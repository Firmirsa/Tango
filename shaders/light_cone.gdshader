// Rayon volumétrique (cône de lumière d'un lampadaire, d'un phare, d'une frontale).
// Mode additif : la lumière s'ajoute à ce qui est derrière.
// UV.y = 0 à la source, 1 au bout du faisceau.
shader_type canvas_item;
render_mode blend_add, unshaded;

#include "res://shaders/noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.91, 0.72, 0.42, 1.0);
uniform float intensity = 0.22;
uniform float top_width = 0.12;      // largeur relative du cône à la source
uniform float edge_softness = 0.5;
uniform float flicker = 0.04;
uniform float dust = 0.5;            // poussière qui flotte dans le faisceau

void fragment() {
	float y = UV.y;
	float half_w = mix(top_width, 1.0, y) * 0.5;
	float dx = abs(UV.x - 0.5) / max(half_w, 0.0001);
	float edge = 1.0 - smoothstep(1.0 - edge_softness, 1.0, dx);
	float core = 1.0 - smoothstep(0.0, 1.0, dx) * 0.5;
	float fall = pow(1.0 - y, 1.6) * smoothstep(0.0, 0.05, y);
	float n = fbm(vec2(UV.x * 5.0, y * 3.0 - TIME * 0.06));
	float fl = 1.0 + flicker * (sin(TIME * 23.0) * 0.5 + sin(TIME * 7.3) * 0.5);
	float a = edge * core * fall * intensity * mix(1.0, 0.55 + n, dust) * fl;
	COLOR = vec4(color.rgb, clamp(a, 0.0, 1.0));
}
