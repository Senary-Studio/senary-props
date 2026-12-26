"""Allège les photos pour le web, sans toucher aux originaux :
uv run --with pillow python tools/compresser.py <dossier photos> <dossier de sortie>
Relancé, il ne refait que les photos nouvelles ou reprises. Écrit aussi props.json, la liste des objets réussis."""
import json, pathlib, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
if src.resolve() == out.resolve(): sys.exit('Les deux dossiers doivent être différents.')
out.mkdir(parents=True, exist_ok=True)
results = {}
for f in sorted(src.glob('etat-*.json')):
    data = json.loads(f.read_text(encoding='utf-8'))
    if isinstance(data, dict): results.update(data)
good = {m: r for m, r in results.items() if r.get('state') == 'ok'}
files = [f for f in sorted(src.glob('*.webp')) if not results or f.stem in good]

def one(f):
    to = out / f.name
    if to.exists() and to.stat().st_mtime >= f.stat().st_mtime: return None
    try:
        with Image.open(f) as im: im.convert('RGB').save(to, 'WEBP', quality=80, method=6)
    except OSError as e:
        to.unlink(missing_ok=True)
        return f'{f.name} : {e}'

with ThreadPoolExecutor() as pool: errors = [e for e in pool.map(one, files) if e]
(out / 'props.json').write_text(json.dumps({m: r.get('size') for m, r in sorted(good.items())}), encoding='utf-8')
before, after = (sum(p.stat().st_size for p in d) for d in (files, [out / f.name for f in files if (out / f.name).exists()]))
print(f'{len(files)} photos : {before / 1e6:.1f} Mo -> {after / 1e6:.1f} Mo ({after / max(1, len(files)) / 1024:.1f} Ko chacune)')
for e in errors: print('illisible :', e)
