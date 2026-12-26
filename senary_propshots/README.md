# senary_propshots — studio photo des props pour ZexM (0.2.3)

Outil de développement : photographie les props de `props.txt` (14 945 noms) un par un et range les images dans `photos/`.
0.1.0 essayée en jeu le 2026-12-26 (17 photos sur 20, 3 modèles inconnus du jeu). 0.2.1 : 18 sur 20, puis 1 334 photos d'affilée avant une perte de connexion de ZexM (os error 997). 0.2.3 reprend seule après une telle coupure, **pas encore vu en jeu**.

## Lancer

1. Dans `server.cfg` : `add_ace group.owner senary.propshots allow` puis `ensure senary_propshots`.
2. Dans `logs/client.cfg` du launcher : `set 6m_photos 1`, puis relancer le jeu.
3. En jeu, dehors, à pied :
   - `/photoprops essai` : refait les 20 de `config.lua`, à regarder avant de lancer la suite ;
   - `/photoprops` : toute la liste. La même commande arrête, puis reprend où on en était, même après un plantage ;
   - `/photoprops reglages` : quelques objets flous avec chaque réglage de `config.lua` (`settings`, `tune`), sans toucher aux autres photos. Comparer avec `tools/reglages.py` ;
   - `/photoprops floues` : refait les photos de `refaire.txt`, écrit par `tools/flou.py`. Relancée, elle ne fait que ce qui reste ;
   - `/photoprops cadrage` : reprend celles de `cadrage.txt`, écrit par `tools/cadrage.py` (objet trop petit, décalé ou coupé). La page compare la photo et le ciel pour trouver l'objet, puis on recentre et on zoome, quatre essais au plus ;
   - `/photoprops inconnus` : retente les noms refusés par le jeu. Il peut les connaître à un autre endroit ou plus tard ;
   - `/photoprops vides` : retente les photos vides et les objets interrompus.
4. Ouvrir `photos/index.html` (page de contrôle, 600 au plus).
5. Alléger pour le web : `uv run --with pillow python tools/compresser.py <photos> galerie`.
6. Trier par netteté : `uv run --with pillow --with numpy --with scipy python tools/flou.py <photos> tri`, puis ouvrir `tri/index.html` (floues, moyennes, nettes, vides ; seuils en haut de `tools/flou.py`). Les originaux ne bougent pas.

Pendant la série, l'heure du serveur est figée à midi et la météo reste en `am_clear`, pour tous les joueurs. À la fin, l'heure et la météo d'avant reviennent et l'horloge repart.

Pendant la série, une carte en haut à gauche dit « Objet détecté », puis « Photo prise » avec la photo une fois le fichier écrit par le serveur, et compte les refus. Elle est hors du carré photographié.

Avant tout : dans VODKA, F10, Picture, `Depth of field` sur Off, puis relancer le jeu. Sinon les petits objets sont flous.
Une photo réussie n'est jamais remplacée par un refus ou une photo vide.

## Comment ça marche

L'objet est posé dans le ciel, au moins 60 m au-dessus du joueur. La caméra regarde vers le haut et c'est l'objet qui est penché vers elle. Le cadrage vient de `GetModelDimensions` (`studio.lua`) ; un objet couché et plat est montré de bien plus haut.
Quand la photo ressemble trop au ciel, le ciel est photographié juste après, sans l'objet : presque pas d'écart, et l'objet est noté « vide ».
Après une perte de connexion de moins de 2 minutes, la série repart seule au bout de 15 s.
L'état est dans `photos/etat-*.json`, par blocs de 200. Un objet qui fait tomber le jeu deux fois n'est plus tenté.

Tests : `uv run --with lupa python tests/run.py` et `node tests/mesure.mjs`
