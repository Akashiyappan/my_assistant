"""Generate platform icon sizes from the supplied Sky Assistant artwork."""

import json
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/branding/sky_assistant_source.png"
ICON_PATH = ROOT / "assets/branding/sky_assistant_icon.png"


def save_sizes(image: Image.Image, sizes: dict[Path, int]) -> None:
    for path, size in sizes.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        image.resize((size, size), Image.Resampling.LANCZOS).save(path)


def generate_catalog_icons(image: Image.Image, catalog: Path) -> None:
    config = json.loads(catalog.read_text(encoding="utf-8"))
    sizes = {}
    for item in config["images"]:
        filename = item.get("filename")
        if not filename:
            continue
        logical_size = float(item["size"].split("x")[0])
        scale = float(item.get("scale", "1x").removesuffix("x"))
        sizes[catalog.parent / filename] = round(logical_size * scale)
    save_sizes(image, sizes)


def main() -> None:
    source = Image.open(SOURCE).convert("RGB")
    # The supplied poster places the square launcher artwork above its larger
    # wordmark. Crop that square artwork for legibility at launcher sizes.
    icon = source.crop((196, 70, 1058, 932))
    icon.save(ICON_PATH)

    save_sizes(
        icon,
        {
            ROOT / f"android/app/src/main/res/mipmap-{density}/ic_launcher.png": size
            for density, size in {
                "mdpi": 48,
                "hdpi": 72,
                "xhdpi": 96,
                "xxhdpi": 144,
                "xxxhdpi": 192,
            }.items()
        },
    )

    generate_catalog_icons(
        icon, ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json"
    )
    generate_catalog_icons(
        icon, ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json"
    )
    save_sizes(
        icon,
        {
            ROOT / "web/icons/Icon-192.png": 192,
            ROOT / "web/icons/Icon-512.png": 512,
            ROOT / "web/icons/Icon-maskable-192.png": 192,
            ROOT / "web/icons/Icon-maskable-512.png": 512,
            ROOT / "web/favicon.png": 32,
        },
    )
    icon.save(
        ROOT / "windows/runner/resources/app_icon.ico",
        format="ICO",
        sizes=[(size, size) for size in (16, 32, 48, 64, 128, 256)],
    )


if __name__ == "__main__":
    main()
