// Ciel en dégradé + lueur d'horizon + lune pâle + nuages lents.
// Posé sur un ColorRect plein écran, dans un CanvasLayer tout au fond.
shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/noise.gdshaderinc"

uniform vec4 top_color : source_color = vec4(0.16, 0.2, 0.3, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.54, 0.58, 0.66, 1.0);
uniform vec4 glow_color : source_color = vec4(0.91, 0.72, 0.42, 1.0);
uniform float horizon = 0.78;
uniform float glow_strength = 0.18;
uniform vec2 moon_pos = vec2(0.74, 0.2);
uniform float moon_radius = 0.035;
uniform vec4 moon_color : source_color = vec4(0.8, 0.82, 0.86, 1.0);
uniform float moon_alpha = 0.55;
uniform float cloud_amount = 0.35;
uniform vec4 cloud_color : source_color = vec4(0.2, 0.24, 0.34, 1.0);
uniform float aspect = 1.7778;

void fragment() {
	vec2 uv = UV;
	float t = clamp(uv.y / horizon, 0.0, 1.0);
	vec3 c = mix(top_color.rgb, horizon_color.rgb, pow(t, 1.8));

	// Lueur chaude basse : le soleil vient de se coucher.
	float g = exp(-pow((uv.y - horizon) * 5.0, 2.0)) * glow_strength;
	c = mix(c, glow_color.rgb, g);

	// Lune : disque doux + halo.
	vec2 d = (uv - moon_pos) * vec2(aspect, 1.0);
	float r = length(d);
	float disk = (1.0 - smoothstep(moon_radius * 0.9, moon_radius, r));
	float halo = exp(-r * 7.0) * 0.45 + exp(-r * 22.0) * 0.4;
	c = mix(c, moon_color.rgb, clamp(disk + halo * 0.5, 0.0, 1.0) * moon_alpha);

	// Nuages en bandes étirées, qui défilent très lentement.
	vec2 cp = vec2(uv.x * aspect * 1.6 + TIME * 0.004, uv.y * 7.0);
	float n = fbm(cp + vec2(0.0, fbm(cp * 0.5) * 1.5));
	float band = smoothstep(0.15, 0.45, uv.y) * (1.0 - smoothstep(0.5, 0.85, uv.y));
	float cl = smoothstep(0.5, 0.8, n) * cloud_amount * band;
	c = mix(c, cloud_color.rgb, cl);

	// Micro-tramage pour éviter les bandes de couleur dans le dégradé.
	c += (hash12(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(c, 1.0);
}
