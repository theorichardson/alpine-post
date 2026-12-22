extends RefCounted

# Render and tire contacts use the same diagonal split in each half-meter cell.
const STEP := .5
const LOW := Vector2(-60,-208)
const COLS := 544
const ROWS := 544
const TILE := 32
const Course = preload("res://course.gd")
const Hazard = Course.Hazard
var course: Course
var chute := PackedByteArray()
var elevations := PackedFloat32Array()
var trail := PackedFloat32Array()
var rock := PackedFloat32Array()
# The second UV2 channel carries ice coverage (+) or crevice depth (-).
var surface := PackedFloat32Array()
var grade := PackedFloat32Array()
var cross_track := PackedFloat32Array()
const DECK := 3.0

# A 16 m terrain tile has a 12.5 cm snow mask, including a shared edge row.
# R = compacted depth, G = displaced snow bank. Tire contacts read the same
# vertex displacements as the shader, interpolated on the same triangles.
const RES := 4
const PIXELS := TILE*RES
const SCALE := STEP/RES
var displacement := PackedFloat32Array()
var tiles := {}
var cuts := {}
var dirty := {}
var fresh_material := ShaderMaterial.new()

func clear_tracks():
	for key in cuts:
		tiles[key].material_override = fresh_material
	cuts.clear()
	dirty.clear()
	displacement.fill(0.0)

func _new_mask(key: Vector2i) -> Image:
	var mask := Image.create(PIXELS+1,PIXELS+1,false,Image.FORMAT_RGBA8)
	mask.fill(Color.BLACK)
	var texture := ImageTexture.create_from_image(mask)
	var material := fresh_material.duplicate()
	material.set_shader_parameter("tracks",texture)
	material.set_shader_parameter("tile_origin",LOW+Vector2(key)*STEP*TILE)
	tiles[key].material_override = material
	cuts[key] = [mask,texture]
	return mask

func flush_tracks():
	for key in dirty:
		cuts[key][1].update(cuts[key][0])
	dirty.clear()

func packed_depth(p: Vector2) -> float:
	var pixel := Vector2i(((p-LOW)/SCALE).round())
	var key := pixel/PIXELS
	if not cuts.has(key):
		return 0
	var uv := pixel-key*PIXELS
	return cuts[key][0].get_pixelv(uv).r*.34

func compress(p: Vector2) -> float:
	if bridge(p) or ice(p) or crevice(p) or rock[_index(p)]>.075 or (p.x<26 and river(p)<5.3):
		return 0
	var depth := .31 if powder(p) else .167+.037*sin(p.x*.51+p.y*.29)
	var loose := maxf(0,depth-packed_depth(p))
	var center := (p-LOW)/SCALE
	var first := Vector2i(((center-Vector2.ONE*4.1)/PIXELS).floor())
	var last := Vector2i(((center+Vector2.ONE*4.1)/PIXELS).floor())
	for tz in range(first.y,last.y+1):
		for tx in range(first.x,last.x+1):
			var key := Vector2i(tx,tz)
			if not tiles.has(key):
				continue
			var mask: Image = cuts[key][0] if cuts.has(key) else _new_mask(key)
			var local := center-Vector2(key)*PIXELS
			for y in range(maxi(0,ceili(local.y-4)),mini(PIXELS,floori(local.y+4))+1):
				for x in range(maxi(0,ceili(local.x-4)),mini(PIXELS,floori(local.x+4))+1):
					var d := local.distance_to(Vector2(x,y))*SCALE
					if d>.50:
						continue
					var old := mask.get_pixel(x,y)
					var cut := maxf(old.r,depth/.34*(1-smoothstep(.127,.322,d)))
					var bank := maxf(old.g,(1-smoothstep(.0,.14,absf(d-.36)))*depth*2.7)
					if cut>.08:
						bank = 0
					if absf(old.r-cut)+absf(old.g-bank)<.004:
						continue
					mask.set_pixel(x,y,Color(cut,bank,0))
					dirty[key] = true
					if x%RES==0 and y%RES==0:
						var i := (tz*TILE+y/RES)*(COLS+1)+tx*TILE+x/RES
						displacement[i] = -.34*cut+.14*bank
	return loose

func _index(p: Vector2) -> int:
	var cell := Vector2i(((p-LOW)/STEP).floor())
	return clampi(cell.y,0,ROWS-1)*(COLS+1)+clampi(cell.x,0,COLS-1)

func sample(p: Vector2) -> float:
	if bridge(p):
		return DECK
	var local := (p-LOW)/STEP
	var i := _index(p)
	var t := local-local.floor()
	var a := elevations[i]+displacement[i]
	var d := elevations[i+COLS+2]+displacement[i+COLS+2]
	if t.x>t.y:
		return a*(1-t.x)+(elevations[i+1]+displacement[i+1])*(t.x-t.y)+d*t.y
	return a*(1-t.y)+(elevations[i+COLS+1]+displacement[i+COLS+1])*(t.y-t.x)+d*t.x

func distance(p: Vector2) -> float:
	return trail[_index(p+Vector2(.25,.25))]

func bridge(p: Vector2) -> bool:
	return course.has_bridge and absf(p.x-course.deck_x)<=2.05 and p.y>=-43 and p.y<=-29

func river(p: Vector2) -> float:
	if not course.has_bridge:
		return INF
	return absf(p.y+36+sin((p.x-course.deck_x)*.17)*1.3)

func basin(p: Vector2) -> float:
	return course.basin(p)

func ice(p: Vector2) -> bool:
	if basin(p)<1.0:
		return true
	if not course.map_seed:
		return false
	# Interpolate the glaze mask on the same triangles as the material.
	var t := ((p-LOW)/STEP).posmod(1.0)
	var i := _index(p)
	var corner := i+1 if t.x>t.y else i+COLS+1
	return surface[i]*(1-maxf(t.x,t.y))+surface[corner]*absf(t.x-t.y)+surface[i+COLS+2]*minf(t.x,t.y)>.5

func crevice(p: Vector2) -> bool:
	return surface[_index(p+Vector2.ONE*.25)]<-.08

func powder(p: Vector2) -> bool:
	for i in course.drifts.size():
		if p.distance_to(course.drifts[i])<course.drift_sizes[i]:
			return true
	return false

func impact_surface(p: Vector2, include_deck := true) -> StringName:
	if include_deck and bridge(p):
		return &"wood"
	if ice(p):
		return &"ice"
	if rock[_index(p)]>.075 or crevice(p):
		return &"rock"
	return &"powder" if powder(p) else &"snow"

func steep(p: Vector2) -> bool:
	if course.map_seed:
		return chute[_index(p)]!=0
	return p.x>51 and p.x<96 and p.y> -131.5 and p.y< -112

func _mass(p: Vector2, peak: Vector2, span: Vector2) -> float:
	return 1.0-smoothstep(.0,1.0,((p-peak)/span).length())

func _base(p: Vector2) -> float:
	var x := p.x
	var z := p.y
	var h := 2.3+sin(x*.13+z*.08)*1.6+cos(z*.21)*.89
	if course.map_seed:
		for mass: Vector4 in course.mountains:
			h += mass.w*(1.0-smoothstep(0,mass.z,p.distance_to(Vector2(mass.x,mass.y))))
		return h
	var peak := course.shortcut[-1]+Vector2(11,-43)
	h += 55*_mass(p,peak,Vector2(117,100))
	h += 31*_mass(p,Vector2(23,-190),Vector2(43,94))
	h += 24*_mass(p,Vector2(187,-64),Vector2(71,82))
	h += 24*_mass(p,Vector2(-39,-100),Vector2(46,60))
	h += 18*_mass(p,Vector2(55,-59),Vector2(36,47))
	h += 17*_mass(p,Vector2(123,-7),Vector2(44,42))
	h += 19*_mass(p,Vector2(-24,11),Vector2(22,36))
	h -= 8*_mass(p,Vector2(90,-99),Vector2(31,34))
	return h

func _roughness(p: Vector2) -> float:
	var x := p.x
	var z := p.y
	var gravel := .085*sin(x*.67-z*.9)+.075*sin(x*1.36+z*.6)*sin(z*1.4)
	if steep(p) and not course.powder_cut:
		gravel += smoothstep(0,1,sin(x*1.42+z*.48))*.24
	if powder(p):
		gravel += sin(z*.86+x*.56)*.21
	return gravel

func _stamp_path(path: PackedVector2Array, heights: PackedFloat32Array, progress: PackedFloat32Array, branch := false):
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var length := a.distance_to(b)
		var middle := Vector2i(((a-LOW)/STEP).round())
		for z in range(middle.y-33,middle.y+34):
			for x in range(middle.x-33,middle.x+34):
				var n := z*(COLS+1)+x
				var p := LOW+Vector2(x,z)*STEP
				var closest := Geometry2D.get_closest_point_to_segment(p,a,b)
				var d := p.distance_to(closest)
				if d<trail[n]:
					trail[n] = d
					if branch:
						chute[n] = int(i>3 and i<path.size()-3 and d<7)
					var along := a.distance_to(closest)
					progress[n] = -1 if branch else course.metres[i-1]+along
					grade[n] = lerpf(heights[i-1],heights[i],along/length)
					cross_track[n] = (p-closest).dot((b-a).normalized().orthogonal())

func _slab(p: Vector2, across: Vector2, width: float, length: float, lift: float):
	var center := Vector2i(((p-LOW)/STEP).round())
	for z in range(center.y-9,center.y+10):
		for x in range(center.x-9,center.x+10):
			var delta := LOW+Vector2(x,z)*STEP-p
			var u := absf(delta.dot(across))/width
			var v := absf(delta.dot(across.orthogonal()))/length
			var profile := maxf(maxf(u,v),.72*(u+v))
			var i := z*(COLS+1)+x
			rock[i] = maxf(rock[i],lift*(1-smoothstep(.22,1.06,profile)))

# Follow the surveyed curve, even around a bend. Progress excludes the other
# branch and any nearby switchback that shares the same bounding square.
func _section(section: Course.Section, progress: PackedFloat32Array):
	var center := Vector2i(((course.road[section.index]-LOW)/STEP).round())
	# Vary the length and pitch of the formations with their location.
	var stretch := .93+.07*sin(course.metres[section.index]*.37)
	for z in range(center.y-21,center.y+22):
		for x in range(center.x-21,center.x+22):
			var i := z*(COLS+1)+x
			var u := (progress[i]-course.metres[section.index])/stretch
			if absf(u)>8 or trail[i]>6:
				continue
			var v := cross_track[i]*section.side
			var end := 1-smoothstep(4.0,8.0,absf(u))
			match section.kind:
				Hazard.LEDGES:
					# Three oblique steps. Their high ends alternate between tire
					# tracks, so a straight charge tosses the cab from side to side.
					for j in range(-1,2):
						var side := v if j==0 else -v
						var edge := absf(u-j*3.65+(.4+.16*j)*side+.14*sin(v*3))
						var slab := (1-smoothstep(.74,1.94,edge))*(1-smoothstep(.52,2.9,absf(side-.95)))
						var lift := slab*(.46+.49*smoothstep(-1.1,1.35,side))
						elevations[i] += lift
						rock[i] = maxf(rock[i],lift)
				Hazard.GROVE:
					# Raised roots on the inside of the staggered stands.
					var root := end*(1-smoothstep(.4,1.85,absf(v-1.95*cos(u*.68))))
					elevations[i] += .32*root
				Hazard.ICE:
					var width := 2.25+.44*sin(.85*u)+.22*cos(1.6*u)
					var edge := absf(v-.55-.45*sin(u*.63))-width
					var glaze := end*(1-smoothstep(-.45,.45,edge))
					surface[i] = glaze
					elevations[i] = lerpf(elevations[i],grade[i]-.10*v,.86*glaze)
				Hazard.CREVICE:
					# A fractured outer lip, a steep slot, then the far bank.
					# Keep both tire tracks on solid ground, tilted toward the gap.
					var lip := 1.8+.17*sin(2.1*u)+.13*sin(4.3*u)
					var gap := end*smoothstep(lip,lip+1.35,v)*(1-smoothstep(4,5.7,v))
					var camber := end*(1-smoothstep(2,4,absf(v)))
					elevations[i] -= .23*v*camber
					elevations[i] = lerpf(elevations[i],minf(elevations[i],grade[i]-3.8),gap)
					surface[i] = -gap

func bake(plan: Course):
	course = plan
	var path := course.road
	var shortcut := course.shortcut
	var stops := course.stops
	var progress := PackedFloat32Array()
	for field in [elevations,trail,rock,grade,cross_track,displacement,chute,progress,surface]:
		field.resize((COLS+1)*(ROWS+1))
	trail.fill(20)
	_stamp_path(path,course.grades,progress)
	_stamp_path(shortcut,course.cut,progress,true)
	var pads: Array[Vector2] = []
	for stop: Vector2 in stops:
		var along := (path[path.find(stop)+1]-stop).normalized()
		pads.append(stop+along.orthogonal()*8)
	# Exposed bedrock only in the rock chute and the wind-scoured saddle.
	for outcrop in course.outcrops:
		_slab(outcrop,Vector2(.39,.921),2.14,1.16,.51)
	for z in ROWS+1:
		for x in COLS+1:
			var i := z*(COLS+1)+x
			var p := LOW+Vector2(x,z)*STEP
			var high := smoothstep(17,34,grade[i])
			# Below the exposed ridge make broad snowfields, not a cut road.
			var shoulder := smoothstep(2.1*high,14.5,trail[i])
			var bank := high*(.13+.20*sin(p.x*.18+p.y*.12))
			if course.map_seed:
				# On unfamiliar slopes keep a truck-width line clear of the
				# surrounding relief. The high shoulder still falls away.
				shoulder = smoothstep(course.shoulder_width,15,trail[i])
				bank *= .48
			var bench := grade[i]+clampf(cross_track[i],-3,3)*bank
			# Both approaches share a saddle where they merge. Without a common
			# grade, adjacent tires can sample two different elevations here.
			var merge := p-shortcut[-1]
			if course.map_seed:
				# Level the two junctions regardless of which direction is uphill.
				var fork := p-shortcut[0]
				if fork.length_squared()<100:
					bench = lerpf(course.cut[0],bench,smoothstep(3,10,fork.length()))
				if merge.length_squared()<100:
					bench = lerpf(course.cut[-1],bench,smoothstep(3,10,merge.length()))
			elif merge.length_squared()<225:
				var saddle := course.cut[-1]+merge.x*.21-merge.y*.17
				bench = lerpf(saddle,bench,smoothstep(7,15,merge.length()))
			if course.map_seed and course.region==Course.Region.ALPINE:
				shoulder = lerpf(shoulder,smoothstep(2.05,10,trail[i]),high)
			elif not course.map_seed and p.x>95 and p.y< -93 and cross_track[i]>0:
				# The exposed side falls toward the eastern valley, not into a trench.
				shoulder = lerpf(shoulder,smoothstep(1.97,10,trail[i]),high)
			var base := _base(p)
			if course.map_seed and base>bench:
				# Set tall cut banks farther back to open sight lines into a bend.
				shoulder *= lerpf(.28,1.0,smoothstep(5,16,trail[i]))
			var h := lerpf(bench,base,shoulder)
			var zone := 1.0
			for stop: Vector2 in stops:
				var d := p.distance_squared_to(stop)
				if d<169:
					zone = smoothstep(30,169,d)
					h = lerpf(grade[_index(stop)],h,zone)
			var knoll := .7+.45*sin(p.x*.42)*cos(p.y*.45)
			var drift := .28*sin(p.x*.43+p.y*.14)*cos(p.y*.35)
			var detail := _roughness(p)+drift+shoulder*knoll
			# Keep ruts and rock steps, but don't stack full-strength bumps on
			# unpredictable cross-slopes along the wheel tracks.
			var relief := lerpf(.64,1.0,smoothstep(1.5,4,trail[i])) if course.map_seed else 1.0
			h += zone*(detail+rock[i])*relief
			if course.has_lake:
				var shore := 2.25 if course.map_seed else 1.47
				h = lerpf(course.lake_height,h,smoothstep(1,shore,basin(p)))
			for j in pads.size():
				var d := p.distance_squared_to(pads[j])
				if d<81 and trail[i]>2:
					var blend := (1-smoothstep(24,81,d))*smoothstep(2,3.25,trail[i])
					h = lerpf(h,grade[_index(stops[j])],blend)
			if p.x<33 and river(p)<7:
				var channel := lerpf(-6.4,h,smoothstep(2.5,6.8,river(p)))
				h = lerpf(channel,h,smoothstep(18,33,p.x))
			if course.has_bridge and absf(p.x-course.deck_x)<2.5 and absf(p.y+36)<8.5:
				h = lerpf(h,DECK,smoothstep(5.7,6.9,absf(p.y+36)))
			elevations[i] = h
	for section in course.sections:
		_section(section,progress)

func render(world: Node3D):
	fresh_material.shader = preload("res://trail.gdshader")
	fresh_material.set_shader_parameter("generated",course.map_seed!=0)
	fresh_material.set_shader_parameter("lake_center",course.lake)
	fresh_material.set_shader_parameter("lake_radius",course.radii)
	fresh_material.set_shader_parameter("has_lake",course.has_lake)
	fresh_material.set_shader_parameter("overcast",course.map_seed!=0 and course.region==Course.Region.SNOWFIELD)
	var normals := PackedVector3Array()
	var stride := COLS+1
	normals.resize(elevations.size())
	for z in ROWS+1:
		for x in COLS+1:
			var i := z*stride+x
			var dx := elevations[i+int(x<COLS)]-elevations[i-int(x>0)]
			var dz := elevations[i+stride*int(z<ROWS)]-elevations[i-stride*int(z>0)]
			normals[i] = Vector3(-dx,2*STEP,-dz).normalized()
	# Chunking lets the elevated camera skip geometry outside its small footprint.
	for z0 in range(0,ROWS,TILE):
		for x0 in range(0,COLS,TILE):
			var mesh := SurfaceTool.new()
			mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
			for z in range(z0,z0+TILE+1):
				for x in range(x0,x0+TILE+1):
					var i := z*stride+x
					var p := LOW+Vector2(x,z)*STEP
					var track := 1.0-smoothstep(1.0,2.6,trail[i]) if course.map_seed else 0.0
					mesh.set_uv(Vector2(track,rock[i]))
					if course.map_seed:
						mesh.set_uv2(Vector2(float(powder(p)),surface[i]))
					mesh.set_normal(normals[i])
					mesh.add_vertex(Vector3(p.x,elevations[i],p.y))
			for z in TILE:
				for x in TILE:
					var a := z*(TILE+1)+x
					var c := a+TILE+2
					for i: int in [a,a+1,c,a,c,c-1]:
						mesh.add_index(i)
			var tile := MeshInstance3D.new()
			tile.mesh = mesh.commit()
			tile.material_override = fresh_material
			tile.extra_cull_margin = .4
			tiles[Vector2i(x0/TILE,z0/TILE)] = tile
			world.add_child(tile)
	_render_foothills(world)

func _render_foothills(world: Node3D):
	# A render-only apron continues the surveyed mesh out to the mountain bases.
	var corners := [Vector2i.ZERO,Vector2i(COLS,0),Vector2i(COLS,ROWS),Vector2i(0,ROWS)]
	var center := LOW+Vector2(COLS,ROWS)*STEP*.5
	var rings := [0.0,12.0,28.0,53.0,88.0,143.0,212.0,320.0]
	for side in 4:
		var first: Vector2i = corners[side]
		var last: Vector2i = corners[(side+1)%4]
		var steps := int(first.distance_to(last))
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in rings.size():
			# Only the inner strip needs to match every half-meter edge vertex.
			for k in steps+1:
				var cell := Vector2i(Vector2(first).lerp(Vector2(last),float(k)/steps).round())
				var edge := LOW+Vector2(cell)*STEP
				var offset: float = rings[j]
				var p := edge+(edge-center)/(Vector2(COLS,ROWS)*STEP*.5)*offset
				var h := elevations[cell.y*(COLS+1)+cell.x]
				var roll := -13.0+11*sin(p.x*.051+p.y*.019)*cos(p.y*.039)+8*cos(p.x*.023-p.y*.044)
				h = lerpf(h,roll,smoothstep(0,74,offset))
				surface.set_smooth_group(0)
				surface.add_vertex(Vector3(p.x,h,p.y))
		for j in rings.size()-1:
			for k in steps:
				var a := j*(steps+1)+k
				var b := a+steps+1
				for i: int in [a,b,b+1,a,b+1,a+1]:
					surface.add_index(i)
		surface.generate_normals()
		var foothill := MeshInstance3D.new()
		foothill.mesh = surface.commit()
		foothill.material_override = fresh_material
		foothill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(foothill)
