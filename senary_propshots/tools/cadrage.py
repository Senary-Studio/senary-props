"""Trouve les photos où l'objet est tout petit, décalé ou coupé : le jeu annonce parfois une taille bien plus grande que ce qu'on voit.
uv run --with pillow --with numpy --with scipy python tools/cadrage.py <dossier photos> <dossier du tri>
Écrit cadrage.txt dans la ressource, pour /photoprops cadrage, et <tri>/cadrage.json (mesures gardées)."""
import os
for v in ('OPENBLAS_NUM_THREADS', 'OMP_NUM_THREADS'): os.environ[v] = '1'
import json, pathlib, sys, time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

SMALL = 0.45   # part de l'image : un objet plus petit que ça est à recadrer (l'objectif est 0.86)
ASIDE = 0.12   # ou son milieu est à plus que ça du centre
EDGE = 0.012   # ou il touche le bord : il est coupé

def wrong(b): return max(b[2] - b[0], b[3] - b[1]) < SMALL or max(abs(b[0] + b[2] - 1), abs(b[1] + b[3] - 1)) / 2 > ASIDE or min(b[0], b[1], 1 - b[2], 1 - b[3]) < EDGE

def box(path):
    """Les bords nets sont ceux de l'objet, les nuages sont doux. Renvoie gauche, haut, droite, bas, de 0 à 1."""
    with Image.open(path) as im: im = im.convert('RGB')
    def steep(img):   # la pente la plus forte des trois couleurs
        a = np.asarray(img, np.int16)
        d = np.zeros(a.shape[:2], np.int16)
        d[1:-1, 1:-1] = np.maximum(np.abs(a[1:-1, 2:] - a[1:-1, :-2]), np.abs(a[2:, 1:-1] - a[:-2, 1:-1])).max(2)
        return d.astype(np.float32) / 510
    slope, wide = steep(im), steep(im.filter(ImageFilter.BoxBlur(4)))
    slope[:3] = slope[-3:] = 0; slope[:, :3] = slope[:, -3:] = 0
    top = float(slope.max())
    m = slope > np.maximum(max(.03, top * .2), wide * 2.5)
    lab, n = nd.label(nd.binary_dilation(m, iterations=2))
    if not n: return None
    sizes = np.bincount(lab[m], minlength=n + 1)[1:]
    good = np.concatenate([[False], sizes >= min(sizes.max(), max(6, sizes.max() * .04))])
    keep = good[lab] & m
    ys, xs = np.flatnonzero(keep.any(1)), np.flatnonzero(keep.any(0))
    h, w = m.shape
    return [round(float(v), 3) for v in (xs[0] / w, ys[0] / h, (xs[-1] + 1) / w, (ys[-1] + 1) / h)]

def main(src, out):
    cache = out / 'cadrage.json'
    old = json.loads(cache.read_text()) if cache.exists() else {}
    files = {f.stem: f for f in sorted(src.glob('*.webp'))}
    stamp = {n: f.stat().st_mtime_ns for n, f in files.items()}
    todo = [n for n in files if old.get(n, [0])[0] != stamp[n]]
    if todo:
        print(len(todo), 'à mesurer', flush=True)
        with ProcessPoolExecutor(max(1, (os.cpu_count() or 4) - 4)) as ex:
            for i in range(0, len(todo), 2000):   # gardées au fur et à mesure : interrompu, il reprend
                part = todo[i:i + 2000]
                for n, b in zip(part, ex.map(box, [files[n] for n in part], chunksize=40)): old[n] = [stamp[n], b]
                cache.write_text(json.dumps(old))
    old = {n: old[n] for n in files}
    cache.write_text(json.dumps(old))
    empty = set(json.loads((out / 'tri.json').read_text())['vide'])
    bad = sorted(n for n, (_, b) in old.items() if b and n not in empty and wrong(b))
    if (src.parent / 'fxmanifest.lua').exists():
        (src.parent / 'cadrage.txt').write_text('\n'.join([f'# {int(time.time())}'] + bad) + '\n', encoding='utf-8', newline='\n')
    print(f'{len(todo)} mesurées, {len(bad)} à recadrer sur {len(old) - len(empty)}')

if __name__ == '__main__': main(pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]))
