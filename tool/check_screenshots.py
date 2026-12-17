"""Checks simulator screenshots: did each look, with its text, reach the page?

Usage: python3 tool/check_screenshots.py FOLDER   (needs Pillow)
"""

import sys
from collections import Counter
from pathlib import Path

from PIL import Image

# Page colour as drawn, including Lamplight's warmth tint.
LOOKS = {
    "Paperback": (244, 236, 220),
    "Lamplight": (55, 39, 26),
    "Open": (232, 241, 242),
    "Original": (255, 255, 255),
}

seen = {}
for path in sorted(Path(sys.argv[1]).glob("*.png")):
    image = Image.open(path).convert("RGB")
    w, h = image.size
    # The part of the page above the look panel and below the top bar.
    pixels = list(image.crop((0, int(h * 0.16), w, int(h * 0.44))).resize((w // 2, int(h * 0.14))).getdata())
    page, count = Counter(pixels).most_common(1)[0]
    ink = sum(sum(abs(a - b) for a, b in zip(p, page)) > 200 for p in pixels) / len(pixels)
    look = next((n for n, c in LOOKS.items() if all(abs(a - b) <= 6 for a, b in zip(c, page))), "-")
    print(f"{path.name}: page {page} covers {count / len(pixels):.0%}, text {ink:.1%}, look {look}")
    if ink > 0.01:
        seen.setdefault(look, path.name)

missing = [name for name in LOOKS if name not in seen]
print("Looks seen with text:", ", ".join(n for n in LOOKS if n in seen) or "none")
if missing:
    sys.exit(f"Never seen: {', '.join(missing)}")
