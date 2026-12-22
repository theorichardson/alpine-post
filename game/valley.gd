extends Node3D

const PAINT = preload("res://paint.gdshader")
const VEHICLE = preload("res://vehicle.gdshader")
const SCENERY = preload("res://scenery.gdshader")
const Backdrop = preload("res://alpine_backdrop.gd")
const Terrain = preload("res://terrain.gd")
const Course = preload("res://course.gd")
const Region = Course.Region
const CARGO = ["KraftParcel","MailCase"]
const Fleet = preload("res://fleet.gd")
const TREES = ["Fir0","Fir1","Birch","BlueSpruce","Lodgepole","ShorePine","Rowan"]
const STOPS = [Vector2(21,-95),Vector2(143,-79),Vector2.ZERO]
const FORK = Vector2(47,-124)
const JOIN = Vector2(108,-135)
const GATES = [
	Vector2(-5,-16),Vector2(3,-43),Vector2(-13,-68),Vector2(21,-72),
	Vector2(39,-112),Vector2(122,-145),Vector2(140,-111),
	Vector2(126,-50),Vector2(94,-47),Vector2(101,-12),Vector2(83,14),
	Vector2(43,25),Vector2(14,23)
]
const ENDS = [4,7,13]
const SECTIONS = ["Fir Hollow","Trestle Gorge","Mirror Lake","East Landing",
	"Timber Camp","Cable Pass","Knife Ridge","Snow Bowl","The Chute",
	"Birch Run","Deep Powder","Mill Road","Home stretch"]
const POINTS = [
	Vector2.ZERO,Vector2(0,-8),GATES[0],Vector2(-3,-22),Vector2(3,-28),Vector2(3,-34),
	Vector2(3,-39),GATES[1],Vector2(1,-48),Vector2(-8,-55),GATES[2],Vector2(-4,-74),
	Vector2(9,-69),GATES[3],Vector2(26,-85),STOPS[0],Vector2(26,-105),
	GATES[4],FORK,Vector2(33,-139),Vector2(38,-151),Vector2(60,-155),Vector2(73,-167),
	Vector2(86,-157),Vector2(77,-144),Vector2(90,-134),JOIN,GATES[5],Vector2(137,-141),
	Vector2(148,-127),GATES[6],Vector2(123,-104),Vector2(125,-91),STOPS[1],
	Vector2(151,-67),Vector2(145,-54),GATES[7],Vector2(111,-63),Vector2(97,-60),
	GATES[8],Vector2(106,-39),Vector2(116,-29),Vector2(111,-20),GATES[9],Vector2(87,-18),
	Vector2(76,-12),Vector2(74,4),GATES[10],Vector2(77,27),Vector2(56,35),
	GATES[11],Vector2(36,10),Vector2(22,11),GATES[12],Vector2(3,20),Vector2(0,10)
]
const CELL = 16
var terrain := Terrain.new()
var course: Course
var pennants: Array = []
var solids := {}
var models := {}
var batches := {}
var mat := ShaderMaterial.new()
var paint_mat := ShaderMaterial.new()
var body_mat := ShaderMaterial.new()
var wheel_mat := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()
var ground := SurfaceTool.new()
var buildings: Array[Vector2] = []
var cable_cars: Array = []
var cable_time := 0.0

class Solid:
	var center: Vector2
	var radius: float
	var surface: StringName
	var label: String

	func _init(p: Vector2, r: float, model: String):
		center = p
		radius = r
		surface = &"wood"
		match model:
			"Crag", "CragRib":
				surface = &"rock"
				label = "Rock"
			"Ice":
				surface = &"ice"
				label = "Ice"
			"Lift":
				surface = &"metal"
				label = "Tower"
			"Timber": label = "Logs"
			"Cabin", "Depot", "Lookout": label = model
			_: label = "Tree"

static func frostline() -> Course:
	var fixed := Course.new()
	fixed.stops.assign(STOPS)
	fixed.gates.assign(GATES)
	fixed.ends.assign(ENDS)
	var grades := [[Vector2.ZERO,4],[GATES[0],6],[Vector2(3,-28),3],
		[GATES[1],3],[Vector2(-8,-55),.55],[Vector2(9,-69),.55],[GATES[3],3],
		[STOPS[0],8],[GATES[4],12],[FORK,14],[Vector2(38,-151),21],
		[Vector2(73,-167),30],[Vector2(77,-144),36],[JOIN,40],[GATES[5],44],
		[Vector2(148,-127),45],[GATES[6],40],[Vector2(123,-104),34],
		[STOPS[1],29],[GATES[7],21],[GATES[8],17],[GATES[9],8],
		[GATES[10],5],[GATES[11],8],[GATES[12],4],[Vector2.ZERO,4]]
	var cut := [[FORK,14],[Vector2(62,-120),18],[Vector2(82,-124),31],[JOIN,40]]
	fixed.survey(POINTS,[FORK,Vector2(62,-120),Vector2(82,-124),JOIN],grades,cut)
	return fixed

func build(plan: Course):
	course = plan
	rng.seed = 706 if not course.map_seed else course.map_seed
	mat.shader = SCENERY
	paint_mat.shader = PAINT
	body_mat.shader = VEHICLE
	wheel_mat.shader = VEHICLE
	wheel_mat.set_shader_parameter("wheel",true)
	_lighting()
	for key in CARGO + TREES + Fleet.MODELS.keys() + ["Wheel","Rock","Fence","Cabin","Lookout","Depot",
			"Timber","Crag","CragRib","Lift","Gondola","Ice","Roof","Brush","Stump"]:
		var path := "res://models/%s.glb" % key
		if key in ["Brush","Stump"] and not ResourceLoader.exists(path):
			continue
		var model: Node = load(path).instantiate()
		var mesh_node = model if model is MeshInstance3D else model.find_children("*", "MeshInstance3D")[0]
		models[key] = mesh_node.mesh
		model.free()
	terrain.bake(course)
	_terrain()
	_mark_course()
	_outposts()
	_landmarks()
	_plant()
	_dress_ground()
	_flush_batches()

func _lighting():
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://winter_sky.gdshader")
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.fog_enabled = true
	env.fog_light_color = Color("b3bdd3")
	env.fog_density = course.fog
	if course.map_seed and course.region==Region.TIMBER:
		env.fog_light_color = Color("f3d6bd")
	elif course.map_seed and course.region==Region.SNOWFIELD:
		env.fog_light_color = Color("d5deea")
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(course.sun_angle.x,course.sun_angle.y,0)
	sun.shadow_enabled = true
	# Keep the chase view in the first cascade and save detail for the treeline.
	sun.directional_shadow_max_distance = 80
	sun.directional_shadow_split_1 = .21
	sun.directional_shadow_split_2 = .38
	sun.directional_shadow_split_3 = .62
	sun.shadow_bias = .045
	sun.shadow_normal_bias = 1.35
	add_child(sun)
	Backdrop.build(self,rng,mat)

func tinted(color: Color, shader: Shader = PAINT) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("tint", color)
	return m

func model_instance(key: String, parent: Node3D) -> MeshInstance3D:
	var ob := MeshInstance3D.new()
	ob.mesh = models[key]
	if key in Fleet.MODELS or key=="Wheel":
		ob.material_override = wheel_mat if key=="Wheel" else body_mat
		# Keep small bevels and tread blocks on the one player vehicle.
		ob.lod_bias = 16.0
	else:
		ob.material_override = paint_mat if key in CARGO else mat
	parent.add_child(ob)
	return ob

func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p/CELL).floor())

func road_distance(p: Vector2) -> float:
	return terrain.distance(p)

func height(p: Vector2) -> float:
	return terrain.sample(p)

func at(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, height(p)+lift, p.y)

func _start_surface():
	ground = SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color):
	ground.set_color(col.srgb_to_linear())
	var normal := (c-a).cross(b-a).normalized()
	if normal.y < 0:
		normal = -normal
	ground.set_normal(normal)
	for v in [a,b,c,a,c,d]:
		ground.add_vertex(v)

func _end_surface(material: ShaderMaterial, casts_shadow := true):
	var ob := MeshInstance3D.new()
	ob.mesh = ground.commit()
	ob.material_override = material
	if not casts_shadow:
		ob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ob)

func _terrain():
	terrain.render(self)
	if not course.has_bridge:
		return
	_start_surface()
	var deck := course.deck_x
	for i in range(-60,33):
		var a := Vector3(i,-5.2,-36-1.3*sin((i-deck)*.17))
		var b := Vector3(i+1,-5.2,-36-1.3*sin((i+1-deck)*.17))
		var span := Vector3(0,0,4.5)
		_quad(a-span,b-span,b+span,a+span,Color.WHITE)
	var water := ShaderMaterial.new()
	water.shader = preload("res://creek.gdshader")
	_end_surface(water,false)
	# An open-sided timber trestle: its deck, not the river below, supports the tires.
	for j in 28:
		_box(Vector3(deck,2.89,-29.25-j*.5),Vector3(4.12,.22,.482),0,Color("b07852") if j%3 else Color("93634a"))
	for x in [deck-1.94,deck+1.94]:
		_box(Vector3(x,2.74,-36),Vector3(.26,.48,14.2),0,Color("543936"))
		for j in 6:
			var z := -29.5-j*2.6
			_box(Vector3(x,-1.43,z),Vector3(.24,10.5,.24),0,Color("664637"))
			_box(Vector3(x,3.87,z),Vector3(.31,.12,.31),0,Color("eaf8ff"))
			if j<5:
				_box(Vector3(x,3.48,z-1.3),Vector3(.077,.075,2.61),0,Color("603935"))
				var brace := _box(Vector3(x,1.26,z-1.3),Vector3(.17,.17,3.79),0,Color("84563a"))
				brace.rotation.x = .8 if j%2 else -.8

func _mark_course():
	for i in course.gates.size():
		var k := course.gate_indices[i]
		var dir := (course.road[k+1]-course.road[k-1]).normalized()
		var side := dir.orthogonal()
		var pair: Array = []
		for s in [-1,1]:
			var p: Vector2 = course.gates[i]+side*s*course.gate_radius(i)
			var yaw := atan2(dir.x,dir.y)
			_box(at(p,.95),Vector3(.11,2.25,.11),yaw,Color("533d30"))
			_box(at(p,1.09),Vector3(.13,.24,.13),yaw,Color("ffeabe"))
			var flag := _box(at(p+side*s*.43,0),Vector3(.94,.66,.085),yaw,Color("f87232"))
			flag.position.y = height(p)+1.77
			flag.material_override = tinted(Color("f87232"))
			pair.append(flag)
		pennants.append(pair)

func mark_progress(count: int):
	for i in pennants.size():
		var color := Color("64c798") if i<count else Color("ff792e")
		for flag in pennants[i]:
			flag.material_override.set_shader_parameter("tint",color)

func _box(pos: Vector3,size: Vector3,yaw: float,col: Color) -> MeshInstance3D:
	var ob := MeshInstance3D.new()
	ob.mesh = BoxMesh.new()
	ob.mesh.size = size
	ob.position = pos
	ob.rotation.y = yaw
	ob.material_override = tinted(col,SCENERY)
	add_child(ob)
	return ob

func _outposts():
	for i in 3:
		var p := course.stops[i]
		var along := (course.road[course.stations[i]+1]-p).normalized()
		var side := along.orthogonal()
		var house := p+side*8
		buildings.append(house)
		_place(["Cabin","Lookout","Depot"][i],house,atan2(-side.x,-side.y),1.22,3.62)
		_place("Roof",house,atan2(-side.x,-side.y),1.22,0)
		for sign_side in [-1,1]:
			for k in 2:
				var q: Vector2 = p+side*5.7+along*(5.3+k*4)*sign_side
				if road_distance(q)<4.0:
					continue
				_place("Fence",q,atan2(-along.y,along.x),1.0,.0)
		_start_surface()
		for k in 32:
			var a := Vector2.from_angle(k*TAU/32)
			var b := Vector2.from_angle((k+1)*TAU/32)
			_quad(at(p+a*3.7,.09),at(p+a*4,.09),at(p+b*4,.09),at(p+b*3.7,.09),Color("f9a13c"))
		# Keep the parking markers in the same readable palette as the gate flags.
		_end_surface(paint_mat,false)
		var board := Label3D.new()
		board.text = ["CREEK CABIN","RIDGE LOOKOUT","ALPINE POST"][i]
		board.font_size = 52
		board.outline_size = 10
		board.pixel_size = .009
		board.modulate = Color("fff2c8")
		board.position = at(house,4.23)-Vector3(side.x,0,side.y)*2.84
		board.rotation.y = atan2(-side.x,-side.y)
		add_child(board)
	for j in 2:
		var path := course.road if j==0 else course.shortcut
		var idx := course.fork_index+5 if j==0 else 5
		var p := path[idx]
		var dir := (path[idx+1]-p).normalized()
		var q := p+dir.orthogonal()*3
		_box(at(q,1.4),Vector3(.2,3,.2),0,Color("885539"))
		var label := Label3D.new()
		label.text = course.branch_names[j]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = at(q,3)
		label.font_size = 72
		label.outline_size = 18
		label.pixel_size = .006
		add_child(label)

func _place(key: String,p: Vector2,yaw: float,scale_factor: float,radius: float,clearance := 3.4):
	if radius==0 and not models.has(key):
		return
	if course.map_seed and radius>0 and key not in ["Cabin","Lookout","Depot"]:
		# Leave room for both tires, the flags and a wide approach to each stop.
		if road_distance(p)<clearance+radius or course.stops.any(func(stop): return stop.distance_to(p)<6+radius):
			return
	var chunk := Vector2i((p/72).floor())
	var id := key + str(chunk)
	if not batches.has(id):
		batches[id] = [key,[]]
	var rotation_basis := Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_factor)
	batches[id][1].append(Transform3D(rotation_basis,at(p,-.055)))
	if radius>0:
		var k := _cell(p)
		if not solids.has(k):
			solids[k] = []
		solids[k].append(Solid.new(p,radius,key))

func _landmarks():
	var timber := [Vector2(32,-105),Vector2(35,-106),Vector2(38,-107),Vector2(45,-110),Vector2(51,27),Vector2(54,28)]
	if course.map_seed:
		timber.clear()
		for camp in course.camps:
			for i in 5:
				timber.append(camp+Vector2(-5+i*3,8-i))
	for p in timber:
		_place("Timber",p,.38,1.14,.95)
	if course.has_lake:
		_ice_formations()
	if not course.towers.is_empty():
		_lift()

func _ice_formations():
	for offset in [Vector2(-14,4),Vector2(0,-2),Vector2(12,1),Vector2(5,-9),Vector2(18,-14)]:
		var p: Vector2 = course.lake+offset
		if road_distance(p)>3.4 and (not course.map_seed or terrain.ice(p)):
			_place("Ice",p,rng.randf()*TAU,1.24,.77)
	for i in 23:
		var p := course.lake+Vector2.from_angle(i*2.4)*(course.radii-Vector2(2,2))
		if road_distance(p)>4.5 and terrain.ice(p):
			_place("Ice",p,i*.31,rng.randf_range(.57,1.25),.77)

func _lift():
	for offset in [Vector2(3,4),Vector2(13,2)]:
		var p: Vector2 = course.stops[1]+offset
		if road_distance(p)>3:
			_place("Lift",p,.3,1.26,.45)
	# A real cable span ties the two approaches to the same summit.
	var previous := Vector3.ZERO
	for p: Vector2 in course.towers:
		if course.map_seed and road_distance(p)<4:
			continue
		_place("Lift",p,0,1.45,.5)
		var top := at(p,11.22)
		if previous!=Vector3.ZERO:
			var cable := _box((top+previous)*.5,Vector3(.068,.068,top.distance_to(previous)),0,Color("203948"))
			cable.look_at(top)
			var car := model_instance("Gondola",self)
			car.position = previous.lerp(top,.5)
			car.look_at(top)
			car.rotation.x = 0
			cable_cars.append([car,previous,top])
		previous = top

func animate(dt: float):
	cable_time = fmod(cable_time+dt*.047,1.0)
	for entry in cable_cars:
		entry[0].position = entry[1].lerp(entry[2],cable_time)

func _evergreen(p: Vector2, grove: float, i: int) -> String:
	# Use the existing sample index so changing species never moves a collider.
	if (terrain.basin(p)<1.55 and i%3!=0) or i%9==0:
		return "ShorePine"
	if grove>.75 and i%4!=0:
		return "Lodgepole"
	if grove<-.58 or i%5==0:
		return "BlueSpruce"
	return "Fir0" if i%3 else "Fir1"

func _grove(section: Course.Section):
	# Alternate the close trunks across the trail. Allow for the rounded
	# half-metre distance grid when preserving the clear line for both paths.
	var path := course.road
	var center := course.metres[section.index]
	for j in range(-3,4):
		var i := course.metres.bsearch(center+j*2.25)
		var across := (path[i+1]-path[i-1]).normalized().orthogonal()*section.side
		for flank in [-1,1]:
			var inside: bool = (absi(j)<=1)==(flank==1)
			var offset := rng.randf_range(2.65,2.95) if inside else rng.randf_range(3.6,4.35)
			var p: Vector2 = path[i]+across*flank*offset
			# A bend or grid rounding can pull the inner row into the buffer.
			if road_distance(p)<2.7:
				p += across*flank*.4
			if course.gates.any(func(g): return p.distance_to(g)<3.55):
				continue
			var key := "Birch" if course.region==Region.TIMBER else "Lodgepole"
			if j%3==0 and not inside:
				key = "ShorePine" if course.region==Region.LAKES else "BlueSpruce"
			_place(key,p,rng.randf()*TAU,rng.randf_range(.68,.94),.24,2.46)

func _plant():
	for section in course.sections:
		if section.kind==Course.Hazard.GROVE:
			_grove(section)
	# Tree line, lake shore and logged clearings have different silhouettes.
	var count: int = [5300,2700,3500,3800,1900][course.region] if course.map_seed else 3300
	for i in count:
		var p := Vector2(rng.randf_range(-55,202),rng.randf_range(-195,53))
		var d := road_distance(p)
		var clearing := 3.65+sin(p.x*.19)*cos(p.y*.21)*1.11
		if d<clearing or terrain.crevice(p) or terrain.basin(p)<1.04 or (terrain.river(p)<5 and p.x<33):
			continue
		if buildings.any(func(h): return h.distance_to(p)<6.7):
			continue
		var altitude := height(p)
		var size := rng.randf_range(.7,1.35)
		if altitude>course.tree_line or (not course.map_seed and p.y< -125 and p.x>80):
			if d>5 and rng.randf()<.43:
				_place("Crag" if i%3 else "CragRib",p,rng.randf()*TAU,size*1.45,1.33)
			continue
		var grove := sin(p.x*.23+p.y*.06)+cos(p.y*.24)
		if course.map_seed:
			if course.camps.any(func(camp): return camp.distance_to(p)<13):
				continue
			if absf(height(p+Vector2.RIGHT)-altitude)>.86 or absf(height(p+Vector2.UP)-altitude)>.86:
				continue
			var species := _evergreen(p,grove,i)
			match course.region:
				Region.FOREST:
					species = "BlueSpruce" if grove>0 else "Lodgepole"
					size *= 1.15
				Region.TIMBER:
					species = "Birch" if i%3 else "Rowan"
				Region.LAKES:
					species = "ShorePine" if grove<.65 else "Birch"
				Region.SNOWFIELD:
					if grove<.48:
						continue
					size *= .75
			_place(species,p,rng.randf()*TAU,size,.23)
		elif p.x>75 and p.y> -45:
			if grove>-.5:
				_place("Rowan" if i%4==0 else "Birch",p,rng.randf()*TAU,size,.15)
		elif p.x<26 or grove>-.29:
			if absf(height(p+Vector2.RIGHT)-altitude)<.86 and absf(height(p+Vector2.UP)-altitude)<.86:
				_place(_evergreen(p,grove,i),p,rng.randf()*TAU,size,.23)
	if course.map_seed:
		return
	var hollow := {
		Vector2(-11,-9):"Lodgepole", Vector2(-9,-14):"BlueSpruce", Vector2(4,-8):"Rowan",
		Vector2(6,-11):"Lodgepole", Vector2(5,-15):"Fir0", Vector2(-9,-21):"ShorePine",
		Vector2(-12,-22):"Lodgepole", Vector2(-8,-23):"Fir1", Vector2(7,-26):"BlueSpruce",
		Vector2(-2,-30):"ShorePine"
	}
	for p: Vector2 in hollow:
		_place(hollow[p],p,p.x,rng.randf_range(.93,1.32),.3)

func _dress_ground():
	# Small scenic props never get collision circles or affect the route seed.
	var road := course.road
	var accents := RandomNumberGenerator.new()
	accents.seed = 4813
	for i in range(1,road.size(),3):
		var along := (road[i]-road[i-1]).normalized()
		if along.is_zero_approx():
			continue
		var side := along.orthogonal()*(1 if i%2 else -1)
		var patch := road[i]+side*accents.randf_range(3.9,8.4)
		for j in accents.randi_range(1,3):
			var p := patch+Vector2.from_angle(accents.randf()*TAU)*accents.randf_range(0,1.7)
			if road_distance(p)<3.15 or terrain.crevice(p) or terrain.basin(p)<1.02 or (p.x<33 and terrain.river(p)<5.4):
				continue
			if course.stops.any(func(stop): return stop.distance_to(p)<5.2) or buildings.any(func(h): return h.distance_to(p)<4.0):
				continue
			var y := height(p)
			var ledge := absf(height(p+Vector2.RIGHT*.7)-y)+absf(height(p+Vector2.UP*.7)-y)
			if ledge>.84:
				continue
			var scrub := y<23 and accents.randf()<.76
			_place("Brush" if scrub else "Crag",p,accents.randf()*TAU,accents.randf_range(.64,1.13) if scrub else accents.randf_range(.18,.32),0)
	var clearings := [Vector2(32,-103),Vector2(39,-106),Vector2(47,-113),Vector2(54,28)]
	if course.map_seed:
		clearings.assign(course.camps)
	for patch in clearings:
		for j in 4:
			var p: Vector2 = patch+Vector2.from_angle(accents.randf()*TAU)*accents.randf_range(1.7,5.0)
			if road_distance(p)>3.3:
				_place("Stump",p,accents.randf()*TAU,accents.randf_range(.7,1.17),0)

func _flush_batches():
	for group in batches.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = models[group[0]]
		var foliage: bool = group[0] in TREES or group[0]=="Brush"
		mm.use_colors = foliage
		mm.instance_count = group[1].size()
		for i in mm.instance_count:
			var tx: Transform3D = group[1][i]
			mm.set_instance_transform(i,tx)
			if foliage:
				var tone := .5+.5*sin(tx.origin.x*.713+tx.origin.z*1.871)
				mm.set_instance_color(i,Color("d9edf0").srgb_to_linear().lerp(Color.WHITE,tone))
		var ob := MultiMeshInstance3D.new()
		ob.multimesh = mm
		ob.material_override = mat
		ob.visibility_range_end = 218
		add_child(ob)
	batches.clear()

func resolve(p: Vector2, radius: float, hits: Array[Solid] = []) -> Vector2:
	var cell := _cell(p)
	for x in range(-1,2):
		for z in range(-1,2):
			var key := cell+Vector2i(x,z)
			if not solids.has(key):
				continue
			for obstacle: Solid in solids[key]:
				var center := obstacle.center
				if p.distance_squared_to(center)<pow(obstacle.radius+radius,2):
					p = center+(p-center).normalized()*(obstacle.radius+radius)
					hits.append(obstacle)
	return p
