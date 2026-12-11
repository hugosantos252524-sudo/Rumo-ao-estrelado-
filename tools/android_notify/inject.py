#!/usr/bin/env python3
"""v21.8: coloca as notificações do sistema no APK exportado pelo Godot, sem o build Gradle.

O que faz (o APK de entrada não é alterado; sai um APK novo, alinhado e assinado):
  1. compila RAENotifyBridge + NotifyReceiver + NotifyStore (javac --release 8 contra um android.jar)
     e converte para classes2.dex (dx); o Android carrega classes2.dex junto do classes.dex;
  2. acrescenta ao AndroidManifest.xml binário o <receiver> do alarme
     (com.hugogamestudio.rae.notify.NotifyReceiver, exported=false, sem intent-filter);
  3. regrava o zip mantendo o modo de compressão de cada arquivo (resources.arsc e .so continuam
     sem compressão), tira a assinatura antiga, alinha (zipalign -p 4) e assina (apksigner).

As permissões (POST_NOTIFICATIONS) vêm do próprio export do Godot (permissions/custom_permissions).
O GDScript chama a ponte pelo JavaClassWrapper (scripts/notify/local_notif.gd).

Uso:
  python3 tools/android_notify/inject.py ENTRADA.apk SAIDA.apk --android-jar android.jar \
      --keystore KS --ks-alias ALIAS   (a senha vem da variável de ambiente RAE_KS_PASS)
  --check SAIDA.apk : só confere se o APK já tem o receptor e o classes2.dex.
"""
import argparse
import os
import struct
import subprocess
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src", "com", "hugogamestudio", "rae", "notify")
JAVA = ["RAENotifyBridge.java", "NotifyReceiver.java", "NotifyStore.java"]
RECEIVER = "com.hugogamestudio.rae.notify.NotifyReceiver"
ANDROID_NS = "http://schemas.android.com/apk/res/android"
ATTR_NAME = 0x01010003
ATTR_EXPORTED = 0x01010010

# ---------------------------------------------------------------- AXML (manifesto binário)
T_STRPOOL, T_XML, T_RESMAP = 0x0001, 0x0003, 0x0180
T_START_EL, T_END_EL = 0x0102, 0x0103
UTF8_FLAG = 0x100


def _read_pool(buf, off):
    typ, hsz, size, count, styles, flags, s_start, st_start = struct.unpack_from("<HHIIIIII", buf, off)
    assert typ == T_STRPOOL
    if styles != 0:
        raise SystemExit("manifesto com estilos no string pool: formato não suportado")
    utf8 = bool(flags & UTF8_FLAG)
    offs = struct.unpack_from("<%dI" % count, buf, off + hsz)
    out = []
    base = off + s_start
    for o in offs:
        p = base + o
        if utf8:
            n = buf[p]; p += 1
            if n & 0x80: p += 1
            blen = buf[p]; p += 1
            if blen & 0x80:
                blen = ((blen & 0x7F) << 8) | buf[p]; p += 1
            out.append(bytes(buf[p:p + blen]).decode("utf-8"))
        else:
            n = struct.unpack_from("<H", buf, p)[0]; p += 2
            if n & 0x8000:
                n = ((n & 0x7FFF) << 16) | struct.unpack_from("<H", buf, p)[0]; p += 2
            out.append(bytes(buf[p:p + n * 2]).decode("utf-16-le"))
    return out, flags, size


def _enc_len8(n):
    return bytes([n]) if n < 0x80 else bytes([0x80 | (n >> 8), n & 0xFF])


def _write_pool(strings, flags):
    utf8 = bool(flags & UTF8_FLAG)
    data = bytearray()
    offs = []
    for s in strings:
        offs.append(len(data))
        if utf8:
            b = s.encode("utf-8")
            data += _enc_len8(len(s)) + _enc_len8(len(b)) + b + b"\x00"
        else:
            u = s.encode("utf-16-le")
            n = len(u) // 2
            data += (struct.pack("<H", n) if n < 0x8000 else struct.pack("<HH", 0x8000 | (n >> 16), n & 0xFFFF)) + u + b"\x00\x00"
    while len(data) % 4:
        data += b"\x00"
    hsz = 28
    s_start = hsz + 4 * len(strings)
    size = s_start + len(data)
    return struct.pack("<HHIIIIII", T_STRPOOL, hsz, size, len(strings), 0, flags, s_start, 0) + struct.pack("<%dI" % len(strings), *offs) + bytes(data)


def patch_manifest(axml: bytes) -> bytes:
    buf = bytearray(axml)
    typ, hsz, total = struct.unpack_from("<HHI", buf, 0)
    assert typ == T_XML, "não é um AXML"
    pos = hsz
    strings, flags, pool_size = _read_pool(buf, pos)
    pool_end = pos + pool_size
    resmap = []
    rest_start = pool_end
    t2, h2, s2 = struct.unpack_from("<HHI", buf, pool_end)
    if t2 == T_RESMAP:
        resmap = list(struct.unpack_from("<%dI" % ((s2 - h2) // 4), buf, pool_end + h2))
        rest_start = pool_end + s2
    if RECEIVER in strings:
        return bytes(axml)   # já tem o receptor
    def find_attr(resid):
        for i, r in enumerate(resmap):
            if r == resid: return i
        return -1
    i_name = find_attr(ATTR_NAME)
    i_exp = find_attr(ATTR_EXPORTED)
    if i_name < 0:
        raise SystemExit("o manifesto não tem o atributo android:name no mapa de recursos")
    i_ns = strings.index(ANDROID_NS)
    # strings novas vão para o fim (os índices antigos não mudam; o mapa de recursos só cobre o começo)
    def add(s):
        if s in strings[len(resmap):]:
            return len(resmap) + strings[len(resmap):].index(s)
        strings.append(s)
        return len(strings) - 1
    i_receiver = add("receiver")
    i_cls = add(RECEIVER)
    # nós: acha o fim do <application>
    nodes = bytearray(buf[rest_start:])
    p = 0
    insert_at = -1
    while p < len(nodes):
        t, h, s = struct.unpack_from("<HHI", nodes, p)
        if t == T_END_EL:
            name = struct.unpack_from("<I", nodes, p + 20)[0]
            if strings[name] == "application":
                insert_at = p
        p += s
    if insert_at < 0:
        raise SystemExit("o manifesto não tem <application>")
    attrs = [(i_ns, i_name, i_cls, 0x03, i_cls)]   # android:name (string)
    if i_exp >= 0:
        attrs.append((i_ns, i_exp, 0xFFFFFFFF, 0x12, 0))   # android:exported="false" (booleano)
    attrs.sort(key=lambda a: resmap[a[1]])
    body = struct.pack("<IIHHHHHH", 0xFFFFFFFF, i_receiver, 20, 20, len(attrs), 0, 0, 0)
    for ns, nm, raw, dtype, data in attrs:
        body += struct.pack("<IIIHBBI", ns, nm, raw, 8, 0, dtype, data)
    # cabeçalho do nó: type, headerSize=16, size, lineNumber, comment
    start_el = struct.pack("<HHIII", T_START_EL, 16, 16 + len(body), 0, 0xFFFFFFFF) + body
    end_el = struct.pack("<HHIIIII", T_END_EL, 16, 24, 0, 0xFFFFFFFF, 0xFFFFFFFF, i_receiver)
    nodes = nodes[:insert_at] + start_el + end_el + nodes[insert_at:]
    pool = _write_pool(strings, flags)
    resm = b""
    if resmap:
        resm = struct.pack("<HHI", T_RESMAP, 8, 8 + 4 * len(resmap)) + struct.pack("<%dI" % len(resmap), *resmap)
    out = bytearray(struct.pack("<HHI", T_XML, 8, 0)) + pool + resm + nodes
    struct.pack_into("<I", out, 4, len(out))
    return bytes(out)


def has_receiver(axml: bytes) -> bool:
    buf = bytearray(axml)
    strings, _, _ = _read_pool(buf, struct.unpack_from("<HHI", buf, 0)[1])
    return RECEIVER in strings


# ---------------------------------------------------------------- build do dex
def build_dex(android_jar, work, build_tools):
    cls = os.path.join(work, "classes")
    os.makedirs(cls, exist_ok=True)
    subprocess.run(["javac", "--release", "8", "-nowarn", "-cp", android_jar, "-d", cls] + [os.path.join(SRC, f) for f in JAVA], check=True, stderr=subprocess.DEVNULL)
    dex = os.path.join(work, "classes2.dex")
    subprocess.run(["java", "-jar", os.path.join(build_tools, "lib", "dx.jar"), "--dex", "--min-sdk-version=24", "--output=" + dex, cls], check=True, stderr=subprocess.DEVNULL)
    return dex


def rebuild_zip(src_apk, dst, manifest, dex):
    with zipfile.ZipFile(src_apk) as zi, zipfile.ZipFile(dst, "w") as zo:
        names = zi.namelist()
        if "classes2.dex" in names:
            raise SystemExit("o APK já tem classes2.dex: confira antes de injetar")
        for info in zi.infolist():
            n = info.filename
            if n.startswith("META-INF/") and (n.endswith(".SF") or n.endswith(".RSA") or n.endswith(".EC") or n.endswith(".DSA") or n == "META-INF/MANIFEST.MF"):
                continue   # assinatura antiga
            data = zi.read(n)
            ni = zipfile.ZipInfo(n, date_time=info.date_time)
            ni.compress_type = info.compress_type
            ni.external_attr = info.external_attr
            if n == "AndroidManifest.xml":
                data = manifest
            zo.writestr(ni, data)
            if n == "classes.dex":
                dz = zipfile.ZipInfo("classes2.dex", date_time=info.date_time)
                dz.compress_type = info.compress_type
                zo.writestr(dz, open(dex, "rb").read())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("apk")
    ap.add_argument("out", nargs="?")
    ap.add_argument("--android-jar")
    ap.add_argument("--build-tools", default="/root/android-sdk/build-tools/34.0.0")
    ap.add_argument("--keystore")
    ap.add_argument("--ks-alias")
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    if a.check:
        with zipfile.ZipFile(a.apk) as z:
            ok = has_receiver(z.read("AndroidManifest.xml")) and "classes2.dex" in z.namelist()
        print("notificações nativas: %s" % ("OK" if ok else "AUSENTES"))
        sys.exit(0 if ok else 1)
    pw = os.environ.get("RAE_KS_PASS", "")
    if not (a.out and a.android_jar and a.keystore and a.ks_alias and pw):
        raise SystemExit("faltam argumentos (saída, --android-jar, --keystore, --ks-alias e RAE_KS_PASS)")
    with tempfile.TemporaryDirectory() as work:
        dex = build_dex(a.android_jar, work, a.build_tools)
        with zipfile.ZipFile(a.apk) as z:
            man = patch_manifest(z.read("AndroidManifest.xml"))
        raw = os.path.join(work, "raw.apk")
        rebuild_zip(a.apk, raw, man, dex)
        aligned = os.path.join(work, "aligned.apk")
        subprocess.run([os.path.join(a.build_tools, "zipalign"), "-f", "-p", "4", raw, aligned], check=True)
        subprocess.run([os.path.join(a.build_tools, "apksigner"), "sign", "--ks", a.keystore, "--ks-key-alias", a.ks_alias,
                        "--ks-pass", "env:RAE_KS_PASS", "--out", a.out, aligned], check=True)
    print("ok:", a.out)


if __name__ == "__main__":
    main()
