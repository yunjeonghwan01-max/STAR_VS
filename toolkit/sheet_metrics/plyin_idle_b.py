"""플라인 B 스타일 idle 시트: 기존 idle 9장에서 주머니에 넣은 손을 꺼내 빛의 검을 쥐여 준다. 생성권 0.

실행 (저장소 루트): python toolkit/sheet_metrics/plyin_idle_b.py [결과 파일]
팔꿈치는 펴서 어깨부터 손목까지 한 줄로 앞쪽 아래, 손가락이 검을 감싸고, 검은 바라보는 방향 아래로 (디렉터 2026-12-20).
그림은 왼쪽을 본다 (앞 = -x). 코트는 원본 그대로.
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
GRIP_AT = (101.0, 91.0)  # 검을 쥔 자리 (손가락 안)
GRIP = 11                # 원본에서 별 중심부터 쥐는 자리까지 (px). 그 뒤의 끝자락은 손에 가려 그리지 않는다
STAR = (64.5, 94.5)      # 원본의 별 중심

SHOULDER, WRIST = (107.0, 46.0), (104.0, 85.0)  # 팔은 이 두 점을 잇는 직선
SLEEVE, CUFF = (14, 20), (20, 29)              # 어깨에서 잰 속소매·소맷부리 구간 (px). 그 앞은 원본 겉소매에 가린다

# 원본 idle에 있는 색만 쓴다
COLOURS = {k: tuple(bytes.fromhex(v)) + (255,) for k, v in {
    "K": "f6f3f1", "O": "dfdce2", "Q": "9291aa", "T": "5175b7", "U": "6a93d2", "b": "82abe2",
    "F": "2e446b", "B": "36457d", "E": "405b9c", "H": "cccad8", "G": "b8b7c9", "D": "a7a6bc",
    "W": "f4ddc7", "s": "e2c7ae", "p": "d8b79e", "l": "ccad94", "j": "a5877b", "y": "865f59", "h": "835246"}.items()}
# 앞쪽 가장자리 → 등 쪽 가장자리
SLEEVE_RAMP = "QOKKKKOOHGDQ"
CUFF_RAMP = "BTUbbbbUUTTEB"
FOREARM_RAMP = "jsWWWspy"
HAND_AT = (95, 83)
HAND = """
.....jsWWWsy.
.....jWWWWWpy
....jsWWWWWpy
...jsWWWWWWpy
..yjWWWWWWWpy
.ysWsWWWWWspy
.yWWpsWWWsWph
.yppysWsWpWjh
..yysWjWjWjyh
...ysWjWjWjh.
...ysWjWpyh..
....ypWpyh...
.....yhhh....
""".split()


def erase_pocket_hand(cell):
    """주머니에 넣은 손의 살색과 굽은 소맷부리를 바지·코트 안쪽 그늘로 바꾼다."""
    px = cell.load()
    for y in range(64, 81):
        for x in range(93, 109):
            r, g, b, a = px[x, y]
            skin = r > b + 12 and x <= 102
            cuff = b > r + 60 and b > 170 and y <= 77 and x >= 97
            if a and (skin or cuff):
                px[x, y] = COLOURS["H" if x < 95 else "G" if x < 96 else "D" if x < 97 else "F" if x < 98 else "B" if x < 100 or y > 75 else "E"]


def axis(a, b):
    length = math.dist(a, b)
    return length, (b[0] - a[0]) / length, (b[1] - a[1]) / length


def arm(shoulder=SHOULDER, wrist=WRIST, elbow=None, hand=True):
    """elbow를 주면 속소매는 위팔, 소맷부리와 팔뚝은 아래팔을 따라간다 (ANIM LAB의 JoInT 시안이 쓴다)."""
    out = Image.new("RGBA", (CELL, CELL))
    elbow = elbow or wrist
    upper, ux, uy = axis(shoulder, elbow)
    lower, lx, ly = axis(elbow, wrist) if elbow != wrist else (0.0, ux, uy)
    length = upper + lower
    for y in range(CELL):
        for x in range(CELL):
            dx, dy = x + 0.5 - shoulder[0], y + 0.5 - shoulder[1]
            along, back = dx * ux + dy * uy, dx * uy - dy * ux
            if lower and not SLEEVE[0] <= along < SLEEVE[1]:
                dx, dy = x + 0.5 - elbow[0], y + 0.5 - elbow[1]
                along, back = upper + dx * lx + dy * ly, dx * ly - dy * lx
            if SLEEVE[0] <= along < SLEEVE[1]:
                ramp, width = SLEEVE_RAMP, 12
            elif CUFF[0] <= along < CUFF[1]:
                ramp, width = CUFF_RAMP, 13
            elif CUFF[1] <= along < length:
                ramp, width = FOREARM_RAMP, 8 - 1.5 * (along - CUFF[1]) / (length - CUFF[1])
            else:
                continue
            i = math.floor((back / width + 0.5) * len(ramp))
            if 0 <= i < len(ramp):
                key = ramp[i]
                if ramp is CUFF_RAMP and along >= CUFF[1] - 1.1:
                    key = "B"  # 소맷부리 끝단
                elif ramp is CUFF_RAMP and along < CUFF[0] + 1.1:
                    key = "E"  # 접힌 윗단
                elif ramp is FOREARM_RAMP and along < CUFF[1] + 1.6 and key in "Ws":
                    key = "l"  # 소매 그늘
                out.putpixel((x, y), COLOURS[key])
    if not hand:
        return out
    for x, y in ((102, 69), (103, 69), (107, 72)):
        out.putpixel((x, y), COLOURS["W"])  # 소맷부리의 별무늬
    for y, row in enumerate(HAND):
        for x, key in enumerate(row):
            if key != ".":
                out.putpixel((HAND_AT[0] + x, HAND_AT[1] + y), COLOURS[key])
    return out


def sword(grip_at=GRIP_AT, angle=ANGLE):
    """검 한 자루를 칸 크기로. 손 뒤로 나가는 끝자락은 뺀다."""
    source = Image.open(SWORD).convert("RGBA").load()
    n = 6
    ux, uy = -math.sin(math.radians(angle)), math.cos(math.radians(angle))  # 검끝 방향
    out = Image.new("RGBA", (CELL, CELL))
    for y in range(CELL):
        for x in range(CELL):
            total = [0.0] * 4
            core = 0
            for i in range(n * n):
                dx, dy = x + (i % n + 0.5) / n - grip_at[0], y + (i // n + 0.5) / n - grip_at[1]
                along, side = (dx * ux + dy * uy) / SCALE, (dx * uy - dy * ux) / SCALE
                if not i and (abs(side) > 66 or not -66 < along < 130):
                    break  # 검에서 먼 칸은 건너뛴다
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
        coat = cell.copy()
        erase_pocket_hand(cell)
        cell.alpha_composite(blade)
        over = limb.copy()
        for x in range(104, 118):  # 흰 겉소매는 팔 앞에 온다: 열마다 소매의 맨 아래까지 팔을 지우고, 바로 밑은 그늘
            hem = max((y for y in range(56, 77) if coat.getpixel((x, y))[3] and min(coat.getpixel((x, y))[:3]) > 195), default=55)
            for y in range(56, hem + 1):
                over.putpixel((x, y), (0, 0, 0, 0))
            red, _, blue, alpha = over.getpixel((x, hem + 1))
            if alpha:
                over.putpixel((x, hem + 1), COLOURS["y" if red > blue else "B"])
        cell.alpha_composite(over)
        sheet.paste(cell, at)
    sheet.save(out)
    print("[OK]", out, sheet.size, "검", box)


if __name__ == "__main__":
    main(*map(Path, sys.argv[1:]))
