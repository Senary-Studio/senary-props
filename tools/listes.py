"""Écrit les listes de noms dans data/ : python tools/listes.py <photos>
<photos> : dossier photos/ de senary_propshots (etat-*.json). À lancer après tools/build.py."""
import csv, json, pathlib, sys
root = pathlib.Path(__file__).resolve().parent.parent
state = {}
for f in sorted(pathlib.Path(sys.argv[1]).glob('etat-*.json')):
    d = json.loads(f.read_text(encoding='utf-8'))
    if isinstance(d, dict): state.update(d)
site = json.loads((root / 'web' / 'props.json').read_text(encoding='utf-8'))
label = [l for _, l in site['categories']]
shown = {p[0]: p for p in site['props']}
refused = sorted(n for n, r in state.items() if r['state'] == 'absent' and n not in shown)
unseen = sorted(n for n in state if n not in shown and n not in set(refused))
gone = set(refused)
data = root / 'data'; data.mkdir(exist_ok=True)
for name, rows in (('props-avec-photo', sorted(shown)), ('props-refuses', refused), ('props-invisibles', unseen)):
    (data / f'{name}.txt').write_text('\n'.join(rows) + '\n', encoding='utf-8', newline='\n')
with open(data / 'props.csv', 'w', encoding='utf-8', newline='') as f:
    w = csv.writer(f, lineterminator='\n'); w.writerow(['nom', 'etat', 'categorie', 'largeur_m', 'profondeur_m', 'hauteur_m', 'image'])
    for n in sorted(state):
        p = shown.get(n)
        w.writerow([n, 'photo', label[p[1]], *(p[2] if any(p[2]) else ['', '', '']), f'web/img/{n}.webp'] if p else [n, 'refuse' if n in gone else 'invisible', '', '', '', '', ''])
print(len(shown), 'avec photo,', len(refused), 'refusés,', len(unseen), 'invisibles, total', len(state))
