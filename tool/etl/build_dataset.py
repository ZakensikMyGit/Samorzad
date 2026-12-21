"""ETL: BIP Świnoujście (IX kadencja) -> JSON w schemacie aplikacji.

Uruchomienie (z katalogu projektu):
    python tool/etl/build_dataset.py
    python tool/etl/build_dataset.py --limit 2      # tylko 2 najnowsze sesje (próba)

Wynik: assets/data_private/swinoujscie.json (poza gitem – prawdziwe nazwiska).
Cache pobranych plików: tool/etl/.cache/ (też poza gitem).
"""

from __future__ import annotations

import argparse
import html
import io
import json
import re
import sys
import unicodedata
from datetime import date, datetime
from pathlib import Path

from pypdf import PdfReader

sys.path.insert(0, str(Path(__file__).parent))
from bip_client import BipClient  # noqa: E402
from parse_votes import parse_any, split_name, voting_result, warsaw_offset  # noqa: E402

BIP = "https://bip.um.swinoujscie.pl"
LIST_URL = BIP + "/artykuly/1865/{page}/25/sesje-rady-miasta-ix-kadencja"

PROJECT = Path(__file__).resolve().parents[2]
OUT = PROJECT / "assets" / "data_private" / "swinoujscie.json"
CACHE = Path(__file__).resolve().parent / ".cache"

# Te same id co w danych fikcyjnych – aplikacja ma działać bez zmian.
JUR_ID = "jur-swinoujscie"
BODY_ID = "body-rm-swinoujscie"
TERM_ID = "term-rm-swi-2024"
SEATS = 21
TERM_START = "2024-04-07"  # kadencja liczy się od dnia wyborów (7.04.2024)

MONTHS = {
    "stycznia": 1, "lutego": 2, "marca": 3, "kwietnia": 4, "maja": 5, "czerwca": 6,
    "lipca": 7, "sierpnia": 8, "września": 9, "października": 10, "listopada": 11, "grudnia": 12,
}

_A = re.compile(r'<a[^>]+href="([^"]+)"[^>]*>(.*?)</a>', re.S)
_ARTICLE = re.compile(r"/artykul/1865/(\d+)/")
_SESSION_TITLE = re.compile(
    r"^([IVXLC]+)\b(.*?)\bw dniu (\d{1,2}) (\w+) (\d{4})", re.IGNORECASE
)
_PART = re.compile(r"część\s+([IVX]+)", re.IGNORECASE)


def _text(fragment: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", html.unescape(fragment))).strip()


def slug(s: str) -> str:
    s = s.replace("ł", "l").replace("Ł", "L")
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")


# ---------------------------------------------------------------- scraping

def list_sessions(client: BipClient) -> list[dict]:
    """Wszystkie artykuły „sesja” z kategorii IX kadencji (z paginacją)."""
    seen: dict[str, dict] = {}
    page = 1
    while True:
        raw = client.get(LIST_URL.format(page=page)).decode("utf-8")
        new = 0
        for href, inner in _A.findall(raw):
            m = _ARTICLE.search(href)
            if not m or m.group(1) in seen:
                continue
            title = _text(inner)
            t = _SESSION_TITLE.match(title)
            if not t or t.group(4).lower() not in MONTHS:
                continue
            part = _PART.search(title)
            seen[m.group(1)] = {
                "article_id": m.group(1),
                "url": href if href.startswith("http") else BIP + href,
                "title": title,
                "number": t.group(1).upper() + (f" cz. {part.group(1)}" if part else ""),
                "date": date(int(t.group(5)), MONTHS[t.group(4).lower()], int(t.group(3))),
            }
            new += 1
        if new == 0:
            break
        page += 1
    return sorted(seen.values(), key=lambda s: s["date"], reverse=True)


def result_attachments(client: BipClient, session_url: str) -> list[tuple[str, str]]:
    """Linki do załączników z wynikami głosowań na stronie sesji."""
    raw = client.get(session_url).decode("utf-8")
    out = []
    for href, inner in _A.findall(raw):
        name = _text(inner)
        if "/attachments/download/" in href and re.search(r"wynik\w*\s+głosowa|głosowania imiennego", name, re.I):
            out.append((href if href.startswith("http") else BIP + href, name))
    return list(dict.fromkeys(out))


def read_pdf(data: bytes) -> list[str]:
    return [p.extract_text() or "" for p in PdfReader(io.BytesIO(data)).pages]


def parse_pdf(data: bytes):
    reader = PdfReader(io.BytesIO(data))
    plain = [p.extract_text() or "" for p in reader.pages]
    return parse_any(plain, lambda: [p.extract_text(extraction_mode="layout") for p in reader.pages])


def session_noon(d: date) -> str:
    """Gdy PDF nie podaje godziny: południe dnia sesji, z poprawną strefą."""
    naive = datetime(d.year, d.month, d.day, 12, 0)
    return naive.replace(tzinfo=warsaw_offset(naive)).isoformat()


# ---------------------------------------------------------------- budowa JSON

def build(sessions: list[dict]) -> dict:
    persons: dict[str, dict] = {}
    seen_dates: dict[str, list[str]] = {}  # mandate_id -> daty głosowań
    json_sessions, votings, votes = [], [], []

    for s in sorted(sessions, key=lambda s: s["date"]):
        sess_id = f"sess-bip-{s['article_id']}"
        json_sessions.append({
            "id": sess_id,
            "term_id": TERM_ID,
            "number": s["number"],
            "date": s["date"].isoformat(),
            "source_url": s["url"],
        })
        used_numbers: set[int] = set()
        for pdf_url, parsed in s["votings"]:
            for v in parsed:
                if v.number in used_numbers:  # ten sam numer w 2 plikach
                    continue
                used_numbers.add(v.number)
                vot_id = f"vot-bip-{s['article_id']}-{v.number:03d}"
                c = v.counts
                votings.append({
                    "id": vot_id,
                    "session_id": sess_id,
                    "resolution_id": None,
                    "subject": v.title or f"Głosowanie nr {v.number}",
                    "voted_at": v.voted_at.isoformat() if v.voted_at else session_noon(s["date"]),
                    "votes_for": c.get("for", 0),
                    "votes_against": c.get("against", 0),
                    "votes_abstain": c.get("abstain", 0),
                    # OBECNY/OBECNA (nie głosował) = nieobecny, spójnie z tabelą votes
                    "votes_absent": c.get("absent", 0) + c.get("present_not_voting", 0),
                    "result": voting_result(c, v.title, SEATS),
                    "source_url": pdf_url,
                })
                day = (v.voted_at.date() if v.voted_at else s["date"]).isoformat()
                for pdf_name, decision in v.votes:
                    first, last = split_name(pdf_name)
                    pid = f"person-{slug(last + ' ' + first)}"
                    persons.setdefault(pid, {
                        "id": pid, "first_name": first, "last_name": last,
                        "photo_url": None, "bio": None, "email": None, "phone": None,
                    })
                    mid = f"mandate-{pid.removeprefix('person-')}-ix"
                    seen_dates.setdefault(mid, []).append(day)
                    votes.append({"voting_id": vot_id, "mandate_id": mid, "decision": decision})

    last_day = max((d for ds in seen_dates.values() for d in ds), default=None)
    mandates = []
    for mid, days in seen_dates.items():
        pid = "person-" + mid.removeprefix("mandate-").removesuffix("-ix")
        first_seen, last_seen = min(days), max(days)
        mandates.append({
            "id": mid,
            "person_id": pid,
            "term_id": TERM_ID,
            "party_id": None,  # PDF-y nie podają klubów
            "electoral_district": None,
            # Radny od początku kadencji -> data wyborów; następca -> 1. głosowanie.
            "start_date": TERM_START if first_seen == min(
                d for ds in seen_dates.values() for d in ds) else first_seen,
            "end_date": None if last_seen == last_day else last_seen,
            "role": "councillor",
        })

    return {
        "_meta": {
            "schema_version": 1,
            "note": "Dane PRAWDZIWE z BIP Świnoujście – NIE commitować. "
                    "Wygenerowane przez tool/etl/build_dataset.py.",
            "generated_at": date.today().isoformat(),
            "assumptions": [
                "result: wyliczony z głosów; większość wymagana wg rodzaju sprawy (parse_votes.required_majority)",
                "OBECNY/OBECNA (obecny, nie głosował) = absent; votes_absent je obejmuje",
                "party_id i electoral_district: brak w źródle",
                "mandate.start_date: data wyborów albo 1. głosowanie następcy; "
                "end_date: ostatnie głosowanie, jeśli radny zniknął z list",
            ],
        },
        "jurisdictions": [{
            "id": JUR_ID, "name": "Świnoujście", "level": "municipality",
            "teryt": "3263011", "parent_id": None, "is_active": True,
        }],
        "bodies": [{
            "id": BODY_ID, "jurisdiction_id": JUR_ID, "name": "Rada Miasta Świnoujście",
            "body_type": "city_council", "seats": SEATS, "bip_url": BIP,
            "esesja_url": "https://swinoujscie.esesja.pl",
        }],
        "terms": [{
            "id": TERM_ID, "body_id": BODY_ID, "name": "IX kadencja 2024–2029",
            "start_date": TERM_START, "end_date": None,
        }],
        "parties": [],
        "persons": sorted(persons.values(), key=lambda p: p["id"]),
        "mandates": sorted(mandates, key=lambda m: m["id"]),
        "committees": [],
        "committee_memberships": [],
        "asset_declarations": [],
        "sessions": json_sessions,
        "resolutions": [],
        "votings": votings,
        "votes": votes,
    }


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("--limit", type=int, help="tylko N najnowszych sesji")
    ap.add_argument("--delay", type=float, default=3.0, help="sekundy między zapytaniami")
    args = ap.parse_args()

    client = BipClient(CACHE, delay=args.delay)
    sessions = list_sessions(client)
    if args.limit:
        sessions = sessions[: args.limit]
    print(f"Sesji: {len(sessions)}")

    for s in sessions:
        s["votings"] = []
        if s["date"] > date.today():
            continue
        for url, name in result_attachments(client, s["url"]):
            try:
                parsed = parse_pdf(client.get(url, immutable=True))
            except Exception as e:  # uszkodzony PDF nie zatrzymuje całości
                print(f"  ! {s['number']}: {name}: {e}")
                continue
            s["votings"].append((url, parsed))
        n = sum(len(p) for _, p in s["votings"])
        print(f"  {s['number']:>12} {s['date']}  głosowań: {n}")

    data = build(sessions)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"Zapisano {OUT.relative_to(PROJECT)}: radnych {len(data['mandates'])}, "
          f"głosowań {len(data['votings'])}, głosów {len(data['votes'])}. "
          f"Zapytań do serwera: {client.network_hits}")


if __name__ == "__main__":
    main()
