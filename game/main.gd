extends Node3D

const Fleet = preload("res://fleet.gd")
const Valley = preload("res://valley.gd")
const Routes = preload("res://routes.gd")
const Course = preload("res://course.gd")
const Hud = preload("res://hud.gd")
const Sounds = preload("res://sounds.gd")
const Tumble = preload("res://tumble.gd")
const Coilover = preload("res://coilover.gd")
const RELEASE_ANGLE := .29
enum Mode { TITLE, DRIVING, PAUSED, FINISHED, LOADING }
const NAMES = ["Creek Cabin", "Ridge Lookout", "Alpine Post Depot"]
const DELIVERY_TIME = .55
var mode := Mode.TITLE
var world := Valley.new()
var classic := Valley.frostline()
var generated: Course
var selected := classic
var vehicle := "Truck"
var stats: Dictionary = Fleet.MODELS[vehicle]
var truck := Node3D.new()
var body: MeshInstance3D
var wheels: Array[MeshInstance3D] = []
var parcels: Array[MeshInstance3D] = []
var camera := Camera3D.new()
var first_person := false
var cabin := preload("res://cabin.gd").new()
var hud := Hud.new()
var audio := Sounds.new()
var point := Vector2.ZERO
var heading := 0.0
var speed := 0.0
var powered := false
var steering := 0.0
var slip := 0.0
var wheel_spin := 0.0
var wheel_speed := 0.0
var stage := 0
var hold := 0.0
var reverse_delay := 0.0
var delivery_brake := false
var powder := false
var icy := false
var winch := preload("res://winch.gd").new()
var fresh_snow := 0.0
var last_cut := Vector2.INF
var camera_yaw := 0.0
var camera_height := 0.0
var scout := 0.0
var snow := CPUParticles3D.new()
var suspension := preload("res://suspension.gd").new()
var shocks: Array[Coilover] = []
var crawling := false
var gate := 0
var checkpoint := 0
var clean_gates := 0
var drops: Array[Dictionary] = []
var tumble: Tumble
var lift_angle := 0.0
var lift_rate := 0.0
var saved_line: Array[Vector2] = []
var crash_focus := Vector3.ZERO
var crash_camera := Vector3.ZERO
var crash_azimuth := 0.0
var crash_goal := 0.0
var risk := 0.0
var rolls := 0
var clean := true
var airtime := 0.0
var blocked_by: Valley.Solid
var blocked_reverse := false
var acceleration := 0.0
var cargo_bounce := 0.0
var cargo_velocity := 0.0
var time_driving := 0.0
var notice := ""
var notice_left := 0.0
var guide := Vector2.ZERO
var on_shortcut := false
var spray: Array[CPUParticles3D] = []

func _ready():
	add_child(world)
	world.build(classic)
	add_child(audio)
	add_child(truck)
	add_child(winch)
	winch.build(world)
	body = world.model_instance(vehicle,truck)
	body.add_child(cabin)
	cabin.fit(vehicle)
	for corner in suspension.CORNERS:
		wheels.append(world.model_instance("Wheel",truck))
		var shock := Coilover.new()
		truck.add_child(shock)
		shock.build(world,corner)
		shocks.append(shock)
	for i in world.CARGO.size():
		parcels.append(world.model_instance(world.CARGO[i],body))
	_make_spray()
	_make_snow()
	add_child(camera)
	camera.current = true
	camera.fov = 52
	camera.far = 820
	camera.near = .075
	hud.game = self
	add_child(hud)
	recover()
	_title_camera()
	if OS.get_cmdline_user_args().has("--tour"):
		_tour()
	elif OS.get_cmdline_user_args().has("--drive-test"):
		_drive_test()
	elif OS.get_cmdline_user_args().has("--roll-test"):
		_roll_test()

func _make_spray():
	var puff := BoxMesh.new()
	puff.size = Vector3(.118,.115,.138)
	puff.material = world.tinted(Color("dfedff"))
	for i in 4:
		var plume := CPUParticles3D.new()
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.mesh = puff
		plume.amount = 16
		plume.lifetime = .44
		plume.spread = 28
		plume.gravity = Vector3(0,-7,0)
		plume.initial_velocity_min = 1.4
		plume.initial_velocity_max = 3.25
		plume.angular_velocity_max = 320
		plume.scale_amount_min = .35
		plume.scale_amount_max = 1.24
		plume.emitting = false
		truck.add_child(plume)
		spray.append(plume)

func _make_snow():
	var flake := BoxMesh.new()
	flake.size = Vector3(.035,.041,.033)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color("f3faff")
	flake.material = white
	snow.mesh = flake
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.amount = 310
	snow.lifetime = 6.5
	snow.preprocess = 6.5
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(15,6,15)
	snow.direction = Vector3(.31,-1,.09)
	snow.gravity = Vector3(.13,-.12,0)
	snow.initial_velocity_min = .72
	snow.initial_velocity_max = 1.82
	snow.local_coords = false
	snow.position = world.at(Vector2.ZERO,7)
	add_child(snow)

func _title_camera():
	cabin.activate(false)
	# Leave room on the right for the random route preview.
	var preview := selected!=classic
	camera.fov = 49 if preview else 44
	var yaw := -heading if world.course.map_seed else 0.0
	var focus := Vector3(.37,1.24,.37) if preview else Vector3(.93,1.24,.92)
	if vehicle=="Van":
		focus.y += .24
	camera.position = truck.position+Vector3(3.95,2.66,-4.59).rotated(Vector3.UP,yaw)
	camera.look_at(truck.position+focus.rotated(Vector3.UP,yaw),Vector3.UP)

func select_vehicle(key: String):
	if mode!=Mode.TITLE or key not in Fleet.MODELS:
		return
	vehicle = key
	stats = Fleet.MODELS[key]
	body.mesh = world.models[key]
	cabin.fit(key)
	_position_cargo()
	_title_camera()

func _position_cargo():
	# Bottom pivots rest on the bed or on the van's wooden roof slats.
	var mount: Vector3 = stats.cargo
	for i in parcels.size():
		parcels[i].position = mount+Vector3((i-.5)*.72,cargo_bounce,0)

func toggle_view():
	if mode in [Mode.TITLE,Mode.DRIVING] and not tumble:
		first_person = not first_person
		if mode==Mode.DRIVING:
			_follow(0)

func _input(event: InputEvent):
	if mode==Mode.DRIVING and cabin.visible and event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			cabin.pan(event.relative)

func _unhandled_key_input(event: InputEvent):
	if not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_1,KEY_2,KEY_3:
			select_vehicle(Fleet.MODELS.keys()[event.keycode-KEY_1])
		KEY_LEFT,KEY_RIGHT:
			if mode==Mode.TITLE:
				select_map(selected==classic)
		KEY_N:
			if mode==Mode.TITLE:
				shuffle_map()
		KEY_C:
			if mode in [Mode.PAUSED,Mode.FINISHED]:
				change_route()
		KEY_V:
			toggle_view()
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if mode!=Mode.DRIVING:
				action()
		KEY_ESCAPE,KEY_P:
			if mode==Mode.DRIVING:
				mode = Mode.PAUSED
				if tumble:
					tumble.pause_motion(true)
			elif mode==Mode.PAUSED:
				action()
		KEY_R:
			if mode==Mode.DRIVING and (not tumble or tumble.overturned):
				clean = false
				recover()
				notify("At checkpoint")
		KEY_M:
			audio.muted = not audio.muted
			notify("Sound off" if audio.muted else "Sound on")

func select_map(random_map: bool):
	if random_map and not generated:
		shuffle_map()
	else:
		selected = generated if random_map else classic
		_title_camera()

func shuffle_map():
	var routes := Routes.new()
	for attempt in 12:
		var next := routes.generate(randi_range(100000,999999))
		if generated and attempt<11:
			if next.region==generated.region or (next.start_site==generated.start_site and next.backwards==generated.backwards):
				continue
		generated = next
		break
	selected = generated
	_title_camera()

func change_route():
	start()
	mode = Mode.TITLE
	_title_camera()

func action():
	if mode==Mode.PAUSED:
		mode = Mode.DRIVING
		if tumble:
			tumble.pause_motion(false)
	elif mode==Mode.TITLE or mode==Mode.FINISHED:
		if selected!=world.course:
			mode = Mode.LOADING
			# Present the loading state before the terrain bake blocks the main thread.
			await get_tree().process_frame
			await get_tree().process_frame
			world.free()
			world = Valley.new()
			add_child(world)
			world.build(selected)
			snow.amount = selected.snowfall
			snow.position = world.at(selected.road[0],7)
			snow.restart()
		start()

func start():
	world.terrain.clear_tracks()
	for drop in drops:
		drop.mesh.queue_free()
	drops.clear()
	rolls = 0
	stage = 0
	gate = 0
	checkpoint = 0
	clean_gates = 0
	clean = true
	world.mark_progress(0)
	time_driving = 0
	notice_left = 0
	mode = Mode.DRIVING
	for parcel in parcels:
		parcel.visible = true
	recover()

func notify(text: String):
	notice = text
	notice_left = 2.25

func forward(yaw: float) -> Vector2:
	return Vector2(sin(yaw),-cos(yaw))

func _clear_tumble():
	if tumble:
		remove_child(tumble)
		tumble.queue_free()
		tumble = null
	lift_angle = 0
	lift_rate = 0
	risk = 0
	saved_line.clear()

func recover():
	_clear_tumble()
	audio.reset_impacts()
	for drop in drops:
		drop.mesh.position = world.at(drop.point,.065)
		drop.mesh.rotation = Vector3.ZERO
		drop.flying = false
	var index := checkpoint
	point = world.course.road[index]
	var d := world.course.road[index+2]-point
	heading = atan2(d.x,-d.y)
	speed = 0
	wheel_speed = 0
	powered = false
	slip = 0
	steering = 0
	reverse_delay = 0
	delivery_brake = false
	hold = 0
	powder = false
	icy = false
	winch.release()
	fresh_snow = 0.0
	last_cut = Vector2.INF
	on_shortcut = false
	acceleration = 0
	cargo_bounce = 0
	cargo_velocity = 0
	crawling = false
	scout = 0
	cabin.look = Vector2.ZERO
	airtime = 0
	blocked_by = null
	camera_yaw = heading
	_position_truck(1.0/60,true)
	_update_guide()
	_follow(1.0)

func _physics_process(dt: float):
	if mode!=Mode.DRIVING:
		return
	var throttle := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var left := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	drive(dt,throttle,brake,int(right)-int(left),Input.is_key_pressed(KEY_SPACE),Input.is_key_pressed(KEY_E))

func drive(dt: float, throttle: bool, brake: bool, turn: float, low := false, reel := false):
	time_driving += dt
	if tumble:
		_step_tumble(dt,throttle,brake)
		return
	_advance_drops(dt)
	var last_pose := body.global_transform.translated_local(Tumble.CENTER)
	winch.engage(world,point,forward(heading),reel and not brake)
	crawling = low or winch.pulling
	on_shortcut = gate==world.course.fork_gate and world.terrain.steep(point)
	icy = world.terrain.ice(point)
	powder = world.terrain.powder(point)
	var limit: float = 3.05 if crawling else (stats.powder_speed if powder else stats.top_speed)
	if not crawling and not icy:
		limit -= fresh_snow*(6.0 if powder else 3.0)*stats.snow_drag
	var slope := suspension.pitch
	var grip := float(suspension.contacts)*.25
	var before := speed
	if not brake:
		delivery_brake = false
	if grip==0 and not winch.pulling:
		# No braking, engine drag or hill resistance without tire contact.
		reverse_delay = 0
	elif winch.pulling:
		speed = move_toward(speed,1.85,dt*10.0)
	elif brake:
		if delivery_brake or (drops.is_empty() and not needs_gate() and absf(speed)<.42 and point.distance_to(world.course.stops[stage])<=4):
			# Keep the truck stationary through the chime. Release S before reversing.
			delivery_brake = true
			speed = 0
		elif speed>.05:
			speed = move_toward(speed,0,(4.8 if icy else stats.brake)*dt)
			reverse_delay = .22
		elif reverse_delay <= 0:
			speed = move_toward(speed,-4.6,6*dt)
		else:
			reverse_delay -= dt
	elif throttle:
		reverse_delay = 0
		var uphill := maxf(0,slope)
		var torque: float = (stats.low_drive if low else stats.drive)*grip*(.59 if icy else 1.0)
		var drag := uphill*(5.4 if low else 9.6)
		if drag>torque and speed>0:
			speed = maxf(0,speed-(drag-torque)*dt)
		else:
			speed = move_toward(speed,maxf(1.2,limit-uphill*(.7 if low else 5)),maxf(0,torque-drag)*dt)
	else:
		reverse_delay = 0
		speed = move_toward(speed,0,(1.53 if icy else 5.2)*dt)
	if grip>0 and speed>limit:
		speed = move_toward(speed,limit,10*dt)
	powered = winch.pulling or (throttle and not brake) or (brake and speed<0)
	steering = move_toward(steering,turn,dt*(4.2 if turn else 6.1))
	var rate := lerpf(1.74,1.26,clampf(absf(speed)/9,0,1))
	var yaw_rate: float = steering*stats.turn*rate*clampf(speed/3.6,-1,1)*grip
	heading += yaw_rate*dt
	var drift := -steering*(.76 if icy else (.35 if powder else .087))*speed/8
	drift -= suspension.roll*(.10 if low else .34)*signf(speed)
	if grip>0:
		slip = lerpf(slip,drift,1-exp(-dt*(2.2 if icy else (3.4 if powder else 9.0))))
	var movement := forward(heading+slip)
	if winch.pulling:
		movement = movement.lerp(point.direction_to(winch.anchor),.86).normalized()
	var next := point+movement*speed*dt
	var hits: Array[Valley.Solid] = []
	var resolved := world.resolve(next,.91,hits)
	var previous_block := blocked_by
	if absf(speed)>.001:
		blocked_by = null
	if not hits.is_empty() and absf(speed)>.001:
		# Only the velocity into a solid is lost. A glancing brush keeps momentum.
		var inward := 0.0
		for obstacle in hits:
			var approach := movement.dot(point.direction_to(obstacle.center))*signf(speed)
			if approach>inward:
				inward = approach
				blocked_by = obstacle
		if blocked_by:
			blocked_reverse = speed<0
			var closing := absf(speed)*inward
			if blocked_by!=previous_block:
				audio.impact(blocked_by.surface,closing)
				if closing>4.4:
					clean = false
			speed *= maxf(0,1.0-inward*inward)
	point = resolved
	if point.x < -49 or point.x>200 or point.y < -196 or point.y>51:
		clean = false
		recover()
		notify("Back on the trail")
		return
	acceleration = clampf((speed-before)/dt,-13,8)
	_spin_wheels(dt,brake)
	if grip>0:
		_cut_snow()
	var lateral := yaw_rate*speed*(.48 if icy else 1.0)
	var descent := -suspension.velocity.x
	_position_truck(dt,false,lateral)
	if suspension.contacts==0:
		airtime += dt
	else:
		if airtime>=.10:
			audio.touchdown(descent)
		airtime = 0
	winch.draw_line(world,body.to_global(Vector3(0,.58,-1.66)))
	var in_gorge := point.x<26 and world.terrain.river(point)<5.3 and not world.terrain.bridge(point)
	# On a cliff there may be no tire line to pivot about. Don't let the lone
	# remaining spring catapult a chassis that's already on its side.
	var unsupported := suspension.contacts<2 and absf(atan(suspension.roll)+lift_angle)>.90
	if absf(lift_angle)>RELEASE_ANGLE or unsupported or in_gorge:
		_release_chassis(last_pose,dt)
		return
	if not drops.is_empty():
		_collect()
		_update_guide()
		return
	_check_gate()
	_update_guide()
	_check_stop(dt)

func wheels_unloaded() -> bool:
	return tumble!=null or suspension.contacts==0 or lift_angle!=0

func _spin_wheels(dt: float, brake: bool):
	# Unloaded tires can run up to the limiter without accelerating the truck.
	if powered and wheels_unloaded():
		var limit := -7.0 if speed<0 else 13.5
		wheel_speed = move_toward(wheel_speed,limit,dt*48)
	elif tumble or suspension.contacts==0:
		wheel_speed = move_toward(wheel_speed,0,dt*(32 if brake else 1.6))
	else:
		wheel_speed = speed
	var angle := -wheel_speed*dt/.435
	wheel_spin = wrapf(wheel_spin+angle,-PI,PI)
	if tumble:
		# The rigid body carries the hubs. Spin around each steered axle only.
		for wheel in wheels:
			wheel.rotate_object_local(Vector3.RIGHT,angle)

func _cut_snow():
	if point.distance_squared_to(last_cut)<.0025:
		return
	last_cut = point
	fresh_snow = 0
	if icy or world.terrain.bridge(point):
		return
	var f := forward(heading)
	for i in 4:
		if suspension.travel[i]<=-suspension.DROOP+.002:
			continue
		var c: Vector2 = suspension.CORNERS[i]
		var tire := point+f*c.y-f.orthogonal()*c.x
		var ahead := tire+f*signf(speed)*.34
		var depth := .31 if world.terrain.powder(ahead) else .17
		fresh_snow += maxf(0,depth-world.terrain.packed_depth(ahead))*.25
		world.terrain.compress(tire)

func _safe_spill_points() -> Array[Vector2]:
	var path := world.course.road
	var first := checkpoint
	var last := world.course.gate_indices[gate] if needs_gate() else (world.course.stations[stage] if stage<2 else path.size()-1)
	if on_shortcut:
		path = world.course.shortcut
		first = 0
		last = path.size()-1
	var possible: Array[Vector2] = []
	for i in range(first,last+1):
		var q := path[i]
		if q.distance_to(world.course.road[checkpoint])<4 or world.resolve(q,1.15).distance_to(q)>.02:
			continue
		possible.append(q)
	possible.sort_custom(func(a,b): return point.distance_squared_to(a)<point.distance_squared_to(b))
	if possible.is_empty():
		return [world.course.road[checkpoint],world.course.road[checkpoint]]
	var nearest := possible[0]
	for q in possible:
		if q.distance_to(nearest)>3.1:
			return [nearest,q]
	return [nearest,nearest]

# Torque about the downhill tire line. Once the inside wheels unload, gravity
# can still pull them back down if the player takes the load off in time.
func _balance(dt: float, lateral: float):
	var height: float = stats.cg_height
	const INERTIA := 3.8
	var angle := atan(suspension.roll)+lift_angle
	var across := suspension.cross_load(lateral,lift_angle)
	var down := suspension.G*cos(angle)-lateral*sin(angle)
	risk = absf(across)*height/(suspension.HALF_TRACK*maxf(.1,down))
	var side := signf(lift_angle) if lift_angle!=0 else signf(across)
	var torque := across*height-side*down*suspension.HALF_TRACK
	if lift_angle==0 and torque*side<=0:
		return
	lift_rate += (torque/INERTIA-1.35*lift_rate)*dt
	lift_angle += lift_rate*dt
	if lift_angle*side<=0:
		lift_rate = 0
		lift_angle = 0

func _pivot_on_tires():
	var side := signf(lift_angle)
	var edge := 0 if side>0 else 1
	var pivot := Vector3(-side*suspension.HALF_TRACK,(wheels[edge].position.y+wheels[edge+2].position.y)*.5-.435,0)
	var rotation_basis := Basis(Vector3.BACK,lift_angle)
	truck.transform *= Transform3D(rotation_basis,pivot-rotation_basis*pivot)

func _release_chassis(last_pose: Transform3D, dt: float):
	winch.release()
	var pose := body.global_transform.translated_local(Tumble.CENTER)
	var linear := (pose.origin-last_pose.origin)/dt
	var delta := (pose.basis*last_pose.basis.transposed()).get_rotation_quaternion()
	# For small per-frame rotations get_axis() can return the unnormalized
	# vector part of the quaternion, losing almost all of a slow tip.
	if delta.w<0:
		delta = -delta
	var axis := Vector3(delta.x,delta.y,delta.z)
	var angular := axis.normalized()*(2*atan2(axis.length(),delta.w)/dt)
	tumble = Tumble.new()
	add_child(tumble)
	tumble.launch(self,linear.limit_length(18),angular.limit_length(9))
	if cabin.visible:
		_follow(0)
	saved_line = _safe_spill_points()
	crash_focus = pose.origin
	crash_camera = camera.position
	var offset := Vector2(crash_camera.x-crash_focus.x,crash_camera.z-crash_focus.z)
	crash_azimuth = offset.angle()
	crash_goal = _open_side(crash_azimuth,pose.origin)
	blocked_by = null
	airtime = 0
	hold = 0
	notice_left = 0

func _open_side(azimuth: float, center: Vector3) -> float:
	var goal := azimuth
	var best := INF
	for step in range(-6,7):
		var candidate := azimuth+step*PI/6
		var ray := Vector2.from_angle(candidate)
		var origin := Vector2(center.x,center.z)
		var rise := world.height(origin+ray*4)-center.y
		var far_rise := world.height(origin+ray*8)-center.y
		var cost := maxf(rise,-1.5)+maxf(far_rise,-2.0)*.55+absf(step)*.5
		if cost<best:
			best = cost
			goal = candidate
	return goal

func _spill():
	tumble.overturned = true
	rolls += 1
	clean = false
	var previous_drops := drops.size()
	for i in range(stage,2):
		if not parcels[i].visible:
			continue
		var pos := saved_line[i-stage]
		var box := world.model_instance(world.CARGO[i],self)
		box.global_position = parcels[i].global_position
		box.global_basis = parcels[i].global_basis
		parcels[i].visible = false
		# Aim the loose parcel at a reachable patch, even over a cliff.
		var distance := world.at(pos,.065)-box.position
		var flight := maxf(.82,sqrt(2.0*absf(distance.y)/9.81)+.32)
		var launch := distance/flight+Vector3.UP*(4.905*flight)
		drops.append({"id":i,"point":pos,"mesh":box,"velocity":launch,
			"spin":tumble.chassis.angular_velocity+Vector3(2,1+i,0),"remaining":flight,"flying":true})
	audio.spill(drops.size()-previous_drops)
	_update_guide()
	notify("Overturned!" if drops.is_empty() else "Cargo spilled!")

func _advance_drops(dt: float):
	for drop in drops:
		if drop.flying:
			drop.remaining -= dt
			drop.mesh.position += drop.velocity*dt+Vector3.DOWN*(4.905*dt*dt)
			drop.velocity.y -= 9.81*dt
			drop.mesh.rotate(drop.spin.normalized(),drop.spin.length()*dt)
			if drop.remaining<=0:
				drop.mesh.position = world.at(drop.point,.065)
				drop.mesh.rotation = Vector3.ZERO
				drop.flying = false

func _step_tumble(dt: float, throttle: bool, brake: bool):
	tumble.sync_pose(truck,dt)
	var chassis := tumble.chassis
	point = Vector2(chassis.position.x,chassis.position.z)
	var up := chassis.basis.y.y
	risk = 1.0-up
	if point.x< -56 or point.x>208 or point.y< -204 or point.y>60:
		recover()
		notify("Trail boundary")
		return
	# A tall body can bob just above the surface as it rolls on the riverbed.
	var waterline := -4.0 if tumble.submerged else -4.5
	var submerged := point.x<26 and world.terrain.river(point)<5 and chassis.position.y<waterline
	if submerged and not tumble.submerged:
		audio.splash(absf(chassis.linear_velocity.y))
	tumble.submerged = submerged
	tumble.read_contacts(world.terrain,audio)
	tumble.refresh_ground(world,point)
	_advance_drops(dt)
	if not tumble.overturned and tumble.landed_inverted():
		_spill()
	powered = throttle and not brake and not submerged
	_spin_wheels(dt,brake)
	if tumble.overturned:
		return
	var in_gorge := point.x<26 and world.terrain.river(point)<5.3 and not world.terrain.bridge(point)
	if in_gorge or submerged:
		# The ravine has no drivable exit. An upright splash isn't a rollover.
		if tumble.settled>.5:
			recover()
			notify("Gorge · Towed back")
		return
	if not tumble.can_drive(dt):
		return
	# Project the actual landing velocity onto the new heading. A bounce
	# doesn't need to run down to a dead stop before the driver gets control.
	heading = atan2(-chassis.basis.z.x,chassis.basis.z.z)
	var velocity := tumble.landing_velocity if tumble.upright_time>0 else chassis.linear_velocity
	speed = Vector2(velocity.x,velocity.z).dot(forward(heading))
	wheel_speed = speed
	powered = throttle and not brake
	audio.touchdown(-velocity.y)
	_clear_tumble()
	slip = 0
	last_cut = Vector2.INF
	acceleration = 0
	_position_truck(dt,true)
	suspension.velocity.x = clampf(velocity.y,-3.0,0.0)
	camera_height = suspension.heave
	_check_gate()
	_update_guide()
	notify("Back on wheels")

func _collect():
	if absf(speed)>1.6:
		return
	for i in range(drops.size()-1,-1,-1):
		var drop := drops[i]
		if point.distance_to(drop.point)>1.85:
			continue
		parcels[drop.id].visible = true
		drop.mesh.queue_free()
		drops.remove_at(i)
		audio.checkpoint(true)
		notify("Cargo recovered" if drops.is_empty() else "One parcel left")

func _position_truck(dt: float, reset := false, lateral := 0.0):
	var previous_speed := suspension.velocity.x
	suspension.update(world.terrain,point,forward(heading),dt,acceleration,lateral,reset)
	truck.position = Vector3(point.x,suspension.heave,point.y)
	truck.basis = Basis(Vector3.UP,-heading)
	body.basis = Basis(Vector3.RIGHT,atan(suspension.pitch))*Basis(Vector3.BACK,atan(suspension.roll))
	body.position.y = .18
	if not reset:
		_balance(dt,lateral)
		cargo_velocity += previous_speed-suspension.velocity.x-(12+95*cargo_bounce+6*cargo_velocity)*dt
		cargo_bounce = clampf(cargo_bounce+cargo_velocity*dt,0,.16)
		if cargo_bounce==0 or cargo_bounce==.16:
			cargo_velocity = 0
	_position_cargo()
	suspension.settle_wheels(lift_angle)
	for i in 4:
		var corner: Vector2 = suspension.CORNERS[i]
		var hub := Vector3(corner.x,.435+suspension.travel[i],-corner.y)
		wheels[i].position = body.basis*hub
		# Keep the tires on their axle plane as the cab leans over them.
		var left := i-i%2
		var rise := suspension.wheel_y[left+1]-suspension.wheel_y[left]
		var axle := Basis(Vector3.RIGHT,atan(suspension.pitch))*Basis(Vector3.BACK,atan2(rise,2*suspension.HALF_TRACK))
		wheels[i].basis = axle*Basis(Vector3.UP,-steering*.5 if i<2 else 0)*Basis(Vector3.RIGHT,wheel_spin)
		shocks[i].pose(body.basis,hub)
	if lift_angle!=0:
		_pivot_on_tires()

func needs_gate() -> bool:
	return gate<world.course.ends[stage]

func target_point() -> Vector2:
	if not drops.is_empty():
		return drops[0].point
	return world.course.gates[gate] if needs_gate() else world.course.stops[stage]

func _check_gate():
	if not needs_gate() or not drops.is_empty():
		return
	var index := world.course.gate_indices[gate]
	var dir := (world.course.road[index+1]-world.course.road[index-1]).normalized()
	var delta := point-target_point()
	if absf(delta.dot(dir))>.52 or absf(delta.dot(dir.orthogonal()))>world.course.gate_radius(gate)-.11:
		return
	checkpoint = index
	gate += 1
	audio.checkpoint(clean)
	if clean:
		clean_gates += 1
	clean = true
	world.mark_progress(gate)
	if not needs_gate():
		notify(NAMES[stage])

func _check_stop(dt: float):
	if not drops.is_empty() or needs_gate() or point.distance_to(world.course.stops[stage])>4 or absf(speed)>.42:
		hold = 0
		return
	hold += dt
	if hold < DELIVERY_TIME:
		return
	hold = 0
	audio.ding()
	if stage==2:
		mode = Mode.FINISHED
		speed = 0
		return
	parcels[stage].visible = false
	checkpoint = world.course.stations[stage]
	stage += 1
	notify("Delivered!" if stage==1 else "Return to depot")
	_update_guide()

func _update_guide():
	if drops.size()==2 and point.distance_to(drops[1].point)<point.distance_to(drops[0].point):
		drops.reverse()
	guide = target_point()
	# The trestle is the only crossing. Otherwise the driver chooses the line.
	var course := world.course
	if course.has_bridge and gate==course.bridge_gate:
		var entry := course.bridge_entry()
		var direction := 1.0 if course.backwards else -1.0
		if (guide.y-entry.y)*direction>0 and (entry.y-point.y)*direction>1:
			guide = entry

func _follow(dt: float):
	camera_yaw = lerp_angle(camera_yaw,heading,minf(1,dt*4.3))
	var scouting := Input.is_action_pressed("ui_focus_next")
	scout = lerpf(scout,1.0 if scouting else 0.0,minf(1.0,dt*5))
	var height := tumble.chassis.position.y-1.12 if tumble else suspension.heave
	camera_height = lerpf(camera_height,height,minf(1,dt*5))
	cabin.activate(first_person and not scouting and not tumble and mode==Mode.DRIVING)
	if cabin.visible:
		cabin.drive(camera,dt,steering,speed,crawling)
		return
	# Keep the boom rigid. Only steering and scouting change the framing.
	var view := forward(camera_yaw-.64)
	var focus := point+forward(camera_yaw)*(2.58+scout*9)
	var behind := focus-view*(10.35+scout*19)
	camera.position = Vector3(behind.x,camera_height+8.85+scout*28,behind.y)
	camera.look_at(Vector3(focus.x,camera_height+.5,focus.y),Vector3.UP)
	camera.fov = 51

func _process(dt: float):
	if mode==Mode.DRIVING:
		if tumble:
			_watch_tumble(dt)
		else:
			_follow(dt)
		world.mat.set_shader_parameter("truck_view",camera.to_local(body.to_global(Tumble.CENTER)))
		notice_left = maxf(0,notice_left-dt)
	if mode!=Mode.PAUSED:
		world.animate(dt)
	RenderingServer.global_shader_parameter_set("world_to_truck",Projection(body.global_transform.affine_inverse()))
	snow.position = truck.position+Vector3.UP*7
	snow.speed_scale = 0 if mode==Mode.PAUSED else 1
	world.terrain.flush_tracks()
	for i in 4:
		var plume := spray[i]
		plume.emitting = mode==Mode.DRIVING and not tumble and absf(speed)>.6 and fresh_snow>.035 and suspension.travel[i]>-.31
		plume.position = wheels[i].position+Vector3(0,-.29,.16*signf(speed))
		plume.direction = Vector3(signf(wheels[i].position.x)*.65,.92,signf(speed)*.85)
		plume.initial_velocity_max = 2.3+fresh_snow*4.5
	audio.update(dt,mode==Mode.DRIVING,self)
	hud.queue_redraw()

func _watch_tumble(dt: float):
	if not tumble.overturned:
		# Keep the familiar chase view until a rollover is confirmed.
		_follow(dt)
		crash_camera = camera.position
		crash_focus = tumble.chassis.position
		return
	# Keep the horizon level; follow the mass, not the truck's rotating axes.
	var center := tumble.chassis.global_position
	crash_focus = crash_focus.lerp(center,1-exp(-dt*14))
	crash_azimuth = move_toward(crash_azimuth,crash_goal,dt*2.25)
	var offset := Vector2.from_angle(crash_azimuth)*7.2
	var desired := crash_focus+Vector3(offset.x,4.2,offset.y)
	crash_camera = crash_camera.lerp(desired,1-exp(-dt*8))
	camera.position = crash_camera
	camera.look_at(crash_focus,Vector3.UP)

# Optional visual smoke test for both editor and exported builds.
func _tour():
	set_physics_process(false)
	for view in ["title","drive","blocked","airborne","bridge","lake","delivery","fork","lift","winch","ridge","lookout","birch","pause","complete","panorama"]:
		if view=="drive":
			start()
		if view=="blocked":
			point = Vector2(4,-6.7)
			heading = 0
			speed = 6
			_position_truck(1.0/60,true)
			drive(1.0/60,true,false,0)
			_follow(1.0)
		if view=="airborne":
			start()
			speed = 6
			suspension.heave += 1.25
			_position_truck(1.0/60)
			for step in 9:
				drive(1.0/60,true,false,0)
		if view=="bridge":
			start()
		if view=="winch":
			point = Vector2(69,-121)
			heading = 1.38
			camera_yaw = heading
			_position_truck(1.0/60,true)
			for step in 120:
				drive(1.0/60,false,false,0,false,true)
			_follow(1.0)
		if view in ["bridge","lake","delivery","fork","lift","ridge","lookout","birch"]:
			var index: int = {"bridge":world.course.gate_indices[1]-7,"lake":world.course.gate_indices[2]-7,"delivery":world.course.stations[0]-7,
				"fork":world.course.fork_index-6,"lift":world.course.road.find(Vector2(60,-155))-6,
				"ridge":world.course.gate_indices[6]-11,"lookout":world.course.stations[1]-9,
				"birch":world.course.gate_indices[9]-6}[view]
			gate = {"bridge":1,"lake":2,"delivery":4,"fork":5,"lift":5,"ridge":6,"lookout":7,"birch":9}[view]
			world.mark_progress(gate)
			checkpoint = world.course.gate_indices[gate-1] if gate else 0
			stage = 0 if view in ["bridge","lake","delivery"] else (2 if view=="birch" else 1)
			parcels[0].visible = stage==0
			parcels[1].visible = stage<2
			point = world.course.road[index]
			var d := world.course.road[index+1]-point
			heading = atan2(d.x,-d.y)
			camera_yaw = heading
			time_driving = 14
			_position_truck(1.0/60,true)
			drive(1.0/60,false,false,0)
			if view=="lift":
				Input.action_press("ui_focus_next")
			_follow(1.0)
		if view=="pause":
			mode = Mode.PAUSED
		if view=="complete":
			mode = Mode.FINISHED
		if view=="panorama":
			hud.hide()
			world.mat.set_shader_parameter("truck_view",Vector3.ZERO)
			camera.position = Vector3(166,65,-106)
			camera.look_at(Vector3(81,46,-151),Vector3.UP)
			camera.fov = 52
		for frame in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var result := image.save_png("user://post-"+view+".png")
		if view=="lift":
			Input.action_release("ui_focus_next")
		print(view," state=",mode," position=",point," image=",image.get_size()," save=",result)
	audio.stop_loops()
	await get_tree().create_timer(.16).timeout
	get_tree().quit()

func _drive_test():
	set_physics_process(false)
	start()
	for frame in 50:
		await get_tree().process_frame
	var begin := Time.get_ticks_usec()
	for frame in 300:
		var error := forward(heading).angle_to(guide-point)
		drive(1.0/60,true,false,clampf(error*2.1,-1,1),true)
		await get_tree().process_frame
	var elapsed := Time.get_ticks_usec()-begin
	print("Fir Hollow: ",get_viewport().get_texture().get_size(),", ",snappedf(300000000.0/elapsed,.1)," fps; position ",point)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("user://post-moving.png")
	audio.stop_loops()
	await get_tree().create_timer(.16).timeout
	get_tree().quit()

# Reproduce a real off-camber departure for recording and visual checks.
func _roll_test():
	set_physics_process(false)
	start()
	stage = 1
	parcels[0].visible = false
	gate = 6
	checkpoint = world.course.gate_indices[5]
	world.mark_progress(gate)
	recover()
	point = Vector2(148,-127)
	heading = PI-.29
	camera_yaw = heading
	_position_truck(1.0/60,true)
	_follow(1)
	var minimum_up := 1.0
	for frame in 900:
		await get_tree().physics_frame
		drive(1.0/60,frame>15,false,0)
		minimum_up = minf(minimum_up,body.global_basis.y.y)
		if frame%60==0:
			print("Rollover test ",frame," up=",body.global_basis.y.y," at ",body.global_position)
		if minimum_up<-.8 and (not tumble or tumble.overturned):
			break
	print("Minimum up: ",minimum_up," spills: ",drops.size())
	var landed := (not tumble and drops.is_empty()) or (tumble and tumble.landed_inverted() and drops.size()==1)
	audio.stop_loops()
	await get_tree().create_timer(.16).timeout
	get_tree().quit(0 if minimum_up<-.8 and landed else 1)
