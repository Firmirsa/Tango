// Ombrage "peint" des personnages découpés (cut-out).
// Chaque morceau (Polygon2D) reçoit des UV normalisés sur sa boîte :
//   UV.x : 0 = côté dos, 1 = côté face  |  UV.y : 0 = haut, 1 = bas
// On en tire : un modelé (dos plus sombre), une occlusion en bas,
// un liseré de contre-jour (la brume derrière elle), et pour le pull
// des côtes de tricot très discrètes.
shader_type canvas_item;

uniform float shade = 0.38;          // assombrissement du côté dos
uniform float bottom_ao = 0.18;      // ombre portée en bas de la forme
uniform float rim = 0.55;            // intensité du liseré de contre-jour
uniform float rim_width = 0.16;
uniform vec4 rim_color : source_color = vec4(0.72, 0.76, 0.84, 1.0);
uniform float knit = 0.0;            // côtes de tricot (pull)
uniform float knit_freq = 55.0;
uniform float sheen = 0.0;           // reflet (cheveux)
uniform float rim_top = 0.0;         // 1 = liseré aussi sur le bord du HAUT (corps horizontal : chien)

void fragment() {
	vec3 base = COLOR.rgb;
	float u = UV.x;
	float v = UV.y;
	// Modelé cylindrique : lumière principale côté face, un peu en haut.
	float form = smoothstep(-0.1, 0.95, u);
	vec3 c = base * mix(1.0 - shade, 1.04, form);
	c *= 1.0 - bottom_ao * smoothstep(0.55, 1.0, v);
	// Côtes de tricot (lignes verticales douces) + petit grain.
	if (knit > 0.0) {
		float rib = 0.5 + 0.5 * sin(u * knit_freq);
		c *= 1.0 - knit * rib;
		float hem = smoothstep(0.88, 0.93, v);   // bord-côte en bas du pull
		c *= 1.0 - knit * 1.5 * hem * (0.5 + 0.5 * sin(u * knit_freq * 2.0));
	}
	// Reflet des cheveux : arc clair sur le dessus.
	if (sheen > 0.0) {
		float arc = smoothstep(0.12, 0.2, v) * (1.0 - smoothstep(0.22, 0.34, v)) * smoothstep(0.15, 0.6, u);
		c = mix(c, c * 1.5 + 0.04, arc * sheen);
	}
	// Liseré de contre-jour sur le bord du dos.
	float r = (1.0 - smoothstep(0.0, rim_width, u)) * (1.0 - 0.6 * v);
	r = max(r, rim_top * (1.0 - smoothstep(0.0, rim_width, v)));
	c = mix(c, rim_color.rgb * max(base.r, 0.35) * 1.4, r * rim);
	COLOR = vec4(c, COLOR.a);
}
