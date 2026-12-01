## Palettes officielles de TANGO (cf. CLAUDE.md). Toute couleur du jeu doit
## venir d'ici (ou d'un mélange de ces couleurs).
##
## RÈGLE ABSOLUE : COLLAR (#C8281E) est réservé au collier de Tango.
## Rien d'autre dans le jeu n'est rouge.
class_name Palette
extends RefCounted

# --- Partout -----------------------------------------------------------------
const COLLAR := Color("#C8281E")
const SWEATER := Color("#E9E1D0")

# --- Prologue : le parc (crépuscule mélancolique) -----------------------------
const PARK_SKY := Color("#3B4A6B")
const PARK_MIST := Color("#8A93A8")
const PARK_LAMP := Color("#E8B86A")
const PARK_SILHOUETTE := Color("#0B0D12")

# --- Chapitre 1 : les rues (nuit froide urbaine) ------------------------------
const STREET_NIGHT := Color("#141B2D")
const STREET_FACADE := Color("#2A3550")
const STREET_SODIUM := Color("#D9963E")
const STREET_REFLECT := Color("#4F6A8F")

# --- Chapitre 2 : la forêt (brouillard oppressant) -----------------------------
const FOREST_BG := Color("#0E1A17")
const FOREST_TREE := Color("#233B33")
const FOREST_FOG := Color("#6F8580")
const FOREST_LAMP := Color("#F2EBD3")

# --- Chapitre 3 : le hangar (malsain, industriel) ------------------------------
const HANGAR_NEON := Color("#B8E0C2")
const HANGAR_RUST := Color("#5A3A2A")
const HANGAR_CONCRETE := Color("#3A3A3A")
const HANGAR_SHADOW := Color("#08090B")

# --- Chapitre 4 : la fuite (urgence, contre-jour) ------------------------------
const ESCAPE_ALARM := Color("#FF6A1A")
const ESCAPE_SKY_A := Color("#2C3E5C")
const ESCAPE_SKY_B := Color("#6B5A7A")
const ESCAPE_SILHOUETTE := Color("#0B0D12")

# --- Épilogue : l'aube (chaleur, soulagement) ----------------------------------
const DAWN_SUN := Color("#F2C9A0")
const DAWN_PEACH := Color("#E89A6B")
const DAWN_SKY := Color("#A7C4D9")
const DAWN_GRASS := Color("#6E8B5A")


## Couleur d'une couche de décor selon sa profondeur.
## depth = 0 -> premier plan (silhouette noire), depth = 1 -> fond (brume).
## C'est LE principe visuel du jeu : plus c'est loin, plus c'est clair et brumeux.
static func depth_tone(silhouette: Color, mist: Color, depth: float) -> Color:
	# Courbe légèrement accélérée : les plans proches restent très sombres.
	return silhouette.lerp(mist, pow(clampf(depth, 0.0, 1.0), 1.35))
