shader_type spatial;
render_mode ambient_light_disabled;
#include "res://winter_light.gdshaderinc"

uniform sampler2D tracks : hint_default_black, filter_linear, repeat_disable;
uniform vec2 tile_origin;
uniform vec2 lake_center;
uniform vec2 lake_radius;
uniform bool has_lake;
uniform bool generated;
uniform bool overcast;
global uniform mat4 world_to_truck;
varying vec2 track_uv;
varying vec2 map_pos;
varying float snow_cover;
varying float altitude;
varying float ice_surface;
varying float powder_weight;
varying vec3 truck_local;

void vertex() {
	map_pos = VERTEX.xz;
	track_uv = ((map_pos-tile_origin)*8.0+0.5)/129.0;
	vec2 snow = textureLod(tracks,track_uv,0.0).rg;
	VERTEX.y += .14*snow.g-.34*snow.r;
	snow_cover = NORMAL.y;
	altitude = VERTEX.y;
	truck_local = (world_to_truck * vec4(VERTEX,1.0)).xyz;
}

float hash_cell(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float drift_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f*f*(3.0-2.0*f);
	return mix(mix(hash_cell(i),hash_cell(i+vec2(1,0)),w.x),
		mix(hash_cell(i+vec2(0,1)),hash_cell(i+vec2(1,1)),w.x),w.y);
}

float ice_seam(float phase, float width, float footprint) {
	float edge = abs(fract(phase+.5)-.5);
	return 1.0-smoothstep(width,width+max(.012,footprint*.15),edge);
}

void fragment() {
	float shelf = UV.y;
	vec2 p = map_pos;
	float drift = drift_noise(p*vec2(.24,.37));
	float grain = drift_noise(p*1.72)-.5;
	float wind = sin(dot(p,vec2(.78,1.64)) + drift*5.0)*.5+.5;
	float footprint = length(fwidth(p));
	float detail = 1.0-smoothstep(.13,.56,footprint);
	// Broad wind-scoured planes, without the old brown/gray mottling in shade.
	vec3 powder = vec3(.834,.864,.895) + .025*smoothstep(.32,.68,drift);
	if (overcast) {
		powder *= vec3(.84,.87,.91);
	}
	powder += (.011*smoothstep(.78,.94,wind)+.014*grain)*detail;
	float strata = fract(altitude*.59+dot(p,vec2(.065,-.041))+drift*.93);
	vec3 slate = mix(vec3(.35,.38,.45),vec3(.56,.55,.56),drift);
	slate += .027*smoothstep(.26,.43,strata)*(1.0-smoothstep(.74,.89,strata));
	slate += grain*.068*detail;
	float cover = smoothstep(.55,.74,snow_cover+(drift-.53)*.14);
	vec3 pigment = mix(slate,powder,cover);
	// A faint wind-packed line helps read blind bends on a new survey.
	vec3 packed = overcast ? vec3(.43,.54,.66) : vec3(.61,.71,.81);
	pigment = mix(pigment,packed,.53*UV.x*cover);
	// Windblown powder softens the packed line and catches more light.
	pigment = mix(pigment,vec3(.94,.965,.995),UV2.x*cover*(.36+.28*wind));
	vec2 snow = texture(tracks,track_uv).rg;
	float exposed = smoothstep(.065,.24,shelf);
	vec3 bedrock = slate+vec3(.09,.08,.08);
	if (generated && shelf>0.0) {
		// Dark risers and pale, banded tops make the height of each step legible.
		exposed = smoothstep(.075,.15,shelf+.055*grain);
		float layer = fract(altitude*3.3+dot(p,vec2(.24,-.13))+.23*drift);
		bedrock *= .56+.58*smoothstep(.68,.99,snow_cover)+.12*smoothstep(.7,.85,layer);
	}
	pigment = mix(pigment,bedrock,exposed);
	pigment = mix(pigment,vec3(.53,.65,.76)+drift*.065,smoothstep(.008,.66,snow.r));
	pigment += snow.g*vec3(.14,.125,.11);
	pigment *= 1.0-.12*smoothstep(.06,.14,snow.r)*(1.0-smoothstep(.14,.33,snow.r));

	// Match the gameplay lake outline but give the ice a soft, frosted shore.
	float basin = length((p-lake_center)/lake_radius)+.042*sin(dot(p,vec2(.42,.31)));
	ice_surface = has_lake ? 1.0-smoothstep(.96,1.015,basin) : 0.0;
	// The trail mesh also carries frozen runoff and the recessed walls of fissures.
	float glaze = max(UV2.y,0.0);
	float fissure = max(-UV2.y,0.0);
	pigment = mix(pigment,mix(slate,vec3(.075,.135,.21),fissure),smoothstep(.015,.34,fissure));
	ice_surface = max(ice_surface,smoothstep(.34,.66,glaze));
	if (ice_surface>0.0) {
		float pools = drift_noise(p*.147+vec2(11.0,6.0));
		float rim = glaze>0.0 ? 1.0-smoothstep(.48,.92,glaze) : smoothstep(.76,.995,basin+(drift-.5)*.11);
		vec3 ice = mix(vec3(.30,.49,.59),vec3(.48,.68,.73),pools);
		ice = mix(ice,vec3(.76,.84,.86),rim*.81);
		vec2 bend = vec2(drift_noise(p*.33),drift_noise(p*.29+vec2(4,17)));
		float main_fault = ice_seam(dot(p,vec2(.086,.042))+(bend.x-.5)*.31,.006,footprint);
		float hairline = ice_seam(dot(p,vec2(-.047,.182))+(bend.y-.5)*.40,.003,footprint);
		float cracks = main_fault*.46*smoothstep(.20,.68,drift)+hairline*.27*smoothstep(.32,.68,pools);
		ice = mix(ice,vec3(.76,.89,.92),cracks*detail);
		float reflected_sky = pow(1.0-max(dot(NORMAL,VIEW),0.0),2.0);
		ice = mix(ice,vec3(.64,.74,.80),reflected_sky*.56);
		pigment = mix(pigment,ice,ice_surface);
	}

	// Displaced rut walls catch light without hardening the whole terrain.
	vec3 track_normal = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float rut = smoothstep(.02,.3,snow.r+snow.g);
	float facets = .66*(1.0-smoothstep(.60,.88,snow_cover));
	if (generated) { facets = max(facets,.84*exposed); }
	NORMAL = normalize(mix(NORMAL,track_normal*sign(dot(track_normal,NORMAL)),max(facets,rut*.62)));
	powder_weight = cover*(1.0-exposed)*(1.0-ice_surface)*(1.0-fissure);

	// Local sky occlusion under the chassis and four tires, even in tree shade.
	// Fade with clearance so it follows slopes but never projects onto the gorge.
	vec3 local = abs(truck_local);
	if (local.x<1.6 && local.z<2.0 && local.y<.95) {
		vec2 edge = max(local.xz-vec2(.56,.99),vec2(0.0));
		float body = 1.0-smoothstep(.0,.79,length(edge));
		float tire = 1.0-smoothstep(.13,.52,length(local.xz-vec2(.886,1.017)));
		float occlusion = (.19*body+.21*tire)*(1.0-smoothstep(.33,.95,local.y));
		pigment *= 1.0-occlusion*vec3(1.0,.87,.66);
	}
	ALBEDO = winter_output(pigment,OUTPUT_IS_SRGB);
}

void light() {
	float facing = dot(NORMAL,LIGHT);
	vec3 terrain = winter_light(snow_cover,facing,ATTENUATION);
	vec3 skylight = mix(vec3(.43,.55,.74),vec3(.53,.65,.82),snow_cover);
	float sun = smoothstep(-.08,.91,facing)*smoothstep(.06,.94,ATTENUATION);
	vec3 powder = mix(skylight,vec3(1.05,.96,.855),sun);
	DIFFUSE_LIGHT += ALBEDO * winter_output(mix(terrain,powder,powder_weight),OUTPUT_IS_SRGB);
	float sheen = pow(max(dot(NORMAL,normalize(LIGHT+VIEW)),0.0),24.0);
	SPECULAR_LIGHT += winter_output(vec3(1.0,.90,.76)*(.29*sheen*ice_surface*ATTENUATION),OUTPUT_IS_SRGB);
}
