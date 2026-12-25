"""플라인 LX: 검 없는 키포즈·중간 장(224×204, 왼쪽 보기)에 빛의 검 원본을 쥐여 준다. 생성권 0.

실행 (저장소 루트): python toolkit/sheet_metrics/plyin_lx_sword.py <키포즈 설정.json> [<중간 장 설정.json>]
키포즈 설정의 포즈마다 "sword": [[손잡이 끝 x, y], [검끝 x, y]] (keypose.py 막대 미리보기와 같은 값).
결과: <out>/sword/<포즈>.png, 장마다 검 교차점은 <out>/sword/muzzle.json. 중간 장 설정을 주면 transitions의 frames/<tag>_<n>.png마다 앞뒤 키의 검을
장 번호에 따라 섞어 (transition의 "sword_end": [n, ...] 장은 끝 키의 검) <중간 장 out>/sword/<tag>_<n>.png로 쓴다.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import plyin_idle_b as idle

W, H = 224, 204
STAR_FROM_POMMEL = 29.0   # 원본 128px에서 손잡이 끝 → 별 중심 (34px × 0.85)
HAND_R = 7                # 손 관절 둘레 이 반경 안의 살색은 검 앞에 다시 그린다


def grip_angle(line):
    (px, py), (tx, ty) = line
    length = math.hypot(tx - px, ty - py)
    ux, uy = (tx - px) / length, (ty - py) / length
    grip = idle.GRIP * idle.SCALE
    return (px + (STAR_FROM_POMMEL - grip) * ux, py + (STAR_FROM_POMMEL - grip) * uy), math.degrees(math.atan2(-ux, uy))


def blade(line):
    idle.CELL = W  # sword()는 정사각 칸에 그린다: 224로 그리고 아래를 자른다
    (gx, gy), angle = grip_angle(line)
    return idle.sword((gx, gy), angle).crop((0, 0, W, H))


def skin(px):
    r, g, b, a = (px[..., i].astype(int) for i in range(4))
    return (a > 200) & (r > 190) & (r - b > 25) & (r - b < 75) & (g > b)


def hold(body, line, hands):
    """검을 그리고, 손 둘레의 살색만 검 위에 다시 올린다."""
    px = np.asarray(body.convert("RGBA"))
    near = np.zeros(px.shape[:2], bool)
    ys, xs = np.mgrid[:H, :W]
    for hx, hy in hands:
        near |= (xs - hx) ** 2 + (ys - hy) ** 2 <= HAND_R ** 2
    over = Image.fromarray(np.where((skin(px) & near)[..., None], px, 0).astype("uint8"))
    out = body.convert("RGBA")
    out.alpha_composite(blade(line))
    out.alpha_composite(over)
    edge = blade(line).getbbox()
    if not (edge and edge[0] > 0 and edge[2] < W and edge[1] > 0):
        print("  [CUT] 검이 칸을 벗어남", edge)  # 키포즈에서 나오면 자세를 고친다. 빠른 중간 장은 쓰지 않으면 된다
    return out


def cross(line):
    """검 교차점(✦) = 이펙트가 나오는 자리."""
    (px, py), (tx, ty) = line
    length = math.hypot(tx - px, ty - py)
    return px + STAR_FROM_POMMEL * (tx - px) / length, py + STAR_FROM_POMMEL * (ty - py) / length


def mix(a, b, t):
    return [[a[i][k] + (b[i][k] - a[i][k]) * t for k in (0, 1)] for i in (0, 1)]


def main(keys_path, between_path=None):
    keys = json.loads(Path(keys_path).read_text(encoding="utf-8"))
    root = Path(keys_path).resolve().parents[1]
    out = root / keys["out"] / "sword"
    out.mkdir(parents=True, exist_ok=True)
    poses = keys["poses"]
    muzzle = {}
    for name, pose in poses.items():
        j = {**pose.get("joints", {})}
        hands = [j[k] for k in ("near_hand", "far_hand") if k in j] or [(91, 115)]
        hold(Image.open(root / keys["out"] / "keys" / f"{name}.png"), pose["sword"], hands).save(out / f"{name}.png")
        muzzle[name] = [round(v) for v in cross(pose["sword"])]
        print("검", name, [round(v, 1) for v in grip_angle(pose["sword"])[0]], round(grip_angle(pose["sword"])[1]))
    if between_path:
        between = json.loads(Path(between_path).read_text(encoding="utf-8"))
        frames, dest = root / between["out"] / "frames", root / between["out"] / "sword"
        dest.mkdir(parents=True, exist_ok=True)
        for tr in between["transitions"]:
            files = sorted(frames.glob(f"{tr['raw']}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1]))
            for n, f in enumerate(files, 1):
                t = 1.0 if n in tr.get("sword_end", []) else n / (len(files) + 1)  # sword_end: 몸이 이미 끝 자세면 끝 키의 검
                a, b = poses[tr["from"]], poses[tr["to"]]
                hands = [[a["joints"].get(k, b["joints"][k])[i] * (1 - t) + b["joints"][k][i] * t for i in (0, 1)]
                         for k in ("near_hand", "far_hand") if k in b["joints"]]
                line = mix(a["sword"], b["sword"], t)
                hold(Image.open(f), line, hands).save(dest / f.name)
                muzzle[f.stem] = [round(v) for v in cross(line)]
            print("검", tr["raw"], len(files), "장")
    (out / "muzzle.json").write_text(json.dumps(muzzle, ensure_ascii=False), encoding="utf-8")
    print("[OK]", out, "+ muzzle.json")


if __name__ == "__main__":
    main(*sys.argv[1:])
