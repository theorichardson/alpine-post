shader_type spatial;
render_mode ambient_light_disabled;

uniform bool wheel = false;
varying vec3 local_pos;
varying vec3 pigment;
varying flat vec4 finish; // enamel, glass, rubber, steel
varying vec3 reflection;
varying float up;
varying float flake;
varying float radial_aa;
varying float axle_height;

void vertex() {
	local_pos = VERTEX;
	// Vehicle bodies and wheels use flat swatches from art/make_models.py.
	// Decode the linear vertex color once, before lighting the display palette.
	pigment = 1.055*pow(max(COLOR.rgb,vec3(.0032)),vec3(1.0/2.4))-.055;
	float enamel = float((pigment.r>.7 && pigment.g<.56) || distance(pigment,vec3(1,.94,.79))<.04);
	float glass = float(!wheel && distance(pigment,vec3(.196,.31,.385))<.045);
	float rubber = float(wheel && length(VERTEX.yz)>.26);
	float steel = float(distance(pigment,vec3(.27,.33,.40))<.04);
	float gold = float(distance(pigment,vec3(.961,.678,.212))<.035);
	float teal = float(distance(pigment,vec3(.149,.706,.686))<.035);
	finish = vec4(max(enamel,max(gold,teal)),glass,rubber,steel);
	// Keep the postal vermilion and cream distinct from the warm sun and snow.
	if (enamel>.5) {
		pigment *= pigment.g<.56 ? vec3(1.05,.61,.49) : vec3(.96,.90,.79);
	}
	axle_height = (mat3(MODEL_MATRIX)*VERTEX).y;
}

float fleck(vec3 cell) {
	vec3 q = fract(cell*vec3(.1031,.1030,.0973));
	q += dot(q,q.yxz+33.33);
	return fract((q.x+q.y)*q.z);
}

void fragment() {
	// Object-space grain moves with each panel. Fade it before cells become
	// smaller than a pixel, so the chase camera never sees sparkling noise.
	vec3 cell = local_pos*112.0;
	float footprint = length(fwidth(cell));
	flake = (fleck(floor(cell))-.5)*(1.0-smoothstep(.42,1.17,footprint));
	flake += .45*(fleck(floor(cell*.4))-.5)*(1.0-smoothstep(1.0,2.8,footprint));
	radial_aa = max(.001,length(fwidth(local_pos.yz))*.5);
	vec3 world_normal = mat3(INV_VIEW_MATRIX)*NORMAL;
	up = world_normal.y;
	reflection = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	// The light function below supplies the complete tinted response.
	ALBEDO = vec3(1.0);
}

void light() {
	float enamel = finish.x;
	float glass = finish.y;
	float rubber = finish.z;
	float steel = finish.w;
	float facing = max(0.0,dot(NORMAL,LIGHT));
	float sky = up*.5+.5;
	float sun = ATTENUATION*(.73*facing+.27*smoothstep(.01,.48,facing));
	vec3 fill = mix(vec3(.33,.40,.49),vec3(.79,.82,.87),sky);
	vec3 lit = pigment*(fill+vec3(.38,.30,.23)*sun);
	float edge = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	float spec = max(0.0,dot(NORMAL,normalize(LIGHT+VIEW)));
	float highlight = pow(spec,52.0)*ATTENUATION*smoothstep(0.0,.12,facing);

	// Snow, a dark treeline and the blue sky form a simple reflected horizon.
	float h = reflection.y;
	vec3 reflected = mix(vec3(.80,.89,1.0),vec3(.15,.27,.33),smoothstep(-.32,.02,h));
	reflected = mix(reflected,vec3(.75,.89,1.0),smoothstep(.05,.28,h));
	reflected = mix(reflected,vec3(.25,.50,.79),smoothstep(.25,.93,h));
	float gloss = .018+.032*enamel+.075*steel;
	lit += reflected*(gloss+edge*.16)*(.60+.40*sky);
	lit += vec3(1.0,.94,.82)*highlight*(.10+enamel*.20+steel*.43);
	lit += flake*(.036*enamel+.018*steel);
	if (!wheel && enamel>.5) {
		// The broad faces keep their flat normals; a slight crown in the
		// clear coat bends a strip of sky across the doors as the truck turns.
		float line = h+.33*(local_pos.y-.94)+.055*reflection.x;
		float glint = 1.0-smoothstep(.0,.14,abs(line+.23));
		float sweep = h+.13*local_pos.x+.08*local_pos.z+.14*reflection.z;
		float hood = 1.0-smoothstep(.0,.22,abs(sweep-.34));
		lit += vec3(.115,.094,.072)*mix(glint,hood,max(up,0.0))*(.52+.48*sun);
	}
	if (glass>.5) {
		float window = smoothstep(1.20,1.80,local_pos.y);
		lit = mix(pigment*vec3(.29,.40,.56),reflected,.065+.115*window+.32*edge);
		lit += vec3(.056,.122,.17)*window+highlight*.42;
	}
	if (!wheel && pigment.b>.83 && pigment.r>.96) {
		lit = vec3(1.0,.94,.76)+.05*up;
	}

	if (rubber>.5) {
		// Raised tread blocks, beveled shoulders and recessed rubber share
		// one mesh. Keep the grooves dark even when they face the sun.
		float radius = length(local_pos.yz);
		float block = smoothstep(.402,.422,radius);
		float bead = smoothstep(.255,.285,radius);
		float value = (.049+.09*sky+.095*sun+.05*block)*(.56+.44*bead);
		value += .055*edge+.017*flake+.07*pow(spec,12.0)*ATTENUATION*facing;
		// The sidewall rolls outward between the rim and shoulder.
		value += .037*(1.0-smoothstep(.0,.055,abs(radius-.322)));
		value -= .035*(1.0-smoothstep(.002,.006+radial_aa,abs(radius-.351)));
		value *= .66+.34*smoothstep(-.43,-.20,axle_height);
		lit = vec3(.83,.93,1.07)*value;
	} else if (wheel) {
		// Pressed wheel dish, raised lip and fasteners. All radial details
		// follow the spinning wheel, not the camera or the chassis.
		float radius = length(local_pos.yz);
		float detail = 1.0-smoothstep(.008,.027,radial_aa);
		float rim = 1.0-smoothstep(.002,.007+radial_aa,abs(radius-.181));
		float dish = smoothstep(.105,.175,radius);
		if (pigment.g>.7) {
			lit *= .65+.35*dish;
			lit += vec3(.19,.18,.16)*rim*detail;
			float a = atan(local_pos.z,local_pos.y);
			float sector = round(a*6.0/TAU)*TAU/6.0;
			vec2 stud = local_pos.yz-.142*vec2(cos(sector),sin(sector));
			float bolt = 1.0-smoothstep(.016-radial_aa,.016+radial_aa,length(stud));
			// Shade the stud in world space so its highlight stays on top.
			vec3 stud_offset = mat3(MODEL_MATRIX)*vec3(0.0,stud);
			float bevel = smoothstep(-.011,.011,stud_offset.y);
			vec3 metal = mix(vec3(.12,.16,.21),vec3(.77,.83,.87),bevel);
			lit = mix(lit,metal,bolt*detail);
		} else if (steel>.5) {
			lit *= .60+.40*smoothstep(.19,.238,radius);
			lit += .17*detail*(1.0-smoothstep(.003,.009+radial_aa,abs(radius-.234)));
		} else if (radius<.074) {
			float lip = 1.0-smoothstep(.002,.008+radial_aa,abs(radius-.059));
			lit += vec3(.12,.15,.19)*detail*lip*smoothstep(-.065,.04,axle_height);
		}
	}

	// Light accumulation is linear, including on the Mac GL renderer.
	DIFFUSE_LIGHT += pow(max(lit,vec3(0.0)),vec3(2.2));
}
