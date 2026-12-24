"""Resources/AppIcon.icns를 그린다. 앱 왼쪽의 조준선과 같은 모양이다. 사용법: python Scripts/make-icon.py (Pillow 필요)"""
from pathlib import Path

from PIL import Image, ImageDraw

SIZE, SCALE = 1024, 4
SIGHT, RANGE, EDGE = (79, 232, 140), (18, 23, 26), (44, 54, 60)


def draw() -> Image.Image:
    n = SIZE * SCALE
    icon = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    pen = ImageDraw.Draw(icon)

    def box(x0, y0, x1, y1):
        return [v * SCALE for v in (x0, y0, x1, y1)]

    # 애플 아이콘 격자: 1024 가운데 824, 모서리 반지름 185.
    pen.rounded_rectangle(box(100, 100, 924, 924), 185 * SCALE, fill=RANGE, outline=EDGE, width=6 * SCALE)
    c, half, gap, reach = 512, 27, 92, 286
    pen.rounded_rectangle(box(c - half, c - reach, c + half, c - gap), half * SCALE, fill=SIGHT)
    pen.rounded_rectangle(box(c - half, c + gap, c + half, c + reach), half * SCALE, fill=SIGHT)
    pen.rounded_rectangle(box(c - reach, c - half, c - gap, c + half), half * SCALE, fill=SIGHT)
    pen.rounded_rectangle(box(c + gap, c - half, c + reach, c + half), half * SCALE, fill=SIGHT)
    pen.ellipse(box(c - 24, c - 24, c + 24, c + 24), fill=SIGHT)
    return icon.resize((SIZE, SIZE), Image.LANCZOS)


if __name__ == "__main__":
    resources = Path(__file__).resolve().parent.parent / "Resources"
    icon = draw()
    icon.save(resources / "AppIcon.icns")
    icon.resize((256, 256), Image.LANCZOS).save(resources / "icon.png")
