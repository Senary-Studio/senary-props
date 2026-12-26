# Senary Props

Tous les props de GTA 6 que nous avons pu afficher avec ZexM, photographiés en jeu un par un. Site en ligne : **https://props.senary.eu**

*In English: photos of every GTA 6 prop we could spawn with ZexM, the gallery website, the name lists (`data/`) and the in-game script that takes the pictures (`senary_propshots/`). Names come from https://getzexm.com/llms/props.txt.*

## Résultat au 26/12/2026

| Sur les 14 945 noms de `props.txt` | |
|---|---|
| Avec photo | 9 212 |
| Refusés par `SixM.CreateObject` (« modèle inconnu de GTA VI ») | 5 344 |
| Acceptés, mais rien (ou presque) de visible sur la photo | 389 |

## Contenu

- `web/` : le site, statique et sans dépendance. `web/img/<nom>.webp` : une photo de 384 × 384 par prop.
- `data/` : les noms.
  - `props.csv` : tous les noms, avec leur état, leur catégorie, leur taille et leur image ;
  - `props-avec-photo.txt`, `props-refuses.txt`, `props-invisibles.txt` : un nom par ligne.
- `senary_propshots/` : la ressource ZexM qui prend les photos, avec son mode d'emploi et ses tests.
- `tools/` : prépare les photos et les listes pour le site.

## Voir le site chez soi

```
python -m http.server 8144 --directory web
```

Puis ouvrir http://localhost:8144.

## Ce que nous avons remarqué dans ZexM

- **Un nom refusé peut passer plus tard.** 5 888 noms étaient refusés à la première série. Relancés, 486 sont passés, puis encore 56. Parmi ces 56, 27 sont des objets d'aéroport. Le lieu, ou ce que le jeu a déjà chargé, semble donc compter ; nous ne l'avons pas prouvé.
- **`GetModelDimensions` donne parfois une taille bien trop grande.** Exemple : 10,86 × 4,50 × 0,47 m pour `prop_am_light_fan_02b`, minuscule à l'image. Dans `props.csv`, la taille est laissée vide quand nous avons vu qu'elle était fausse ; les autres sont celles annoncées par le jeu.
- **`GetModelDimensions` peut changer** entre le premier affichage d'un objet dans une session et les suivants.

## Droits

Les images montrent des objets de Grand Theft Auto VI, qui appartiennent à Rockstar Games et Take-Two Interactive. Projet non officiel, sans lien avec eux. Polices Inter et Barlow : licence SIL Open Font License.
