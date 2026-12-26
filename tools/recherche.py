"""Page locale d'une recherche et liste de ce qui ne s'affiche pas : python tools/recherche.py <photos> <tri> "2026-12-26 17:02" ["2026-12-26 17:13"]
<photos> : dossier photos/ de senary_propshots. <tri> : dossier écrit par flou.py. Les dates : le début de la recherche, et sa fin si d'autres séries ont suivi. Écrit local/index.html, local/img/ et local/props-non-affiches.txt."""
import json, pathlib, shutil, sys, time
src = pathlib.Path(sys.argv[1])
since, until = [time.mktime(time.strptime(d, '%Y-%m-%d %H:%M')) for d in (sys.argv[3:5] + ['2099-01-01 00:00'])[:2]]
out = pathlib.Path(__file__).resolve().parent.parent / 'local'
(out / 'img').mkdir(parents=True, exist_ok=True)
state = {}
for f in sorted(src.glob('etat-*.json')):
    d = json.loads(f.read_text(encoding='utf-8'))
    if isinstance(d, dict): state.update(d)
SKY = {'veg_grass_graze_01', 'veg_grass_graze_dry_01'} | set(json.loads((pathlib.Path(sys.argv[2]) / 'tri.json').read_text(encoding='utf-8'))['vide'])   # que du ciel
found = sorted((n for n, r in state.items() if r['state'] == 'ok' and since <= r.get('at', 0) < until and n not in SKY), key=lambda n: state[n]['at'])
refused = sorted(n for n, r in state.items() if r['state'] == 'absent')
blank = sorted(n for n, r in state.items() if r['state'] in ('vide', 'essai') or n in SKY and r['state'] == 'ok')
for f in (out / 'img').glob('*.webp'): f.unlink()
for n in found: shutil.copy2(src / f'{n}.webp', out / 'img')
(out / 'props-non-affiches.txt').write_text('\n'.join([
    f'# Props qui ne s\'affichent pas : {len(refused) + len(blank)} sur {len(state)} ({time.strftime("%d/%m/%Y %H:%M")})', '',
    f'# Refusés par le jeu, « modèle inconnu de GTA VI » : {len(refused)}', *refused, '',
    f'# Acceptés par le jeu, mais rien de visible sur la photo : {len(blank)}', *blank, '']), encoding='utf-8-sig', newline='\r\n')
data = json.dumps({'found': [[n, state[n].get('size') or [0, 0, 0]] for n in found], 'refused': refused, 'blank': blank}, separators=(',', ':'))
(out / 'index.html').write_text((pathlib.Path(__file__).with_name('recherche.html').read_text(encoding='utf-8')
    .replace('/*DATA*/null', data).replace('{{DATE}}', time.strftime('%d/%m/%Y à %H:%M', time.localtime(since)))), encoding='utf-8')
print(f'{len(found)} trouvés, {len(refused)} refusés, {len(blank)} sans rien de visible, total {len(state)}')
