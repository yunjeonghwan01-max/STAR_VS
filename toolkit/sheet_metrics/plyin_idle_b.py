"""플라인 B 스타일 idle 시트: 기존 idle 9장에서 주머니에 넣은 손을 꺼내 빛의 검을 쥐여 준다. 생성권 0.

실행 (저장소 루트): python toolkit/sheet_metrics/plyin_idle_b.py [결과 파일]
쥐는 법은 디렉터 러프 기준: 팔뚝은 앞쪽 아래로 비스듬히, 손목에서 꺾여 손은 수직으로 늘어지고, 검은 손가락 쪽에서 바라보는 방향 아래로.
그림은 왼쪽을 본다 (앞 = -x). 소매와 코트는 원본 그대로.
"""
import math
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
IDLE = ROOT / "assets/characters/player/STAR_PLAYER_idle.png"
SWORD = ROOT / "assets/temporary/plyin_light_sword/blade_prism_aa_128.png"
OUT = ROOT / "assets/temporary/STAR_PLAYER_idle_b.png"
CELL = 168

SCALE = 0.85             # 검 크기 (원본 128px → 109px)
ANGLE = 57               # 똑바로 아래에서 앞으로 든 각도 (0 = 수직 아래, 90 = 수평)
GRIP_AT = (89.0, 83.5)   # 검을 쥔 자리 (손가락 안)
GRIP = 11                # 원본에서 별 중심부터 쥐는 자리까지 (px). 그 뒤의 끝자락은 손에 가려 그리지 않는다
STAR = (64.5, 94.5)      # 원본의 별 중심

SLEEVE, WRIST = (102.0, 70.0), (91.5, 77.0)  # 팔뚝이 소매에서 나오는 곳, 손목

# 원본 idle에 있는 색만 쓴다
COLOURS = {k: tuple(bytes.fromhex(v)) + (255,) for k, v in {
    "F": "2e446b", "B": "36457d", "E": "405b9c", "H": "cccad8", "G": "b8b7c9", "D": "a7a6bc",
    "W": "f4ddc7", "s": "e2c7ae", "p": "d8b79e", "l": "ccad94", "j": "a5877b", "y": "865f59", "h": "835246"}.items()}
FOREARM_RAMP = "hsWWWspy"   # 위 가장자리 → 아래 가장자리
HAND_AT = (85, 76)
HAND = """
..hsWWWWj..
.hsWWWWWsj.
hsWWWWWWWh.
hsWsWWWWWh.
hpypsWWWWsh
hWWhsWWWWsh
hsshpWWWWsh
hpWWhsWWWph
hjsshpWWWph
.hWWhsWWsh.
.jpsypssph.
..hphsspph.
...hhhhh...
""".split()


def erase_pocket_hand(cell):
    """주머니에 넣은 손의 살색만 바지·코트 안쪽 그늘로 바꾼다."""
    px = cell.load()
    for y in range(68, 81):
        for x in range(93, 103):
            r, g, b, a = px[x, y]
            if a and r > b + 12:
                px[x, y] = COLOURS["H" if x < 95 else "G" if x < 96 else "D" if x < 97 else "F" if x < 98 else "B" if x < 100 or y > 75 else "E"]


def arm():
    out = Image.new("RGBA", (CELL, CELL))
    length = math.dist(SLEEVE, WRIST)
    ux, uy = (WRIST[0] - SLEEVE[0]) / length, (WRIST[1] - SLEEVE[1]) / length
    for y in range(CELL):
        for x in range(CELL):
            dx, dy = x + 0.5 - SLEEVE[0], y + 0.5 - SLEEVE[1]
            along, down = dx * ux + dy * uy, dx * uy - dy * ux
            i = math.floor(down + len(FOREARM_RAMP) / 2)
            if 0 <= along < length + 2 and 0 <= i < len(FOREARM_RAMP):
                key = FOREARM_RAMP[i]
                out.putpixel((x, y), COLOURS["l" if along < 1.5 and key in "Ws" else key])  # 소매 바로 밑은 그늘
    for y, row in enumerate(HAND):
        for x, key in enumerate(row):
            if key != ".":
                out.putpixel((HAND_AT[0] + x, HAND_AT[1] + y), COLOURS[key])
    return out


def sword():
    """검 한 자루를 칸 크기로. 손 뒤로 나가는 끝자락은 뺀다."""
    source = Image.open(SWORD).convert("RGBA").load()
    n = 6
    ux, uy = -math.sin(math.radians(ANGLE)), math.cos(math.radians(ANGLE))  # 검끝 방향
    out = Image.new("RGBA", (CELL, CELL))
    for y in range(CELL):
        for x in range(CELL):
            total = [0.0] * 4
            core = 0
            for i in range(n * n):
                dx, dy = x + (i % n + 0.5) / n - GRIP_AT[0], y + (i // n + 0.5) / n - GRIP_AT[1]
                along, side = (dx * ux + dy * uy) / SCALE, (dx * uy - dy * ux) / SCALE
                sx, sy = math.floor(STAR[0] + side), math.floor(STAR[1] + GRIP - along)
                if 0 <= sx < 128 and 0 <= sy < 128 and (along > 0 or abs(side) > 8):
                    r, g, b, a = source[sx, sy]
                    total = [total[0] + r * a, total[1] + g * a, total[2] + b * a, total[3] + a]
                    core += abs(side) * SCALE < 0.75 and 4 <= sy <= 122  # 줄이고 돌려도 흰 심은 1px 넘게 남긴다
            if total[3]:
                alpha, white = total[3] / (n * n), core / (n * n)
                colour = [c / total[3] for c in total[:3]]
                out.putpixel((x, y), (*(round(c + (255 - c) * white) for c in colour), round(max(alpha, 255 * white))))
    return out


def main(out=OUT):
    sheet = Image.open(IDLE).convert("RGBA")
    blade, limb = sword(), arm()
    box = blade.getbbox()
    assert 0 < box[0] and 0 < box[1] and box[2] < CELL and box[3] <= 166, f"검이 칸이나 바닥을 벗어남: {box}"
    for i in range(9):
        at = (i % 3 * CELL, i // 3 * CELL)
        cell = sheet.crop((*at, at[0] + CELL, at[1] + CELL))
        erase_pocket_hand(cell)
        cell.alpha_composite(blade)
        cell.alpha_composite(limb)
        sheet.paste(cell, at)
    sheet.save(out)
    print("[OK]", out, sheet.size, "검", box)


if __name__ == "__main__":
    main(*map(Path, sys.argv[1:]))
