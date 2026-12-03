"""Windows 트레이 아이콘(.ico)을 macOS 템플릿 이미지(assets/icon/tray_icon_mac.png)와 같은 뷰파인더 모양으로 만든다.

macOS는 템플릿 이미지에 메뉴바 색을 입히지만 Windows는 그대로 그리므로 두 벌을 만든다.
- tray_icon.ico: 흰색 (어두운 작업 표시줄, Windows 기본)
- tray_icon_light.ico: 검은색 (밝은 작업 표시줄)

실행: python tool/icon/generate_tray_icons.py
"""

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets" / "icon" / "tray_icon_mac.png"
SIZES = [16, 20, 24, 32, 40, 48, 64, 256]


def tinted(color: tuple[int, int, int]) -> Image.Image:
    src = Image.open(SOURCE).convert("RGBA")
    out = Image.new("RGBA", src.size, color + (0,))
    out.putalpha(src.getchannel("A"))
    return out


def main() -> None:
    for name, color in (("tray_icon.ico", (255, 255, 255)), ("tray_icon_light.ico", (0, 0, 0))):
        base = tinted(color)
        # 72px 원본을 4배로 키운 뒤 크기마다 줄여서 작은 크기도 고르게 보이게 한다.
        big = base.resize((288, 288), Image.LANCZOS)
        frames = [big.resize((s, s), Image.LANCZOS) for s in SIZES]
        path = ROOT / "assets" / "icon" / name
        frames[-1].save(path, format="ICO", sizes=[(s, s) for s in SIZES], append_images=frames[:-1])
        print("wrote", path)


if __name__ == "__main__":
    main()
