# TANGO

Jeu 2D (Godot 4.7, GDScript). Une petite fille part seule dans la nuit pour retrouver Tango, son chien.
Le design complet est dans `CLAUDE.md`.

## Lancer

Ouvre le dossier dans Godot (Importer → `project.godot`), puis **F5**.
Scène de départ : `scenes/main.tscn` → prototype du parc.

## Contrôles

| Action | Clavier | Manette |
|---|---|---|
| Bouger | Q/D (AZERTY) ou flèches | Stick gauche / croix |
| Sauter | Espace | A |
| Attraper / tirer (maintenir) | E ou Ctrl | X ou gâchette droite |
| Marcher doucement | Shift | LB (ou stick à moitié) |
| Monter d'un rebord | Z / ↑ / Espace (suspendue) | Haut / A |
| Lâcher un rebord | S / ↓ | Bas |
| Recommencer au checkpoint | R | Select |
| Quitter | Échap | — |

Les touches sont repérées par leur **position** (physical keycode) : ZQSD sur AZERTY = WASD sur QWERTY.

## Arborescence

```
scenes/      scènes (.tscn) : niveaux, personnages, objets
scripts/     code GDScript, rangé par thème (core, player, world, fx, camera, props)
shaders/     effets visuels (brume, ciel, rayons de lumière, post-process, vent)
assets/      sons (placeholders générés), textures
tools/       outils de dev (génération de scène, sons, captures automatiques)
```

## Outils

- `tools/build_park.tscn` : régénère `scenes/levels/park_prototype.tscn` (⚠️ écrase les retouches faites dans l'éditeur).
- `tools/gen_audio.py` : régénère les sons placeholder (`python3 tools/gen_audio.py`, nécessite numpy).
- `tools/capture.tscn` : partie jouée automatiquement + captures d'écran (test visuel).
- `tools/rig_sheet.tscn` : planche-contact des animations de la fille.
- `tools/setup_input.gd` : régénère l'Input Map.
