// Post-process plein écran : bloom léger, étalonnage, aberration, vignette, grain.
// Il lit l'image déjà rendue (hint_screen_texture) et la retouche.
shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float bloom = 0.55;
uniform float bloom_threshold = 0.32;
uniform float vignette = 0.55;
uniform float grain = 0.045;
uniform float aberration = 0.0018;
uniform vec4 shadow_tint : source_color = vec4(0.043, 0.051, 0.07, 1.0);
uniform vec4 highlight_tint : source_color = vec4(1.0, 0.96, 0.9, 1.0);
uniform float contrast = 1.06;
uniform float saturation = 0.9;
uniform float exposure = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);

	// Aberration chromatique très légère vers les bords.
	vec2 off = c * aberration * (0.5 + r2 * 3.0);
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;

	// Bloom bon marché : on lit des versions floues (mipmaps) de l'écran.
	vec3 b = textureLod(screen_tex, uv, 2.5).rgb * 0.35
		+ textureLod(screen_tex, uv, 4.0).rgb * 0.4
		+ textureLod(screen_tex, uv, 5.5).rgb * 0.25;
	b = max(b - bloom_threshold, vec3(0.0)) / (1.0 - bloom_threshold);
	col += b * bloom;

	col *= exposure;
	// Étalonnage : contraste, saturation, teinte des ombres / lumières.
	col = (col - 0.5) * contrast + 0.5;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation);
	col = mix(col, col * highlight_tint.rgb, smoothstep(0.3, 1.0, l));
	col = max(col, shadow_tint.rgb * 0.6);

	// Vignette.
	float v = smoothstep(0.08, 0.62, r2 * 1.35);
	col = mix(col, shadow_tint.rgb, v * vignette);

	// Grain animé (24 images/s pour un aspect pellicule).
	float t = floor(TIME * 24.0);
	float gn = hash12(FRAGCOORD.xy + vec2(t * 37.0, t * 91.0)) - 0.5;
	col += gn * grain * (1.0 - l * 0.5);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
