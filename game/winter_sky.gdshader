shader_type sky;

float cloud(vec2 p) {
	return sin(p.x + sin(p.y*.77))*.54 + sin(p.x*2.15-p.y*.57)*.29 + cos(p.x*3.84+p.y*1.17)*.17;
}

void sky() {
	float h = max(EYEDIR.y,0.0);
	vec3 sun_dir = LIGHT0_DIRECTION;
	float sunward = max(dot(EYEDIR,sun_dir),0.0);
	vec3 horizon = mix(vec3(.64,.69,.79),vec3(.98,.77,.58),pow(sunward,5.0));
	vec3 pigment = mix(horizon,vec3(.26,.46,.66),smoothstep(0.0,.76,pow(h,.61)));
	vec2 cloud_uv = EYEDIR.xz / (h+.29);
	float streak = cloud(vec2(cloud_uv.x*7.0+cloud_uv.y*5.0,cloud_uv.y*1.9));
	float cloud_cover = smoothstep(.54,.91,streak)*smoothstep(.08,.30,h)*(1.0-smoothstep(.43,.88,h));
	pigment = mix(pigment,mix(vec3(.74,.80,.89),vec3(1.0,.83,.66),pow(sunward,3.0)),cloud_cover*.45);
	float disc = smoothstep(.99960,.99985,sunward);
	pigment = mix(pigment,vec3(1.0,.93,.75),clamp(disc+pow(sunward,45.0)*.24,0.0,1.0));
	// The sky shader's display palette is authored for GL Compatibility.
	COLOR = pigment;
}
