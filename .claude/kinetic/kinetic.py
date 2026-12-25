"""KINETIC tools of this project: the mechanical steps between a generated drawing and a filmstrip of the real game.

python .claude/kinetic/kinetic.py <command>       (run from anywhere; needs Pillow + numpy)
  doctor                                   check the programs, the two LABs and the folders this pipeline needs
  fetch  <inbetween.json> <n> tag=job ...  download finished PixelLab jobs into <out>/raw/<tag>/0..n.png (n = frame_count)
  strip  <inbetween.json> tag ...          look at raw frames: one row per tag -> <out>/strip.png, plus numbers per frame
  build  <inbetween.json|-> <export.json>  clean heads -> export a release -> import it into the game ("-" = no in-betweens)
  pack   <id>/<rev> "<title>" <segment:start-end,...> <layer=sheet.json> ... [add=layer,...] [packs=folder]
                                           vfx_workbench exports (white/grey, one per colour; file or URL) -> VFX LAB pack
  split  <export.json> <folder>            one grey vfx_workbench sheet -> rim.json/body.json/core.json for pack
                                           (core = pure white, body = the greys, rim = 1 px ring round both: a dark outline layer)
  film   <Attack> [boss] [air=N] [gap=N] [crop=x,y,w,h]
                                           play the attack in the real arena, A + every V candidate -> film_*.png
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

GAME = Path(__file__).resolve().parents[2]
ANIM = GAME.parent / "STAR_VS_Anim_Lab" / "STAR_Animation_Lab"
VFX = GAME.parent / "STAR_VS_VFX_Lab"
GODOT = Path(os.environ.get("GODOT_EXE", Path(os.environ.get("LOCALAPPDATA", "")) / "Godot" / "Godot.exe"))
ENV = {**os.environ, "PYTHONUTF8": "1", "PYTHONDONTWRITEBYTECODE": "1"}


def run(*command, timeout=300):
    r = subprocess.run([str(c) for c in command], capture_output=True, text=True, encoding="utf-8", errors="replace",
                       env=ENV, timeout=timeout)
    return r.returncode, r.stdout + r.stderr


def load(path):
    config = json.loads(Path(path).read_text(encoding="utf-8"))
    return config, ANIM / config["out"]


def doctor():
    program = Path(os.environ.get("ProgramFiles", "C:/Program Files"))
    need = {"Godot": GODOT, "ANIM LAB": ANIM / "scripts" / "export_release.py", "key pose tool": ANIM / "scripts" / "keypose.py",
            "VFX LAB": VFX / "studio" / "project.godot", "lab import": GAME / "toolkit" / "lab_sync" / "lab_sync.gd",
            "Plyin original": ANIM / "references" / "plyin_original.png"}
    optional = {"Aseprite (hand edits)": program / "Aseprite" / "Aseprite.exe",
                "Blender (3D posing only)": program / "Blender Foundation" / "Blender 5.2" / "blender.exe"}
    ok = True
    for name, path in {**need, **optional}.items():
        found = path.exists()
        ok &= found or name in optional
        print("OK  " if found else ("--  " if name in optional else "MISS"), name, path)
    for module in ("PIL", "numpy"):
        code, _ = run(sys.executable, "-c", f"import {module}")
        ok &= code == 0
        print("OK  " if code == 0 else "MISS", "python", module)
    return 0 if ok else 1


def fetch(config, count, *jobs):
    _, out = load(config)
    end = time.time() + 570

    def frame(job, i):
        request = urllib.request.Request(f"https://api.pixellab.ai/mcp/images/{job}/download?index={i}",
                                         headers={"User-Agent": "curl/8"})
        while True:
            try:
                return urllib.request.urlopen(request, timeout=60).read()
            except urllib.error.HTTPError as e:
                if e.code not in (423, 429) or time.time() > end:
                    raise RuntimeError(f"{job} frame {i}: HTTP {e.code} {e.read()[:200]}") from None
                time.sleep(min(float(e.headers.get("Retry-After") or 5), 15))

    def one(spec):
        tag, job = spec.split("=")
        folder = out / "raw" / tag
        if folder.exists():
            return f"FAIL {tag}: already exists, use a new tag (raw generations are never overwritten)"
        try:
            frames = [frame(job, i) for i in range(int(count) + 1)]
        except Exception as e:
            return f"FAIL {tag}: {e}"
        folder.mkdir(parents=True)
        for i, data in enumerate(frames):
            (folder / f"{i}.png").write_bytes(data)
        return f"OK {tag}"

    with ThreadPoolExecutor(8) as pool:
        lines = list(pool.map(one, jobs))
    print("\n".join(lines))
    return 1 if any(line.startswith("FAIL") for line in lines) else 0


def strip(config, *tags):
    import numpy as np
    from PIL import Image, ImageDraw
    c, out = load(config)
    read = lambda p: np.array(Image.open(p).convert("RGBA")).astype(int)
    keys = {name: read(ANIM / file) for name, file in c["keys"].items()}
    palette = {tuple(p) for k in keys.values() for p in k[k[:, :, 3] > 0]}
    ends = {t["raw"]: t for t in c["transitions"]}
    gold = lambda a: int(((a[..., 3] > 0) & (a[..., 0] > 170) & (a[..., 0] - a[..., 2] > 60)).sum())
    differ = lambda a, b: int(((a != b).any(-1) & ((a[..., 3] > 0) | (b[..., 3] > 0))).sum())
    unknown = [tag for tag in tags if tag not in ends]
    if unknown:
        print(f"FAIL: add {unknown} to \"transitions\" in {config} first")
        return 1
    rows = []
    for tag in tags:
        folder, target = out / "raw" / tag, keys[ends[tag]["to"]]
        frames = [read(folder / f"{i}.png") for i in range(len(list(folder.glob("*.png"))))]
        print(f"{tag}: gold in keys {gold(keys[ends[tag]['from']])} -> {gold(target)}")
        for i, f in enumerate(frames):
            visible = f[f[..., 3] > 0]
            ys, xs = np.nonzero(f[..., 3] > 0)
            edge = xs.min() == 0 or ys.min() == 0 or xs.max() == f.shape[1] - 1 or ys.max() == f.shape[0] - 1
            off = sum(tuple(p) not in palette for p in visible)
            print(f"  {i:2} area {len(visible)} gold {gold(f)} off-palette {off} changed {differ(f, frames[max(i - 1, 0)])}"
                  f" to-end {differ(f, target)}{'  CUT AT EDGE' if edge else ''}")
        h, w = frames[0].shape[:2]
        row = Image.new("RGB", (w * len(frames), h), (90, 96, 110))
        for i, f in enumerate(frames):
            image = Image.fromarray(f.astype("uint8"))
            row.paste(image, (i * w, 0), image)
            ImageDraw.Draw(row).text((i * w + 4, 4), f"{tag} {i}", fill="white")
        rows += [row.crop((i, 0, min(i + 9 * w, row.width), h)) for i in range(0, row.width, 9 * w)]
    sheet = Image.new("RGB", (max(r.width for r in rows), sum(r.height for r in rows)))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height
    sheet.save(out / "strip.png")
    print("LOOK AT", out / "strip.png")
    return 0


def build(config, export):
    steps = [] if config == "-" else [(sys.executable, ANIM / "scripts" / "inbetween.py", Path(config).resolve())]
    steps.append((sys.executable, ANIM / "scripts" / "export_release.py", Path(export).resolve()))
    release = json.loads(Path(export).read_text(encoding="utf-8"))["id"]
    steps.append((GODOT, "--headless", "--path", GAME, "-s", "res://toolkit/lab_sync/lab_sync.gd", "--", release))
    for step in steps:
        code, text = run(*step)
        print("\n".join(line for line in text.splitlines() if not line.startswith(("{'frame'", "Godot Engine"))).strip())
        if code:
            print("FAIL", *step)
            return 1
    return 0


def pack(name, title, segments, *options):
    from PIL import Image
    option = dict(o.split("=", 1) for o in options)
    packs = Path(option.pop("packs", VFX / "packs")).resolve()
    additive = option.pop("add", "").split(",")
    home = packs / name
    if home.exists():
        print("FAIL", home, "already exists: use the next revision")
        return 1
    cuts = [(s.split(":")[0], *map(int, s.split(":")[1].split("-"))) for s in segments.split(",")]
    count, shape, images = cuts[-1][2], None, {}
    with tempfile.TemporaryDirectory() as temp:
        for layer, source in option.items():
            local = Path(temp) / layer
            for end in (".json", ".png"):
                where = source.removesuffix(".json") + end
                if where.startswith("https://"):
                    request = urllib.request.Request(where, headers={"User-Agent": "curl/8"})
                    local.with_suffix(end).write_bytes(urllib.request.urlopen(request, timeout=60).read())
                else:
                    shutil.copyfile(where, local.with_suffix(end))
            frames = json.loads(local.with_suffix(".json").read_text(encoding="utf-8"))["frames"]
            image = Image.open(local.with_suffix(".png")).convert("RGBA")
            w, h = frames[0]["sourceSize"]["w"], frames[0]["sourceSize"]["h"]
            cols, rows = image.width // w, image.height // h
            now = {"fps": min((60, 30, 20, 15, 12, 10), key=lambda f: abs(1000 / f - frames[0]["duration"])), "grid": [cols, rows], "cell": [w, h],
                   "pivot": [round(frames[0]["pivot"]["x"] * w), round(frames[0]["pivot"]["y"] * h)]}
            plain = all((f["frame"]["x"], f["frame"]["y"]) == (i % cols * w, i // cols * h) for i, f in enumerate(frames))
            coloured = any(a and max(r, g, b) - min(r, g, b) > 8 for _, (r, g, b, a) in image.getcolors(1 << 24))
            if (shape or now) != now or not plain or len(frames) < count or coloured or max(image.size) > 8192:
                print(f"FAIL {layer}: {now} vs {shape}, frames {len(frames)}, plain grid {plain}, coloured {coloured}, {image.size}")
                return 1
            shape, images[layer] = now, image
    home.mkdir(parents=True)
    for layer, image in images.items():
        image.save(home / f"{layer}.png")
    effect = {"schema": 1, "id": name.split("/")[0], "revision": name.split("/")[1], "title": title, "adapter": "atlas2d.v1",
              **shape, "frames": count, "alpha": "straight", "blend": "normal", "sampling": "nearest",
              "segments": [{"id": i, "label": i, "start": a, "end": b} for i, a, b in cuts],
              "layers": [{"id": i, "pages": [f"{i}.png"], **({"blend": "add"} if i in additive else {})} for i in images],
              "targets": [{"id": i, "label": i, "layer": i, "mode": "layer.v1", "source": "#FFFFFF"} for i in images], "files": {}}
    (home / "effect.json").write_text(json.dumps(effect, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    code, text = run(GODOT, "--headless", "--path", VFX / "studio", "--script", "res://tools/check_pack.gd", "--", name,
                     f"--packs={packs.as_posix()}")
    print("\n".join(line for line in text.splitlines() if line.startswith(("[", "    "))))
    print(f"texture memory {sum(i.width * i.height * 4 for i in images.values()) / 1e6:.1f} MB", home)
    return code


def split(source, folder):
    import numpy as np
    from PIL import Image
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    px = np.asarray(Image.open(Path(source).with_suffix(".png")).convert("RGBA")).astype(int)
    solid, tone = px[..., 3] > 0, px[..., :3].max(-1)
    core, body = solid & (tone >= 250), solid & (tone < 250)
    ring = np.zeros_like(solid)
    for frame in json.loads(Path(source).read_text(encoding="utf-8"))["frames"]:
        f = frame["frame"]
        cell = solid[f["y"]:f["y"] + f["h"], f["x"]:f["x"] + f["w"]]
        grown = cell.copy()
        grown[1:] |= cell[:-1]; grown[:-1] |= cell[1:]; grown[:, 1:] |= cell[:, :-1]; grown[:, :-1] |= cell[:, 1:]
        ring[f["y"]:f["y"] + f["h"], f["x"]:f["x"] + f["w"]] = grown & ~cell
    grey = np.clip(tone * 255 // max(int(tone[body].max(initial=1)), 1), 0, 255)  # the lightest grey becomes white: the picked colour
    for name, mask, value in (("rim", ring, 255), ("body", body, grey), ("core", core, 255)):
        out = np.zeros_like(px)
        out[..., :3] = np.where(mask, value, 0)[..., None]
        out[..., 3] = np.where(mask, 255, 0)
        Image.fromarray(out.astype("uint8")).save(folder / f"{name}.png")
        shutil.copyfile(source, folder / f"{name}.json")
        print(name, int(mask.sum()), "px")
    return 0


def film(attack, *options):
    from PIL import Image, ImageDraw
    crop = next((tuple(map(int, o[5:].split(","))) for o in options if o.startswith("crop=")), None)
    out = Path(tempfile.gettempdir()) / "kinetic_film" / attack
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)
    code, text = run(GODOT, "--path", GAME, "-s", "res://toolkit/capture_attack.gd", "--", out, attack,
                     *(o for o in options if not o.startswith("crop=")), timeout=580)
    problems = [line for line in text.splitlines() if "ERROR" in line or "[Capture]" in line or "[Sheet" in line]
    print("\n".join(problems))
    if code or not (out / "log.json").exists():
        print("FAIL capture", code)
        return 1
    log = json.loads((out / "log.json").read_text(encoding="utf-8"))
    rows = [[e for e in log if e["v"] == v] for v in range(max(e["v"] for e in log) + 1)]
    # every phase edge, then evenly between them
    first = rows[0]
    edges = {i for i, e in enumerate(first) if i == 0 or (e["attack"], e["phase"]) != (first[i - 1]["attack"], first[i - 1]["phase"])}
    picked = sorted(edges | {i + k for i in edges for k in (1, 3)} | set(range(0, len(first), max(len(first) // 18, 1))))
    picked = [i for i in picked if i < len(first)]
    x, y, w, h = crop or (180, 360, 420, 340)
    for page, start in enumerate(range(0, len(picked), 6)):
        columns = picked[start:start + 6]
        sheet = Image.new("RGB", (len(columns) * w, len(rows) * h))
        for r, entries in enumerate(rows):
            for c, i in enumerate(columns):
                e = entries[min(i, len(entries) - 1)]
                image = Image.open(out / e["file"]).convert("RGB").crop((x, y, x + w, y + h))
                ImageDraw.Draw(image).text((4, 4), f"{'ABCDEFGH'[r]} {e['attack']} {e['phase']} {e['frame']}", fill="white")
                sheet.paste(image, (c * w, r * h))
        sheet.save(out / f"film_{page + 1}.png")
        print("LOOK AT", out / f"film_{page + 1}.png")
    return 0


if __name__ == "__main__":
    commands = {"doctor": doctor, "fetch": fetch, "strip": strip, "build": build, "pack": pack, "split": split, "film": film}
    if len(sys.argv) < 2 or sys.argv[1] not in commands:
        sys.exit(__doc__)
    sys.exit(commands[sys.argv[1]](*sys.argv[2:]))
