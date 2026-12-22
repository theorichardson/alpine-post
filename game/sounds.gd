extends Node

const RATE = 22050
var engine := AudioStreamPlayer.new()
var intake := AudioStreamPlayer.new()
var surface := AudioStreamPlayer.new()
var bell := AudioStreamPlayer.new()
var flag := AudioStreamPlayer.new()
var scrape := AudioStreamPlayer.new()
var water := AudioStreamPlayer.new()
var cargo := AudioStreamPlayer.new()
var chassis := [AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var strikes := [AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var clips: Dictionary[StringName,AudioStreamWAV] = {}
var variation := RandomNumberGenerator.new()
var voice := 0
var hit_delay := 0.0
var last_hit := 0.0
var scrape_gain := 0.0
var muted := false:
	set(value):
		muted = value
		if muted:
			bell.stop()
			flag.stop()
			reset_impacts()
var revs := .86
var wind_up := 0.0
var load_amount := 0.0
var road_gain := 0.0
var landing_swish := 0.0
var mix_gain := 0.0

func _ready():
	var rng := RandomNumberGenerator.new()
	rng.seed = 214
	var motor := PackedFloat32Array()
	var growl := PackedFloat32Array()
	var grit := PackedFloat32Array()
	var melody := PackedFloat32Array()
	var note := PackedFloat32Array()
	var low := 0.0
	var mid := 0.0
	var hiss := 0.0
	for i in RATE*2:
		var t := float(i)/RATE
		# Three firings per revolution. Both layers share a crank, with a
		# little unevenness over the six cylinders' two-revolution cycle.
		var crank := TAU*16*t + .045*sin(TAU*2.5*t) + .022*sin(TAU*5*t)
		var pulse := 3*crank + .13*sin(crank*.5) + .06*sin(crank*1.5)
		var firing := .88+.08*sin(crank)+.04*sin(crank*1.5)
		motor.append(firing*(.43*sin(pulse)+.19*sin(2*pulse+.45)+.10*sin(crank*1.5)))
		# Only the noise needs feathering: the tonal components loop in phase.
		var edge := smoothstep(0,.025,minf(t,2.0-t))
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,.055)
		mid = lerpf(mid,noise,.23)
		hiss = lerpf(hiss,rng.randf_range(-1,1),.46)
		var breath := (mid-low)*edge*(.68+.32*sin(pulse))
		growl.append(.26*sin(1.5*pulse)+.14*sin(3*pulse+.8)+.08*sin(4*pulse)+.38*breath)
		# A continuous wash of displaced snow, with slow changes in texture.
		grit.append(edge*(.94*low+.26*mid+.095*hiss)*(.82+.12*sin(TAU*t)+.06*sin(TAU*2.5*t)))
		if t>=1.0:
			continue
		if t<.32:
			note.append(.11*sin(TAU*t*784)*smoothstep(0,.038,t)*exp(-14*t)*smoothstep(0,.04,.32-t))
		var chord := 0.0
		for j in 3:
			var dt := t-j*.12
			if dt>0:
				chord += .20*smoothstep(0,.028,dt)*exp(-6*dt)*sin(TAU*dt*[523.25,659.25,783.99][j])
		melody.append(chord*smoothstep(0,.06,1.0-t))
	for player in [engine,intake,surface,bell,flag,scrape,water,cargo]+chassis+strikes:
		add_child(player)
	engine.stream = _clip(motor,true)
	intake.stream = _clip(growl,true)
	surface.stream = _clip(grit,true)
	bell.stream = _clip(melody,false)
	flag.stream = _clip(note,false)
	_build_impacts(rng)
	for player in [engine,intake,surface,scrape]:
		player.volume_linear = 0
		if DisplayServer.get_name()!="headless":
			player.play()

func _build_impacts(rng: RandomNumberGenerator):
	# Only body collisions use these clips. Tire contact stays in the road bed.
	var samples := {}
	for key in [&"dent",&"snow",&"powder",&"wood",&"rock",&"metal",&"ice",&"water",&"scrape",&"cargo"]:
		samples[key] = PackedFloat32Array()
	var low := 0.0
	var mid := 0.0
	var grain := 0.0
	for i in RATE:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,.047)
		mid = lerpf(mid,noise,.31)
		grain = lerpf(grain,rng.randf_range(-1,1),.008)
		var grit := mid-low
		var treble := noise-mid
		var edge := smoothstep(0,.018,t)*smoothstep(0,.08,1-t)
		var spray := (1.55*low+.64*grit+.22*treble)*(.8+3*grain)
		samples[&"water"].append(edge*(spray*smoothstep(0,.043,t)*exp(-3.5*t)+1.5*low*exp(-14*t)))
		var rasp := (.38*low+.45*grit+.066*treble)*(.72+2*grain+.09*sin(TAU*13*t))
		samples[&"scrape"].append(rasp*smoothstep(0,.025,minf(t,1-t)))
		if t>=.48:
			continue
		var attack := edge*smoothstep(0,.04,.48-t)
		var frame := .45*sin(TAU*(58*t+.39*(1-exp(-32*t))))+.18*sin(TAU*113*t)
		samples[&"dent"].append(attack*(frame+.52*low+.20*grit)*exp(-13*t))
		var slide := (.73*mid+.08*treble)*(.75+.24*sin(TAU*9*t))
		samples[&"cargo"].append(attack*slide*smoothstep(0,.06,t)*exp(-5*t))
		var puff := (1.38*low+.34*grit)*(.86+2*grain)
		samples[&"snow"].append(attack*puff*smoothstep(0,.035,t)*exp(-8*t))
		samples[&"powder"].append(attack*puff*smoothstep(0,.065,t)*exp(-5*t))
		var plank := .34*sin(TAU*104*t)+.14*sin(TAU*221*t)+.06*sin(TAU*397*t)
		samples[&"wood"].append(attack*(plank+.54*mid)*exp(-15*t))
		var clang := .19*sin(TAU*317*t)+.13*sin(TAU*753*t)+.07*sin(TAU*1231*t)
		samples[&"metal"].append(attack*(clang+.47*grit)*exp(-10*t))
		samples[&"rock"].append(attack*(.88*low+.62*grit)*exp(-11*t))
		var frost := .12*sin(TAU*846*t)+.07*sin(TAU*1331*t)
		samples[&"ice"].append(attack*(.51*grit+frost)*exp(-9*t))
	for key in samples:
		clips[key] = _clip(samples[key],key==&"scrape")
	scrape.stream = clips[&"scrape"]
	water.stream = clips[&"water"]
	cargo.stream = clips[&"cargo"]

func stop_loops():
	for player in [engine,intake,surface,scrape]:
		player.stop()
	reset_impacts()

func _clip(samples: PackedFloat32Array, repeating: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	var bytes := PackedByteArray()
	bytes.resize(samples.size()*2)
	for i in samples.size():
		bytes.encode_s16(i*2,int(clampf(samples[i],-1,1)*32760))
	wav.data = bytes
	if repeating:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav

func update(dt: float, active: bool, drive):
	var audible := active and not muted
	mix_gain = move_toward(mix_gain,1.0 if audible else 0.0,dt*12)
	if active:
		hit_delay = maxf(0,hit_delay-dt)
		_motor(dt,drive)
		_tires(dt,drive)
	elif last_hit>0 or water.playing or cargo.playing or landing_swish>0:
		reset_impacts()
	_scraping(dt,drive.tumble if audible else null)
	engine.pitch_scale = revs
	intake.pitch_scale = revs
	engine.volume_linear = mix_gain*(.064+.018*revs+.025*load_amount)
	intake.volume_linear = mix_gain*.18*load_amount
	surface.volume_linear = mix_gain*road_gain

func _motor(dt: float, drive):
	var unloaded: bool = drive.wheels_unloaded()
	var speed := absf(drive.wheel_speed if unloaded else drive.speed)
	var geared := minf(speed/drive.stats.top_speed,1.0)
	if drive.speed<0:
		geared = minf(speed/4.6,1.0)*.62
	elif drive.crawling:
		geared = minf(speed/3.05,1.0)*.70
	var demand := 0.0
	if unloaded:
		# A tap blips the intake. Sustained throttle winds the engine up,
		# while the tires can keep coasting after the driver lifts.
		demand = .34+.66*wind_up if drive.powered else 0.0
	elif drive.powered:
		var grade := maxf(0,-drive.suspension.pitch if drive.speed<0 else drive.suspension.pitch)
		var resistance: float = grade*1.5 + drive.fresh_snow*.65 + (.22 if drive.powder else 0.0)
		var stalled := (1.0-smoothstep(.1,1.6,speed))*(1.0-smoothstep(.3,2,absf(drive.acceleration)))
		var strain := 1.0 if drive.winch.pulling else clampf(maxf(stalled,resistance),0,1)
		demand = .34+.66*strain
	load_amount = lerpf(load_amount,demand,1-exp(-dt*7))
	# Keep building revs after road speed levels off; let the engine unwind on lift.
	var target := .55+.45*geared if drive.powered else 0.0
	var response := .62 if drive.powered else 2.8
	if unloaded:
		response = 1.9 if drive.powered else 5.0
		geared *= .25+.75*wind_up
	wind_up = lerpf(wind_up,target,1-exp(-dt*response))
	var pitch := .86+1.22*geared+.86*wind_up+load_amount
	revs = lerpf(revs,pitch,1-exp(-dt*(8 if unloaded else 4)))

func _tires(dt: float, drive):
	var speed := clampf(absf(drive.speed)/9.3,0,1)
	var contact: float = 0.0 if drive.tumble else drive.suspension.contacts*.25
	var roughness := smoothstep(.15,2.5,absf(drive.suspension.velocity.x))
	var texture := .68 if drive.powder else (1.15 if drive.icy else .91)
	var gain := .17 if drive.powder else (.055 if drive.icy else .11)
	if drive.world.terrain.bridge(drive.point):
		texture = .49
		gain = .09
	# A landing swells the running texture rather than restarting an impact sample.
	var target := (sqrt(speed)*(gain+.038*roughness)+landing_swish)*contact
	landing_swish *= exp(-dt*5.5)
	road_gain = lerpf(road_gain,target,1-exp(-dt*(14 if contact==0 or landing_swish>.01 else 7)))
	surface.pitch_scale = lerpf(surface.pitch_scale,texture+.34*speed,1-exp(-dt*5))

func touchdown(descent: float):
	if not muted:
		landing_swish = maxf(landing_swish,.19*smoothstep(1.3,7.5,descent))

func reset_impacts():
	for player in chassis+strikes:
		player.stop()
	water.stop()
	cargo.stop()
	hit_delay = 0
	last_hit = 0
	landing_swish = 0
	scrape_gain = 0
	scrape.volume_linear = 0

func impact(material: StringName, speed: float):
	if muted or speed<2.2 or (hit_delay>0 and speed<last_hit*1.8):
		return
	hit_delay = .32
	last_hit = speed
	voice = 1-voice
	var force := smoothstep(2.2,9.0,speed)
	var gain := .045+.24*sqrt(force)
	var soft := material==&"powder" or material==&"snow"
	var body: AudioStreamPlayer = chassis[voice]
	if speed>4.4 and not soft:
		body.stream = clips[&"dent"]
		body.pitch_scale = 1.04-.22*force
		body.volume_linear = gain*.52
		body.play()
	var strike: AudioStreamPlayer = strikes[voice]
	strike.stream = clips[material]
	strike.pitch_scale = 1.02-.14*force
	strike.volume_linear = gain
	strike.play()

func splash(speed: float):
	if not muted:
		water.volume_linear = .42+.3*smoothstep(1,12,speed)
		water.pitch_scale = variation.randf_range(.87,1.0)
		water.play()

func spill(count: int):
	if not muted and count>0:
		cargo.volume_linear = .25 if count==1 else .34
		cargo.pitch_scale = variation.randf_range(.93,1.08)
		cargo.play()

func _scraping(dt: float, tumble):
	var target := 0.0
	if tumble and tumble.scrape_speed>.35:
		var speed := smoothstep(.35,7,tumble.scrape_speed)
		var texture := 1.0
		match tumble.scrape_surface:
			&"powder": texture = .32
			&"snow": texture = .51
			&"wood": texture = .72
			&"ice": texture = 1.52
			&"metal": texture = 1.24
		scrape.pitch_scale = lerpf(scrape.pitch_scale,texture*(.78+.51*speed),1-exp(-dt*18))
		target = sqrt(speed)*(.18 if texture<.6 else .33)
	scrape_gain = lerpf(scrape_gain,target,1-exp(-dt*18))
	scrape.volume_linear = mix_gain*scrape_gain

func ding():
	if not muted:
		bell.play()

func checkpoint(clean: bool):
	if not muted:
		flag.pitch_scale = 1.15 if clean else .83
		flag.play()
