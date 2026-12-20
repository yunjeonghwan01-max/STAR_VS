"""플라인 B 스타일 걷기·달리기 시트: PixelLab이 그린 검 없는 그림에 빛의 검 원본을 쥐여 준다. 생성권 0.

실행 (저장소 루트): python toolkit/sheet_metrics/plyin_move_b.py [결과 폴더]
원본 = plyin_light_sword/<동작>_raw.png. B 대기 8번째 장에서 검만 뺀 그림으로 시작했다.
게임 Sprite2D가 3×3 칸이라 동작마다 9장 + 나머지, 두 시트로 나눈다.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import plyin_idle_b as idle

OUT = idle.ROOT / "assets/temporary"
CELL = idle.CELL
# raw: 칸 크기, 한 줄의 칸 수 / pad: 생성할 때 168 칸 왼쪽·위에 붙인 여백 / cell: 시트 한 칸의 폭 (좌우를 똑같이 넓혀 몸 위치는 그대로)
# hand: 검을 쥔 손을 찾을 범위 (168 칸의 x0, y0, x1, y1) / angle: 검 각도 (0 = 수직 아래, 90 = 수평 앞, 음수 = 등 뒤)
# still_head: 머리를 원본 idle로 되돌린다 (달리기는 고개 각도가 달라 생성된 머리를 쓴다)
MOVES = {
    "walk": {"raw": (216, 192, 5), "count": 15, "pad": (24, 14), "cell": 168, "hand": (84, 74, 126, 102), "angle": idle.ANGLE, "still_head": True},
    "run": {"raw": (232, 196, 3), "count": 9, "pad": (32, 16), "cell": 240, "hand": (100, 36, 130, 66), "angle": -68, "still_head": False},
}
HEAD = (64, 0, 106, 28)   # 168 칸에서 깃 위의 머리 (원본 idle)
FIST_TO_GRIP = (-1, 2)    # 주먹 중심 → 검을 쥔 자리 (B 대기와 같은 관계)


def head_shift(cell, head):
    """생성된 머리가 원본보다 몇 px 위아래에 있는지."""
    a, box = np.asarray(head).astype(int), HEAD
    def miss(dy):
        b = np.asarray(cell.crop((box[0], box[1] + dy, box[2], box[3] + dy))).astype(int)
        return np.abs(a[..., :3] * (a[..., 3:] > 0) - b[..., :3] * (b[..., 3:] > 0)).mean()
    return min(range(-4, 5), key=miss)


def near_arm(px, hand):
    """검을 쥔 팔의 살색 덩어리와 그 윤곽 (검 앞에 온다)."""
    r, g, b, a = (px[..., i].astype(int) for i in range(4))
    skin = (a > 200) & (r > 190) & (r - b > 25) & (r - b < 75) & (g > b)
    window = np.zeros_like(skin)
    x0, y0, x1, y1 = hand
    window[y0:y1, x0:x1] = skin[y0:y1, x0:x1]
    left, best = set(zip(*np.where(window))), []
    while left:
        group = stack = [left.pop()]
        for y, x in stack:  # 이어진 칸을 뒤에 붙이며 끝까지 따라간다
            for near in ((y + j, x + i) for j in (-1, 0, 1) for i in (-1, 0, 1)):
                if near in left:
                    left.remove(near)
                    group.append(near)
        best = max(best, group, key=len)
    assert len(best) > 80, f"검을 쥔 손을 찾지 못함: {len(best)}px"
    mask = np.zeros_like(skin)
    mask[tuple(zip(*best))] = True
    grown = mask.copy()
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            grown |= np.roll(mask, (j, i), (0, 1))
    ys, xs = np.where(mask)
    fist = ys >= ys.max() - 9
    return mask | (grown & (r > b + 10)), (xs[fist].mean(), ys[fist].mean())


def build(name, move, out, raw=None):
    raw = Image.open(raw or OUT / f"plyin_light_sword/{name}_raw.png").convert("RGBA")
    width, height, columns = move["raw"]
    still = Image.open(idle.IDLE).convert("RGBA").crop((CELL, 2 * CELL, 2 * CELL, 3 * CELL))
    head = still.crop(HEAD)
    known = np.asarray(Image.open(idle.OUT).convert("RGBA")).reshape(-1, 4)
    palette = np.unique(known[known[:, 3] == 255][:, :3], axis=0).astype(int)
    grip = idle.GRIP_AT if move["angle"] > 0 else (CELL - idle.GRIP_AT[0], idle.GRIP_AT[1])  # 168 칸 안에서 검이 잘리지 않는 자리
    blade = idle.sword(grip, move["angle"])
    wide, side = move["cell"], (move["cell"] - CELL) // 2
    sheets = [Image.new("RGBA", (3 * wide, 3 * CELL)) for _ in range((move["count"] + 8) // 9)]
    for n in range(move["count"]):
        x, y = n % columns * width + move["pad"][0] - side, n // columns * height + move["pad"][1]
        cell = raw.crop((x, y, x + wide, y + CELL))
        px = np.asarray(cell).copy()
        arm, fist = near_arm(px, [v + side * (i % 2 == 0) for i, v in enumerate(move["hand"])])
        solid = px[..., 3] > 127
        colours = px[solid][:, :3].astype(int)
        px[solid, :3] = palette[[np.abs(palette - c).sum(1).argmin() for c in colours]]
        px[..., 3] = solid * 255
        body = Image.fromarray(px)
        if move["still_head"]:
            dy = head_shift(cell, head)
            body.paste((0, 0, 0, 0), (HEAD[0], 0, HEAD[2], HEAD[3] + dy))
            body.alpha_composite(head.crop((0, max(0, -dy), *head.size)), (HEAD[0], max(0, dy)))
        # 정수 픽셀로만 옮겨 검 그림이 모든 장에서 똑같다
        shift = [round(fist[i] + FIST_TO_GRIP[i] - grip[i]) for i in (0, 1)]
        held, box = Image.new("RGBA", body.size), blade.getbbox()
        held.paste(blade.crop(box), (box[0] + shift[0], box[1] + shift[1]))
        edge = held.getbbox()
        assert edge[2] - edge[0] == box[2] - box[0] and 0 < edge[0] and edge[3] <= 166, f"{name} {n + 1}번 장에서 검이 칸이나 바닥을 벗어남"
        over = body.copy()
        over.putalpha(Image.fromarray((arm & solid).astype("uint8") * 255))
        body.alpha_composite(held)
        body.alpha_composite(over)
        sheets[n // 9].paste(body, (n % 9 % 3 * wide, n % 9 // 3 * CELL))
        print(name, n + 1, "검", shift, body.getbbox())
    for i, sheet in enumerate(sheets):
        sheet.save(Path(out) / f"STAR_PLAYER_{name}_b{i + 1}.png")


def main(out=OUT):
    for name, move in MOVES.items():
        build(name, move, out)
    print("[OK]", out)


if __name__ == "__main__":
    main(*map(Path, sys.argv[1:]))
