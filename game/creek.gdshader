shader_type spatial;
render_mode ambient_light_disabled;
#include "res://winter_light.gdshaderinc"

varying vec2 river_pos;

void vertex() {
	river_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = river_pos;
	float flow = sin(dot(p,vec2(.65,3.8))+TIME*.6+sin(p.x*.9)*1.3);
	float ripple = sin(dot(p,vec2(1.8,7.2))+TIME*1.3);
	float glint = smoothstep(.72,.99,flow)*smoothstep(.2,.8,sin(p.x*.85-p.y*.7));
	vec3 water = mix(vec3(.21,.38,.48),vec3(.39,.60,.66),.48+.21*flow+.08*ripple);
	water = mix(water,vec3(.61,.73,.77),glint*.34);
	ALBEDO = winter_output(water,OUTPUT_IS_SRGB);
}

void light() {
	DIFFUSE_LIGHT += ALBEDO * winter_output(winter_light(1.0,dot(NORMAL,LIGHT),ATTENUATION),OUTPUT_IS_SRGB);
}
