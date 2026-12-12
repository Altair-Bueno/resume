#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["openpyxl>=3.1", "pyyaml>=6", "truststore>=0.10"]
# ///
from __future__ import annotations

import argparse
import concurrent.futures as cf
import datetime as dt
import html
import json
import re
import sys
import time
import unicodedata
import urllib.error
import urllib.request
from pathlib import Path

import truststore
import yaml

truststore.inject_into_ssl()

USER_AGENT = "job-matcher/1.0 (personal job search; low volume)"
EURES_SEARCH = "https://europa.eu/eures/api/jv-searchengine/public/jv-search/search"
EURES_DETAILS = "https://europa.eu/eures/portal/jv-se/jv-details/{id}?lang=en"
MOREJOBS_SITEMAP = "https://www.more-jobs.ch/sitemap.php"
PERIODS = ["LAST_DAY", "LAST_THREE_DAYS", "LAST_WEEK", "LAST_MONTH"]
LANGS = ["English", "German", "French", "Italian"]

LANG_TOKENS = {
    "English": r"englisch\w*|english|anglais|inglese",
    "German": r"deutsch(?!land)\w*|german(?!y)|allemand|tedesco",
    "French": r"franz[öo]e?sisch\w*|fran[cç]ais\w*|french|francese",
    "Italian": r"italienisch\w*|italian(?!y)|italien(?:ne)?\b|italiano",
}
LANG_CONTEXT = re.compile(
    r"kenntnis|skill|fluent|flie(?:ß|ss)end|\b[abc][12]\b|courant|sprach|language|langue|lingua|"
    r"mündlich|schriftlich|wort und schrift|proficien|native|mutterspr|verhandlungssicher|"
    r"ma[iî]trise|communicat|spoken|written|niveau|level|parl[ée]|écrit|requis|vorausgesetzt|"
    r"von vorteil|a plus|advantage|atout|nice to have|wünschenswert",
    re.I,
)
LANG_BONUS = re.compile(
    r"\ba plus\b|advantage|von vorteil|\bvorteil|atout|un plus|nice to have|wünschenswert|"
    r"von nutzen|desirable|preferred|bevorzugt|idéalement|ideally|is a bonus|\bbonus\b",
    re.I,
)
LANG_REQUIRED = re.compile(
    r"fluent|flie(?:ß|ss)end|sehr gut\w*|verhandlungssicher|mutterspr\w*|native|\bc[12]\b|\bmust\b|"
    r"required|vorausgesetzt|zwingend|erforderlich|courant|excellent\w*|ausgezeichnet\w*|stilsicher|"
    r"indispensable|obligatoire|requis|exig[ée]|essential|parfaite? ma[iî]trise",
    re.I,
)
AD_LANG_WORDS = {
    "English": "the and you with for our will are your this",
    "German": "und der die das mit für sie wir ist eine",
    "French": "et les des vous nous avec pour une est dans",
    "Italian": "il della che per con una sono nel gli delle",
}
REMOTE_FULL = re.compile(r"fully remote|100\s?% remote|remote[- ]first|full[- ]remote|vollständig remote|100\s?% home ?office|télétravail complet", re.I)
REMOTE_HYBRID = re.compile(r"hybrid|home[- ]?office|homeoffice|remote|télétravail|teletravail|mobiles arbeiten", re.I)

HEADERS = [
    "Match", "Job", "Company", "Region", "Area", "Remote", "Languages required",
    "Languages wanted", "Languages bonus", "Ad written in", "Posted", "Source",
    "Fit score", "Skill points", "Language & region factor", "ID",
]
FIRST_INGREDIENT_COL = len(HEADERS) + 1
FIRST_DATA_ROW = 3


def log(*a):
    print(*a, file=sys.stderr, flush=True)


def load_profile(path: Path) -> dict:
    p = yaml.safe_load(path.read_text())
    for ing in p["ingredients"]:
        try:
            ing["re"] = re.compile(ing["pattern"], re.I)
        except re.error as e:
            sys.exit(f"profile: bad pattern for {ing['label']!r}: {e}")
    labels = [i["label"] for i in p["ingredients"]]
    if len(set(labels)) != len(labels):
        sys.exit("profile: ingredient labels must be unique")
    p.setdefault("languages", {}).setdefault("factors", {})
    p["languages"].setdefault("working", "English")
    p["languages"].setdefault("ad_written_in_without_working", {})
    p.setdefault("regions", {}).setdefault("factors", {})
    return p


def read_json(path: Path, default):
    return json.loads(path.read_text()) if path.exists() else default


def write_json(path: Path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    tmp.replace(path)


def http(url: str, body: dict | None = None, retries: int = 2, timeout: int = 30) -> bytes:
    data = json.dumps(body).encode() if body is not None else None
    headers = {"User-Agent": USER_AGENT, "Accept": "application/json, text/html;q=0.9, */*;q=0.5"}
    if data:
        headers["Content-Type"] = "application/json"
    last = None
    for attempt in range(retries + 1):
        try:
            req = urllib.request.Request(url, data=data, headers=headers)
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            last = e
            if e.code < 500 or body is not None:
                break
        except (urllib.error.URLError, TimeoutError) as e:
            last = e
        time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(f"{url}: {last}")


def strip_html(s: str) -> str:
    s = re.sub(r"(?i)<\s*(br|/p|/li|/h\d|/div|li)[^>]*>", "\n", s or "")
    s = re.sub(r"<[^>]+>", " ", s)
    s = html.unescape(s)
    s = re.sub(r"[ \t\xa0]+", " ", s)
    return re.sub(r"\n\s*\n+", "\n", s).strip()


def norm(s: str) -> str:
    s = unicodedata.normalize("NFKD", s or "").encode("ascii", "ignore").decode().lower()
    s = re.sub(r"\(?[mwfdx]\s*/\s*[mwfdx](\s*/\s*[mwfdx])?\)?", " ", s)
    s = re.sub(r"\d+\s*-\s*\d+\s*%|\d+\s*%", " ", s)
    return re.sub(r"[^a-z0-9]+", " ", s).strip()


def now_iso() -> str:
    return dt.datetime.now().astimezone().replace(microsecond=0).isoformat()


def cmd_fetch(a):
    prof = load_profile(a.profile)
    out = a.dir
    state = read_json(out / "sync.json", {})
    sources = [s.strip() for s in a.sources.split(",") if s.strip()]
    if "eures" in sources:
        fetch_eures(prof, out, state, a)
    if "more-jobs" in sources:
        if prof.get("country", "").lower() != "ch":
            log("more-jobs: skipped, it only covers Switzerland")
        else:
            fetch_morejobs(prof, out, state, a)
    write_json(out / "sync.json", state)


def pick_period(state: dict, requested: str) -> str:
    if requested != "auto":
        return requested
    last = state.get("eures", {}).get("time")
    if not last:
        return "LAST_MONTH"
    age = dt.datetime.now().astimezone() - dt.datetime.fromisoformat(last)
    return "LAST_WEEK" if age < dt.timedelta(days=7) else "LAST_MONTH"


def fetch_eures(prof, out, state, a):
    period = pick_period(state, a.period)
    cache_path = out / "raw-eures.json"
    cache = read_json(cache_path, {})
    country = prof["country"].lower()
    pages_total = 0
    new = 0
    for q in prof["eures"]["queries"]:
        where = q.get("where", "EVERYWHERE")
        for page in range(1, a.max_pages + 1):
            body = {
                "resultsPerPage": 50, "page": page, "sortSearch": "BEST_MATCH",
                "keywords": [{"keyword": q["keyword"], "specificSearchCode": where}],
                "publicationPeriod": period,
                "occupationUris": [], "skillUris": [], "requiredExperienceCodes": [],
                "positionScheduleCodes": [], "sectorCodes": [],
                "educationAndQualificationLevelCodes": [], "positionOfferingCodes": [],
                "locationCodes": [country], "euresFlagCodes": [], "otherBenefitsCodes": [],
                "requiredLanguages": [], "minNumberPost": None,
                "sessionId": "job-matcher", "requestLanguage": "en",
            }
            try:
                res = json.loads(http(EURES_SEARCH, body))
            except RuntimeError as e:
                log(f"eures: {q['keyword']!r} page {page} failed: {e}")
                break
            pages_total += 1
            jvs = res.get("jvs") or []
            for j in jvs:
                if j["id"] not in cache:
                    new += 1
                    cache[j["id"]] = {
                        "id": j["id"],
                        "title": j.get("title") or "",
                        "description": strip_html(j.get("description") or ""),
                        "company": (j.get("employer") or {}).get("name") or "",
                        "nuts": [c for codes in (j.get("locationMap") or {}).values() for c in (codes or []) if c],
                        "posted": dt.datetime.fromtimestamp(int(j["creationDate"]) / 1000).date().isoformat() if j.get("creationDate") else "",
                        "url": EURES_DETAILS.format(id=j["id"]),
                        "query": q["keyword"],
                    }
            log(f"eures: {q['keyword']!r} [{where}] page {page}: {len(jvs)} ads (total {res.get('numberRecords')})")
            if len(jvs) < 50 or page * 50 >= int(res.get("numberRecords") or 0):
                break
            time.sleep(0.3)
        time.sleep(0.3)
    write_json(cache_path, cache)
    state["eures"] = {
        "time": now_iso(), "period": period, "queries": len(prof["eures"]["queries"]),
        "pages": pages_total, "new_ads": new, "cached_ads": len(cache),
        "filters": f"location={country}",
    }
    log(f"eures: {new} new ads, {len(cache)} cached in {cache_path}")


def morejobs_id(url: str) -> str:
    m = re.search(r"-(\d+)\.html$", url)
    return m.group(1) if m else url


def fetch_morejobs(prof, out, state, a):
    cache_path = out / "raw-more-jobs.json"
    cache = read_json(cache_path, {})
    skip = set(cache)
    if a.xlsx and a.xlsx.exists():
        skip |= {i.split(":", 1)[1] for i in workbook_ids(a.xlsx) if i.startswith("more-jobs:")}
    slug_re = re.compile(rf"(?<![a-z0-9])(?:{prof['more_jobs']['slug_pattern']})", re.I)
    index = http(MOREJOBS_SITEMAP).decode()
    sitemaps = re.findall(r"<loc>\s*([^<\s]+)\s*</loc>", index)
    urls = []
    for sm in sitemaps:
        xml = http(html.unescape(sm)).decode(errors="replace")
        urls += re.findall(r"<loc>\s*([^<\s]+)\s*</loc>", xml)
        time.sleep(0.5)
    matched = [u for u in urls if slug_re.search(u.rsplit("/", 1)[-1])]
    todo = [u for u in matched if morejobs_id(u) not in skip]
    if a.limit:
        todo = todo[: a.limit]
    log(f"more-jobs: {len(urls)} sitemap URLs, {len(matched)} match the slug filter, fetching {len(todo)} new pages")

    def one(url):
        page = http(url).decode(errors="replace")
        for block in re.findall(r'<script[^>]*application/ld\+json[^>]*>(.*?)</script>', page, re.S):
            try:
                d = json.loads(block)
            except json.JSONDecodeError:
                continue
            items = d if isinstance(d, list) else d.get("@graph", [d])
            for it in items:
                if isinstance(it, dict) and it.get("@type") == "JobPosting":
                    return url, it
        return url, None

    new = 0
    failed = 0
    with cf.ThreadPoolExecutor(max_workers=4) as pool:
        for fut in cf.as_completed([pool.submit(one, u) for u in todo]):
            try:
                url, jp = fut.result()
            except RuntimeError as e:
                failed += 1
                log(f"more-jobs: {e}")
                continue
            if not jp:
                failed += 1
                continue
            loc = jp.get("jobLocation") or {}
            loc = loc[0] if isinstance(loc, list) and loc else loc
            addr = (loc or {}).get("address") or {}
            org = jp.get("hiringOrganization") or {}
            cache[morejobs_id(url)] = {
                "id": morejobs_id(url),
                "title": html.unescape(jp.get("title") or ""),
                "description": strip_html(jp.get("description") or ""),
                "company": html.unescape(org.get("name") if isinstance(org, dict) else str(org)),
                "locality": addr.get("addressLocality") or "",
                "postal_code": str(addr.get("postalCode") or ""),
                "posted": (jp.get("datePosted") or "")[:10],
                "url": url,
            }
            new += 1
    write_json(cache_path, cache)
    state["more-jobs"] = {
        "time": now_iso(), "sitemap_urls": len(urls), "slug_matches": len(matched),
        "pages_fetched": len(todo), "new_ads": new, "failed": failed, "cached_ads": len(cache),
        "filters": f"slug ~ /{prof['more_jobs']['slug_pattern']}/",
    }
    log(f"more-jobs: {new} new ads ({failed} failed), {len(cache)} cached in {cache_path}")


def strengths(prof, title: str, text: str) -> list[float]:
    full = f"{title}\n{text}"
    res = []
    for ing in prof["ingredients"]:
        n = len(ing["re"].findall(full))
        if not n:
            res.append(0)
            continue
        s = 2 if ing["re"].search(title) else 1
        res.append(s + min(0.5, 0.25 * (n - 1)))
    return res


def clauses(text: str):
    for sent in re.split(r"[.;:!?•·▪●|]+(?=\s|$)|\n", text):
        yield sent, re.split(r"(?<!-),\s*", sent)


def languages(text: str) -> dict[str, set[str]]:
    found = {"required": set(), "wanted": set(), "bonus": set()}
    for sent, parts in clauses(text):
        for lang, tok in LANG_TOKENS.items():
            m = re.search(rf"\b(?:{tok})", sent, re.I)
            if not m:
                continue
            if not (LANG_CONTEXT.search(sent) or re.search(r"kenntnis|sprach", m.group(0), re.I)):
                continue
            part = next((p for p in parts if re.search(rf"\b(?:{tok})", p, re.I)), sent)
            if LANG_BONUS.search(part):
                level = "bonus"
            elif LANG_REQUIRED.search(part) or (LANG_REQUIRED.search(sent) and not LANG_BONUS.search(sent)):
                level = "required"
            else:
                level = "wanted"
            found[level].add(lang)
    found["wanted"] -= found["required"]
    found["bonus"] -= found["required"] | found["wanted"]
    return found


def ad_language(text: str) -> str:
    words = re.findall(r"[a-zà-ÿ]+", text.lower())
    counts = {lang: sum(words.count(w) for w in ws.split()) for lang, ws in AD_LANG_WORDS.items()}
    lang, n = max(counts.items(), key=lambda kv: kv[1])
    return lang if n >= 3 else ""


def remote(text: str) -> str:
    if REMOTE_FULL.search(text):
        return "Remote"
    if REMOTE_HYBRID.search(text):
        return "Hybrid"
    return "On-site"


def region_from_nuts(prof, codes: list[str]) -> tuple[str, str]:
    table = prof["regions"].get("nuts") or {}
    best = None
    for c in codes:
        for k in sorted(table, key=len, reverse=True):
            if c.upper().startswith(k.upper()):
                if not best or len(k) > len(best):
                    best = k
                break
    if not best:
        return "", "Not stated"
    area, region = table[best]
    return area, region


def region_from_place(prof, locality: str, postal: str) -> tuple[str, str]:
    towns = prof["regions"].get("towns") or {}
    for town, (area, region) in towns.items():
        if locality and norm(town) and re.search(rf"\b{re.escape(norm(town))}\b", norm(locality)):
            return area, region
    if postal.isdigit():
        pc = int(postal)
        for r in prof["regions"].get("postal_codes") or []:
            if r["from"] <= pc <= r["to"]:
                return r.get("area") or locality, r["region"]
    return locality, "Not stated"


def language_factor(prof, row) -> float:
    f = 1.0
    lf = prof["languages"]["factors"]
    for lang, levels in lf.items():
        for level in ("required", "wanted", "bonus"):
            if lang in row[f"lang_{level}"]:
                f *= float(levels.get(level, 1))
    f *= float(prof["regions"]["factors"].get(row["region"], 1))
    working = prof["languages"]["working"]
    mentioned = row["lang_required"] + row["lang_wanted"] + row["lang_bonus"]
    if working not in mentioned:
        f *= float(prof["languages"]["ad_written_in_without_working"].get(row["ad_lang"], 1))
    return f


def build_row(prof, source: str, ad: dict) -> dict:
    text = ad["description"]
    langs = languages(f"{ad['title']}\n{text}")
    if source == "EURES":
        area, region = region_from_nuts(prof, [c for c in ad.get("nuts") or [] if c])
    else:
        area, region = region_from_place(prof, ad.get("locality", ""), ad.get("postal_code", ""))
    row = {
        "id": f"{'eures' if source == 'EURES' else 'more-jobs'}:{ad['id']}",
        "title": ad["title"].strip(),
        "url": ad["url"],
        "company": ad["company"].strip(),
        "region": region,
        "area": area,
        "remote": remote(f"{ad['title']}\n{text}"),
        "lang_required": ", ".join(l for l in LANGS if l in langs["required"]),
        "lang_wanted": ", ".join(l for l in LANGS if l in langs["wanted"]),
        "lang_bonus": ", ".join(l for l in LANGS if l in langs["bonus"]),
        "ad_lang": ad_language(text),
        "posted": ad.get("posted", ""),
        "source": source,
        "strengths": strengths(prof, ad["title"], text),
    }
    return row


def preview_scores(prof, rows, points=None, factor_fn=None):
    points = points or [i["points"] for i in prof["ingredients"]]
    for r in rows:
        r["skill_points"] = round(sum(s * p for s, p in zip(r["strengths"], points)), 2)
        r["factor"] = round((factor_fn or (lambda x: language_factor(prof, x)))(r), 4)
        r["fit"] = round(max(0, r["skill_points"]) * r["factor"], 2)
    top = max((r["fit"] for r in rows), default=0) or 1
    for r in rows:
        r["match"] = round(r["fit"] / top, 2)
    return rows


def cmd_score(a):
    prof = load_profile(a.profile)
    eures = read_json(a.dir / "raw-eures.json", {})
    mj = read_json(a.dir / "raw-more-jobs.json", {})
    rows = [build_row(prof, "EURES", ad) for ad in eures.values()]
    seen = {}
    for r in sorted(rows, key=lambda r: r["posted"], reverse=True):
        seen.setdefault((norm(r["title"]), norm(r["company"])), r)
    eures_rows = list(seen.values())
    dup_eures = len(rows) - len(eures_rows)
    mj_rows = []
    dup_mj = 0
    for ad in mj.values():
        r = build_row(prof, "more-jobs", ad)
        key = (norm(r["title"]), norm(r["company"]))
        if key in seen:
            dup_mj += 1
            continue
        seen[key] = r
        mj_rows.append(r)
    rows = preview_scores(prof, eures_rows + mj_rows)
    kept = [r for r in rows if r["skill_points"] > 0]
    kept.sort(key=lambda r: r["fit"], reverse=True)
    write_json(a.dir / "scored.json", {
        "time": now_iso(), "fetched": len(eures) + len(mj), "reposts_dropped": dup_eures,
        "cross_source_duplicates": dup_mj, "kept": len(kept), "rows": kept,
    })
    log(f"score: {len(eures)} EURES + {len(mj)} more-jobs ads, {dup_eures} reposts and {dup_mj} cross-source duplicates dropped, {len(kept)} with skill points > 0")
    print(f"{'match':>5} {'fit':>6} {'skill':>6} {'factor':>6}  title | company | region | langs req")
    for r in kept[: a.top]:
        print(f"{r['match']:>5.2f} {r['fit']:>6.1f} {r['skill_points']:>6.1f} {r['factor']:>6.2f}  {r['title'][:60]} | {r['company'][:30]} | {r['region']} | {r['lang_required']}")


def cmd_explain(a):
    prof = load_profile(a.profile)
    key = a.id.split(":", 1)[-1]
    for name, source in (("raw-eures.json", "EURES"), ("raw-more-jobs.json", "more-jobs")):
        ad = read_json(a.dir / name, {}).get(key)
        if ad:
            break
    else:
        sys.exit(f"{a.id}: not in the caches")
    row = preview_scores(prof, [build_row(prof, source, ad)])[0]
    full = f"{ad['title']}\n{ad['description']}"
    print(f"{row['title']} | {row['company']} | {row['url']}")
    print(f"region={row['region']} area={row['area']} remote={row['remote']} ad_lang={row['ad_lang']}")
    print(f"languages required=[{row['lang_required']}] wanted=[{row['lang_wanted']}] bonus=[{row['lang_bonus']}]")
    print(f"skill points={row['skill_points']} factor={row['factor']} fit={row['fit']}")
    for ing, s in zip(prof["ingredients"], row["strengths"]):
        if s:
            hits = sorted({m.group(0) for m in ing["re"].finditer(full)})[:6]
            print(f"  {s:>4} x {ing['points']:>3}  {ing['label']}: {hits}")
    for sent, _ in clauses(full):
        if any(re.search(rf"\b(?:{t})", sent, re.I) for t in LANG_TOKENS.values()):
            print(f"  lang clause: {sent.strip()[:160]}")


# ---------- workbook ----------

def factor_names(prof):
    names = []
    for lang, levels in prof["languages"]["factors"].items():
        for level in ("required", "wanted", "bonus"):
            names.append((f"F_{lang.upper()}_{level.upper()}", f"{lang} {level}", float(levels.get(level, 1)), lang, level))
    working = prof["languages"]["working"]
    for lang, v in prof["languages"]["ad_written_in_without_working"].items():
        names.append((f"F_AD_{lang.upper()}", f"Ad in {lang}, {working} not mentioned", float(v), lang, "ad"))
    return names


def language_formula(prof, r: int) -> str:
    col = {"required": "G", "wanted": "H", "bonus": "I"}
    parts = []
    ad_parts = []
    for name, _, _, lang, level in factor_names(prof):
        if level == "ad":
            ad_parts.append((lang, name))
        else:
            parts.append(f'IF(ISNUMBER(SEARCH("{lang}",{col[level]}{r})),{name},1)')
    parts.append(f"IFERROR(VLOOKUP(D{r},REGION_FACTORS,2,FALSE),1)")
    if ad_parts:
        working = prof["languages"]["working"]
        inner = "1"
        for lang, name in reversed(ad_parts):
            inner = f'IF(J{r}="{lang}",{name},{inner})'
        parts.append(f'IF(ISERROR(SEARCH("{working}",G{r}&H{r}&I{r})),{inner},1)')
    return "=" + "*".join(parts)


def ing_cols(prof):
    from openpyxl.utils import get_column_letter as L
    n = len(prof["ingredients"])
    return L(FIRST_INGREDIENT_COL), L(FIRST_INGREDIENT_COL + n - 1)


def write_job_row(ws, prof, r: int, row: dict):
    from openpyxl.styles import Font, Alignment
    first, last = ing_cols(prof)
    ws.cell(r, 2, row["title"]).hyperlink = row["url"]
    ws.cell(r, 2).font = Font(color="0563C1", underline="single")
    ws.cell(r, 2).alignment = Alignment(wrap_text=True, vertical="top")
    values = [row["company"], row["region"], row["area"], row["remote"], row["lang_required"],
              row["lang_wanted"], row["lang_bonus"], row["ad_lang"]]
    for i, v in enumerate(values, start=3):
        ws.cell(r, i, v)
    posted = row["posted"]
    try:
        ws.cell(r, 11, dt.date.fromisoformat(posted)).number_format = "yyyy-mm-dd"
    except ValueError:
        ws.cell(r, 11, posted)
    ws.cell(r, 12, row["source"])
    ws.cell(r, 13, f"=MAX(0,N{r})*O{r}")
    ws.cell(r, 14, f"=SUMPRODUCT({first}{r}:{last}{r},{first}$2:{last}$2)")
    ws.cell(r, 15, language_formula(prof, r))
    ws.cell(r, 16, row["id"])
    for j, s in enumerate(row["strengths"]):
        ws.cell(r, FIRST_INGREDIENT_COL + j, s)


def refresh_match(ws, last_row: int):
    for r in range(FIRST_DATA_ROW, last_row + 1):
        ws.cell(r, 1, f'=IF(M{r}="","",ROUND(M{r}/MAX(M${FIRST_DATA_ROW}:M${last_row}),2))')
        ws.cell(r, 1).number_format = "0.00"


def write_sync_block(ws, start_row: int, state: dict, scored: dict):
    from openpyxl.styles import Font
    ws.cell(start_row, 1, "Last sync").font = Font(bold=True, size=12)
    r = start_row + 1
    for src in ("eures", "more-jobs"):
        s = state.get(src)
        if not s:
            continue
        details = ", ".join(f"{k}={v}" for k, v in s.items() if k != "time")
        ws.cell(r, 1, f"{'EURES' if src == 'eures' else 'more-jobs.ch'}")
        ws.cell(r, 2, s["time"])
        ws.cell(r, 3, details)
        r += 1
    ws.cell(r, 1, "Scoring")
    ws.cell(r, 2, scored.get("time", ""))
    ws.cell(r, 3, f"fetched={scored.get('fetched')}, reposts_dropped={scored.get('reposts_dropped')}, "
                  f"cross_source_duplicates={scored.get('cross_source_duplicates')}, kept={scored.get('kept')}")
    return r


def build_workbook(prof, rows, state, scored, path: Path):
    from openpyxl import Workbook
    from openpyxl.styles import Font, Alignment, PatternFill
    from openpyxl.workbook.defined_name import DefinedName
    from openpyxl.worksheet.datavalidation import DataValidation
    from openpyxl.utils import get_column_letter as L

    wb = Workbook()
    jobs = wb.active
    jobs.title = "Jobs"
    weights = wb.create_sheet("Weights")
    bold = Font(bold=True)
    title_font = Font(bold=True, size=12)

    weights.cell(1, 1, "Ingredients").font = title_font
    for c, h in enumerate(["Ingredient", "Points", "Kind", "Looks for"], 1):
        weights.cell(2, c, h).font = bold
    ing_first = 3
    for i, ing in enumerate(prof["ingredients"]):
        r = ing_first + i
        weights.cell(r, 1, ing["label"])
        weights.cell(r, 2, ing["points"])
        weights.cell(r, 3, ing.get("kind", ""))
        weights.cell(r, 4, ing["pattern"])
    r = ing_first + len(prof["ingredients"]) + 1
    weights.cell(r, 1, "Language factors").font = title_font
    weights.cell(r + 1, 1, "Situation").font = bold
    weights.cell(r + 1, 2, "Factor").font = bold
    r += 2
    for name, label, value, _, _ in factor_names(prof):
        weights.cell(r, 1, label)
        weights.cell(r, 2, value)
        weights.cell(r, 3, name)
        wb.defined_names[name] = DefinedName(name, attr_text=f"Weights!$B${r}")
        r += 1
    r += 1
    weights.cell(r, 1, "Region factors").font = title_font
    weights.cell(r + 1, 1, "Region").font = bold
    weights.cell(r + 1, 2, "Factor").font = bold
    r += 2
    reg_first = r
    for region, v in prof["regions"]["factors"].items():
        weights.cell(r, 1, region)
        weights.cell(r, 2, v)
        r += 1
    wb.defined_names["REGION_FACTORS"] = DefinedName("REGION_FACTORS", attr_text=f"Weights!$A${reg_first}:$B${r - 1}")
    write_sync_block(weights, r + 1, state, scored)
    weights.column_dimensions["A"].width = 34
    weights.column_dimensions["B"].width = 26
    weights.column_dimensions["C"].width = 22
    weights.column_dimensions["D"].width = 70

    headers = HEADERS + [i["label"] for i in prof["ingredients"]]
    for c, h in enumerate(headers, 1):
        cell = jobs.cell(1, c, h)
        cell.font = bold
        cell.alignment = Alignment(wrap_text=True, vertical="top")
    jobs.cell(2, 1, "Points (from Weights)").font = Font(italic=True, color="666666")
    grey = PatternFill("solid", fgColor="EEEEEE")
    for c in range(1, len(headers) + 1):
        jobs.cell(2, c).fill = grey
    for i in range(len(prof["ingredients"])):
        jobs.cell(2, FIRST_INGREDIENT_COL + i, f"=Weights!$B${ing_first + i}").font = Font(italic=True, color="666666")

    last_row = FIRST_DATA_ROW + len(rows) - 1
    for i, row in enumerate(rows):
        write_job_row(jobs, prof, FIRST_DATA_ROW + i, row)
    refresh_match(jobs, last_row)

    dv = DataValidation(type="list", formula1='"Remote,Hybrid,On-site"', allow_blank=True)
    jobs.add_data_validation(dv)
    dv.add(f"F{FIRST_DATA_ROW}:F{FIRST_DATA_ROW + 5000}")
    jobs.freeze_panes = "C3"
    widths = {"A": 7, "B": 48, "C": 26, "D": 16, "E": 16, "F": 10, "G": 16, "H": 16, "I": 16, "J": 10, "K": 11, "L": 10, "M": 9, "N": 9, "O": 9, "P": 14}
    for col, w in widths.items():
        jobs.column_dimensions[col].width = w
    for i in range(len(prof["ingredients"])):
        jobs.column_dimensions[L(FIRST_INGREDIENT_COL + i)].width = 9
    jobs.auto_filter.ref = f"A1:{L(len(headers))}{max(last_row, FIRST_DATA_ROW)}"
    path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(path)


def read_sheet_weights(wb, prof):
    ws = wb["Weights"]
    labels = []
    points = []
    r = 3
    while ws.cell(r, 1).value not in (None, ""):
        labels.append(ws.cell(r, 1).value)
        points.append(float(ws.cell(r, 2).value or 0))
        r += 1
    want = [i["label"] for i in prof["ingredients"]]
    if labels != want:
        sys.exit(
            "sync: the workbook's ingredients differ from the profile's.\n"
            f"  workbook: {labels}\n  profile:  {want}\n"
            "Keep the profile's ingredient list identical to the sheet (tune points in the sheet), "
            "or build a new workbook with a different --xlsx path."
        )
    factors = {}
    for name, dn in wb.defined_names.items():
        for sheet, ref in dn.destinations:
            if sheet == "Weights" and ":" not in ref:
                factors[name] = float(wb[sheet][ref.replace("$", "")].value or 0)
    regions = {}
    if "REGION_FACTORS" in wb.defined_names:
        sheet, ref = next(wb.defined_names["REGION_FACTORS"].destinations)
        for a_cell, b_cell in wb[sheet][ref.replace("$", "")]:
            regions[a_cell.value] = float(b_cell.value or 0)
    return points, factors, regions


def sheet_factor_fn(prof, factors, regions):
    def fn(row):
        f = 1.0
        for name, _, default, lang, level in factor_names(prof):
            if level == "ad":
                continue
            if lang in row[f"lang_{level}"]:
                f *= factors.get(name, default)
        f *= regions.get(row["region"], 1)
        working = prof["languages"]["working"]
        if working not in row["lang_required"] + row["lang_wanted"] + row["lang_bonus"]:
            for name, _, default, lang, level in factor_names(prof):
                if level == "ad" and row["ad_lang"] == lang:
                    f *= factors.get(name, default)
        return f
    return fn


def cmd_workbook(a):
    prof = load_profile(a.profile)
    scored = read_json(a.dir / "scored.json", None)
    if not scored:
        sys.exit("workbook: run `score` first")
    state = read_json(a.dir / "sync.json", {})
    xlsx = a.xlsx or a.dir / "jobs.xlsx"
    rows = scored["rows"]
    if not xlsx.exists():
        build_workbook(prof, rows, state, scored, xlsx)
        print(f"built {xlsx}: {len(rows)} jobs")
        return

    from openpyxl import load_workbook
    wb = load_workbook(xlsx)
    points, factors, regions = read_sheet_weights(wb, prof)
    jobs = wb["Jobs"]
    last = jobs.max_row
    while last >= FIRST_DATA_ROW and not jobs.cell(last, 16).value:
        last -= 1
    have_ids = {jobs.cell(r, 16).value for r in range(FIRST_DATA_ROW, last + 1)}
    have_keys = {(norm(str(jobs.cell(r, 2).value or "")), norm(str(jobs.cell(r, 3).value or ""))) for r in range(FIRST_DATA_ROW, last + 1)}
    new = [r for r in rows if r["id"] not in have_ids and (norm(r["title"]), norm(r["company"])) not in have_keys]
    preview_scores(prof, new, points, sheet_factor_fn(prof, factors, regions))
    new.sort(key=lambda r: r["fit"], reverse=True)
    new_last = last + len(new)
    for i, row in enumerate(new):
        write_job_row(jobs, prof, last + 1 + i, row)
    refresh_match(jobs, new_last)
    if jobs.auto_filter.ref:
        jobs.auto_filter.ref = re.sub(r"\d+$", str(new_last), jobs.auto_filter.ref)
    ws = wb["Weights"]
    start = next((r for r in range(1, ws.max_row + 1) if ws.cell(r, 1).value == "Last sync"), None)
    if start:
        for r in range(start, ws.max_row + 1):
            for c in range(1, 4):
                ws.cell(r, c).value = None
        write_sync_block(ws, start, state, scored)
    wb.save(xlsx)
    if new:
        print(f"synced {xlsx}: {len(new)} new jobs appended (rows {last + 1}-{new_last}); re-sort by Match in your spreadsheet app")
    else:
        print(f"synced {xlsx}: no new jobs; Last sync updated")
    for r in new[: a.top]:
        print(f"  fit {r['fit']:>6.1f}  {r['title'][:60]} | {r['company'][:30]} | {r['region']}")


def workbook_ids(xlsx: Path) -> set[str]:
    from openpyxl import load_workbook
    wb = load_workbook(xlsx, read_only=True)
    ws = wb["Jobs"]
    return {str(v) for (v,) in ws.iter_rows(min_row=FIRST_DATA_ROW, min_col=16, max_col=16, values_only=True) if v}


def main():
    ap = argparse.ArgumentParser(description="Find, score and rank job ads against a CV profile.")
    sub = ap.add_subparsers(dest="cmd", required=True)

    def common(p):
        p.add_argument("--profile", type=Path, required=True, help="profile YAML (queries, ingredients, factors)")
        p.add_argument("--dir", type=Path, required=True, help="working directory for caches and output")

    p = sub.add_parser("fetch", help="download ads into the caches in --dir")
    common(p)
    p.add_argument("--sources", default="eures,more-jobs")
    p.add_argument("--period", default="auto", choices=["auto", *PERIODS])
    p.add_argument("--max-pages", type=int, default=6, help="EURES pages of 50 per query")
    p.add_argument("--limit", type=int, default=0, help="cap on new more-jobs pages (0 = no cap)")
    p.add_argument("--xlsx", type=Path, help="skip more-jobs pages already in this workbook")
    p.set_defaults(fn=cmd_fetch)

    p = sub.add_parser("score", help="score every cached ad into scored.json and print the top")
    common(p)
    p.add_argument("--top", type=int, default=25)
    p.set_defaults(fn=cmd_score)

    p = sub.add_parser("explain", help="show why one ad scored the way it did")
    common(p)
    p.add_argument("id", help="row ID, e.g. eures:Nzg... or more-jobs:560166")
    p.set_defaults(fn=cmd_explain)

    p = sub.add_parser("workbook", help="build the .xlsx, or append new rows to an existing one")
    common(p)
    p.add_argument("--xlsx", type=Path, help="default: <dir>/jobs.xlsx")
    p.add_argument("--top", type=int, default=15)
    p.set_defaults(fn=cmd_workbook)

    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
