"""Parser tekstu z PDF-ów „Wyniki głosowania” (BIP Świnoujście, IX kadencja).

Funkcje są czyste (tekst -> dane), żeby dało się je testować na
FIKCYJNYCH fixture'ach bez pobierania czegokolwiek.

Układ strony (wycinek, po ekstrakcji pypdf każda komórka to osobna linia):

    23
    XXIII sesja Rady Miasta ... w dniu 25 września 2025 r.
    Głosowanie
    1
    1. Wniosek o ...                    <- tytuł bywa też PRZED linią „sesja”
    Typ głosowania
    jawne
    Data głosowania:  25.09.2025 10:35
    Liczba uprawnionych / 21 / Głosy za / 18 / ...
    1. / Nazwisko Imię / ZA / 12. / Nazwisko Imię / ZA ...   <- dwie kolumny
    Wydrukowano: / 25.09.2025 18:02:37
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone

# Słowa z PDF -> wartość `decision` w naszym schemacie (enum VoteDecision).
# OBECNY/OBECNA = był na sali, ale nie zagłosował. Ustalenie (2026-12-21):
# traktujemy jak nieobecność – liczy się udział w głosowaniu, nie obecność na sali.
DECISIONS = {
    "ZA": "for",
    "PRZECIW": "against",
    "WSTRZYMUJĘ SIĘ": "abstain",
    "WSTRZYMAŁ SIĘ": "abstain",
    "WSTRZYMAŁA SIĘ": "abstain",
    "NIEOBECNY": "absent",
    "NIEOBECNA": "absent",
    "OBECNY": "absent",
    "OBECNA": "absent",
}

_LP = re.compile(r"^\d+\.$")
_DATE = re.compile(r"Data głosowania:\s*(\d{2})\.(\d{2})\.(\d{4})\s+(\d{1,2}):(\d{2})")
# Nagłówek strony: „XXIII sesja Rady Miasta … w dniu …”, „XXXVII Nadzwyczajna
# sesja …”, a bywa też bez „w dniu” (sesja XXXIV). Punkty porządku obrad
# zaczynają się cyfrą, więc rzymska liczba na początku ich nie złapie.
_SESSION_LINE = re.compile(r"^[IVXLC]+\s+(?:\S+\s+)*?sesja\b", re.IGNORECASE)

_COUNT_LABELS = {
    "Liczba uprawnionych": "eligible",
    "Liczba obecnych": "present",
    "Liczba nieobecnych": "absent",
    "Głosy za": "for",
    "Głosy przeciw": "against",
    "Głosy wstrzymujące się": "abstain",
    "Obecni niegłosujący": "present_not_voting",
}


@dataclass
class ParsedVoting:
    number: int
    title: str
    secret: bool
    voted_at: datetime | None
    counts: dict[str, int]
    # (nazwa z PDF w kolejności "Nazwisko Imię", decision ze schematu)
    votes: list[tuple[str, str]] = field(default_factory=list)


def warsaw_offset(naive_local: datetime) -> timezone:
    """Strefa Europe/Warsaw bez bazy tzdata: CEST od ostatniej niedzieli
    marca do ostatniej niedzieli października (zmiana o 01:00 UTC)."""

    def last_sunday(year: int, month: int) -> datetime:
        d = datetime(year, month + 1, 1) - timedelta(days=1)
        return d - timedelta(days=(d.weekday() + 1) % 7)

    y = naive_local.year
    # granice w czasie lokalnym: 02:00 CET w marcu, 03:00 CEST w październiku
    start = last_sunday(y, 3).replace(hour=2)
    end = last_sunday(y, 10).replace(hour=3)
    hours = 2 if start <= naive_local < end else 1
    return timezone(timedelta(hours=hours))


def _lines(text: str) -> list[str]:
    return [ln.strip() for ln in text.splitlines() if ln.strip()]


def _parse_votes(lines: list[str]) -> list[tuple[str, str]]:
    """Szuka trójek: „Lp.” -> nazwisko (1+ linii) -> słowo decyzji."""
    votes: list[tuple[str, str]] = []
    i = 0
    while i < len(lines):
        if _LP.match(lines[i]):
            name_parts: list[str] = []
            j = i + 1
            while j < len(lines) and j <= i + 3:
                word = lines[j].upper()
                if word in DECISIONS:
                    if name_parts:
                        votes.append((" ".join(name_parts), DECISIONS[word]))
                    break
                if _LP.match(lines[j]):
                    break
                name_parts.append(lines[j])
                j += 1
            i = j
        i += 1
    return votes


def parse_page(text: str) -> ParsedVoting | None:
    """Jedna strona PDF. Zwraca None, jeśli to nie początek głosowania
    (np. kontynuacja listy nazwisk – wtedy użyj `parse_votes_only`)."""
    lines = _lines(text)
    try:
        g = lines.index("Głosowanie")
        typ = lines.index("Typ głosowania")
    except ValueError:
        return None
    if g + 1 >= len(lines) or not lines[g + 1].isdigit():
        return None
    number = int(lines[g + 1])

    # Tytuł = wszystko przed „Typ głosowania” poza nagłówkami strony.
    skip = {0, g, g + 1}
    title_parts = [
        ln
        for k, ln in enumerate(lines[:typ])
        if k not in skip and not _SESSION_LINE.search(ln)
    ]
    title = re.sub(r"\s+", " ", " ".join(title_parts)).strip()

    secret = typ + 1 < len(lines) and lines[typ + 1].lower().startswith("tajne")

    voted_at = None
    m = _DATE.search(text)
    if m:
        d, mo, y, h, mi = map(int, m.groups())
        naive = datetime(y, mo, d, h, mi)
        voted_at = naive.replace(tzinfo=warsaw_offset(naive))

    counts: dict[str, int] = {}
    for k, ln in enumerate(lines[:-1]):
        key = _COUNT_LABELS.get(ln)
        if key and lines[k + 1].isdigit():
            counts[key] = int(lines[k + 1])

    return ParsedVoting(
        number=number,
        title=title,
        secret=secret,
        voted_at=voted_at,
        counts=counts,
        votes=_parse_votes(lines[typ:]),
    )


def parse_votes_only(text: str) -> list[tuple[str, str]]:
    return _parse_votes(_lines(text))


def parse_any(pages: list[str], layout_pages) -> list[ParsedVoting]:
    """Rozpoznaje format i wybiera parser. `layout_pages` to funkcja zwracająca
    tekst z zachowanym układem – liczymy go tylko, gdy jest potrzebny (wolniejszy)."""
    fmt = detect_format("\n".join(pages))
    if fmt == "current":
        return parse_document(pages)
    if fmt == "legacy":
        return [v for v in map(parse_legacy_page, pages) if v is not None]
    if fmt == "x_table":
        return [parse_x_table(t) for t in layout_pages() if "NAZWISKO I IMIĘ" in t]
    raise FormatError("nieznany format PDF")


def parse_document(pages: list[str]) -> list[ParsedVoting]:
    """Cały PDF -> lista głosowań. Strona bez nagłówka głosowania
    dokleja nazwiska do poprzedniego głosowania."""
    out: list[ParsedVoting] = []
    for text in pages:
        v = parse_page(text)
        if v is not None:
            out.append(v)
        elif out:
            out[-1].votes.extend(parse_votes_only(text))
    return out


def split_name(pdf_name: str) -> tuple[str, str]:
    """„Kowalska-Nowak Anna” -> ("Anna", "Kowalska-Nowak").
    „KOWALSKA-NOWAK Anna” (format ręcznych list) -> to samo."""
    parts = [p.title() if p.isupper() and len(p) > 1 else p for p in pdf_name.split()]
    if len(parts) == 1:
        return "", parts[0]
    return parts[-1], " ".join(parts[:-1])


# --------------------------------------------------------- inne formaty PDF
# Oprócz wydruku z obecnego systemu (Reporting Services) na BIP są:
#  - „legacy”: wydruk starego systemu (I sesja): „Głosowanie Nr 1”, TAK/NIE,
#  - „x_table”: ręczna tabela (sesje nadzwyczajne): „X” w kolumnie Za/Przeciw/
#    Wstrzymuję się. Tu kolumnę rozpoznajemy po POZYCJI znaku w wierszu, więc
#    potrzebny jest tekst z zachowanym układem (pypdf extraction_mode="layout").


class FormatError(ValueError):
    """PDF nie przeszedł kontroli spójności – lepiej go pominąć niż zgadywać."""


def detect_format(text: str) -> str:
    if "Typ głosowania" in text:
        return "current"
    if "Głosowanie Nr" in text and "GŁOSOWAŁO" in text:
        return "legacy"
    if "Lista głosowania imiennego" in text:
        return "x_table"
    return "unknown"


def _check_tally(v: ParsedVoting) -> None:
    """Imienne głosy muszą się zgadzać z sumami z nagłówka."""
    tally = {k: sum(1 for _, d in v.votes if d == k) for k in ("for", "against", "abstain")}
    expected = {k: v.counts[k] for k in tally if k in v.counts}
    if len(expected) < 3 or any(tally[k] != expected[k] for k in tally):
        raise FormatError(f"głosowanie {v.number}: imiennie {tally}, w nagłówku {v.counts}")


_LEGACY_ROW = re.compile(
    r"^\d+\s+(.+?)\s+(TAK|NIE GŁOSOWAŁ[A]?|NIE|WSTRZYMAŁ[A]? SIĘ|NIEOBECN[YA]|-+)$"
)
_LEGACY_DECISIONS = {"TAK": "for", "NIE": "against"}


def parse_legacy_page(text: str) -> ParsedVoting | None:
    lines = _lines(text)
    m_nr = next((re.match(r"Głosowanie Nr (\d+)", ln) for ln in lines if ln.startswith("Głosowanie Nr")), None)
    if not m_nr:
        return None
    start = next(i for i, ln in enumerate(lines) if ln.startswith("Głosowanie Nr"))

    counts: dict[str, int] = {}
    title_parts: list[str] = []
    for ln in lines[start + 1:]:
        m = re.match(r"^(TAK|NIE|WSTRZYMAŁO SIĘ)\s+(\d+)$", ln)
        if m:
            counts[{"TAK": "for", "NIE": "against", "WSTRZYMAŁO SIĘ": "abstain"}[m.group(1)]] = int(m.group(2))
        elif not counts:
            title_parts.append(ln)
    # „GŁOSOWAŁO 18 z 21” liczy ZALOGOWANYCH, nie oddane głosy (bywa „---” mimo
    # obecności). Nie głosował = nieobecny, więc: uprawnieni − oddane głosy.
    m = re.search(r"GŁOSOWAŁO (\d+) z (\d+)", text)
    if m:
        counts["eligible"] = int(m.group(2))
        counts["absent"] = int(m.group(2)) - sum(counts.get(k, 0) for k in ("for", "against", "abstain"))

    voted_at = None
    m = re.search(r"Data:\s*(\d{2})\.(\d{2})\.(\d{4})\s+(\d{1,2}):(\d{2})", text)
    if m:
        d, mo, y, h, mi = map(int, m.groups())
        naive = datetime(y, mo, d, h, mi)
        voted_at = naive.replace(tzinfo=warsaw_offset(naive))

    votes = []
    for ln in lines:
        row = _LEGACY_ROW.match(ln)
        if row:
            word = row.group(2)
            decision = _LEGACY_DECISIONS.get(word) or ("abstain" if word.startswith("WSTRZYMA") else "absent")
            votes.append((re.sub(r"\s+", " ", row.group(1)), decision))

    v = ParsedVoting(int(m_nr.group(1)), " ".join(title_parts), False, voted_at, counts, votes)
    _check_tally(v)
    return v


_X_COLUMNS = (("Za", "for"), ("Przeciw", "against"), ("Wstrzymuję się", "abstain"))
_X_ROW = re.compile(r"^\s*\d+\.\s+(\S+(?: \S+)*?)(?=\s{2,}|\s*$)")


def parse_x_table(layout_text: str) -> ParsedVoting:
    """Ręczna lista głosowania imiennego (jedno głosowanie na stronę)."""
    lines = [ln for ln in layout_text.splitlines() if ln.strip()]
    h = next((i for i, ln in enumerate(lines) if "NAZWISKO I IMIĘ" in ln), None)
    if h is None:
        raise FormatError("brak nagłówka tabeli")
    header = lines[h]
    # środek każdej kolumny w nagłówku = punkt odniesienia dla „X”
    centers = []
    for label, decision in _X_COLUMNS:
        pos = header.find(label)
        if pos < 0:
            raise FormatError(f"brak kolumny {label}")
        centers.append((pos + len(label) / 2, decision))

    title = " ".join(
        ln.strip() for ln in lines[1:h]
        if not re.match(r"\s*w dniu \d", ln) and not ln.strip().startswith("Głosów za")
    )

    votes = []
    for ln in lines[h + 1:]:
        row = _X_ROW.match(ln)
        if not row:
            continue
        rest_start = row.end()
        marks = [(m.start() + rest_start, m.group()) for m in re.finditer(r"\S+", ln[rest_start:])]
        xs = [pos for pos, tok in marks if tok.upper() == "X"]
        if len(xs) > 1:
            raise FormatError(f"kilka X w wierszu: {ln.strip()}")
        if xs:
            decision = min(centers, key=lambda c: abs(c[0] - xs[0]))[1]
        else:
            decision = "absent"
        votes.append((row.group(1), decision))

    counts: dict[str, int] = {}
    m = re.search(r"WYNIK GŁOSOWANIA\s+(\d+)\s+(\d+)\s+(\d+)", layout_text) or re.search(
        r"Głosów za (\d+), przeciw (\d+), wstrzymujących się (\d+)", layout_text)
    if m:
        counts.update(zip(("for", "against", "abstain"), map(int, m.groups())))
    counts["absent"] = sum(1 for _, d in votes if d == "absent")

    # Data w nagłówku tych list bywa błędna (XXIV: lipiec zamiast października),
    # więc voted_at zostawiamy puste – builder weźmie datę sesji.
    v = ParsedVoting(1, title, False, None, counts, votes)
    _check_tally(v)
    return v


# ------------------------------------------------------------ wynik głosowania
# PDF nie podaje, czy wniosek przeszedł – liczymy go z głosów. Wymaganej
# większości NIE da się wyczytać z liczb (te same 10:3:7 to „przyjęta” przy
# zwykłej i „odrzucona” przy bezwzględnej), wynika ona z RODZAJU sprawy.
# Ustawa o samorządzie gminnym, art. 14: domyślnie zwykła większość;
# wyjątki ustawowe rozpoznajemy po tytule.
_MAJORITY_RULES: list[tuple[re.Pattern[str], str]] = [
    # 3/5 ustawowego składu – referendum w sprawie odwołania prezydenta (art. 28 ust. 3)
    (re.compile(r"referendum.*odwołani", re.I), "three_fifths_statutory"),
    # bezwzględna większość ustawowego składu: wotum zaufania (art. 28aa ust. 9),
    # absolutorium (art. 28a ust. 2), odwołanie przewodniczącego/wiceprzew. rady (art. 19 ust. 2)
    (re.compile(r"wotum zaufania|absolutori", re.I), "absolute_statutory"),
    (re.compile(r"odwołani\w*\s+(\w+\s+)?(wice)?przewodnicząc\w*\s+rady", re.I), "absolute_statutory"),
    # bezwzględna większość głosów: wybór przewodniczącego/wiceprzew. rady (art. 19 ust. 1)
    (re.compile(r"wyb[oó]r\w*\s+(\w+\s+)?(wice)?przewodnicząc\w*\s+rady", re.I), "absolute_votes"),
]


def required_majority(title: str) -> str:
    for pattern, rule in _MAJORITY_RULES:
        if pattern.search(title):
            return rule
    return "simple"


def voting_result(counts: dict[str, int], title: str, seats: int) -> str:
    """'adopted' / 'rejected' / 'unknown' wg większości wymaganej dla sprawy."""
    try:
        za, przeciw, wstrz = counts["for"], counts["against"], counts["abstain"]
    except KeyError:
        return "unknown"
    rule = required_majority(title)
    passed = {
        "simple": za > przeciw,
        "absolute_votes": za > przeciw + wstrz,
        "absolute_statutory": za > seats / 2,
        "three_fifths_statutory": za * 5 >= seats * 3,
    }[rule]
    return "adopted" if passed else "rejected"
