extends RefCounted

const SIDES := 14
const CENTER := Vector2(76,-64)

static func build(world: Node3D, rng: RandomNumberGenerator, material: ShaderMaterial):
	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Keep the four seeded draws per peak so gameplay prop placement stays fixed.
	for i in 29:
		var width := rng.randf_range(69,101)
		var skew := rng.randf_range(1,9)
		var rise := rng.randf_range(131,218)
		var distance := rng.randf_range(185,225)
		var far_peak := i%3==0 or i%7==0
		var angle := TAU*i/29+(skew-5)*.021
		var p := CENTER+Vector2.from_angle(angle)*(distance+(212 if far_peak else 104))
		var base := Vector3(p.x,-48 if far_peak else -27,p.y)
		var crest := base+Vector3((skew-4)*5,rise*(.97 if far_peak else .72),(6-skew)*6)
		var rings: Array[PackedVector3Array] = []
		for row in 4:
			var ring := PackedVector3Array()
			var t: float = [0.0,.38,.65,.86][row]
			var spread: float = [1.32,.81,.51,.23][row]
			for j in SIDES:
				var a := TAU*j/SIDES+angle*.81
				var rib := 1.0+.19*sin(a*5+skew)+.17*cos(a*3+float(i))
				var ledge := 1.0+.17*sin(a*4+row*.91)+.11*cos(a*7+skew)
				var radii := Vector2(width*1.14,width*.85)*spread*rib*ledge
				var q := Vector2.from_angle(a)*radii
				var v := base.lerp(crest,t)
				v += Vector3(q.x,spread*(10*sin(a*3+skew)+7*cos(a*5+row)),q.y)
				ring.append(v)
			rings.append(ring)
		for row in rings.size():
			for j in SIDES:
				var n := (j+1)%SIDES
				var a := rings[row][j]
				var b := rings[row][n]
				if row<rings.size()-1:
					var c := rings[row+1][n]
					var d := rings[row+1][j]
					_face(faces,a,c,d,i,j,row,far_peak)
					_face(faces,a,b,c,i,j+1,row,far_peak)
				else:
					_face(faces,a,b,crest,i,j,row,far_peak)
	var mountains := MeshInstance3D.new()
	mountains.name = "Alpine skyline"
	mountains.mesh = faces.commit()
	var skyline := material.duplicate() as ShaderMaterial
	skyline.set_shader_parameter("aerial_perspective",true)
	mountains.material_override = skyline
	mountains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mountains)

static func _face(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,i: int,j: int,row: int,far_peak: bool):
	var normal := (c-a).cross(b-a).normalized()
	var facet := .5+.5*sin(j*4.27+i*1.71+row*.58)
	var rock := Color("555d7d").lerp(Color("8790a3"),facet*.82)
	var snow := Color("b0c1d5").lerp(Color("e5e5e7"),facet)
	var snow_line := float(row)+normal.y*2.7+.67*sin(j*2.8+float(i))
	var pigment := rock.lerp(snow,smoothstep(2.28,3.8,snow_line))
	if far_peak:
		pigment = pigment.lerp(Color("879ab3"),.42)
	surface.set_normal(normal)
	surface.set_color(pigment.srgb_to_linear())
	for v in [a,b,c]:
		surface.add_vertex(v)
