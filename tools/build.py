"""Prépare les photos et la liste du site : uv run --with pillow python tools/build.py <photos> <tri>
<photos> : dossier photos/ de senary_propshots sur le serveur. <tri> : dossier écrit par senary_propshots/tools/flou.py.
Relancé, il ne refait que les photos nouvelles ou reprises. Écrit web/img/*.webp et web/props.json."""
import json, pathlib, re, sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

src, tri = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
web = pathlib.Path(__file__).resolve().parent.parent / 'web'
(web / 'img').mkdir(exist_ok=True)

# Le premier groupe dont un mot est dans le nom l'emporte : l'ordre compte.
CATEGORIES = [
    ('vegetation', 'Végétation', 'veg'),
    ('dechets', 'Poubelles et déchets', 'rub rubbish bin dumpster binbag trash litter garbage homeless compost'),
    ('epaves', 'Véhicules et pièces', 'wreck scrap car auto tyre tire truck trailer boat boatlift outboard helicopter plane motorbike bike bikerack railcar forklift caddy licenceplate donk carwash engine wheel stalledboat ship coupe trains train uld aircraft rim rims freshner garage lowrider airplane'),
    ('cartes', 'Cartes, papiers et livres', 'card book books magazine read notepad note notes notebook folder leaflet flyer map photo polaroid poster envelope paper papers passport id licence library newspaper clipboard document documents letter menu comic ticket mysteryphotos cash money pamphlet leaflets placards pictureframe photoframe flyers'),
    ('panneaux', 'Panneaux et signalisation', 'sign roadcone trafficlight trafficbarricade trafficdrum flag flagpole billboard banner neon signage tl clearancebar signboard woodsign pedcrossing streetsign'),
    ('barrieres', 'Clôtures et barrières', 'fence fencetech gate barrier bollard rail railing stanchion impactbarrier sandbag cage breezeblock wall handrail barricade'),
    ('portes', 'Portes et fenêtres', 'door window shutter blinds hatch skylight curtain garagedoor elevator windowframe'),
    ('eclairage', 'Éclairage', 'light walllight ceilinglight streetlight pathlight floorlight worklight fairylight festoonlight lamp lighttower torch candle lantern spotlight lights uplight tablelamp desklamp exitlight mirrorball'),
    ('meubles', 'Meubles', 'chair table sofa desk bench cabinet shelf stool lounger bed mattress cushion pillow wardrobe locker drawer drawers rack armchair sideboard couch ottoman counter dresser parasol gazebo bedsheet shelving mirror rug booth stand candelabra bedpillow bleachers'),
    ('boissons', 'Nourriture et boissons', 'beer soda cup drink drinks wine glass champagne whiskey vodka rum gin tequila juice milk energy spirit coffee food snack snacks produce canned bread sauce cereal grocery fruit lime orange burger pizza cake icecream sugar seasoning protein petfood dogcookie lobster meat fish cheese egg bottle can jar jug water tea spreads mug candy donut spirits keg banana pineapple mango olive sushi hotdog burger gumball flask pitcher icebox kitchroll chopping liquor cooler coolbox plate cutlery napkin tray bowl butter peanutbutter'),
    ('technique', 'Électricité et électronique', 'electricbox utilitypole utilitypipe antenna aerial satellite cctv camera tv speaker phone smartphone cell laptop pc monitor desktop printer server intercom stereo turntable microphone atm phonebox till vending aircon fan vent alarm safetyswitch electrical generator solar radio con console borescope earbud battery meter fridge freezer washing appliance kettle standpipe extinguisher firehydrant gaspump printer dispenser walkie jukebox chip toll boiler panel security roof amp dj harddrive headphones projector scanner doorssensor motionsensor gasmeter duct usb cutter sewing'),
    ('outils', 'Outils et chantier', 'tool toolbox construction cement pipes pipe scaffold stepladder ladder plywood lumber wood paint bucket crane rebar drywall steel plank bricks brick conv compressor chainsaw spraypaint cablespool rope paintcan hammer drill log woodpile farm haybale lawnmower feedbag garden welder wateringcan mop mopbucket hoses excav axe axle stand turf membrane machine pump loader pigsty chain hook lock equipment concrete cleaning strut'),
    ('stockage', 'Caisses et stockage', 'crate box pallet barrel container tank storage luggage hardcase flightcase guncase case ammo sack bag basket trolley cart postlift mailbox suitcase cargo covered gas oil'),
    ('vetements', 'Vêtements et bijoux', 'shoe shoes dress clothes helmet mask balaclava towel watch watchface necklace ring bracelet hat cap glasses sunglasses jewel gold makeup mannequin shirt jacket handcuffs clothing earring wallet armour suit coupons bez keys lockerkey flipflop'),
    ('plage', 'Plage et mer', 'beach buoy dock marina lifering surfboard paddlingpool pool inflatable anchor fishing fishingnet fender gondola suncream tanningoil snorkel paddle coral ocean pier gangway pontoon bridge'),
    ('sport', 'Sport et loisirs', 'weight dumbbell barbell gym golf football basketball tennis boxing punching racing training baseball guitar instrument drum chess game toy balloon camping bbq firepit playing skateboard ball yoga arcade dog animal halloween domino pulldown paraglider yogamat whistle pumpkin beachball boardgame pullup bowling'),
    ('deco', 'Maison et décoration', 'orn vase statue art artwork painting paintings clock decor pot house kitchen pan utensils tissue toiletroll soap shampoo cleaner bathroom bath toilet sink gnome trophy headstone cemetery laundry cigarettes lighter vape condom sculpture frame bong ashtray candle clutter collect cigarette tobacco blunt joint urn chimes knife hanging wallfiller hairtongs perch plate'),
    ('mission', 'Mission, drogue et militaire', 'mission mis bk04 heist survival evidence excon ufo dn28 tw10 military cannon coke shrooms'),
    ('autres', 'Autres', ''),
]
RULES = [(i, set(words.split())) for i, (_, _, words) in enumerate(CATEGORIES)]
OTHER = len(CATEGORIES) - 1

def category(name):
    words = name.split('_')
    words = words if words[0] == 'veg' else words[1:]
    for n in (3, 99):            # d'abord le début du nom, qui dit ce que c'est ; puis tout le nom
        lead = [w for w in words if w not in ('am', 'ld', 'cs', 'ped', 'excon', 'int')][:1 if n == 3 else n]
        for i, rule in RULES:
            if rule & set(lead): return i
    return next((i for i, rule in RULES if rule & set(words)), OTHER)

results = {}
for f in sorted(src.glob('etat-*.json')):
    data = json.loads(f.read_text(encoding='utf-8'))
    if isinstance(data, dict): results.update(data)
empty = set(json.loads((tri / 'tri.json').read_text(encoding='utf-8'))['vide'])
KEEP = {'prop_am_napkin_paper_01a'}   # blanche sur un nuage blanc : on garde la photo déjà sur le site
empty -= KEEP
empty |= {'veg_grass_graze_01', 'veg_grass_graze_dry_01'}   # vus à l'œil : que du ciel
names = sorted(n for n, r in results.items() if r.get('state') == 'ok' and n not in empty and (src / f'{n}.webp').exists())

def size(r):   # real : taille vue / taille annoncée par le jeu, mesurée par /photoprops cadrage
    return [0, 0, 0] if r.get('real', 1) < .5 else r.get('size') or [0, 0, 0]

def photo(n):
    a, b = src / f'{n}.webp', web / 'img' / f'{n}.webp'
    if b.exists() and (n in KEEP or b.stat().st_mtime >= a.stat().st_mtime): return None
    try:
        with Image.open(a) as im: im.convert('RGB').save(b, 'WEBP', quality=82, method=6)
    except OSError as e:
        return f'{n} : {e}'
with ThreadPoolExecutor(8) as pool: errors = [e for e in pool.map(photo, names) if e]

names = [n for n in names if (web / 'img' / f'{n}.webp').exists()]
for f in (web / 'img').glob('*.webp'):
    if f.stem not in set(names): f.unlink()   # photo devenue vide : seulement nos copies allégées
rows, count = [], Counter()
for n in names:
    c = category(n); count[c] += 1
    rows.append([n, c, size(results[n]), int((web / 'img' / f'{n}.webp').stat().st_mtime) % 10**7])
(web / 'props.json').write_text(json.dumps({'categories': [[k, l] for k, l, _ in CATEGORIES], 'props': rows}, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
total = sum(f.stat().st_size for f in (web / 'img').glob('*.webp'))
print(f'{len(rows)} props, {total / 1e6:.0f} Mo de photos, liste de {(web / "props.json").stat().st_size / 1e3:.0f} Ko')
for i, k in count.most_common(): print(f'{k:5} {CATEGORIES[i][1]}')
for e in errors: print('illisible :', e)
