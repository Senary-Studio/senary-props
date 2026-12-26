"""Compare les réglages de l'essai : uv run --with pillow --with numpy --with scipy python tools/reglages.py <dossier essai-reglages>
Affiche le classement et écrit index.html dans ce dossier : une ligne par objet, une colonne par réglage, du plus net au moins net."""
import html, json, pathlib, sys
import numpy as np
from flou import BLUR, measure

folder = pathlib.Path(sys.argv[1])
info = json.loads((folder / 'essai.json').read_text(encoding='utf-8')) if (folder / 'essai.json').exists() else {}
score = {}
for f in sorted(folder.glob('*--*.webp')):
    model, setting = f.stem.split('--', 1)
    score.setdefault(setting, {})[model] = measure(f)[0]
if not score: sys.exit('Aucune photo dans ce dossier.')
models = sorted({m for s in score.values() for m in s})
order = sorted(score, key=lambda s: -np.median(list(score[s].values())))
mean = lambda s, k: np.mean([info.get(f'{m}--{s}', {}).get(k, 0) for m in score[s]])
rows = [(s, np.median(list(score[s].values())), min(score[s].values()), sum(v < BLUR for v in score[s].values()), len(score[s]), mean(s, 'ms') / 1000) for s in order]
print(f'{"réglage":16} netteté  pire  floues  durée')
for s, med, low, bad, n, sec in rows: print(f'{s:16} {med:7.2f} {low:5.2f}  {bad:2}/{n:<2}  {sec:4.1f} s')
cell = lambda m, s: f'<td><img src="{m}--{s}.webp" alt="" loading="lazy"><small>{score[s][m]:.2f}</small></td>' if m in score[s] else '<td>-</td>'
(folder / 'index.html').write_text('<!DOCTYPE html><html lang="fr"><meta charset="utf-8"><title>Essai de réglages</title><style>body{background:#0A090D;color:#F5F3F4;font:14px system-ui;padding:20px}'
    'th,td{padding:4px;text-align:center}th{position:sticky;top:0;background:#0A090D}img{display:block;width:230px;border-radius:8px}td:first-child{max-width:160px;overflow-wrap:anywhere}</style><h1>Essai de réglages</h1><table><tr><th></th>'
    + ''.join(f'<th>{html.escape(s)}<br>{med:.2f}, {bad} floues sur {n}</th>' for s, med, _, bad, n, _ in rows) + '</tr>'
    + ''.join(f'<tr><td>{html.escape(m)}</td>' + ''.join(cell(m, s) for s in order) + '</tr>' for m in models) + '</table></html>', encoding='utf-8')
