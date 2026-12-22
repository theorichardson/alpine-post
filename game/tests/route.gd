extends SceneTree

const Game = preload("res://main.gd")
const DT = 1.0/60
var game := Game.new()
var failures := 0

func check(ok: bool, description: String):
	if not ok:
		printerr("FAIL: ",description," at ",game.point," stage ",game.stage)
		failures += 1

func _initialize():
	call_deferred("run")

func simulate_fall():
	var lowest_up := 1.0
	var peak_spin := 0.0
	if not game.tumble:
		printerr("No handoff at ",game.point)
		return
	var initial := game.tumble.chassis.position
	var splashes := 0
	var hits := 0
	var scraped := false
	game.audio.muted = false
	for frame in 720:
		await physics_frame
		var voice := game.audio.voice
		var dry := not game.tumble.submerged
		game.drive(DT,false,false,0)
		if not game.tumble:
			break
		if voice!=game.audio.voice:
			hits += 1
			check(game.tumble.panel_contact,"tumble impacts require actual panel contact")
		scraped = scraped or game.audio.scrape.volume_linear>.001
		if dry and game.tumble.submerged and game.audio.water.playing:
			splashes += 1
		if game.tumble.settled<=Game.Tumble.SETTLE_TIME:
			check(not game.tumble.overturned and game.drops.is_empty(),"tumbling truck keeps its cargo")
		var body := game.tumble.chassis
		lowest_up = minf(lowest_up,body.basis.y.y)
		peak_spin = maxf(peak_spin,body.angular_velocity.length())
		if frame%60==0:
			print("  ",frame," body ",body.position," up ",body.basis.y.y," omega ",body.angular_velocity.length())
		if game.tumble.settled>.65:
			break
	print("Minimum up ",lowest_up," peak angular speed ",peak_spin," displacement ",initial.distance_to(game.body.global_position))
	check(peak_spin>.5 and lowest_up<-.8,"truck rotates past the side and onto its roof")
	if game.tumble:
		check(game.tumble.overturned and game.tumble.landed_inverted(),"only resting inverted needs recovery")
	else:
		check(game.rolls==0 and game.drops.is_empty(),"rolling back upright keeps cargo")
	if initial.y>10:
		check((hits>0 or scraped) and splashes==0,"ridge contacts produce strikes or glancing scrapes")
	else:
		check(splashes==1,"single splash on water entry even after inversion")
	game.audio.muted = true

func roof_landing():
	game.audio.muted = false
	# Use the flat bridge deck, away from the sloping ridge checkpoint.
	game.point = Vector2(3,-36)
	game._position_truck(DT,true)
	var pose := game.body.global_transform.translated_local(Game.Tumble.CENTER)
	game._release_chassis(pose,DT)
	game.tumble.chassis.transform = Transform3D(Basis(Vector3.BACK,PI),game.world.at(game.point,2))
	var hit := false
	for frame in 180:
		await physics_frame
		game.drive(DT,false,false,0)
		if not game.tumble or game.tumble.overturned:
			break
		hit = hit or (game.tumble.panel_contact and game.audio.hit_delay>0)
		check(game.drops.is_empty() and game.rolls==0,"a roof strike alone doesn't spill parcels")
	check(hit,"roof impact sounds before the truck settles")
	check(game.tumble!=null and game.tumble.overturned,"resting on the roof requires recovery")
	check(game.audio.cargo.playing,"spilled parcels slide across the bed")
	for frame in 10:
		await physics_frame
		game.drive(DT,false,false,0)
	check(game.rolls==1 and not game.clean,"a resting truck only spills once")
	game.audio.muted = true

func press_recover():
	var recover_key := InputEventKey.new()
	recover_key.keycode = KEY_R
	recover_key.pressed = true
	game._unhandled_key_input(recover_key)

func full_flip():
	game.start()
	game.speed = 4
	game.truck.position.y += 5
	var pose := game.body.global_transform.translated_local(Game.Tumble.CENTER)
	var previous := Transform3D(Basis(Vector3.BACK,-7*DT)*pose.basis,pose.origin+Vector3.BACK*4*DT)
	game._release_chassis(previous,DT)
	var inverted := false
	var spinning := true
	for frame in 180:
		await physics_frame
		var before := game.wheels.map(func(wheel): return wheel.basis)
		game.drive(DT,true,false,0)
		if not game.tumble:
			break
		for i in 4:
			spinning = spinning and not game.wheels[i].basis.is_equal_approx(before[i])
		if game.tumble.chassis.basis.y.y<-.95 and not inverted:
			inverted = true
			check(game.powered and game.audio.engine.pitch_scale>1.5,"throttle keeps the engine revving through inversion")
			press_recover()
			check(game.tumble!=null and game.drops.is_empty(),"R cannot interrupt an airborne flip")
			if not game.tumble:
				break
	check(inverted and spinning,"all four wheels spin through a full flip")
	check(not game.tumble and game.speed>3,"wheels-first flip carries forward speed through staggered contact")
	check(game.rolls==0 and game.clean and game.drops.is_empty(),"full flip keeps both deliveries and clean point")
	var before := game.speed
	game.drive(DT,true,false,0)
	check(game.speed>before,"throttle works immediately after a full rotation")
	game.start()

func snow_and_winch():
	var snow := game.world.terrain
	var seam := Vector2(4,-16)
	var original: float = snow.sample(seam)
	snow.compress(seam)
	check(snow.sample(seam)<original-.1,"snow rut lowers the tire contact")
	check(snow.packed_depth(seam)>.10,"cut persists on a tile boundary")
	check(snow.sample(seam+Vector2(.5,0))>=snow.elevations[snow._index(seam+Vector2(.5,0))],"no gouge beside tire")
	var packed: float = snow.sample(seam)
	snow.compress(seam)
	check(is_equal_approx(snow.sample(seam),packed),"repeated passes do not dig endlessly")
	for p in [Vector2(3,-34),Vector2(-8,-62)]:
		snow.compress(p)
		check(snow.packed_depth(p)==0,"bridge and lake have no snow ruts")
	game.recover()
	check(is_equal_approx(snow.sample(seam),packed),"checkpoint preserves snow")
	game.start()
	check(is_equal_approx(snow.sample(seam),original),"new run clears tracks")
	game.stage = 1
	game.checkpoint = game.world.course.gate_indices[4]
	game.gate = 5
	game.point = Vector2(69,-121)
	game.heading = 1.38
	game._position_truck(DT,true)
	var start := game.point
	for frame in 45:
		game.drive(DT,true,false,0)
	print("Steep start: slope=",game.suspension.pitch," unassisted speed=",game.speed)
	if game.vehicle=="Pickup":
		check(game.speed>.3,"pickup pulls away on the chute in normal gear")
	else:
		check(game.speed<.8,"normal gear stalls on the chute")
	for frame in 110:
		game.drive(DT,false,false,0,false,true)
	check(game.winch.pulling and game.winch.visible,"uphill snow anchor attached")
	check(game.point.distance_to(start)>2.4 and snow.sample(game.point)>snow.sample(start)+1,"winch advances stalled truck uphill")
	for frame in 180:
		game.drive(DT,false,false,0,false,true)
	check(not game.winch.pulling and game.winch.latched,"hook stops and requires release")
	game.drive(DT,false,false,0)
	check(not game.winch.latched and not game.winch.visible,"release clears line")
	game.start()
	check(game.guide==game.world.course.gates[0],"compass targets gate, not a trail sample")

func camera_framing():
	var initial := game.camera.transform
	initial.origin -= game.truck.position
	# Pass trees, the gorge and the ridge without steering or scouting.
	for p in [Vector2(-5,-16),Vector2(3,-36),Vector2(148,-127)]:
		game.point = p
		game._position_truck(DT,true)
		game.risk = .95
		game._follow(1.0)
		var relative := game.camera.transform
		relative.origin -= game.truck.position
		check(relative.is_equal_approx(initial),"scenery and tip risk cannot move the camera boom")
	game.recover()

func drive_sound():
	var audio := game.audio
	audio.muted = false
	game.speed = 3
	game.suspension.pitch = 0
	for i in 120:
		audio.update(DT,true,game)
	var coast := audio.engine.pitch_scale
	game.powered = true
	for i in 180:
		audio.update(DT,true,game)
	var flat := audio.engine.pitch_scale
	var flat_gain := audio.intake.volume_linear
	game.suspension.pitch = .6
	for i in 90:
		audio.update(DT,true,game)
	check(flat>coast and audio.engine.pitch_scale>flat+.4,"revs respond to throttle and grade at the same speed")
	check(audio.intake.volume_linear>flat_gain*2,"climbing brings out the intake")
	game.recover()
	for i in 180:
		audio.update(DT,true,game)
	check(audio.surface.volume_linear<.001,"tire noise fades to silence at rest")
	game.powered = true
	game.speed = game.stats.top_speed
	for i in 90:
		audio.update(DT,true,game)
	var initial := audio.engine.pitch_scale
	for i in 180:
		audio.update(DT,true,game)
	check(audio.engine.pitch_scale>initial+.2,"engine keeps winding up at sustained speed")
	# Hold the chassis aloft while sampling keyboard taps, sustained gas and lift.
	game.recover()
	game.truck.position.y += 5
	var pose := game.body.global_transform.translated_local(Game.Tumble.CENTER)
	game._release_chassis(pose.translated(Vector3.UP*DT),DT)
	for i in 90:
		game.drive(DT,false,false,0)
		audio.update(DT,true,game)
	var idle := audio.engine.pitch_scale
	check(not game.powered and idle<1.0,"a tumble alone doesn't open the throttle")
	for i in 12:
		game.drive(DT,true,false,0)
		audio.update(DT,true,game)
	var tap := audio.engine.pitch_scale
	var tap_gain := audio.intake.volume_linear
	for i in 60:
		game.drive(DT,true,false,0)
		audio.update(DT,true,game)
	var held := audio.engine.pitch_scale
	check(tap>idle+.2 and held>tap+1 and audio.intake.volume_linear>tap_gain,"a tap revs less than sustained throttle in midair")
	for i in 24:
		game.drive(DT,false,false,0)
		audio.update(DT,true,game)
	check(game.tumble!=null and game.wheel_speed>0 and audio.engine.pitch_scale<held-1 and audio.intake.volume_linear<tap_gain,"lifting quiets the engine while the wheels coast")
	audio.muted = true
	for i in 10:
		audio.update(DT,true,game)
	for player in [audio.engine,audio.intake,audio.surface]:
		check(player.volume_linear<.001,"mute silences all driving layers")
	game.recover()

func damage_sound():
	var audio := game.audio
	audio.muted = false
	for key in audio.clips:
		var data := audio.clips[key].data
		check(data.size()>10000 and data.count(0)<data.size()*.9,"audible generated clip: "+str(key))
	audio.impact(&"wood",1.4)
	check(audio.hit_delay==0,"light brush stays quiet")
	audio.impact(&"wood",3)
	var first := audio.voice
	var light: float = audio.strikes[first].volume_linear
	check(not audio.chassis[first].playing,"moderate knock has no metal layer")
	audio.impact(&"wood",3)
	check(audio.voice==first,"persistent contact suppressed")
	audio.impact(&"wood",8)
	var heavy: AudioStreamPlayer = audio.chassis[audio.voice]
	check(audio.voice!=first and heavy.stream==audio.clips[&"dent"] and audio.strikes[audio.voice].volume_linear>light*2,"hard strike adds frame resonance")
	game.recover()
	game.point = Vector2(4,-6.7)
	game.heading = 0
	game.speed = 8
	game._position_truck(DT,true)
	game.drive(DT,true,false,0)
	check(audio.hit_delay>0 and audio.strikes[audio.voice].stream==audio.clips[&"wood"],"collision with a tree strikes wood")
	check(game.blocked_by!=null and not game.clean and game.speed<.1,"head-on collision explains the stop")
	var contact_voice := audio.voice
	for i in 60:
		game.drive(DT,true,false,0)
		audio.update(DT,true,game)
	check(audio.voice==contact_voice and game.blocked_by!=null,"no repeated knocks while pushing a tree")
	game.drive(DT,false,true,0)
	check(not game.blocked_by and game.speed<0,"reverse frees the truck")
	audio.spill(0)
	check(not audio.cargo.playing,"empty bed stays quiet")
	game.start()
	game.speed = 6
	game.suspension.heave -= .2
	game.suspension.velocity.x = -6
	game.drive(DT,false,false,0)
	check(game.clean and audio.hit_delay==0 and game.speed>5.8,"spring compression cannot smack or cut speed")
	# Drop the same inverted cab onto the actual collision patch each time.
	var sites := {&"snow":Vector2.ZERO, &"ice":Vector2(-8,-62), &"wood":Vector2(3,-36),
		&"powder":Vector2(79,4), &"rock":Vector2(69,-120)}
	for key in sites:
		game.start()
		game.point = sites[key]
		game._position_truck(DT,true)
		game.tumble = Game.Tumble.new()
		game.add_child(game.tumble)
		game.tumble.launch(game,Vector3(1,-4,0),Vector3.ZERO)
		game.tumble.chassis.transform = Transform3D(Basis(Vector3.BACK,PI),game.world.at(game.point,2))
		game.tumble.overturned = true
		var hit := false
		var dragged := false
		for frame in 50:
			await physics_frame
			game.drive(DT,false,false,0)
			if audio.hit_delay>0:
				hit = hit or audio.strikes[audio.voice].stream==audio.clips[key]
			dragged = dragged or audio.scrape.volume_linear>.001
		check(hit,"roof impact on "+str(key))
		check(dragged,"body scrape on "+str(key))
	audio.splash(10)
	audio.spill(2)
	audio.muted = true
	check(audio.scrape.volume_linear==0 and not audio.water.playing and not audio.cargo.playing,"mute cuts slide, splash and spill")
	for player in audio.chassis+audio.strikes:
		check(not player.playing,"mute stops impacts")
	var silent_voice := audio.voice
	audio.impact(&"metal",9)
	check(audio.voice==silent_voice,"mute ignores new hits")
	game.start()

func landings():
	game.start()
	game.audio.muted = false
	game.speed = 6
	game.suspension.heave += 1.25
	game._position_truck(DT)
	for i in 90:
		game.drive(DT,false,true,0)
		if game.suspension.contacts:
			break
		check(is_equal_approx(game.speed,6),"no braking without contact")
	check(game.suspension.contacts>0 and game.speed>5.9 and game.clean,"land on springs without speed penalty")
	check(game.audio.landing_swish>0 and game.audio.hit_delay==0,"landing swells rolling sound without a strike")
	game.start()
	game.speed = 6
	game.tumble = Game.Tumble.new()
	game.add_child(game.tumble)
	game.tumble.launch(game,Vector3(0,-1,-6),Vector3.ZERO)
	game.tumble.chassis.position.y += .55
	for frame in 60:
		await physics_frame
		game.drive(DT,true,false,0)
		if not game.tumble:
			print("Landed frame ",frame," forward speed ",game.speed)
			break
	check(not game.tumble and game.speed>5.3,"moving rigid-body landing preserves rolling speed")
	check(game.drops.is_empty() and game.rolls==0 and game.clean,"upright landing keeps cargo and clean point")
	var before := game.speed
	game.drive(DT,true,false,0)
	check(game.speed>before,"throttle works immediately after landing")
	game.start()
	game.tumble = Game.Tumble.new()
	game.add_child(game.tumble)
	game.tumble.launch(game,Vector3.ZERO,Vector3.ZERO)
	game.tumble.chassis.rotation.z = deg_to_rad(87)
	game.drive(DT,false,false,0)
	check(not game.tumble.overturned and game.drops.is_empty(),"near-sideways isn't inverted")
	game.tumble.settled = .5
	game.drive(DT,false,false,0)
	check(not game.tumble and game.rolls==0,"non-inverted side rest returns control without recovery")
	game.start()
	game.tumble = Game.Tumble.new()
	game.add_child(game.tumble)
	game.tumble.launch(game,Vector3.ZERO,Vector3.ZERO)
	game.tumble.chassis.position = Vector3(10,-4.9,-36)
	for frame in 85:
		game.drive(DT,false,false,0)
		if not game.tumble:
			break
	check(not game.tumble and game.point==Vector2.ZERO and game.drops.is_empty() and game.rolls==0,"upright water rescue is automatic and keeps both parcels")
	game.start()
	game.audio.muted = true

func suspension_response():
	# Use the level bridge deck to isolate body roll from terrain camber.
	game.point = Vector2(3,-36)
	game.heading = 0
	game._position_truck(DT,true)
	var s := game.suspension
	for i in 24:
		game._position_truck(DT,false,5)
	check(s.roll>.06 and s.contacts==4 and game.lift_angle==0,"cab leans before wheels leave the ground")
	check(s.travel[0]>.05 and s.travel[1]<-.05,"outside spring loads while inside spring extends")
	check(game.shocks[1].spring.scale.y>game.shocks[0].spring.scale.y+.09,"visible coil travel follows the load")
	check(absf(game.wheels[1].global_position.y-game.wheels[0].global_position.y)<.01,"tires stay level under body roll")
	game._position_truck(DT,true)
	# Release the steering at the same amount of wheel lift on each chassis.
	for i in 45:
		game._position_truck(DT,false,11)
		if s.contacts==2 and game.wheels[1].global_position.y>game.wheels[0].global_position.y+.02:
			break
	check(s.contacts==2 and game.wheels[1].global_position.y>game.wheels[0].global_position.y+.02,"inside tires lift after droop runs out")
	var peak := game.lift_angle
	for i in 90:
		game._position_truck(DT)
		peak = maxf(peak,game.lift_angle)
	check(peak<Game.RELEASE_ANGLE and game.lift_angle==0 and s.contacts==4,"straightening after lift saves the truck")
	check(game.rolls==0 and game.drops.is_empty(),"recoverable tip does not spill parcels")
	game.recover()

func run():
	root.add_child(game)
	game.set_physics_process(false)
	game.audio.muted = true
	for key in OS.get_cmdline_user_args():
		if key in Game.Fleet.MODELS:
			game.select_vehicle(key)
			check(game.vehicle==key,"vehicle selected")
	game.action()
	check(game.mode==Game.Mode.DRIVING,"start")
	snow_and_winch()
	camera_framing()
	drive_sound()
	await damage_sound()
	await landings()
	await full_flip()
	suspension_response()
	for frame in 90:
		game.drive(DT,false,true,0)
	check(game.speed < -3,"reverse")
	game.point = game.world.course.stops[1]
	game.speed = 0
	game._check_stop(1)
	check(game.stage==0,"lookout cannot be first")
	game.recover()
	check(game.point==Vector2.ZERO and game.speed==0,"initial recovery")
	game.point = game.world.course.stops[0]
	game._check_stop(1)
	check(game.stage==0,"must clear gates before delivery")
	game.gate = game.world.course.ends[0]
	game._position_truck(DT,true)
	game.speed = 3
	for frame in 75:
		game.drive(DT,false,true,0)
	check(game.stage==1 and game.speed==0,"holding brake completes delivery without reversing")
	game.drive(DT,false,false,0)
	for frame in 45:
		game.drive(DT,false,true,0)
	check(game.speed<0,"reverse after releasing delivery brake")
	game.start()
	for frame in 240:
		game.drive(DT,true,false,0)
	check(game.gate==0,"straight-line driving misses the first bend")
	# Drive out over the exposed ridge without injecting a roll state.
	game.start()
	game.stage = 1
	game.parcels[0].visible = false
	game.gate = 6
	game.checkpoint = game.world.course.gate_indices[5]
	game.recover()
	# Approach the eastern edge at a shallow angle with the left tires downhill.
	game.point = Vector2(148,-127)
	game.heading = PI-.29
	game._position_truck(DT,true)
	var peak_risk := 0.0
	for frame in 180:
		game.drive(DT,true,false,0)
		peak_risk = maxf(peak_risk,game.risk)
		if game.tumble:
			break
	print("Ridge edge: peak risk ",peak_risk)
	check(game.tumble!=null and game.drops.is_empty(),"handoff preserves cargo until the truck actually rolls")
	check(game.tumble.chassis.angular_velocity.length()>.2,"slow tip keeps its angular momentum at release")
	await simulate_fall()
	if not game.tumble:
		game.recover()
		await roof_landing()
	check(game.rolls==1 and game.drops.size()==1 and game.drops[0].id==1,"roof landing only spills the remaining parcel")
	game.start()
	check(game.drops.is_empty() and game.rolls==0,"restarting clears spilled parcels")
	game.point = game.world.course.gates[0]
	game._check_gate()
	game.recover()
	check(game.gate==1 and game.point==game.world.course.gates[0],"gate checkpoint")
	game._check_gate()
	check(game.gate==1,"same gate cannot count twice")
	game.suspension.heave += .6
	game._position_truck(DT)
	check(game.suspension.contacts==0,"droop limit and loss of traction")
	for i in 120:
		game._position_truck(DT)
	check(game.suspension.contacts>=3 and absf(game.suspension.velocity.x)<.1,"springs settle after drop")
	game.point = Vector2(3,-36)
	game.heading = PI*.5
	game._position_truck(DT,true)
	for frame in 90:
		game.drive(DT,true,false,0)
		if game.tumble:
			break
	await simulate_fall()
	if game.tumble:
		check(game.tumble.overturned and game.tumble.submerged,"inverted gorge landing needs recovery")
	else:
		check(game.point==game.world.course.gates[0] and game.drops.is_empty(),"upright gorge landing tows back with cargo")
		await roof_landing()
	check(game.rolls==1 and game.drops.size()==2,"roof landing spills both parcels")
	check(game.parcels[0].mesh!=game.parcels[1].mesh,"deliveries have distinct cargo models")
	for drop in game.drops:
		check(drop.mesh.mesh==game.parcels[drop.id].mesh,"spilled cargo keeps its delivery model")
	press_recover()
	check(game.point==game.world.course.gates[0] and not game.tumble,"overturn recovery")
	check(game.drops.size()==2 and not game.parcels[0].visible,"reset cannot restore cargo")
	game.point = game.world.course.gates[1]
	game._check_gate()
	check(game.gate==1,"cannot progress with lost cargo")
	game.recover()
	var index := game.checkpoint
	for frame in 1200:
		if game.drops.is_empty():
			break
		var path := game.world.course.road
		while index<game.world.course.gate_indices[1] and game.point.distance_squared_to(path[index+1])<game.point.distance_squared_to(path[index]):
			index += 1
		var error := game.forward(game.heading).angle_to(path[index+2]-game.point)
		var brake := game.point.distance_to(game.target_point())<1.5
		game.drive(DT,not brake,brake,clampf(error*2.1,-1,1),true)
	check(game.drops.is_empty() and game.parcels[0].visible and game.parcels[1].visible,"cargo recovered")
	game.point = game.world.course.gates[1]
	game._check_gate()
	check(game.clean_gates==1 and game.gate==2,"dirty gate keeps progress without a clean point")
	for short in [false,true]:
		game.start()
		follow_route(short)
		check(game.mode==Game.Mode.FINISHED,"return and complete")
		check(not game.parcels[0].visible and not game.parcels[1].visible,"empty truck")
		game.action()
		check(game.stage==0 and game.gate==0 and game.clean_gates==0 and game.parcels[0].visible and game.parcels[1].visible,"replay")
	game.stage = 1
	game.gate = 4
	game.checkpoint = game.world.course.stations[0]
	game.parcels[0].visible = false
	for i in [game.world.course.fork_index+12,game.world.course.join_index-1]:
		game.point = game.world.course.road[i]
		game.speed = 7
		game.recover()
		check(game.point==game.world.course.stops[0] and game.stage==1 and game.speed==0 and not game.parcels[0].visible,"delivery checkpoint")
	game.point = game.world.course.shortcut[32]
	game.recover()
	check(game.point==game.world.course.stops[0],"shortcut recovery")
	game.audio.stop_loops()
	await create_timer(.16).timeout
	print("Failures: ",failures)
	quit(1 if failures else 0)

func follow_route(short: bool):
	var w := game.world.course
	var path := w.road
	if short:
		path = path.slice(0,w.fork_index)+w.shortcut+path.slice(w.join_index+1)
	var i := 0
	var lake_seen := false
	var glaze_seen := false
	var bridge_seen := false
	var powder_seen := false
	var fork_seen := false
	var last_stage := 0
	var worst := 0.0
	var travel := 0.0
	var idle := 0
	var last_index := -1
	for frame in 21000:
		# Pure pursuit uses only throttle, steering and braking, never warping the truck.
		while i+1<path.size() and game.point.distance_squared_to(path[i+1])<game.point.distance_squared_to(path[i]):
			i += 1
		idle = idle+1 if last_index==i else 0
		last_index = i
		if idle>300:
			print("Stopped at path index ",i," gate ",game.gate," pos ",game.point," target ",game.target_point()," speed ",game.speed)
			break
		var dist := game.point.distance_to(w.stops[game.stage])
		var target := path[mini(i+2,path.size()-1)]
		var error := game.forward(game.heading).angle_to(target-game.point)
		var desired := minf(3.1,sqrt(maxf(0,dist-1.6)*9))
		var turn := clampf(error*2.1,-1,1)
		game.drive(DT,game.speed<desired-.03,game.speed>desired+.45,turn,true)
		if game.tumble:
			print("Unexpected rollover near ",path[i]," position ",game.point," slope ",game.suspension.pitch," roll ",game.suspension.roll," wheel elevations ",game.suspension.previous)
			break
		travel = maxf(travel,game.suspension.travel[0]-game.suspension.travel[1])
		if game.icy:
			if w.basin(game.point)<1.1:
				lake_seen = true
			else:
				glaze_seen = true
		bridge_seen = bridge_seen or game.world.terrain.bridge(game.point)
		powder_seen = powder_seen or game.powder
		fork_seen = fork_seen or game.on_shortcut
		worst = maxf(worst,game.point.distance_to(path[i]))
		if game.stage!=last_stage:
			check(not game.parcels[last_stage].visible,"parcel removed on delivery")
			last_stage = game.stage
		if game.mode==Game.Mode.FINISHED:
			break
	check(lake_seen==w.has_lake and bridge_seen==w.has_bridge,"only the surveyed crossings are present")
	var glaze_expected := w.sections.any(func(s): return s.kind==w.Hazard.ICE and (not short or s.index<w.fork_index or s.index>w.join_index))
	check(glaze_seen==glaze_expected,"road ice on the selected branch")
	if not short:
		check(powder_seen,"crossed the powder fields")
	check(game.rolls==0,"stable crawl")
	check(fork_seen==short,"correct fork chosen")
	check(game.gate==w.gates.size() and game.clean_gates==game.gate,"all trail gates clean")
	check(travel>.14,"independent front suspension articulation")
	check(worst<4.5,"stayed on road")
	print("Short route: ",short," drive seconds: ",snappedf(game.time_driving,.1)," max deviation: ",snappedf(worst,.01)," travel difference: ",travel," clean gates: ",game.clean_gates)
