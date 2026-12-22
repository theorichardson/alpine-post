shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "res://winter_light.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform bool aerial_perspective = false;
uniform vec3 truck_view = vec3(0.0);
varying float up;
varying float air;

void vertex() {
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	// Feather foreground props around the truck, leaving the sun's shadow pass intact.
	if (PROJECTION_MATRIX[3][3] == 0.0 && VERTEX.z > truck_view.z + .5) {
		vec2 offset = VERTEX.xy * (truck_view.z / VERTEX.z) - truck_view.xy;
		float coverage = smoothstep(2.1,3.4,length(offset)) * smoothstep(.6,2.6,-VERTEX.z);
		float dither = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))));
		if (coverage <= dither) {
			discard;
		}
	}
	ALBEDO = (OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(1.0/2.2)) : COLOR.rgb) * tint.rgb;
	air = aerial_perspective ? .30+.28*smoothstep(190.0,430.0,length(VERTEX)) : 0.0;
}

void light() {
	vec3 lit = ALBEDO * winter_output(winter_light(up,dot(NORMAL,LIGHT),ATTENUATION),OUTPUT_IS_SRGB);
	DIFFUSE_LIGHT += mix(lit,winter_output(vec3(.66,.73,.81),OUTPUT_IS_SRGB),air);
}
