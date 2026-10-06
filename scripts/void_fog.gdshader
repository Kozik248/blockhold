shader_type fog;

uniform float density : hint_range(0.0, 0.1) = 0.025;
uniform vec3 fog_color : source_color = vec3(0.66, 0.77, 0.90);

void fog() {
	// UVW jest lokalne dla FogVolume: gradient działa także po przesunięciu wyspy.
	// Brak TIME oznacza brak ruchu shaderowego podczas pauzy gry.
	float altitude = 1.0 - smoothstep(0.45, 1.0, UVW.y);
	float radius = length((UVW.xz - vec2(0.5)) * 2.0);
	float rim = 1.0 - smoothstep(0.68, 1.0, radius);
	// Froxel może wychodzić poza box; jawnie wygaszamy wszystkie jego brzegi.
	vec3 edge_distance = min(UVW, vec3(1.0) - UVW);
	vec3 edge_fade = smoothstep(vec3(0.0), vec3(0.08), edge_distance);
	DENSITY = density * altitude * rim * edge_fade.x * edge_fade.y * edge_fade.z;
	ALBEDO = fog_color;
	// Rozproszona poświata utrzymuje lekki błękit również w cieniu wyspy.
	EMISSION = fog_color * 0.25;
}
