extends Node3D

var model: Node3D
var eye: Node3D
var wheel: Node3D
var wheel_rest: Basis
var speedometer: Node3D
var bank: Node3D
var gear: Node3D
var rear := SubViewport.new()
var mirror_camera := Camera3D.new()
var look := Vector2.ZERO

func _ready():
	hide()
	# One low-resolution, horizontally flipped view of the road behind the load.
	rear.size = Vector2i(440,100)
	rear.render_target_update_mode = SubViewport.UPDATE_DISABLED
	rear.positional_shadow_atlas_size = 0
	add_child(rear)
	rear.add_child(mirror_camera)
	mirror_camera.fov = 32
	mirror_camera.far = 125
	mirror_camera.current = true

func fit(vehicle: String):
	if model:
		model.free()
	model = load("res://models/%sCab.glb"%vehicle).instantiate()
	add_child(model)
	eye = model.get_node("Eye")
	wheel = model.get_node("Steering")
	wheel_rest = wheel.basis
	speedometer = model.get_node("Dials/Speed")
	bank = model.get_node("Dials/Bank")
	gear = model.get_node("Dials/Gear")
	var trim := ShaderMaterial.new()
	trim.shader = preload("res://cabin.gdshader")
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D"):
		mesh.material_override = trim
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.lod_bias = 16
	# The wings show the left and right edges of the same wide image.
	_mirror("Mirror",.83,.66)
	_mirror("Left",1,.15)
	_mirror("Right",.15,.15)

func _mirror(key: String, offset: float, width: float):
	var mirror := StandardMaterial3D.new()
	mirror.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mirror.albedo_texture = rear.get_texture()
	mirror.uv1_scale.x = -width
	mirror.uv1_scale.y = .8
	mirror.uv1_offset.y = .1
	mirror.uv1_offset.x = offset
	model.get_node(key).material_override = mirror

func activate(inside: bool):
	if visible==inside:
		return
	visible = inside
	look = Vector2.ZERO
	# The exterior is a solid mesh. Keep its shadow and the cargo on its roof.
	var body: MeshInstance3D = get_parent()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if inside else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not inside:
		rear.render_target_update_mode = SubViewport.UPDATE_DISABLED

func pan(motion: Vector2):
	look = (look-motion*.004).clamp(Vector2(-1.65,-.88),Vector2(1.65,.48))

func drive(camera: Camera3D, dt: float, steering: float, speed: float, low: bool):
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		look = look.lerp(Vector2.ZERO,1-exp(-dt*14))
	var aim := Basis.from_euler(Vector3(look.y-deg_to_rad(12),look.x,0))
	camera.global_transform = eye.global_transform * Transform3D(aim,Vector3.ZERO)
	camera.fov = 69
	wheel.basis = wheel_rest*Basis(Vector3.BACK,-steering*2.25)
	speedometer.rotation_degrees.z = 105.0-clampf(absf(speed)*3.6,0,50)*4.2
	bank.rotation.z = -atan2(global_basis.x.y,global_basis.y.y)
	gear.rotation_degrees.z = 65 if speed<0 else (-65 if low else 0)
	var behind := Transform3D(Basis.from_euler(Vector3(-.15,PI,0)),Vector3(0,1.55,1.78))
	mirror_camera.global_transform = global_transform*behind
	rear.render_target_update_mode = SubViewport.UPDATE_ONCE
