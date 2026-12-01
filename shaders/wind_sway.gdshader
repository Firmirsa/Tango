// Balancement au vent (herbes, buissons, feuillages).
// La hauteur de chaque sommet est encodée dans UV.y : 0 = pointe (bouge), 1 = base (fixe).
shader_type canvas_item;

uniform float strength = 4.0;
uniform float speed = 1.3;
uniform float wave = 0.012;

void vertex() {
	vec2 world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float k = 1.0 - clamp(UV.y, 0.0, 1.0);
	float gust = sin(TIME * speed + world.x * wave) * 0.7 + sin(TIME * speed * 2.3 + world.x * wave * 3.1) * 0.3;
	VERTEX.x += gust * strength * k * k;
}
