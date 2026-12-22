extends RefCounted

# Corner coordinates: lateral position and distance forward of the chassis.
const HALF_TRACK := .886
const CORNERS = [Vector2(-HALF_TRACK,1.017), Vector2(HALF_TRACK,1.017),
	Vector2(-HALF_TRACK,-1.017), Vector2(HALF_TRACK,-1.017)]
const DROOP := .32
const BUMP := .225
const GRAVITY := 15.0
const G := 9.81
const RATE := 124.0
const DAMPING := 11.5
var heave := 0.0
var pitch := 0.0
var roll := 0.0
var velocity := Vector3.ZERO
var wheel_y := PackedFloat32Array([0,0,0,0])
var travel := PackedFloat32Array([0,0,0,0])
var previous := PackedFloat32Array([0,0,0,0])
var contacts := 4

func cross_load(lateral: float, lift := 0.0) -> float:
	var angle := atan(roll)+lift
	return G*sin(angle)+lateral*cos(angle)

func update(terrain, p: Vector2, f: Vector2, dt: float, acceleration: float, lateral: float, reset: bool):
	var side := -f.orthogonal()
	var ground := PackedFloat32Array()
	var height_sum := Vector3.ZERO
	for c: Vector2 in CORNERS:
		var axle := p+f*c.y+side*c.x
		# A rolling tire meets a step before the center of the hub reaches it.
		var y: float = terrain.sample(axle)
		y = maxf(y, maxf(terrain.sample(axle+f*.245),terrain.sample(axle-f*.245))-.075)
		ground.append(y)
		height_sum += Vector3(y,y/c.y,y/c.x)
	if reset:
		velocity = Vector3.ZERO
		heave = height_sum.x*.25
		pitch = height_sum.y*.25
		roll = height_sum.z*.25
		previous = ground.duplicate()
	var supported := false
	var force := Vector3(-GRAVITY, acceleration*.82, 0)
	for i in 4:
		var c: Vector2 = CORNERS[i]
		var compression := ground[i]-(heave+pitch*c.y+roll*c.x)
		var corner_speed := velocity.x+velocity.y*c.y+velocity.z*c.x
		var closing := (ground[i]-previous[i])/dt-corner_speed
		if compression > -DROOP:
			supported = true
			var spring := GRAVITY+compression*RATE
			var damper := clampf(closing,-3.8,3.8)*DAMPING
			var stop := maxf(0,compression-BUMP)*465
			var load := clampf(spring+damper+stop,0,135)
			force += Vector3(1,c.y*.82,c.x*1.03)*load*.25
	# The downhill springs carry more weight even when driving straight.
	# Limit the sprung moment below single-side support; excess tips the truck.
	if supported:
		force.z += clampf(cross_load(lateral)*1.25,-10.5,10.5)
	velocity += force*dt
	velocity.y *= exp(-dt*1.6)
	velocity.z *= exp(-dt*1.6)
	heave += velocity.x*dt
	pitch = clampf(pitch+velocity.y*dt,-1.05,1.05)
	roll = clampf(roll+velocity.z*dt,-1.05,1.05)
	# Do not store angular momentum against a travel stop.
	if absf(pitch)>=1.05:
		velocity.y = 0
	if absf(roll)>=1.05:
		velocity.z = 0
	previous = ground

func settle_wheels(lift: float):
	# The unloaded wheels follow the ground until the shocks top out.
	var rise := 2*HALF_TRACK*absf(sin(lift))
	contacts = 0
	for i in 4:
		var c: Vector2 = CORNERS[i]
		var anchor := heave+pitch*c.y+roll*c.x
		var compression := previous[i]-anchor-(rise if c.x*lift>0 else 0.0)
		if compression > -DROOP:
			contacts += 1
		travel[i] = clampf(compression,-DROOP,BUMP)
		wheel_y[i] = anchor+travel[i]+.435
