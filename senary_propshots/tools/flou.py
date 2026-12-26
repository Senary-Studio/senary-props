"""Trie les photos : nettes, moyennes, floues, vides. Les originaux ne bougent pas.
uv run --with pillow --with numpy --with scipy python tools/flou.py <dossier photos> <dossier du tri>
Coupe d'abord « Depth of field » dans VODKA (F10, Picture), sinon les petits objets sont flous.
Écrit <tri>/net, moyen, flou et vide (liens vers les originaux, sans place en plus), tri.json et index.html à ouvrir.
Écrit aussi refaire.txt dans la ressource, pour /photoprops floues.
Relancé, il ne remesure que les photos nouvelles ou reprises."""
import os
for v in ('OPENBLAS_NUM_THREADS', 'OMP_NUM_THREADS'): os.environ[v] = '1'
import json, pathlib, shutil, sys, time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy import ndimage as nd

EMPTY = 0.06     # contraste du bord le plus marqué : en dessous, il n'y a sans doute que du ciel…
SKY = 0.0063     # … sauf si un bord a une couleur qui n'est ni celle du ciel ni celle des nuages
BLUR, SOFT = 2.8, 3.3   # netteté : flou en dessous du premier, moyen entre les deux
# À refaire : les photos de près d'avant la coupure de « Depth of field ». Les autres, même mal notées, sont juste lisses.
FOCUS, CLOSE = 1798297500, 1.3
KINDS = ('net', 'moyen', 'flou', 'vide')

def measure(path):
    """Netteté des bords les plus marqués : pente fine / pente large. Un bord net garde une pente fine forte, un bord flou non."""
    with Image.open(path) as im: im = im.convert('RGB')
    g = np.asarray(im.convert('L'), np.float32) / 255
    slope = lambda a: np.hypot(nd.sobel(a, 0), nd.sobel(a, 1))[8:-8, 8:-8] / 8
    smooth = lambda s: nd.gaussian_filter(g, s, truncate=3)
    fine, mid, wide = slope(g), slope(smooth(1.2)), slope(smooth(3))
    top = float(mid.max())
    edge = (mid >= nd.maximum_filter(mid, 5)) & (mid >= max(top * .3, .012))
    odd = 1.0
    if top < EMPTY:   # du bleu au blanc, le vert reste entre le rouge et le bleu : l'écart trahit un objet
        c = np.asarray(im, np.float32) / 255
        odd = float(slope(nd.gaussian_filter(c[..., 1] - (c[..., 0] + c[..., 2]) / 2, 1.2)).max())
    if not edge.any(): return [0, 0, round(top, 4), round(odd, 4)]
    r = nd.maximum_filter(fine, 3)[edge] / (wide[edge] + 1e-4)
    return [round(float(np.median(r)), 3), round(float(np.percentile(r, 75)), 3), round(top, 4), round(odd, 4)]

def kind(m): return 'vide' if m[2] < EMPTY and m[3] < SKY else 'flou' if m[0] < BLUR else 'moyen' if m[0] < SOFT else 'net'

def main(src, out):
    out.mkdir(parents=True, exist_ok=True)
    cache = out / 'mesures.json'
    old = json.loads(cache.read_text()) if cache.exists() else {}
    files = {f.stem: f for f in sorted(src.glob('*.webp'))}
    if not files: sys.exit(f'Aucune photo dans {src}')
    stamp = {n: f.stat().st_mtime_ns for n, f in files.items()}
    todo = [n for n in files if old.get(n, [0])[0] != stamp[n]]
    if todo:
        with ProcessPoolExecutor(max(1, (os.cpu_count() or 4) - 4)) as ex:
            for n, m in zip(todo, ex.map(measure, [files[n] for n in todo], chunksize=40)): old[n] = [stamp[n], m]
    old = {n: old[n] for n in files}
    cache.write_text(json.dumps(old))
    size = {}
    for f in sorted(src.glob('etat-*.json')):
        data = json.loads(f.read_text(encoding='utf-8'))
        if isinstance(data, dict): size.update((n, r) for n, r in data.items() if r.get('size'))
    for k in KINDS:
        shutil.rmtree(out / k, ignore_errors=True); (out / k).mkdir()
    rows = []
    for n, (_, m) in old.items():
        k, r = kind(m), size.get(n, {})
        to = out / k / files[n].name
        try: os.link(files[n], to)
        except OSError: shutil.copy2(files[n], to)
        rows.append([n, k, m[0], r.get('size'), r.get('distance')])
    redo = sorted(n for n, k, m, _, d in rows if k != 'vide' and d and d <= CLOSE and size[n].get('at', 0) < FOCUS)
    rows.sort(key=lambda r: r[2])
    (out / 'tri.json').write_text(json.dumps({k: sorted(r[0] for r in rows if r[1] == k) for k in KINDS}, indent=1))
    if (src.parent / 'fxmanifest.lua').exists():
        (src.parent / 'refaire.txt').write_text('\n'.join([f'# {int(time.time())}'] + redo) + '\n', encoding='utf-8', newline='\n')
    page = (pathlib.Path(__file__).parent / 'flou.html').read_text(encoding='utf-8')
    (out / 'index.html').write_text(page.replace('/*ROWS*/[]', json.dumps(rows)), encoding='utf-8')
    print(f'{len(todo)} mesurées. ' + ', '.join(f'{k} : {sum(r[1] == k for r in rows)}' for k in KINDS) + f'. À refaire : {len(redo)}')

if __name__ == '__main__':
    src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    if src.resolve() == out.resolve() or src.resolve() in out.resolve().parents: sys.exit('Le dossier du tri doit être en dehors des photos.')
    main(src, out)
