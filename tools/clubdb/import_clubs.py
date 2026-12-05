#!/usr/bin/env python3
"""Importador do Banco Mundial de Clubes (Rumo ao Estrelato Mobile, v19.1).

Fontes (licenças verificadas, ambas CC0 1.0 / domínio público):
  - openfootball/clubs       -> cadastro: nome, apelidos, cidade, região, fundação, estádio, extintos
  - openfootball/football.json -> participantes das ligas por temporada (liga atual e divisão)
Nada é inventado: campo sem fonte fica null. Atributos de jogo (força, reputação...) são
SIMULADOS pelo balanceamento e ficam separados, marcados como "sim".

Uso:
  python3 tools/clubdb/import_clubs.py --src <pasta com of_clubs e fj> [--fetch]
  --fetch clona as fontes (git) dentro de --src.
Saída: data/world/*.json + data/world/IMPORT_REPORT.md
IDs permanentes: data/world/id_registry.json (nunca muda; reimportar só acrescenta IDs novos).
"""
import argparse, collections, datetime, glob, hashlib, json, os, re, subprocess, sys, unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "data", "world")
TODAY = datetime.date.today().isoformat()

SOURCES = {
    "of_clubs": ("https://github.com/openfootball/clubs.git", "CC0-1.0"),
    "fj": ("https://github.com/openfootball/football.json.git", "CC0-1.0"),
}

CONTINENTS = {
    "europe": "Europa", "south-america": "América do Sul", "north-america": "América do Norte",
    "central-america": "América Central", "caribbean": "Caribe", "africa": "África",
    "asia": "Ásia", "middle-east": "Ásia", "pacific": "Oceania",
}

# pasta openfootball -> (código do jogo, nome em português). Códigos de 2 letras, estáveis.
COUNTRIES = {
    "brazil": ("BR", "Brasil"), "argentina": ("AR", "Argentina"), "uruguay": ("UY", "Uruguai"),
    "chile": ("CL", "Chile"), "colombia": ("CO", "Colômbia"), "peru": ("PE", "Peru"),
    "paraguay": ("PY", "Paraguai"), "bolivia": ("BO", "Bolívia"), "ecuador": ("EC", "Equador"),
    "venezuela": ("VE", "Venezuela"), "suriname": ("SR", "Suriname"), "guyana": ("GY", "Guiana"),
    "england": ("EN", "Inglaterra"), "scotland": ("SC", "Escócia"), "wales": ("WA", "País de Gales"),
    "northern-ireland": ("NI", "Irlanda do Norte"), "ireland": ("IE", "Irlanda"),
    "spain": ("ES", "Espanha"), "germany": ("DE", "Alemanha"), "italy": ("IT", "Itália"),
    "france": ("FR", "França"), "portugal": ("PT", "Portugal"), "netherlands": ("NL", "Holanda"),
    "belgium": ("BE", "Bélgica"), "turkey": ("TR", "Turquia"), "austria": ("AT", "Áustria"),
    "switzerland": ("CH", "Suíça"), "greece": ("GR", "Grécia"), "russia": ("RU", "Rússia"),
    "ukraine": ("UA", "Ucrânia"), "poland": ("PL", "Polônia"), "czech-republic": ("CZ", "Tchéquia"),
    "slovakia": ("SK", "Eslováquia"), "hungary": ("HU", "Hungria"), "romania": ("RO", "Romênia"),
    "bulgaria": ("BG", "Bulgária"), "serbia": ("RS", "Sérvia"), "croatia": ("HR", "Croácia"),
    "slovenia": ("SI", "Eslovênia"), "bosnia-n-herzegovina": ("BA", "Bósnia e Herzegovina"),
    "montenegro": ("ME", "Montenegro"), "macedonia": ("MK", "Macedônia do Norte"),
    "albania": ("AL", "Albânia"), "kosovo": ("XK", "Kosovo"), "andorra": ("AD", "Andorra"),
    "armenia": ("AM", "Armênia"), "azerbaijan": ("AZ", "Azerbaijão"), "georgia": ("GE", "Geórgia"),
    "belarus": ("BY", "Belarus"), "moldova": ("MD", "Moldávia"), "lithuania": ("LT", "Lituânia"),
    "latvia": ("LV", "Letônia"), "latvija": ("LV", "Letônia"), "estonia": ("EE", "Estônia"), "finland": ("FI", "Finlândia"),
    "sweden": ("SE", "Suécia"), "norway": ("NO", "Noruega"), "denmark": ("DK", "Dinamarca"),
    "iceland": ("IS", "Islândia"), "faroe-islands": ("FO", "Ilhas Faroé"), "luxembourg": ("LU", "Luxemburgo"),
    "liechtenstein": ("LI", "Liechtenstein"), "malta": ("MT", "Malta"), "cyprus": ("CY", "Chipre"),
    "israel": ("IL", "Israel"), "kazakhstan": ("KZ", "Cazaquistão"), "gibraltar": ("GI", "Gibraltar"),
    "san-marino": ("SM", "San Marino"), "monaco": ("MC", "Mônaco"),
    "united-states": ("US", "Estados Unidos"), "canada": ("CA", "Canadá"), "mexico": ("MX", "México"),
    "costa-rica": ("CR", "Costa Rica"), "honduras": ("HN", "Honduras"), "guatemala": ("GT", "Guatemala"),
    "el-salvador": ("SV", "El Salvador"), "panama": ("PA", "Panamá"), "nicaragua": ("NI2", "Nicarágua"),
    "belize": ("BZ", "Belize"), "jamaica": ("JM", "Jamaica"), "haiti": ("HT", "Haiti"),
    "trinidad-n-tobago": ("TT", "Trinidad e Tobago"), "puerto-rico": ("PR", "Porto Rico"),
    "anguilla": ("AI", "Anguila"), "cuba": ("CU", "Cuba"), "dominican-republic": ("DO", "República Dominicana"),
    "japan": ("JP", "Japão"), "south-korea": ("KR", "Coreia do Sul"), "china": ("CN", "China"),
    "india": ("IN", "Índia"), "thailand": ("TH", "Tailândia"), "vietnam": ("VN", "Vietnã"),
    "indonesia": ("ID", "Indonésia"), "malaysia": ("MY", "Malásia"), "singapore": ("SG", "Singapura"),
    "hong-kong": ("HK", "Hong Kong"), "philippines": ("PH", "Filipinas"), "uzbekistan": ("UZ", "Uzbequistão"),
    "saudi-arabia": ("SA", "Arábia Saudita"), "united-arab-emirates": ("AE", "Emirados Árabes Unidos"),
    "qatar": ("QA", "Catar"), "iran": ("IR", "Irã"), "iraq": ("IQ", "Iraque"), "jordan": ("JO", "Jordânia"),
    "kuwait": ("KW", "Kuwait"), "bahrain": ("BH", "Bahrein"), "oman": ("OM", "Omã"), "lebanon": ("LB", "Líbano"),
    "syria": ("SY", "Síria"),
    "australia": ("AU", "Austrália"), "new-zealand": ("NZ", "Nova Zelândia"),
    "egypt": ("EG", "Egito"), "morocco": ("MA", "Marrocos"), "tunisia": ("TN", "Tunísia"),
    "algeria": ("DZ", "Argélia"), "south-africa": ("ZA", "África do Sul"), "nigeria": ("NG", "Nigéria"),
    "ghana": ("GH", "Gana"), "congo-dr": ("CD", "RD Congo"), "kenya": ("KE", "Quênia"),
    "cameroon": ("CM", "Camarões"), "ivory-coast": ("CI", "Costa do Marfim"), "senegal": ("SN", "Senegal"),
    "angola": ("AO", "Angola"), "mozambique": ("MZ", "Moçambique"), "tanzania": ("TZ", "Tanzânia"),
    "zambia": ("ZM", "Zâmbia"), "zimbabwe": ("ZW", "Zimbábue"), "ethiopia": ("ET", "Etiópia"),
    "sudan": ("SD", "Sudão"), "libya": ("LY", "Líbia"), "mali": ("ML", "Mali"), "uganda": ("UG", "Uganda"),
}

# football.json: código da liga -> (país, divisão, nome)
LEAGUES = {
    "en.1": ("EN", 1, "Premier League"), "en.2": ("EN", 2, "Championship"), "en.3": ("EN", 3, "League One"),
    "en.4": ("EN", 4, "League Two"), "de.1": ("DE", 1, "Bundesliga"), "de.2": ("DE", 2, "2. Bundesliga"),
    "es.1": ("ES", 1, "La Liga"), "es.2": ("ES", 2, "Segunda División"), "it.1": ("IT", 1, "Serie A"),
    "it.2": ("IT", 2, "Serie B"), "fr.1": ("FR", 1, "Ligue 1"), "fr.2": ("FR", 2, "Ligue 2"),
    "pt.1": ("PT", 1, "Primeira Liga"), "nl.1": ("NL", 1, "Eredivisie"), "be.1": ("BE", 1, "Pro League"),
    "tr.1": ("TR", 1, "Süper Lig"), "at.1": ("AT", 1, "Bundesliga (Áustria)"), "at.2": ("AT", 2, "2. Liga (Áustria)"),
    "gr.1": ("GR", 1, "Super League (Grécia)"), "sco.1": ("SC", 1, "Premiership (Escócia)"),
    "br.1": ("BR", 1, "Brasileirão Série A"), "br.2": ("BR", 2, "Brasileirão Série B"),
    "ar.1": ("AR", 1, "Liga Profesional (Argentina)"), "co.1": ("CO", 1, "Primera A (Colômbia)"),
    "mx.1": ("MX", 1, "Liga MX"), "jp.1": ("JP", 1, "J1 League"), "cn.1": ("CN", 1, "Super League (China)"),
    "au.1": ("AU", 1, "A-League"), "eg.1": ("EG", 1, "Premier League (Egito)"), "ma.1": ("MA", 1, "Botola Pro"),
    "dz.1": ("DZ", 1, "Ligue 1 (Argélia)"), "mls": ("US", 1, "Major League Soccer"),
}
# ligas que recebem clubes de outro país (associação de fato, não muda o país do clube)
CROSS = {"EN": ["WA"], "FR": ["MC"], "US": ["CA"], "ES": ["AD"], "AU": ["NZ"], "IT": ["SM"], "CH": ["LI"]}
CUPS = {"uefa.cl": ("EU", "UEFA Champions League"), "copa.l": ("SA", "Copa Libertadores")}

RESERVE_RE = re.compile(r"(\bII\b|\bIII\b|\bU-?2[13]\b|\bU-?19\b|\bReserves?\b|\bB\b$|\s2$|\bAcademy\b)")
WOMEN_RE = re.compile(r"(\bWomen\b|\bLadies\b|\bFemenino\b|\bFeminino\b|\bFrauen\b|\bFéminine\b)", re.I)


def norm(s):
    s = unicodedata.normalize("NFKD", s)
    s = "".join(c for c in s if not unicodedata.combining(c)).lower()
    s = re.sub(r"[^a-z0-9 ]+", " ", s.replace("ß", "ss"))
    return re.sub(r"\s+", " ", s).strip()


GENERIC = {"fc", "cf", "sc", "ac", "afc", "cd", "ca", "club", "de", "sv", "fk", "sk", "the", "football", "futebol", "clube",
           "ec", "se", "aa", "cr", "ad", "us", "as", "ss", "kv", "rc", "ud", "sd", "cs", "nk", "tsv", "vfb", "vfl", "bk", "if", "ik"}


def key_name(s):
    w = [x for x in norm(s).split() if x not in GENERIC]
    return " ".join(w) or norm(s)


def fetch(src):
    os.makedirs(src, exist_ok=True)
    for d, (url, _) in SOURCES.items():
        p = os.path.join(src, d)
        if os.path.isdir(p):
            subprocess.run(["git", "-C", p, "pull", "--ff-only"], check=False)
        else:
            subprocess.run(["git", "clone", "--depth", "1", url, p], check=True)


def git_rev(p):
    try:
        return subprocess.run(["git", "-C", p, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip() or None
    except Exception:
        return None


def parse_int(s):
    s = s.replace("_", "").replace(".", "").strip()
    return int(s) if s.isdigit() else None


def parse_stadiums(path):
    """Estádios: 'Nome, capacidade, [ano,] Cidade' + apelidos '| ...'."""
    out, cur = [], None
    for raw in open(path, encoding="utf-8"):
        mc = re.match(r"^#\s*club:\s*(.+?)\s*$", raw.strip())
        if mc and cur:
            cur.setdefault("clubs", []).append(mc.group(1))
            continue
        line = raw.split("#")[0].rstrip()
        if not line.strip() or line.lstrip().startswith("="):
            continue
        if line.lstrip().startswith("|"):
            if cur:
                cur["aliases"] += [a.strip().replace("$", "") for a in line.strip()[1:].split("|") if a.strip()]
            continue
        if raw[0] in " \t":
            continue
        parts = [p.strip() for p in line.split(",")]
        name = parts[0].replace("$", "")
        cap = parse_int(parts[1]) if len(parts) > 1 else None
        city = None
        rest = parts[2:] if cap is not None else parts[1:]
        rest = [r for r in rest if not re.fullmatch(r"\d{4}", r)]
        if rest:
            city = rest[-1]
        cur = {"name": name, "capacity": cap, "city": city, "aliases": []}
        out.append(cur)
    return out


def parse_clubs(path):
    """Clubes: '[ii)] Nome[ (1928-2019)], [ano,] [@ Estádio,] Cidade' + apelidos '| ...'."""
    out, cur, region = [], None, None
    for raw in open(path, encoding="utf-8"):
        line = re.split(r"\s#", raw.rstrip("\n"))[0].rstrip()
        if line.startswith("#"):
            continue
        st = line.strip()
        if not st:
            continue
        m = re.match(r"^==\s*(.+?)\s*=*$", st)
        if m and st.startswith("=="):
            rg = m.group(1).strip()
            if rg.strip("= "):   # linha só de "=" é separador, não região
                region = rg
            continue
        if st.startswith("="):
            continue
        if st.startswith("|"):
            if cur:
                for a in st[1:].split("|"):
                    a = re.sub(r"\[[a-z]{2}\]", "", a).strip()
                    if a and a not in cur["aliases"] and a != cur["name"]:
                        cur["aliases"].append(a)
            continue
        if raw[0] in " \t":
            continue   # endereço
        reserve = False
        if st.startswith("ii)"):
            reserve = True
            st = st[3:].strip()
        parts = [p.strip() for p in st.split(",")]
        name = parts[0]
        status, start, end = "ativo", None, None
        mh = re.search(r"\((\d{4})?\s*-\s*(\d{4})?\)", name)
        if mh:
            start = int(mh.group(1)) if mh.group(1) else None
            end = int(mh.group(2)) if mh.group(2) else None
            name = name[:mh.start()].strip()
            if end:
                status = "historico"
        founded, stadium, city = start, None, None
        for p in parts[1:]:
            if re.fullmatch(r"\d{4}", p):
                founded = int(p)
            elif p.startswith("@"):
                stadium = p[1:].strip().replace("$", "") or None
            elif p:
                city = p
        if city:
            city = re.split(r"\s*[›>]\s*", city)[0].strip()
            city = re.sub(r"\s+", " ", city)
        cur = {"name": name, "aliases": [], "city": city or None, "region": region, "founded": founded,
               "dissolved": end, "stadium": stadium, "status": status, "reserve": reserve}
        out.append(cur)
    return out


def load_registry():
    p = os.path.join(OUT, "id_registry.json")
    if os.path.exists(p):
        return json.load(open(p, encoding="utf-8"))
    return {"refs": {}, "next": {}}


def ext_ref(cc, c):
    return "openfootball:%s:%s|%s" % (cc, norm(c["name"]), norm(c["city"] or ""))


OV_FIELDS = {"name", "city", "region", "founded", "dissolved", "stadium", "status", "nickname", "short"}


def apply_overrides(merged, reg, countries):
    """overrides.json: {"fix": {ID: {campo: {"value", "source", "date", "replace"?}}}, "add": [...]}.
    Regras: toda correção precisa de fonte; trocar um valor já preenchido exige "replace": true
    (nada sobrescreve dado correto sem validação). Clubes novos ganham ID permanente no registro."""
    p = os.path.join(OUT, "overrides.json")
    log = []
    if not os.path.exists(p):
        return log
    ov = json.load(open(p, encoding="utf-8"))
    by_id = {c.get("id"): c for c in merged if c.get("id")}
    for cid, fields in ov.get("fix", {}).items():
        c = by_id.get(cid)
        if not c:
            log.append("IGNORADO %s: ID inexistente" % cid)
            continue
        for k, v in fields.items():
            if k not in OV_FIELDS or not isinstance(v, dict) or not v.get("source"):
                log.append("IGNORADO %s.%s: campo inválido ou sem fonte" % (cid, k))
                continue
            if c.get(k) not in (None, "", v["value"]) and not v.get("replace"):
                log.append("IGNORADO %s.%s: já tem valor (%s); use replace=true" % (cid, k, c.get(k)))
                continue
            c[k] = v["value"]
            c.setdefault("fixes", []).append({"field": k, "source": v["source"], "date": v.get("date")})
            log.append("OK %s.%s = %s" % (cid, k, v["value"]))
    for n in ov.get("add", []):
        cc = n.get("country")
        if cc not in countries or not n.get("name") or not n.get("source"):
            log.append("IGNORADO novo clube %s: país/nome/fonte faltando" % n.get("name"))
            continue
        c = {"name": n["name"], "aliases": n.get("aliases", []), "city": n.get("city"), "region": n.get("region"),
             "founded": n.get("founded"), "dissolved": n.get("dissolved"), "stadium": n.get("stadium"),
             "status": n.get("status", "ativo"), "reserve": False, "cc": cc, "src_file": "manual:" + n["source"]}
        r = "manual:%s:%s|%s" % (cc, norm(c["name"]), norm(c["city"] or ""))
        if any(x.get("ext") == r for x in merged):
            log.append("IGNORADO novo clube %s: já existe" % n["name"])
            continue
        if r not in reg["refs"]:
            k = int(reg["next"].get(cc, 1))
            reg["refs"][r] = "%s-%06d" % (cc, k)
            reg["next"][cc] = k + 1
        c["id"], c["ext"] = reg["refs"][r], r
        merged.append(c)
        log.append("OK novo clube %s %s" % (c["id"], c["name"]))
    return log


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--fetch", action="store_true")
    a = ap.parse_args()
    if a.fetch:
        fetch(a.src)
    ofc, fj = os.path.join(a.src, "of_clubs"), os.path.join(a.src, "fj")
    rep = collections.OrderedDict()
    reg = load_registry()

    # ---------- países ----------
    countries, raw_clubs, stadiums = {}, [], {}
    skipped_files = []
    for f in sorted(glob.glob(os.path.join(ofc, "*", "*", "*.clubs.txt"))):
        rel = os.path.relpath(f, ofc)
        cont_dir, ctry_dir = rel.split(os.sep)[0], rel.split(os.sep)[1]
        if ctry_dir not in COUNTRIES or cont_dir not in CONTINENTS:
            skipped_files.append(rel)
            continue
        cc, cname = COUNTRIES[ctry_dir]
        countries[cc] = {"id": cc, "name": cname, "continent": CONTINENTS[cont_dir], "src_dir": ctry_dir}
        for c in parse_clubs(f):
            c["cc"], c["src_file"] = cc, rel
            raw_clubs.append(c)
        for sf in glob.glob(os.path.join(os.path.dirname(f), "*.stadiums.txt")):
            stadiums.setdefault(cc, [])
            for s in parse_stadiums(sf):
                if not any(x["name"] == s["name"] for x in stadiums[cc]):
                    stadiums[cc].append(s)
    rep["arquivos ignorados (país sem mapeamento)"] = skipped_files

    # ---------- deduplicação ----------
    # mesmo país + mesmo nome normalizado + mesma cidade = mesmo registro (fundir apelidos).
    # nomes parecidos NÃO são fundidos (só aparecem no relatório como "verificar").
    merged, by_key, dup_resolved = [], {}, []
    for c in raw_clubs:
        k = (c["cc"], norm(c["name"]), norm(c["city"] or ""), c["status"])
        if k in by_key:
            t = by_key[k]
            for al in c["aliases"]:
                if al not in t["aliases"]:
                    t["aliases"].append(al)
            for fld in ("founded", "stadium", "region"):
                if not t.get(fld) and c.get(fld):
                    t[fld] = c[fld]
            dup_resolved.append("%s: %s (%s)" % (c["cc"], c["name"], c["city"]))
            continue
        by_key[k] = c
        merged.append(c)
    similar = collections.defaultdict(list)
    for c in merged:
        similar[(c["cc"], key_name(c["name"]))].append(c)
    to_check = ["%s: %s" % (k[0], " / ".join("%s (%s)" % (x["name"], x["city"]) for x in v))
                for k, v in similar.items() if len(v) > 1]

    # ---------- IDs permanentes ----------
    seen_refs = set()
    for c in merged:
        r = ext_ref(c["cc"], c)
        if r in seen_refs:   # mesmo nome+cidade (ex.: ativo e histórico): ref distinta
            r += "|" + c["status"]
        seen_refs.add(r)
        if r not in reg["refs"]:
            n = int(reg["next"].get(c["cc"], 1))
            reg["refs"][r] = "%s-%06d" % (c["cc"], n)
            reg["next"][c["cc"]] = n + 1
        c["id"], c["ext"] = reg["refs"][r], r

    # ---------- correções do painel (data/world/overrides.json) ----------
    ov_log = apply_overrides(merged, reg, countries)

    # ---------- estádios ----------
    st_rows, st_index, st_club = [], {}, {}
    for cc, lst in sorted(stadiums.items()):
        for i, s in enumerate(lst):
            sid = "ST-%s-%04d" % (cc, i + 1)
            st_rows.append({"id": sid, "name": s["name"], "country": cc, "city": s["city"], "capacity": s["capacity"],
                            "aliases": s["aliases"], "source": "openfootball/clubs"})
            for nm in [s["name"]] + s["aliases"]:
                st_index[(cc, norm(nm))] = sid
            for cn in s.get("clubs", []):
                st_club[(cc, key_name(cn))] = sid
    st_by_id = {s["id"]: s for s in st_rows}
    for c in merged:
        c["stadium_id"] = st_index.get((c["cc"], norm(c["stadium"]))) if c["stadium"] else None
        if not c["stadium"] and c["status"] == "ativo":
            # só quando o arquivo de estádios diz o clube (comentário "club:") e o nome bate
            for nm in [c["name"]] + c["aliases"]:
                sid = st_club.get((c["cc"], key_name(nm)))
                # e a cidade do estádio tem que ser a do clube (Botafogo-SP não ganha o estádio do Botafogo-RJ)
                if sid and c["city"] and norm(st_by_id[sid]["city"] or "") == norm(c["city"]):
                    c["stadium_id"] = sid
                    break
        if c["stadium"] and not c["stadium_id"]:
            sid = "ST-%s-C%s" % (c["cc"], c["id"].split("-")[1])
            st_rows.append({"id": sid, "name": c["stadium"], "country": c["cc"], "city": c["city"], "capacity": None,
                            "aliases": [], "source": "openfootball/clubs"})
            st_by_id[sid] = st_rows[-1]
            c["stadium_id"] = sid

    # ---------- competições e temporadas ----------
    name_idx = collections.defaultdict(list)
    for c in merged:
        if c["status"] != "ativo":
            continue
        for nm in [c["name"]] + c["aliases"]:
            name_idx[(c["cc"], norm(nm))].append(c)
            name_idx[(c["cc"], key_name(nm))].append(c)
    comps, seasons, cc_rows, unmatched = {}, {}, [], collections.defaultdict(set)
    latest = {}
    for sd in sorted(os.listdir(fj)):
        if not re.fullmatch(r"\d{4}(-\d{2})?", sd):
            continue
        season = sd.replace("-", "/")
        for jf in sorted(glob.glob(os.path.join(fj, sd, "*.json"))):
            code = os.path.basename(jf)[:-5]
            if code.endswith("-full"):
                continue
            league = LEAGUES.get(code)
            cup = CUPS.get(code)
            if not league and not cup:
                continue
            try:
                d = json.load(open(jf, encoding="utf-8"))
            except Exception:
                continue
            teams = set()
            for m in d.get("matches", []):
                teams.update([m.get("team1"), m.get("team2")])
            for r in d.get("rounds", []):
                for m in r.get("matches", []):
                    t1, t2 = m.get("team1"), m.get("team2")
                    teams.update([t1.get("name") if isinstance(t1, dict) else t1, t2.get("name") if isinstance(t2, dict) else t2])
            teams.discard(None)
            cid = "CP-" + code.upper().replace(".", "-")
            if cid not in comps:
                if league:
                    comps[cid] = {"id": cid, "name": league[2], "type": "liga", "country": league[0], "division": league[1], "source": "openfootball/football.json"}
                else:
                    comps[cid] = {"id": cid, "name": cup[1], "type": "copa continental", "country": None, "region": cup[0], "division": None, "source": "openfootball/football.json"}
            seasons[season] = {"id": season, "label": season}
            if not league:
                continue   # copas continentais: só a competição (clubes de vários países, nomes ambíguos)
            cc = league[0]
            for t in sorted(teams):
                hits = []
                for c2 in [cc] + CROSS.get(cc, []):
                    hits = name_idx.get((c2, norm(t))) or name_idx.get((c2, key_name(t))) or []
                    if hits: break
                uniq = {h["id"]: h for h in hits}
                if len(uniq) != 1:
                    unmatched[cid].add(t + (" (ambíguo)" if len(uniq) > 1 else ""))
                    continue
                club = list(uniq.values())[0]
                cc_rows.append({"club": club["id"], "competition": cid, "season": season})
                key = sd.split("-")[0]
                prev = latest.get(club["id"])
                if prev is None or key > prev[0] or (key == prev[0] and league[1] < prev[1]):
                    latest[club["id"]] = (key, league[1], cid, season)

    # liga definida no painel (admin.py division) vale mais que a dedução pelas temporadas
    ovp = os.path.join(OUT, "overrides.json")
    if os.path.exists(ovp):
        for cid, v in json.load(open(ovp, encoding="utf-8")).get("league", {}).items():
            cp = comps.get(v.get("value"))
            if cp and v.get("source") and any(c["id"] == cid for c in merged):
                latest[cid] = ("9999", cp["division"], cp["id"], "manual")
                ov_log.append("OK %s liga = %s" % (cid, cp["id"]))

    # ---------- clubes ----------
    clubs = []
    for c in merged:
        lv = latest.get(c["id"])
        kind = "reserva" if (c["reserve"] or RESERVE_RE.search(c["name"])) else ("feminino" if WOMEN_RE.search(c["name"]) else "principal")
        short = min([c["name"]] + [x for x in c["aliases"] if len(x) >= 3], key=len) if c["aliases"] else c["name"]
        st = st_by_id.get(c["stadium_id"]) if c["stadium_id"] else None
        kt = set(key_name(short).split())
        official = max([c["name"]] + [x for x in c["aliases"] if kt and kt <= set(norm(x).split())], key=len)
        clubs.append({
            "id": c["id"], "name": c["name"], "official": official, "short": short, "nickname": None,
            "country": c["cc"], "continent": countries[c["cc"]]["continent"], "city": c["city"], "region": c["region"],
            "founded": c["founded"], "dissolved": c["dissolved"], "stadium": c["stadium_id"],
            "stadium_name": st["name"] if st else None, "capacity": st["capacity"] if st else None,
            "league": lv[2] if lv else None, "division": lv[1] if lv else None, "league_season": lv[3] if lv else None,
            "level": lv[1] if lv else None, "status": c["status"], "kind": kind,
            "source": "openfootball/clubs:" + c["src_file"], "ext_ref": c["ext"], "verified": TODAY,
        })
    clubs.sort(key=lambda x: x["id"])
    aliases = [{"club": c["id"], "alias": al} for c in merged for al in c["aliases"]]

    # ---------- atributos SIMULADOS (balanceamento do jogo, não são dados oficiais) ----------
    def h(s, k):
        return int(hashlib.sha1((s + k).encode()).hexdigest()[:6], 16) % 1000 / 1000.0
    country_tier = {"EN": 10, "ES": 9, "DE": 9, "IT": 9, "FR": 8, "PT": 7, "NL": 7, "BR": 8, "AR": 7, "BE": 5, "TR": 5, "SA": 5,
                    "US": 5, "MX": 6, "JP": 5, "KR": 4, "SC": 4, "AT": 4, "CH": 4, "GR": 4, "RU": 4, "UY": 4, "CO": 4, "CL": 3}
    sim = []
    for c in clubs:
        if c["status"] != "ativo":
            continue
        t = country_tier.get(c["country"], 2)
        div = c["division"] or 4   # sem liga conhecida = tratado como divisão de acesso (simulado)
        base = 40 + t * 4.2 - (div - 1) * 7 + (h(c["id"], "s") - 0.5) * 8
        if c["kind"] == "reserva":
            base -= 8
        f = max(30, min(90, round(base)))
        def att(k, spread=10):
            return max(1, min(99, round(f + (h(c["id"], k) - 0.5) * spread)))
        sim.append({"club": c["id"], "sim": True, "strength": f, "reputation": att("r", 14), "finance": att("f", 18),
                    "training": att("t", 12), "infrastructure": att("i", 12), "fans": att("x", 20),
                    "prestige": att("p", 14), "level": div})

    # ---------- escudos/uniformes genéricos (originais do jogo, determinísticos pelo ID) ----------
    PAL = ["#c41e3a", "#1f4fb5", "#f5a623", "#1f7a3d", "#111111", "#ffffff", "#6cb4ee", "#7a1020", "#e8c547", "#5c2d91",
           "#f36c21", "#0b2a5b", "#d6162d", "#2e7d32", "#9e9e9e", "#00838f"]
    assets = []
    for c in clubs:
        hv = int(hashlib.sha1(c["id"].encode()).hexdigest(), 16)
        p1 = PAL[hv % len(PAL)]
        p2 = PAL[(hv >> 4) % len(PAL)]
        if p2 == p1:
            p2 = "#ffffff" if p1 != "#ffffff" else "#111111"
        assets.append({"club": c["id"], "crest": {"shape": (hv >> 8) % 6, "emblem": (hv >> 12) % 10, "c1": p1, "c2": p2},
                       "kits": {"home": {"c1": p1, "c2": p2, "pattern": (hv >> 16) % 4},
                                "away": {"c1": p2, "c2": p1, "pattern": (hv >> 18) % 4},
                                "third": {"c1": PAL[(hv >> 20) % len(PAL)], "c2": "#111111", "pattern": (hv >> 22) % 4},
                                "gk": {"c1": PAL[(hv >> 24) % len(PAL)], "c2": "#111111", "pattern": 0}},
                       "generic": True, "official_colors": False})

    # ---------- índice de busca (compacto, carregado sob demanda) ----------
    sim_st = {x["club"]: x["strength"] for x in sim}
    index = [[c["id"], c["name"], c["short"], c["country"], c["league"], c["division"], c["status"][0], c["kind"][0], sim_st.get(c["id"], 0),
              " ".join(sorted({norm(x) for x in [c["name"], c["short"], c["city"] or ""] + [a["alias"] for a in aliases if a["club"] == c["id"]][:6]}))]
             for c in clubs]

    # ---------- escrever ----------
    os.makedirs(os.path.join(OUT, "clubs"), exist_ok=True)
    def dump(name, obj):
        with open(os.path.join(OUT, name), "w", encoding="utf-8") as fh:
            json.dump(obj, fh, ensure_ascii=False, separators=(",", ":"))
    for f in glob.glob(os.path.join(OUT, "clubs", "*.json")):
        os.remove(f)
    by_cc = collections.defaultdict(list)
    for c in clubs:
        by_cc[c["country"]].append(c)
    al_by = collections.defaultdict(list)
    for x in aliases:
        al_by[x["club"]].append(x["alias"])
    sim_by = {x["club"]: x for x in sim}
    as_by = {x["club"]: x for x in assets}
    for cc, lst in by_cc.items():
        dump("clubs/%s.json" % cc, {"country": cc, "clubs": lst, "aliases": {c["id"]: al_by.get(c["id"], []) for c in lst},
                                     "sim": {c["id"]: sim_by[c["id"]] for c in lst if c["id"] in sim_by},
                                     "assets": {c["id"]: as_by[c["id"]] for c in lst}})
    for cc in countries:
        countries[cc]["clubs"] = len(by_cc.get(cc, []))
    dump("countries.json", sorted(countries.values(), key=lambda x: x["id"]))
    dump("competitions.json", sorted(comps.values(), key=lambda x: x["id"]))
    dump("seasons.json", sorted(seasons.values(), key=lambda x: x["id"]))
    dump("club_competitions.json", cc_rows)
    dump("stadiums.json", st_rows)
    dump("index.json", {"cols": ["id", "name", "short", "country", "league", "division", "status", "kind", "strength", "search"], "rows": index})
    with open(os.path.join(OUT, "id_registry.json"), "w", encoding="utf-8") as fh:
        json.dump(reg, fh, ensure_ascii=False, indent=0, sort_keys=True)

    # ---------- relatório ----------
    active = [c for c in clubs if c["status"] == "ativo"]
    unique_main = [c for c in active if c["kind"] == "principal"]
    incomplete = [c for c in active if not c["city"] or not c["founded"] or not c["stadium"]]
    meta = {"generated": TODAY, "sources": {k: {"url": v[0], "license": v[1], "rev": git_rev(os.path.join(a.src, k))} for k, v in SOURCES.items()},
            "total_records": len(raw_clubs), "unique_records": len(clubs), "active": len(active), "historic": len(clubs) - len(active),
            "active_main_clubs": len(unique_main), "reserve_teams": sum(1 for c in active if c["kind"] == "reserva"),
            "women_teams": sum(1 for c in active if c["kind"] == "feminino"), "countries": len(countries),
            "competitions": len(comps), "seasons": len(seasons), "stadiums": len(st_rows), "club_competitions": len(cc_rows),
            "with_league": sum(1 for c in clubs if c["league"]), "incomplete_active": len(incomplete),
            "duplicates_resolved": len(dup_resolved), "similar_names_to_check": len(to_check)}
    dump("meta.json", meta)
    L = ["# Relatório de importação — Banco Mundial de Clubes", "", "Gerado em %s por `tools/clubdb/import_clubs.py`." % TODAY, ""]
    L += ["## Totais", "", "| | |", "|---|---|"] + ["| %s | %s |" % (k, v) for k, v in meta.items() if not isinstance(v, dict)]
    L += ["", "## Fontes e licenças", ""] + ["- %s — %s (licença %s, revisão %s)" % (k, v["url"], v["license"], v["rev"]) for k, v in meta["sources"].items()]
    L += ["", "## Clubes por continente", ""]
    for k, v in sorted(collections.Counter(c["continent"] for c in clubs).items(), key=lambda x: -x[1]):
        L.append("- %s: %d" % (k, v))
    L += ["", "## Clubes por país (total / ativos / principais ativos)", ""]
    for cc in sorted(by_cc, key=lambda x: -len(by_cc[x])):
        lst = by_cc[cc]
        L.append("- %s %s: %d / %d / %d" % (cc, countries[cc]["name"], len(lst), sum(1 for c in lst if c["status"] == "ativo"),
                                            sum(1 for c in lst if c["status"] == "ativo" and c["kind"] == "principal")))
    L += ["", "## Competições", ""] + ["- %s %s (%s, divisão %s)" % (c["id"], c["name"], c.get("country") or c.get("region"), c["division"]) for c in sorted(comps.values(), key=lambda x: x["id"])]
    L += ["", "## Nomes de liga sem correspondência segura (não associados — nada foi chutado)", ""]
    for cid, ts in sorted(unmatched.items()):
        L.append("- %s: %s" % (cid, ", ".join(sorted(ts))))
    L += ["", "## Duplicidades resolvidas (mesmo país, nome e cidade: apelidos fundidos)", ""] + ["- " + x for x in dup_resolved]
    L += ["", "## Nomes parecidos mantidos separados (verificar no painel)", ""] + ["- " + x for x in to_check[:400]]
    L += ["", "## Correções do painel aplicadas", ""] + ["- " + x for x in ov_log]
    L += ["", "## Arquivos de origem ignorados", ""] + ["- " + x for x in skipped_files]
    open(os.path.join(OUT, "IMPORT_REPORT.md"), "w", encoding="utf-8").write("\n".join(L) + "\n")
    print(json.dumps(meta, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
