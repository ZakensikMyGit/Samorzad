"""Generuje grafiki marki "Jawny Samorząd": ekran startowy i ikony aplikacji.

Uruchom z katalogu projektu:  python tool/generate_brand_assets.py

Wszystko powstaje z JEDNEGO rysunku ratusza (draw_glyph), więc logo, ekran
startowy i ikony zawsze do siebie pasują. Zmiana koloru lub proporcji to
edycja stałych poniżej i ponowne uruchomienie – bez programu graficznego.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
IOS = ROOT / "ios/Runner/Assets.xcassets"

SEA = (0x00, 0xA8, 0x88, 255)      # morski – ten sam co "Za" w statystykach
MAGENTA = (0xE2, 0x4D, 0x8B, 255)  # magenta – "Przeciw"
WHITE = (255, 255, 255, 255)

SS = 4  # supersampling: rysujemy 4× większe i zmniejszamy → gładkie krawędzie

# Gęstości ekranów Androida: mnożnik dp → px.
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def draw_glyph(d: ImageDraw.ImageDraw, cx: float, cy: float, size: float,
               body=WHITE, base=MAGENTA) -> None:
    """Ratusz wpisany w kwadrat `size` o środku (cx, cy).

    Współrzędne w siatce 56×56 (tyle zajmował rysunek w pierwszym logo).
    """
    u = size / 56
    x0, y0 = cx - size / 2, cy - size / 2

    def p(x, y):
        return (x0 + x * u, y0 + y * u)

    d.polygon([p(0, 19), p(28, 0), p(56, 19)], fill=body)          # tympanon
    d.rectangle((*p(2, 21), *p(54, 25)), fill=body)                 # belka
    for x in (7, 24, 41):                                           # kolumny
        d.rectangle((*p(x, 28), *p(x + 8, 47)), fill=body)
    d.rounded_rectangle((*p(0, 50), *p(56, 56)), radius=1.5 * u, fill=base)  # podstawa


def render(size: int, paint) -> Image.Image:
    """Rysuje w powiększeniu SS× (paint(draw, s)) i zmniejsza do `size`."""
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    paint(ImageDraw.Draw(img), s)
    return img.resize((size, size), Image.LANCZOS)


def logo(size: int) -> Image.Image:
    """Pełne logo: morskie koło + ratusz (56% średnicy)."""
    def paint(d, s):
        d.ellipse((0, 0, s - 1, s - 1), fill=SEA)
        draw_glyph(d, s / 2, s * 0.49, s * 0.56)
    return render(size, paint)


def save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)
    print("zapisano", path.relative_to(ROOT))


# ───────────────────────────── ekran startowy ─────────────────────────────

def splash() -> None:
    # Android: płótno 288 dp, logo 176 dp (mieści się w kole 192 dp, które
    # Android 12+ wycina z ikony ekranu startowego).
    for name, k in DENSITIES.items():
        canvas = Image.new("RGBA", (round(288 * k),) * 2, (0, 0, 0, 0))
        mark = logo(round(176 * k))
        off = (canvas.width - mark.width) // 2
        canvas.alpha_composite(mark, (off, off))
        save(canvas, RES / f"drawable-{name}/splash_logo.png")

    # iOS: 120 pt bez marginesu (1×, 2×, 3×).
    for suffix, k in (("", 1), ("@2x", 2), ("@3x", 3)):
        save(logo(120 * k), IOS / f"LaunchImage.imageset/LaunchImage{suffix}.png")


# ───────────────────────────── ikony Androida ─────────────────────────────
# Ikona adaptacyjna (Android 8+): osobne warstwy tła i rysunku, 108×108 dp.
# Launcher przycina je do swojego kształtu (koło, kwadrat, "kropla")
# i może je przesuwać przy animacji – stąd margines. Bezpieczna strefa to
# koło 66 dp na środku; ratusz ma 40 dp, więc nic nie zostanie ucięte.

ADAPTIVE_CANVAS_DP = 108
ADAPTIVE_GLYPH_DP = 40


def android_icons() -> None:
    for name, k in DENSITIES.items():
        canvas = round(ADAPTIVE_CANVAS_DP * k)
        glyph = ADAPTIVE_GLYPH_DP * k * SS

        def fg(d, s, glyph=glyph):
            draw_glyph(d, s / 2, s * 0.49, glyph)

        def mono(d, s, glyph=glyph):
            # Monochromatyczna (Android 13+, „ikony tematyczne”): liczy się
            # tylko kształt – system sam przebarwia go na kolor tapety.
            draw_glyph(d, s / 2, s * 0.49, glyph, body=WHITE, base=WHITE)

        save(render(canvas, fg), RES / f"mipmap-{name}/ic_launcher_foreground.png")
        save(render(canvas, mono), RES / f"mipmap-{name}/ic_launcher_monochrome.png")

        # Zwykła ikona dla Androida < 8: 48 dp, pełne logo w kole.
        save(logo(round(48 * k)), RES / f"mipmap-{name}/ic_launcher.png")


# ─────────────────────────────── ikony iOS ────────────────────────────────
# iOS: pełny kwadrat BEZ przezroczystości (App Store odrzuca ikony z kanałem
# alfa); zaokrąglone rogi dodaje system. Rozmiary bierzemy z Contents.json,
# więc skrypt nadąża za szablonem Xcode.

def ios_icons() -> None:
    folder = IOS / "AppIcon.appiconset"
    contents = json.loads((folder / "Contents.json").read_text(encoding="utf-8"))
    done = set()
    for entry in contents["images"]:
        name = entry["filename"]
        if name in done:
            continue
        done.add(name)
        px = round(float(entry["size"].split("x")[0]) * int(entry["scale"].rstrip("x")))

        def paint(d, s):
            d.rectangle((0, 0, s, s), fill=SEA)
            draw_glyph(d, s / 2, s * 0.49, s * 0.52)

        save(render(px, paint).convert("RGB"), folder / name)  # RGB = bez alfy


if __name__ == "__main__":
    splash()
    android_icons()
    ios_icons()
    logo(512).save(ROOT / "tool/logo_preview.png")
