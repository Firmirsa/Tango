# TANGO — Brief complet pour Claude Code

Tu es le développeur principal de **TANGO**, un jeu vidéo 2D réalisé avec **Godot 4 (GDScript)**.
Ce fichier contient TOUT ce qui a été décidé avec Lenny (le porteur du projet). Lis-le en entier avant d'agir.

## Ta mission

- Godot 4 est déjà installé sur la machine. **Tout le reste, c'est toi** : créer le projet, l'arborescence, les scènes, les scripts, les visuels (générés en code / shaders / formes vectorielles), les sons placeholder, et lancer le jeu pour vérifier.
- Travaille étape par étape (voir « Plan de production »). À la fin de chaque étape : lance le jeu, vérifie que ça marche, fais un commit git, puis résume à Lenny ce qui a été fait et ce qu'il doit regarder.
- Lenny est étudiant à l'École 42 (C, Python). Explique les concepts Godot importants au fur et à mesure, de façon pédagogique : le concept d'abord, puis le code. Parle-lui en français, ton direct et décontracté.
- Ne lui demande que ce que tu ne peux vraiment pas faire toi-même.

## PRIORITÉ ABSOLUE : LE VISUEL

Le jeu doit être **beau dès le premier prototype**. Lenny insiste : le visuel est le point le plus important.
- Silhouettes noires au premier plan, décors en **4 à 6 couches de parallaxe** de plus en plus claires dans la brume
- **Lumières 2D** (PointLight2D, LightOccluder2D, ombres), **rayons volumétriques**, **brouillard animé** (shader), **particules** (pluie, poussière, lucioles), **léger grain** et vignette (shader plein écran)
- Les faisceaux de lampes et de phares sont aussi des zones de danger (lumière = gameplay)
- Respecte **strictement** les palettes hexa ci-dessous
- **Le rouge #C8281E est réservé au collier de Tango.** Rien d'autre dans le jeu n'est rouge (l'alarme est orange)
- La palette se réchauffe de chapitre en chapitre : nuit froide → aube dorée
- Animations fluides : personnages découpés en morceaux et animés avec **Skeleton2D / AnimationPlayer** (pas de sprites raides)
- Aucune interface à l'écran (pas de barre de vie, pas de texte en jeu)

## Le pitch

Une petite fille part seule dans la nuit pour retrouver **Tango**, son chien, enlevé par un réseau de trafiquants d'animaux. Plateforme / énigmes / infiltration en 2D vue de côté, **sans dialogues**, ambiance sombre et tendue façon INSIDE (mais univers 100 % original), avec une tendresse qui grandit jusqu'à l'aube.

- Durée visée : 30 à 45 min
- Plateforme : PC d'abord (itch.io puis Steam), portage mobile plus tard
- Contrôles : clavier + manette
- Ton : stress et danger constants, jamais gore

## Personnages

### La fille (jouable)
- Petite, **carré châtain clair** qui bouge quand elle court
- Long **pull écru (#E9E1D0)** trop grand, manches qui dépassent
- Ne se bat jamais : court, saute, grimpe, s'accroche, pousse/tire, se cache
- Tient le **collier rouge** de Tango dans sa main (visible à l'arrêt)

### Tango (jouable au chapitre 4)
- Petit bâtard **mi-pinscher, mi-teckel** : corps bas et allongé, oreilles de pinscher dressées
- Pelage **noir**, museau **grisonnant**, ventre **gris-blanc**
- Joyeux, nerveux, queue toujours en mouvement
- **Collier rouge #C8281E**
- Gameplay : sprinte, se faufile sous les grilles, mord/tire les cordes, aboie pour distraire

### Les méchants
- **Les Rabatteurs** : énormes, parkas et bonnets, **lampe frontale à la place du visage** (on ne voit jamais leurs traits). Démarche lourde, bottes, radio qui grésille. IA : patrouille → entend un bruit → fouille → poursuite. Capture = écran noir + checkpoint.
- **Les chiens dressés** : grands, maigres, muselières métal, yeux qui reflètent la lumière. Plus rapides que la fille : il faut un obstacle, de l'eau ou une cachette.
- **Le Boucher** (chef) : une tête de plus, long ciré noir, gants de cuir, **perche de capture** à collet. Ne court jamais, toujours là où on ne l'attend pas. Aperçu de loin au chap. 1, mène la poursuite finale.
- **La camionnette blanche** : phares qui balaient le décor, moteur qui gronde. Son bruit = peur.

## Histoire

**Prologue — Le parc** : crépuscule d'automne. Elle lance la balle, Tango la rapporte (tuto : courir, sauter, ramasser). La balle part dans les buissons, jappement, portières, phares qui s'éloignent. Il reste le collier rouge. Elle le ramasse et court.

**Chapitre 1 — Les rues** : banlieue pavillonnaire de nuit. Énigmes : poubelle pour grimper, vélo à pousser contre un mur, passer de jardin en jardin. Danger : chien de garde. Stress : cachée sous une voiture, deux Rabatteurs fument (on voit leurs bottes). Action : la camionnette fonce en marche arrière dans une impasse, sprint + saut de portail. Fin : le Boucher sous un lampadaire, puis disparaît.

**Chapitre 2 — La forêt** : arbres immenses, brouillard. Énigmes : faire tomber un tronc sur un ravin, souche comme marchepied, déclencher un piège à loup avec une branche. Danger : Rabatteurs qui ratissent en ligne. Action : poursuite par les chiens, elle saute dans un ruisseau et le courant l'emporte. Fin : néons d'une vieille ferme.

**Chapitre 3 — Le hangar** : ferme transformée en entrepôt de trafic, cages, néons verdâtres. Infiltration (rondes), couper le courant, voler des clés, monte-charge. Elle libère les autres animaux → diversion. Fin : Tango dans la dernière cage, sans musique, il remue la queue.

**Chapitre 4 — La fuite** : alarme orange. Duo jouable (alterner Tango / la fille). Poursuite dans la forêt avec le Boucher et la camionnette, pont qui s'effondre. Climax : saut du ravin, Tango tire une corde pour lui faire un passage. Le Boucher reste de l'autre côté, à contre-jour.

**Épilogue — L'aube** : retour au parc, les couleurs reviennent. Elle remet le collier à Tango, ils s'endorment dans l'herbe. Générique.

## Gameplay

- Contrôles « lourds » et précis façon INSIDE : accélération, inertie, coyote time, jump buffer, saut à hauteur variable
- Grimper sur un rebord, s'accrocher, pousser/tirer des caisses, se cacher
- **Mort instantanée + checkpoint juste avant**
- Énigmes compréhensibles en regardant le décor, sans texte
- Rythme : calme → tension → poursuite → respiration
- Caméra qui suit en douceur, léger décalage vers l'avant, zooms/cadrages cinématiques aux moments clés
- L'action = fuite et poursuite, **jamais de combat**

## Palettes par chapitre

| Chapitre | Ambiance | Couleurs |
|---|---|---|
| Prologue — Le parc | Crépuscule mélancolique | Ciel #3B4A6B · brume #8A93A8 · lampadaires #E8B86A · silhouettes #0B0D12 |
| 1 — Les rues | Nuit froide urbaine | Bleu nuit #141B2D · façades #2A3550 · sodium #D9963E · reflets #4F6A8F |
| 2 — La forêt | Brouillard oppressant | Fond #0E1A17 · arbres #233B33 · brouillard #6F8580 · lampes #F2EBD3 |
| 3 — Le hangar | Malsain, industriel | Néon #B8E0C2 · rouille #5A3A2A · béton #3A3A3A · ombres #08090B |
| 4 — La fuite | Urgence, contre-jour | Alarme #FF6A1A · ciel pré-aube #2C3E5C → #6B5A7A · silhouettes #0B0D12 |
| Épilogue — L'aube | Chaleur, soulagement | Soleil #F2C9A0 · pêche #E89A6B · ciel #A7C4D9 · herbe #6E8B5A |

Partout : collier #C8281E · pull #E9E1D0 (un peu assombri la nuit).

## Son

- Peu de musique, surtout des ambiances (vent, pluie, moteur lointain, néons qui bourdonnent)
- Musique seulement aux moments forts (disparition, poursuite, retrouvailles, aube)
- Sons signatures : moteur de la camionnette, radio des Rabatteurs, clochette du collier de Tango entendue au loin
- Silence aux retrouvailles
- Au début : sons placeholder générés ou libres de droits (CC0), à remplacer plus tard

## Plan de production

1. **Setup** : projet Godot 4, arborescence propre (`scenes/`, `scripts/`, `shaders/`, `assets/`), git init, input map clavier + manette
2. **Prototype de déplacement** dans le décor du parc : la fille animée (idle, marche, course, saut, atterrissage, grimper, pousser), contrôles réglés, caméra. **Déjà beau** : parallaxe, brume, lumières, grain
3. **Prologue complet** jouable (balle, Tango, enlèvement, collier)
4. **Chapitre 1** en blockout puis en graphismes, IA des Rabatteurs, camionnette
5. **Chapitres 2 à 4** (blockout puis graphismes)
6. **Épilogue**, son, musique, polish
7. Export PC, tests, sortie itch.io, puis page Steam

## Règles

- Univers original : ne reprends aucun élément, personnage ou scène d'INSIDE
- Mieux vaut un prologue + chapitre 1 parfaits qu'un jeu complet bâclé
- Code propre, commenté, scènes réutilisables
- Après chaque étape : lancer le jeu, vérifier, commit, résumé à Lenny

**Démarre maintenant par l'étape 1 puis l'étape 2.** Présente ton plan en quelques lignes, puis code.
