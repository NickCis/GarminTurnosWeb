#!/usr/bin/env python3
"""Generate Turnos Web launcher icons per device (sizes from compiler.json)."""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
LOGO = ROOT / "scripts" / "assets" / "turnosweb-icon.png"

# Non-default launcherIcon sizes from Devices/*/compiler.json.
# int => square N×N; (w, h) => rectangular.
IconSize = int | tuple[int, int]
DEVICE_ICON_SIZE: dict[str, IconSize] = {
    "vivoactive4s": 30,
    "fr55": 35,
    "vivoactive4": 35,
    "venusq": 36,
    "venusqm": 36,
    "vivoactive3": (40, 33),
    "vivoactive3m": (40, 33),
    "fr70": 54,
    "fr165": 54,
    "fr165m": 54,
    "fr170": 54,
    "fr170m": 54,
    "fr57042mm": 54,
    "venu441mm": 54,
    "vivoactive6": 54,
    "vivoactive5": 56,
    "epix2": 60,
    "epix2pro42mm": 60,
    "epix2pro47mm": 60,
    "epix2pro51mm": 60,
    "fr265": 60,
    "fr265s": 60,
    "fenix843mm": 60,
    "fenixe": 60,
    "venu": 60,
    "venu2s": 61,
    "fr57047mm": 65,
    "fr965": 65,
    "fr970": 65,
    "fenix847mm": 65,
    "fenix8pro47mm": 65,
    "venu445mm": 65,
    "venux1": 65,
    "venu2": 70,
    "venu2plus": 70,
    "venu3": 70,
    "venu3s": 70,
}

DRAWABLES_XML = """\
<drawables>
  <bitmap id="LauncherIcon" filename="launcher_icon.png"/>
</drawables>
"""


def as_wh(size: IconSize) -> tuple[int, int]:
    if isinstance(size, tuple):
        return size
    return (size, size)


def size_key(size: IconSize) -> str:
    w, h = as_wh(size)
    return f"{w}x{h}"


def render(size: IconSize) -> Image.Image:
    w, h = as_wh(size)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    logo = Image.open(LOGO).convert("RGBA")

    # Cover the icon area. For square icons this is an exact resize; for
    # rectangular launchers (e.g. 40x33) it crops the rounded top/bottom
    # slightly so the logo fills the width instead of looking tiny.
    scale = max(w / logo.width, h / logo.height)
    nw = max(1, int(round(logo.width * scale)))
    nh = max(1, int(round(logo.height * scale)))
    resized = logo.resize((nw, nh), Image.LANCZOS)
    left = max(0, (nw - w) // 2)
    top = max(0, (nh - h) // 2)
    cropped = resized.crop((left, top, left + w, top + h))
    canvas.paste(cropped, (0, 0), cropped)
    return canvas


def write_icon(dir_path: Path, img: Image.Image) -> None:
    drawables = dir_path / "drawables"
    drawables.mkdir(parents=True, exist_ok=True)
    img.save(drawables / "launcher_icon.png")
    (drawables / "drawables.xml").write_text(DRAWABLES_XML)
    print(f"wrote {drawables / 'launcher_icon.png'} ({img.size[0]}x{img.size[1]})")


def main() -> None:
    cache: dict[str, Image.Image] = {}
    write_icon(ROOT / "resources", cache.setdefault("40x40", render(40)))

    unique_sizes = sorted({as_wh(s) for s in DEVICE_ICON_SIZE.values()})
    for wh in unique_sizes:
        key = size_key(wh)
        write_icon(ROOT / f"resources-icon-{key}", cache.setdefault(key, render(wh)))

    for device, size in sorted(DEVICE_ICON_SIZE.items()):
        key = size_key(size)
        write_icon(ROOT / f"resources-{device}", cache.setdefault(key, render(size)))


if __name__ == "__main__":
    main()
