#!/usr/bin/env python3
"""Painel de administração do Banco Mundial de Clubes (linha de comando).

As correções NÃO editam os arquivos gerados: ficam em data/world/overrides.json e são aplicadas
pelo importador a cada importação (assim uma atualização das fontes não apaga uma correção, e uma
correção não sobrescreve um dado já preenchido sem "--replace"). Toda correção exige --source.

  admin.py find "palmeiras" [--country BR]      consultar clubes
  admin.py show BR-000003                        ver um clube completo
  admin.py fix BR-000003 founded 1914 --source "https://..." [--replace]
  admin.py add --country BR --name "Clube X" --city "Cidade" --source "https://..." [--founded 1950]
  admin.py division BR-000003 CP-BR-1 --source "..."   (registra a liga em overrides -> aplicada na importação)
  admin.py historic BR-000003 --year 2019 --source "..."
  admin.py duplicates                            nomes parecidos no mesmo país (para conferir)
  admin.py incomplete [--country BR]             clubes ativos sem cidade, fundação ou estádio
  admin.py update --src <pasta>                  baixa as fontes de novo e reimporta (IDs preservados)
  admin.py validate                              confere IDs únicos, formato e referências
"""
import argparse, collections, datetime, json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W = os.path.join(ROOT, "data", "world")
OV = os.path.join(W, "overrides.json")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from import_clubs import norm, key_name  # noqa: E402


def load(name):
    return json.load(open(os.path.join(W, name), encoding="utf-8"))


def ov_load():
    return json.load(open(OV, encoding="utf-8")) if os.path.exists(OV) else {"fix": {}, "add": [], "league": {}}


def ov_save(o):
    json.dump(o, open(OV, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("salvo em data/world/overrides.json — rode `admin.py update --src ...` ou o importador para aplicar.")


def club(cid):
    cc = cid.split("-")[0]
    d = load("clubs/%s.json" % cc)
    for c in d["clubs"]:
        if c["id"] == cid:
            return c, d
    return None, d


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    p = sp.add_parser("find"); p.add_argument("q"); p.add_argument("--country")
    p = sp.add_parser("show"); p.add_argument("id")
    p = sp.add_parser("fix"); p.add_argument("id"); p.add_argument("field"); p.add_argument("value")
    p.add_argument("--source", required=True); p.add_argument("--replace", action="store_true")
    p = sp.add_parser("add"); p.add_argument("--country", required=True); p.add_argument("--name", required=True)
    p.add_argument("--city"); p.add_argument("--founded", type=int); p.add_argument("--stadium"); p.add_argument("--source", required=True)
    p = sp.add_parser("division"); p.add_argument("id"); p.add_argument("league"); p.add_argument("--source", required=True)
    p = sp.add_parser("historic"); p.add_argument("id"); p.add_argument("--year", type=int); p.add_argument("--source", required=True)
    sp.add_parser("duplicates")
    p = sp.add_parser("incomplete"); p.add_argument("--country")
    p = sp.add_parser("update"); p.add_argument("--src", required=True)
    sp.add_parser("validate")
    a = ap.parse_args()
    today = datetime.date.today().isoformat()

    if a.cmd == "find":
        q = norm(a.q)
        idx = load("index.json")
        n = 0
        for r in idx["rows"]:
            if (not a.country or r[3] == a.country) and q in r[-1]:
                print("%s  %-40s %s  liga=%s div=%s %s" % (r[0], r[1], r[3], r[4], r[5], "" if r[6] == "a" else "[histórico]"))
                n += 1
        print("%d resultado(s)" % n)
    elif a.cmd == "show":
        c, d = club(a.id)
        if not c:
            sys.exit("não encontrado")
        print(json.dumps({"clube": c, "apelidos": d["aliases"].get(a.id), "simulado": d["sim"].get(a.id), "visual": d["assets"].get(a.id)}, ensure_ascii=False, indent=1))
    elif a.cmd == "fix":
        c, _ = club(a.id)
        if not c:
            sys.exit("ID inexistente")
        val = int(a.value) if a.value.isdigit() else (None if a.value == "null" else a.value)
        if c.get(a.field) not in (None, "", val) and not a.replace:
            sys.exit("%s já tem %s = %r. Para trocar, confira a fonte e use --replace." % (a.id, a.field, c.get(a.field)))
        o = ov_load()
        o.setdefault("fix", {}).setdefault(a.id, {})[a.field] = {"value": val, "source": a.source, "date": today, "replace": a.replace}
        ov_save(o)
    elif a.cmd == "add":
        idx = load("index.json")
        for r in idx["rows"]:
            if r[3] == a.country and norm(r[1]) == norm(a.name):
                sys.exit("já existe: %s %s" % (r[0], r[1]))
        o = ov_load()
        o.setdefault("add", []).append({"country": a.country, "name": a.name, "city": a.city, "founded": a.founded,
                                        "stadium": a.stadium, "source": a.source, "date": today})
        ov_save(o)
    elif a.cmd == "division":
        comps = {c["id"] for c in load("competitions.json")}
        if a.league not in comps:
            sys.exit("competição inexistente: %s" % a.league)
        o = ov_load()
        o.setdefault("league", {})[a.id] = {"value": a.league, "source": a.source, "date": today}
        ov_save(o)
    elif a.cmd == "historic":
        o = ov_load()
        f = o.setdefault("fix", {}).setdefault(a.id, {})
        f["status"] = {"value": "historico", "source": a.source, "date": today, "replace": True}
        if a.year:
            f["dissolved"] = {"value": a.year, "source": a.source, "date": today}
        ov_save(o)
    elif a.cmd == "duplicates":
        g = collections.defaultdict(list)
        for r in load("index.json")["rows"]:
            g[(r[3], key_name(r[1]))].append(r)
        for k, v in g.items():
            if len(v) > 1:
                print("%s: %s" % (k[0], " / ".join("%s %s" % (x[0], x[1]) for x in v)))
    elif a.cmd == "incomplete":
        n = 0
        for c0 in load("countries.json"):
            if a.country and c0["id"] != a.country:
                continue
            p = os.path.join(W, "clubs", c0["id"] + ".json")
            if not os.path.exists(p):
                continue
            for c in json.load(open(p, encoding="utf-8"))["clubs"]:
                miss = [k for k in ("city", "founded", "stadium") if not c.get(k)]
                if c["status"] == "ativo" and miss:
                    n += 1
                    if a.country:
                        print("%s %-36s falta: %s" % (c["id"], c["name"], ", ".join(miss)))
        print("%d clube(s) ativo(s) incompleto(s)" % n)
    elif a.cmd == "update":
        subprocess.run([sys.executable, os.path.join(os.path.dirname(__file__), "import_clubs.py"), "--src", a.src, "--fetch"], check=True)
    elif a.cmd == "validate":
        idx = load("index.json")
        ids = [r[0] for r in idx["rows"]]
        reg = load("id_registry.json")
        errs = []
        if len(ids) != len(set(ids)):
            errs.append("IDs repetidos")
        bad = [i for i in ids if not re.fullmatch(r"[A-Z]{2}\d?-\d{6}", i)]
        if bad:
            errs.append("IDs fora do formato: %s" % bad[:5])
        vals = list(reg["refs"].values())
        if len(vals) != len(set(vals)):
            errs.append("registro de IDs com ID repetido")
        comps = {c["id"] for c in load("competitions.json")}
        for r in idx["rows"]:
            if r[4] and r[4] not in comps:
                errs.append("%s aponta para competição inexistente %s" % (r[0], r[4]))
        for x in load("club_competitions.json"):
            if x["club"] not in set(ids):
                errs.append("club_competitions com clube inexistente %s" % x["club"]); break
        print("OK: %d clubes, IDs únicos e estáveis" % len(ids) if not errs else "\n".join(errs))
        sys.exit(1 if errs else 0)


if __name__ == "__main__":
    main()
