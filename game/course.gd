extends RefCounted

# A lightweight survey shared by the title preview, terrain, scenery and driver.
# No meshes or physics objects are allocated when shuffling the survey.
enum Region { FOREST, ALPINE, LAKES, TIMBER, SNOWFIELD }
const REGIONS := ["Spruce Hollow","Granite Range","Glacier Basin","Birch Valley","White Divide"]

enum Hazard { LEDGES, GROVE, ICE, CREVICE }
class Section:
	var kind: Hazard
	var index: int
	var side: float

	func _init(hazard: Hazard, at: int, direction: float):
		kind = hazard
		index = at
		side = direction

var map_seed := 0
var region := Region.FOREST
var start_site := 0
var backwards := false
var fog := .0038
var snowfall := 310
var sun_angle := Vector2(-42,42)
var tree_line := 27.0
var shoulder_width := 2.4
var mountains: Array[Vector4] = []
var branch_names := ["Lift trail","Steep chute"]
var valley_fork := false
var powder_cut := false
var fork_gate := 5
var has_bridge := true
var bridge_gate := 1
var has_lake := true
var lake_height := .55
var camps: Array[Vector2] = []
var road := PackedVector2Array()
var shortcut := PackedVector2Array()
var grades := PackedFloat32Array()
var cut := PackedFloat32Array()
var stops: Array[Vector2] = []
var gates: Array[Vector2] = []
var stations: Array[int] = []
var gate_indices: Array[int] = []
var ends: Array[int] = []
var fork_index: int
var join_index: int
var deck_x := 3.0
var lake := Vector2(-6,-63)
var radii := Vector2(24,15)
var drifts := [Vector2(79,4),Vector2(104,-37)]
var drift_sizes := [13.0,9.0]
var outcrops := [Vector2(64,-120),Vector2(69,-120),Vector2(74,-122),Vector2(81,-124),
	Vector2(144,-116),Vector2(139,-111),Vector2(131,-107)]
var towers := [Vector2(51,-129),Vector2(57,-148),Vector2(77,-153),Vector2(103,-142),Vector2(118,-139)]
var sections: Array[Section] = []
var metres := PackedFloat32Array([0.0])
var length_m := 0.0
var climb_m := 0.0

func bridge_entry() -> Vector2:
	return Vector2(deck_x,-43 if backwards else -29)

func gate_radius(index: int) -> float:
	if not map_seed:
		return 2.45
	if basin(gates[index])<1.2:
		return 2.9
	return [2.15,2.23,2.55,2.35,2.8][region]

func basin(p: Vector2) -> float:
	if not has_lake:
		return INF
	return ((p-lake)/radii).length()+.042*sin(p.x*.42+p.y*.31)

func survey(points: Array, branch: Array, anchors: Array, branch_anchors: Array):
	road = _sample(points,true)
	shortcut = _sample(branch,false)
	fork_index = road.find(branch[0])
	join_index = road.find(branch[-1])
	for p in stops:
		stations.append(road.find(p))
	for p in gates:
		gate_indices.append(road.find(p))
	grades = _profile(road,anchors)
	cut = _profile(shortcut,branch_anchors)
	if map_seed and has_lake:
		_level_lake()
	for i in range(1,road.size()):
		length_m += road[i].distance_to(road[i-1])
		metres.append(length_m)
		climb_m += maxf(0,grades[i]-grades[i-1])

func _level_lake():
	# Sink a level basin into the local grade, then feather the approaches
	# by distance along the trail, including across the loop seam.
	lake_height = INF
	for i in road.size():
		if basin(road[i])<1.2:
			lake_height = minf(lake_height,grades[i])
	for i in road.size():
		if basin(road[i])<1.55:
			grades[i] = lake_height
	for direction in [-1,1]:
		var prev := road.size()-1 if direction<0 else 0
		for step in range(1,road.size()):
			var i: int = prev+direction
			grades[i] = minf(grades[i],grades[prev]+road[i].distance_to(road[prev])*.32)
			prev = i

func _sample(points: Array, loop: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := points.size()
	for i in range(count if loop else count-1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i+1)%count]
		var prev: Vector2 = points[i-1] if loop or i>0 else a*2-b
		var post: Vector2 = points[(i+2)%count] if loop or i+2<count else b*2-a
		var steps := int(ceil(a.distance_to(b)/1.6))
		for k in steps:
			out.append(a.cubic_interpolate(b, prev, post, float(k)/steps))
	out.append(points[0] if loop else points[-1])
	return out

func _profile(path: PackedVector2Array, anchors: Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var first := 0
	for j in range(1,anchors.size()):
		var end := path.find(anchors[j][0],first+1)
		assert(end>first)
		# Frostline was tuned by sample index. New splines use distance so
		# a cluster of samples on a tight turn can't concentrate the climb.
		var distance := 0.0
		if map_seed:
			for i in range(first,end):
				distance += path[i].distance_to(path[i+1])
		var traveled := 0.0
		for i in range(first,end):
			var weight := traveled/distance if map_seed else float(i-first)/(end-first)
			result.append(lerpf(anchors[j-1][1],anchors[j][1],weight))
			traveled += path[i].distance_to(path[i+1])
		first = end
	result.append(anchors[-1][1])
	return result
