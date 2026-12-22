extends Node3D

# A portable ground anchor, not a boost: the cable pulls only toward the
# point the driver picked, and stops before the bumper reaches the hook.
const REACH := 9.0
const STOP := 2.45
const SEGMENTS := 12
var anchor := Vector2.ZERO
var pulling := false
var latched := false
var hint := ""
var rope: Array[MeshInstance3D] = []
var stake := Node3D.new()

func build(world):
	add_child(stake)
	for i in SEGMENTS:
		var link := MeshInstance3D.new()
		link.mesh = BoxMesh.new()
		link.material_override = world.tinted(Color("283548"))
		add_child(link)
		rope.append(link)
	for i in 3:
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		part.mesh.size = [Vector3(.16,.98,.16),Vector3(.68,.15,.2),Vector3(.18,.17,.18)][i]
		part.position.y = [.46,.87,.49][i]
		part.material_override = world.tinted([Color("c43c23"),Color("ff9d23"),Color("fff3ca")][i])
		stake.add_child(part)
	release()

func release():
	pulling = false
	latched = false
	visible = false
	hint = ""

func _plant(world, point: Vector2, ahead: Vector2):
	latched = true
	var base: float = world.height(point)
	for i in range(18,6,-1):
		var q := point+ahead*(i*.5)
		if world.terrain.ice(q) or world.terrain.bridge(q) or world.height(q)<base+.65:
			continue
		if q.x<26 and world.terrain.river(q)<5.3:
			continue
		if world.resolve(q,.24).distance_to(q)>.01:
			continue
		anchor = q
		pulling = true
		visible = true
		stake.position = world.at(q)
		stake.rotation.y = atan2(ahead.x,ahead.y)
		return
	hint = "Aim uphill"

func engage(world, point: Vector2, ahead: Vector2, held: bool):
	if not held:
		release()
		return
	if not latched:
		_plant(world,point,ahead)
	if not pulling:
		return
	var delta := anchor-point
	if delta.length()<=STOP or delta.length()>REACH+.5 or delta.normalized().dot(ahead)<.56:
		visible = false
		pulling = false
		hint = "Release E to reset"
	else:
		hint = "Winching"

func draw_line(world, bumper: Vector3):
	if not pulling:
		return
	var end := stake.position+Vector3.UP*.72
	var previous := bumper
	for i in SEGMENTS:
		var next := bumper.lerp(end,float(i+1)/SEGMENTS)
		next.y = maxf(next.y,world.height(Vector2(next.x,next.z))+.13)
		var link := rope[i]
		link.position = previous.lerp(next,.5)
		link.look_at(next)
		link.scale = Vector3(.052,.052,next.distance_to(previous)+.014)
		previous = next
