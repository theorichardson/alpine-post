extends Node3D

# All four shocks share one low-poly winding between the spring seats.
static var winding: ArrayMesh
var spring: MeshInstance3D
var rod: MeshInstance3D
var upper: Node3D
var lower: Node3D
var collar: MeshInstance3D
var arm: MeshInstance3D
var mount: Vector3
var pivot: Vector3

static func _winding() -> ArrayMesh:
	var tube := SurfaceTool.new()
	tube.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 48
	const SIDES := 6
	for i in STEPS+1:
		var t := float(i)/STEPS
		var radial := Vector3(cos(t*TAU*4),0,sin(t*TAU*4))
		for j in SIDES:
			var a := j*TAU/SIDES
			tube.set_normal(radial*cos(a)+Vector3.UP*sin(a))
			tube.add_vertex(radial*(.077+.019*cos(a))+Vector3.UP*(t+.05*sin(a)))
			if i==0:
				continue
			var k := i*SIDES+j
			var next := i*SIDES+(j+1)%SIDES
			for index in [k-SIDES,k,next,next,next-SIDES,k-SIDES]:
				tube.add_index(index)
	return tube.commit()

func _part(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	parent.add_child(part)
	return part

func _cylinder(parent: Node3D, radius: float, length: float, material: Material, y: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	mesh.rings = 0
	return _part(parent,mesh,material,Vector3.UP*y)

func build(world, corner: Vector2):
	var side := signf(corner.x)
	var end := -signf(corner.y)
	var frame: Material = world.tinted(Color("344359"))
	var steel: Material = world.tinted(Color("849bad"))
	var chrome: Material = world.tinted(Color("e1edf1"))
	mount = Vector3(side*1.025,.84,end*.36)
	pivot = Vector3(side*.24,.50,-corner.y)
	var bracket := _part(self,BoxMesh.new(),frame,Vector3(side*.91,mount.y,mount.z))
	bracket.scale = Vector3(.31,.115,.15)
	arm = _part(self,BoxMesh.new(),frame)
	upper = Node3D.new()
	upper.position = mount
	add_child(upper)
	lower = Node3D.new()
	add_child(lower)
	# The spring seat is carried by a dogleg link around the inside of the tire.
	var link := _part(lower,BoxMesh.new(),frame,Vector3(-side*.37,0,end*.25))
	link.scale = Vector3(.13,.105,.61)
	var seat := _part(lower,BoxMesh.new(),frame,Vector3(-side*.16,0,0))
	seat.scale = Vector3(.44,.10,.12)
	for eye in [upper,lower]:
		_cylinder(eye,.05,.22,steel,0).rotation.z = PI*.5
		_cylinder(eye,.027,.24,chrome,0).rotation.z = PI*.5
	_cylinder(upper,.059,.19,frame,-.15)
	_cylinder(upper,.105,.037,steel,-.069)
	collar = _cylinder(lower,.105,.037,steel,.069)
	rod = _cylinder(self,.038,1,steel,0)
	if not winding:
		winding = _winding()
	spring = _part(self,winding,world.tinted(Color("ffb53c")))

func pose(chassis: Basis, hub: Vector3):
	basis = chassis
	var base := Vector3(mount.x,hub.y-.115,signf(hub.z)*.51)
	var top_to_base := base-mount
	var length := top_to_base.length()
	var tilt := Basis(Vector3.RIGHT,atan2(-top_to_base.z,-top_to_base.y))
	upper.basis = tilt
	lower.position = base
	collar.transform = Transform3D(tilt,tilt.y*.069)
	rod.transform = Transform3D(tilt.scaled_local(Vector3(1,length,1)),(base+mount)*.5)
	spring.transform = Transform3D(tilt.scaled_local(Vector3(1,length-.17,1)),base+tilt.y*.085)
	var joint := Vector3(signf(hub.x)*.78,base.y,hub.z)
	arm.position = (joint+pivot)*.5
	arm.basis = Basis.looking_at(joint-pivot).scaled_local(Vector3(.14,.13,joint.distance_to(pivot)))
