// Hand-tuned display palette shared by the snow, stone and painted scenery.
vec3 winter_output(vec3 pigment, bool srgb) {
	return srgb ? pigment : pow(max(pigment, vec3(0.0)), vec3(2.2));
}

vec3 winter_light(float up, float facing, float shadow) {
	vec3 fill = mix(vec3(.40,.46,.58),vec3(.57,.63,.77),clamp(up*.65+.35,0.0,1.0));
	float key = .42*smoothstep(.04,.25,facing)+.58*smoothstep(.32,.85,facing);
	return fill+vec3(.46,.35,.19)*key*shadow;
}
