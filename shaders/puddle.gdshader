// Flaque d'eau : reflète l'écran au-dessus d'elle (miroir vertical),
// avec des ondulations et un bord adouci en ellipse.
// Astuce : dFdy() donne le rapport entre UV local et UV écran, ce qui permet
// de retrouver la ligne du haut de la flaque à l'écran sans rien passer du script.
shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float reflectivity = 0.55;
uniform float ripple = 0.004;
uniform vec4 water_tint : source_color = vec4(0.06, 0.07, 0.1, 1.0);
uniform float blur = 1.2;

void fragment() {
	float ratio = dFdy(SCREEN_UV.y) / max(dFdy(UV.y), 1e-5);
	float top = SCREEN_UV.y - UV.y * ratio;
	float ry = 2.0 * top - SCREEN_UV.y;
	vec2 wob = vec2(sin(UV.y * 90.0 - TIME * 2.2) * ripple + (vnoise(UV * vec2(40.0, 8.0) + TIME * 0.6) - 0.5) * ripple * 1.5, 0.0);
	vec3 refl = textureLod(screen_tex, vec2(SCREEN_UV.x, ry) + wob, blur + UV.y * 2.0).rgb;
	// Ellipse adoucie
	vec2 c = UV * 2.0 - 1.0;
	float mask = 1.0 - smoothstep(0.55, 1.0, length(c * vec2(1.0, 1.0)));
	// Le reflet s'estompe en s'éloignant de la ligne de contact
	float fade = 1.0 - UV.y * 0.6;
	vec3 col = mix(water_tint.rgb, refl, reflectivity * fade);
	COLOR = vec4(col, mask * 0.92);
}
