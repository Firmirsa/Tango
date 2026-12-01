// Brume animée : bande de brouillard qui dérive lentement.
// Se place ENTRE deux couches de parallaxe : c'est ce qui donne la profondeur.
shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/noise.gdshaderinc"

uniform vec4 fog_color : source_color = vec4(0.54, 0.58, 0.66, 1.0);
uniform float density = 0.55;
uniform float noise_scale = 0.0022;
uniform vec2 drift = vec2(14.0, 1.5);   // pixels / seconde
uniform float band_center = 0.6;        // position verticale du cœur de la bande (UV)
uniform float band_width = 0.35;
uniform float softness = 0.45;          // contraste du bruit
uniform float bottom_dense = 0.9;       // la brume reste dense vers le bas de la bande
uniform float bottom_fade = 0.25;       // fondu sur le bord bas (évite une coupure nette)
uniform float top_fade = 0.1;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = (world_pos + TIME * drift) * noise_scale;
	float n1 = fbm(p);
	float n2 = fbm(p * 2.1 - TIME * drift * noise_scale * 0.7 + 4.7);
	float n = mix(n1, n2, 0.35);
	float profile = exp(-pow((UV.y - band_center) / band_width, 2.0));
	// Le bas de la bande reste dense (la brume tombe au sol).
	profile = max(profile, smoothstep(band_center, 1.0, UV.y) * bottom_dense);
	profile *= (1.0 - smoothstep(1.0 - bottom_fade - 0.0001, 1.0, UV.y)) * smoothstep(0.0, top_fade, UV.y);
	float a = density * profile * smoothstep(0.5 - softness * 0.5, 0.5 + softness * 0.5, n);
	COLOR = vec4(fog_color.rgb, clamp(a, 0.0, 1.0));
}
