shader_type spatial;
render_mode ambient_light_disabled;

// Soft light from the windshield keeps controls legible under the roof.
varying vec3 pigment;
varying float up;

void vertex() {
	pigment = 1.055 * pow(max(COLOR.rgb,vec3(.0032)),vec3(1.0/2.4)) - .055;
	up = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	ALBEDO = vec3(1.0);
}

void light() {
	float sky = .5 + .5*up;
	float sun = max(0.0,dot(NORMAL,LIGHT))*ATTENUATION;
	float edge = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	vec3 fill = mix(vec3(.43,.48,.57),vec3(.91,.97,1.03),sky);
	vec3 lit = pigment*(fill+vec3(.31,.24,.17)*sun);
	lit += vec3(.12,.16,.21)*edge*sky;
	lit += .18*sun*pow(max(0.0,dot(NORMAL,normalize(LIGHT+VIEW))),32.0);
	DIFFUSE_LIGHT += pow(lit,vec3(2.2));
}
