shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec3 pigment = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(1.0 / 2.2)) : COLOR.rgb;
	ALBEDO = pigment * tint.rgb;
}
void light() {
	float face = dot(NORMAL, LIGHT);
	float band = smoothstep(0.14, 0.20, face);
	vec3 fill = vec3(0.69, 0.72, 0.78);
	vec3 sun = vec3(0.38, 0.30, 0.24);
	DIFFUSE_LIGHT += ALBEDO * (fill + sun * band * ATTENUATION);
}
