"""플라인 B 스타일 idle 시트: 기존 idle 9장에서 주머니에 넣은 손을 지우고, 내린 팔 + 쥔 빛의 검을 그린다. 생성권 0.

실행 (저장소 루트): python toolkit/sheet_metrics/plyin_idle_b.py [결과 파일]
쥐는 법은 디렉터 러프 기준: 팔뚝은 바깥 아래로 비스듬히, 손목에서 꺾여 손은 수직으로 늘어지고, 검은 손가락 쪽에서 바깥 아래로.
좌표는 원래 idle 칸(168) 기준이고 그림은 왼쪽을 본다.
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
SIDE = 32                # 검이 들어가게 칸 양옆에 똑같이 더하는 폭 (가운데가 그대로라 몸 위치는 안 변한다)
WIDTH = CELL + 2 * SIDE

SCALE = 0.85             # 검 크기 (원본 128px → 109px)
ANGLE = 57               # 똑바로 아래에서 화면 오른쪽(등 쪽)으로 기운 각도
GRIP_AT = (121.0, 83.5)  # 검을 쥔 자리 (손가락 안)
GRIP = 11                # 원본에서 별 중심부터 쥐는 자리까지 (px). 그 뒤의 끝자락은 손에 가려 그리지 않는다
STAR = (64.5, 94.5)      # 원본의 별 중심

ELBOW, WRIST = (102.0, 65.0), (118.5, 77.0)
CUFF = (1, 10)           # 팔꿈치에서 잰 소맷부리 구간 (px)

# 원본 idle에 있는 색만 쓴다
COLOURS = {k: tuple(bytes.fromhex(v)) + (255,) for k, v in {
    "0": "203252", "F": "2e446b", "B": "36457d", "E": "405b9c", "T": "5175b7", "U": "6a93d2", "b": "82abe2",
    "H": "cccad8", "G": "b8b7c9", "D": "a7a6bc",
    "W": "f4ddc7", "s": "e2c7ae", "p": "d8b79e", "l": "ccad94", "j": "a5877b", "y": "865f59", "h": "835246"}.items()}
FOREARM_RAMP = "hsWWWspy"   # 위 가장자리 → 아래 가장자리
CUFF_RAMP = "BTUbbbbUTTEB"
HAND_AT = (114, 76)
HAND = """
..jWWWWsh..
.jsWWWWWsh.
.hWWWWWWWsh
.hWWWWWsWsh
hsWWWWspyph
hsWWWWshWWh
hsWWWWphssh
hpWWWshWWph
hpWWWphssjh
.hsWWshWWh.
.hpsspyspj.
..hppshph..
...hhhhh...
""".split()


def erase_pocket_hand(cell):
    """살색과 밝은 소맷부리만 코트 안쪽 그늘로 바꾼다 (원래 어두운 안감·바지는 그대로)."""
    px = cell.load()
    for y in range(64, 81):
        for x in range(93, 109):
            r, g, b, a = px[x, y]
            skin = r > b + 12 and x <= 102
            cuff = b > r + 60 and b > 170 and y <= 77 and x >= 97
            if a and (skin or cuff):
                px[x, y] = COLOURS["H" if x < 95 else "G" if x < 96 else "D" if x < 97 else "F" if x < 98 else "B" if x < 100 or y > 75 else "E"]


def arm():
    out = Image.new("RGBA", (CELL, CELL))
    length = math.dist(ELBOW, WRIST)
    ux, uy = (WRIST[0] - ELBOW[0]) / length, (WRIST[1] - ELBOW[1]) / length
    for ramp, start, end in ((FOREARM_RAMP, CUFF[1], length + 2), (CUFF_RAMP, *CUFF)):
        for y in range(CELL):
            for x in range(CELL):
                dx, dy = x + 0.5 - ELBOW[0], y + 0.5 - ELBOW[1]
                along, down = dx * ux + dy * uy, dy * ux - dx * uy
                i = math.floor(down + len(ramp) / 2)
                if start <= along < end and 0 <= i < len(ramp):
                    key = ramp[i]
                    if ramp is CUFF_RAMP and along >= end - 1.2:
                        key = "B"  # 소맷부리 끝단
                    elif ramp is FOREARM_RAMP and along < start + 1.5 and key in "Ws":
                        key = "l"  # 소매 그늘
                    out.putpixel((x, y), COLOURS[key])
    for y, row in enumerate(HAND):
        for x, key in enumerate(row):
            if key != ".":
                out.putpixel((HAND_AT[0] + x, HAND_AT[1] + y), COLOURS[key])
    return out


def sword():
    """검 한 자루를 넓힌 칸 크기로. 손 뒤로 나가는 끝자락은 뺀다."""
    source = Image.open(SWORD).convert("RGBA").load()
    n = 6
    ux, uy = math.sin(math.radians(ANGLE)), math.cos(math.radians(ANGLE))  # 검끝 방향
    out = Image.new("RGBA", (WIDTH, CELL))
    for y in range(CELL):
        for x in range(WIDTH):
            total = [0.0] * 4
            core = 0
            for i in range(n * n):
                dx, dy = x - SIDE + (i % n + 0.5) / n - GRIP_AT[0], y + (i // n + 0.5) / n - GRIP_AT[1]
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
    idle = Image.open(IDLE).convert("RGBA")
    blade, limb = sword(), arm()
    box = blade.getbbox()
    assert 0 < box[0] and 0 < box[1] and box[2] < WIDTH and box[3] <= 166, f"검이 칸이나 바닥을 벗어남: {box}"
    sheet = Image.new("RGBA", (WIDTH * 3, CELL * 3))
    for i in range(9):
        at = (i % 3 * CELL, i // 3 * CELL)
        body = idle.crop((*at, at[0] + CELL, at[1] + CELL))
        coat = body.copy()
        erase_pocket_hand(body)
        over = limb.copy()
        for x in range(98, 126):  # 흰 겉소매는 팔 앞에 온다: 열마다 소매의 맨 아래까지 팔을 지우고, 바로 밑은 그늘
            hem = max((y for y in range(56, 77) if coat.getpixel((x, y))[3] and min(coat.getpixel((x, y))[:3]) > 195), default=55)
            for y in range(56, hem + 1):
                over.putpixel((x, y), (0, 0, 0, 0))
            r, _, b, a = over.getpixel((x, hem + 1))
            if hem > 55 and a:
                over.putpixel((x, hem + 1), COLOURS["y" if r > b else "B"])
        cell = Image.new("RGBA", (WIDTH, CELL))
        cell.paste(body, (SIDE, 0))
        cell.alpha_composite(blade)
        cell.alpha_composite(over, (SIDE, 0))
        sheet.paste(cell, (i % 3 * WIDTH, at[1]))
    sheet.save(out)
    print("[OK]", out, sheet.size, "검", box)


if __name__ == "__main__":
    main(*map(Path, sys.argv[1:]))
