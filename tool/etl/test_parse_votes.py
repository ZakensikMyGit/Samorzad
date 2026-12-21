"""Testy parsera na FIKCYJNYM tekście (układ jak w PDF z BIP, nazwiska zmyślone).

    python -m unittest discover -s tool/etl
"""

import sys
import unittest
from datetime import datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from parse_votes import FormatError, parse_any, parse_document, required_majority, split_name, voting_result, warsaw_offset  # noqa: E402

HEADER = """23
XXIII sesja Rady Miasta Przykładowo w dniu 25 września 2025 r.
Głosowanie
{n}
{title}
Typ głosowania
jawne
Data głosowania:  {date}
Liczba uprawnionych
4
Głosy za
2
Liczba obecnych
3
Głosy przeciw
0
Liczba nieobecnych
1
Głosy wstrzymujące się
0
Obecni niegłosujący
1
Kworum zostało osiągnięte
Uprawnieni do głosowania
Lp
Nazwisko i imię
Głos
Lp
Nazwisko i imię
Głos
"""

PAGE_1 = HEADER.format(n=1, title="1. Wniosek o zmianę porządku obrad.", date="25.09.2025 10:35") + """1.
Przykładowy Jan
ZA
3.
Fikcyjna-Testowa Anna
OBECNA
2.
Próbna Ewa
NIEOBECNA
4.
Zmyślony Piotr
ZA
Wydrukowano:
25.09.2025 18:02:37
"""

# Drugi układ: tytuł przed linią „sesja”, zawinięty na 2 linie.
PAGE_2 = """28
13. Podjęcie uchwały w sprawie
czegoś bardzo ważnego.
XXVIII sesja Rady Miasta Przykładowo w dniu 18 grudnia 2025 r.
Głosowanie
20
Typ głosowania
jawne
Data głosowania:  18.12.2025 19:04
Głosy za
1
Głosy przeciw
1
Głosy wstrzymujące się
1
1.
Przykładowy Jan
PRZECIW
2.
Próbna Ewa
WSTRZYMUJĘ SIĘ
"""

# Nagłówek bez „w dniu” (tak wygląda sesja XXXIV).
PAGE_3 = """34
XXXIV sesja Rady Miasta Przykładowo
Głosowanie
4
5. Podjęcie uchwały w sprawie udzielenia Prezydentowi wotum zaufania.
Typ głosowania
jawne
"""

# Kontynuacja listy na kolejnej stronie (bez nagłówka głosowania).
PAGE_2_CONT = """3.
Zmyślony Piotr
ZA
Wydrukowano:
18.12.2025 19:04:53
"""


# Stary system (I sesja): „Głosowanie Nr”, TAK/NIE, „---” = nie głosował.
LEGACY = """13
---------------------------------------------------------------
Data: 23.05.2024   11:34
Głosowanie Nr 13
Podjęcie uchwały w sprawie
czegoś fikcyjnego.
TAK   2
NIE   0
WSTRZYMAŁO SIĘ 1
GŁOSOWAŁO 4 z 5
KWORUM 3
L.p. Nazwisko i imię  Głos
1 Przykładowy Jan  TAK
2 Próbna Ewa   TAK
3 Zmyślony Piotr  WSTRZYMAŁ SIĘ
4 Fikcyjna Anna  ---
5 Testowy Adam  ---
"""

# Ręczna tabela – tekst z zachowanym układem (extraction_mode="layout").
X_TABLE = """  Lista głosowania imiennego Nadzwyczajnej sesji Rady Miasta Przykładowo
                                       w dniu 04.07.2025 r.
        Podjęcie uchwały w sprawie fikcyjnego jubileuszu.
Lp.        NAZWISKO I IMIĘ                          Za                Przeciw         Wstrzymuję się
1.    PRZYKŁADOWY Jan                                X
2.    PRÓBNA Ewa                                     --                   --                   --
3.    ZMYŚLONY Piotr                                                      X
4.    FIKCYJNA-TESTOWA Anna                                                                 X
5.    TESTOWY Adam                                   X                                         --
  WYNIK GŁOSOWANIA                                  2                    1                    1
"""


class ParseTest(unittest.TestCase):
    def test_first_layout(self):
        [v] = parse_document([PAGE_1])
        self.assertEqual(v.number, 1)
        self.assertEqual(v.title, "1. Wniosek o zmianę porządku obrad.")
        self.assertFalse(v.secret)
        self.assertEqual(v.voted_at.isoformat(), "2025-09-25T10:35:00+02:00")
        self.assertEqual(v.counts["for"], 2)
        self.assertEqual(v.counts["absent"], 1)
        self.assertEqual(v.counts["present_not_voting"], 1)
        self.assertEqual(v.votes, [
            ("Przykładowy Jan", "for"),
            ("Fikcyjna-Testowa Anna", "absent"),  # OBECNA = nie głosowała
            ("Próbna Ewa", "absent"),
            ("Zmyślony Piotr", "for"),
        ])

    def test_title_before_session_line_and_continuation_page(self):
        [v] = parse_document([PAGE_2, PAGE_2_CONT])
        self.assertEqual(v.number, 20)
        self.assertEqual(v.title, "13. Podjęcie uchwały w sprawie czegoś bardzo ważnego.")
        self.assertEqual(v.voted_at.isoformat(), "2025-12-18T19:04:00+01:00")
        self.assertEqual([d for _, d in v.votes], ["against", "abstain", "for"])

    def test_session_header_without_date_is_not_part_of_title(self):
        [v] = parse_document([PAGE_3])
        self.assertEqual(v.title, "5. Podjęcie uchwały w sprawie udzielenia Prezydentowi wotum zaufania.")

    def test_required_majority(self):
        self.assertEqual(required_majority("7. Wniosek o zamknięcie dyskusji."), "simple")
        self.assertEqual(required_majority("5. Uchwała w sprawie udzielenia wotum zaufania."), "absolute_statutory")
        self.assertEqual(required_majority("6. Uchwała … oraz w sprawie udzielenia absolutorium"), "absolute_statutory")
        self.assertEqual(required_majority("3. Wybór Wiceprzewodniczącego Rady Miasta"), "absolute_votes")
        self.assertEqual(required_majority("4. Uchwała w sprawie odwołania Przewodniczącego Rady"), "absolute_statutory")
        # przewodniczący KOMISJI to nie przewodniczący rady
        self.assertEqual(required_majority("16. Przyjęcie kandydatury na Przewodniczącego Komisji"), "simple")

    def test_voting_result_depends_on_required_majority(self):
        c = {"for": 10, "against": 3, "abstain": 7}
        self.assertEqual(voting_result(c, "Wniosek o przerwę", 21), "adopted")          # 10 > 3
        self.assertEqual(voting_result(c, "Wybór Przewodniczącego Rady", 21), "rejected")  # 10 ≤ 3+7
        self.assertEqual(voting_result(c, "Wotum zaufania", 21), "rejected")            # 10 < 11
        self.assertEqual(voting_result({"for": 11, "against": 0, "abstain": 0}, "Wotum zaufania", 21), "adopted")
        self.assertEqual(voting_result({}, "cokolwiek", 21), "unknown")

    def test_legacy_format(self):
        [v] = parse_any([LEGACY], lambda: [])
        self.assertEqual(v.number, 13)
        self.assertEqual(v.title, "Podjęcie uchwały w sprawie czegoś fikcyjnego.")
        self.assertEqual(v.voted_at.isoformat(), "2024-05-23T11:34:00+02:00")
        # „GŁOSOWAŁO 4 z 5” to zalogowani; nie głosowało 2 (5 − 3 oddane głosy)
        self.assertEqual(v.counts["absent"], 2)
        self.assertEqual([d for _, d in v.votes], ["for", "for", "abstain", "absent", "absent"])

    def test_x_table_column_by_position(self):
        [v] = parse_any(["Lista głosowania imiennego"], lambda: [X_TABLE])
        self.assertEqual(v.title, "Podjęcie uchwały w sprawie fikcyjnego jubileuszu.")
        self.assertIsNone(v.voted_at)  # data w nagłówku bywa błędna -> data sesji
        self.assertEqual(v.votes, [
            ("PRZYKŁADOWY Jan", "for"),
            ("PRÓBNA Ewa", "absent"),
            ("ZMYŚLONY Piotr", "against"),
            ("FIKCYJNA-TESTOWA Anna", "abstain"),
            ("TESTOWY Adam", "for"),  # „X … --” = głos za
        ])

    def test_x_table_rejects_mismatched_totals(self):
        broken = X_TABLE.replace("2                    1                    1", "3                    0                    1")
        with self.assertRaises(FormatError):
            parse_any(["Lista głosowania imiennego"], lambda: [broken])

    def test_split_name(self):
        self.assertEqual(split_name("FIKCYJNA-TESTOWA Anna"), ("Anna", "Fikcyjna-Testowa"))
        self.assertEqual(split_name("Fikcyjna-Testowa Anna"), ("Anna", "Fikcyjna-Testowa"))

    def test_warsaw_dst_boundaries(self):
        # 2025: CEST od 30.03 02:00 do 26.10 03:00
        def off(*a):
            return warsaw_offset(datetime(*a)).utcoffset(None)

        self.assertEqual(off(2025, 3, 30, 1, 59), timedelta(hours=1))
        self.assertEqual(off(2025, 3, 30, 3, 0), timedelta(hours=2))
        self.assertEqual(off(2025, 10, 26, 2, 30), timedelta(hours=2))
        self.assertEqual(off(2025, 10, 26, 3, 0), timedelta(hours=1))


if __name__ == "__main__":
    unittest.main()
