extends Node3D

# Free motion after the truck lifts off its supports. World space is shared
# with the driving solver, so the first physics pose is the last driven pose.
const CENTER := Vector3(0,.94,0)
const RADIUS := 18
const LAYER := 4
var chassis := RigidBody3D.new()
var scenery := StaticBody3D.new()
var truck_offset := Transform3D.IDENTITY
var overturned := false
var settled := 0.0
var frozen_linear := Vector3.ZERO
var frozen_angular := Vector3.ZERO
var patch_center := Vector2.ZERO
var previous_linear := Vector3.ZERO
var previous_angular := Vector3.ZERO
var scenery_surfaces: Array[StringName] = []
var scrape_speed := 0.0
var scrape_surface := &"snow"
var submerged := false
var water_time := 0.0
var wheel_mask := 0
var upright_time := 0.0
var panel_contact := false
var landing_velocity := Vector3.ZERO

func _shape(parent: PhysicsBody3D, shape: Shape3D, pose: Transform3D):
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = pose
	parent.add_child(node)

func _box(parent: PhysicsBody3D, center: Vector3, size: Vector3):
	var box := BoxShape3D.new()
	box.size = size
	_shape(parent,box,Transform3D(Basis.IDENTITY,center))

func _ground(world, point: Vector2):
	patch_center = point
	# Rebuild only the nearby collision patch, including the actual tire ruts.
	# The trestle is a separate deck; the canyon continues underneath it.
	var t = world.terrain
	var origin := Vector2i(((point-t.LOW)/t.STEP).floor())
	var span := int(RADIUS/t.STEP)
	var vertices := PackedVector3Array()
	for z in range(maxi(0,origin.y-span),mini(t.ROWS,origin.y+span)):
		for x in range(maxi(0,origin.x-span),mini(t.COLS,origin.x+span)):
			var i: int = z*(t.COLS+1)+x
			var j: int = i+t.COLS+1
			var p: Vector2 = t.LOW+Vector2(x,z)*t.STEP
			var a := Vector3(p.x,t.elevations[i]+t.displacement[i],p.y)
			var b := Vector3(p.x+t.STEP,t.elevations[i+1]+t.displacement[i+1],p.y)
			var c := Vector3(p.x+t.STEP,t.elevations[j+1]+t.displacement[j+1],p.y+t.STEP)
			var d := Vector3(p.x,t.elevations[j]+t.displacement[j],p.y+t.STEP)
			vertices.append(a)
			vertices.append(b)
			vertices.append(c)
			vertices.append(a)
			vertices.append(c)
			vertices.append(d)
	var ground := ConcavePolygonShape3D.new()
	ground.set_faces(vertices)
	_shape(scenery,ground,Transform3D.IDENTITY)
	_box(scenery,Vector3(3,2.82,-36),Vector3(4.12,.36,14))
	# In collider shape order. The terrain mesh needs a lookup at the hit,
	# since a fall under the wooden deck can land on the riverbed.
	scenery_surfaces.assign([&"", &"wood"])
	for group in world.solids.values():
		for obstacle in group:
			var p: Vector2 = obstacle.center
			if p.distance_to(point)>RADIUS:
				continue
			var pillar := CylinderShape3D.new()
			pillar.radius = obstacle.radius
			pillar.height = 4.8 if obstacle.radius<.6 or obstacle.radius>3 else 2.35
			_shape(scenery,pillar,Transform3D(Basis.IDENTITY,world.at(p,pillar.height*.5)))
			scenery_surfaces.append(obstacle.surface)

func refresh_ground(world, point: Vector2):
	if patch_center.distance_squared_to(point)<100:
		return
	# Keep a margin in front of a truck sliding a long way down a slope.
	remove_child(scenery)
	scenery.queue_free()
	scenery = StaticBody3D.new()
	scenery.collision_layer = LAYER
	scenery.collision_mask = LAYER
	_ground(world,point)
	add_child(scenery)

func launch(game, linear: Vector3, angular: Vector3):
	scenery.collision_layer = LAYER
	scenery.collision_mask = LAYER
	_ground(game.world,game.point)
	add_child(scenery)
	var pose: Transform3D = game.body.global_transform.translated_local(CENTER)
	truck_offset = pose.affine_inverse()*game.truck.global_transform
	chassis.transform = pose
	chassis.mass = 920
	chassis.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	chassis.center_of_mass = Vector3.ZERO
	chassis.collision_layer = LAYER
	chassis.collision_mask = LAYER
	chassis.continuous_cd = true
	chassis.max_contacts_reported = 16
	chassis.linear_damp = .09
	chassis.angular_damp = .19
	chassis.physics_material_override = PhysicsMaterial.new()
	chassis.physics_material_override.bounce = .12
	chassis.physics_material_override.friction = .86
	_box(chassis,Vector3(0,.76,0)-CENTER,Vector3(1.72,.76,3.15))
	_box(chassis,Vector3(0,1.51,-.17)-CENTER,Vector3(1.73,.85,1.42))
	_box(chassis,Vector3(0,1.17,1.02)-CENTER,Vector3(1.7,.28,1.04))
	for wheel in game.wheels:
		var tire := CylinderShape3D.new()
		tire.radius = .434
		tire.height = .35
		var wheel_pose: Transform3D = pose.affine_inverse()*wheel.global_transform
		_shape(chassis,tire,wheel_pose.rotated_local(Vector3.BACK,PI*.5))
	chassis.linear_velocity = linear
	chassis.angular_velocity = angular
	previous_linear = linear
	previous_angular = angular
	add_child(chassis)

func read_contacts(terrain, audio):
	scrape_speed = 0
	var incoming := previous_linear
	wheel_mask = 0
	var was_touching := panel_contact
	panel_contact = false
	var state := PhysicsServer3D.body_get_direct_state(chassis.get_rid())
	var strongest := 0.0
	var material := &""
	var obstruction := false
	if state and not submerged:
		for i in state.get_contact_count():
			var pos := state.get_contact_collider_position(i)
			var normal := state.get_contact_local_normal(i)
			# Three chassis boxes, then front L/R and rear L/R tires.
			var wheel := state.get_contact_local_shape(i)-3
			if wheel>=0:
				if normal.y>.45:
					wheel_mask |= 1<<wheel
				else:
					obstruction = true
				continue
			panel_contact = true
			var surface := scenery_surfaces[state.get_contact_collider_shape(i)]
			if surface==&"":
				surface = terrain.impact_surface(Vector2(pos.x,pos.z),false)
			# Use pre-solver speed at the contact, including the arc of the
			# roof around the axle. Only inward motion makes a new impact.
			var velocity := previous_linear+previous_angular.cross(pos-chassis.global_position)
			var closing := -velocity.dot(normal)
			if closing>strongest:
				strongest = closing
				material = surface
			var slide := velocity.slide(normal).length()
			if slide>scrape_speed:
				scrape_speed = slide
				scrape_surface = surface
	# The tumble colliders are fixed cylinders. Their friction would act like
	# locked brakes on a wheels-first landing. Keep the pre-contact velocity
	# only through the short support check, never through a body or wall hit.
	if panel_contact or obstruction:
		landing_velocity = chassis.linear_velocity
	elif upright_time==0:
		landing_velocity = incoming
	previous_linear = chassis.linear_velocity
	previous_angular = chassis.angular_velocity
	if not was_touching and strongest>2.2:
		audio.impact(material,strongest)

func can_drive(dt: float) -> bool:
	# A wheel on each side, not a fender or a tree, must catch the truck.
	# Horizontal speed is intentionally unrestricted.
	var supported := (wheel_mask & 5)!=0 and (wheel_mask & 10)!=0
	var upright := chassis.basis.y.y>.62 and chassis.angular_velocity.length()<2.8
	upright_time = upright_time+dt if supported and upright else 0.0
	return upright_time>=.033 or settled>.42

func pause_motion(paused: bool):
	if paused:
		frozen_linear = chassis.linear_velocity
		frozen_angular = chassis.angular_velocity
		chassis.freeze = true
	else:
		chassis.freeze = false
		chassis.linear_velocity = frozen_linear
		chassis.angular_velocity = frozen_angular

func sync_pose(truck: Node3D,dt: float):
	truck.global_transform = chassis.global_transform*truck_offset
	var still := chassis.linear_velocity.length()<.23 and chassis.angular_velocity.length()<.28
	settled = settled+dt if still or chassis.sleeping else 0.0
