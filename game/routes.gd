extends RefCounted

const Course = preload("res://course.gd")
const Region = Course.Region
const Hazard = Course.Hazard
const Terrain = preload("res://terrain.gd")
var rng := RandomNumberGenerator.new()
var plan: Course
var points: Array[Vector2] = []
var elevations := {}

func generate(map_seed: int) -> Course:
	# Use a private stream so previews and failed attempts never change scenery.
	rng.seed = map_seed
	for attempt in 64:
		plan = Course.new()
		plan.map_seed = map_seed
		points.clear()
		elevations.clear()
		_region()
		_layout()
		if valid(plan) and _sections():
			_hazards()
			return plan
	# Bounded fallback to a regression-tested survey, with its actual seed.
	if map_seed!=1:
		return generate(1)
	return null

func _point(p: Vector2, height := NAN, gate := false):
	points.append(p)
	if not is_nan(height):
		elevations[p] = height
	if gate:
		plan.gates.append(p)

func _stop(p: Vector2, height: float):
	_point(p,height)
	plan.stops.append(p)

func _region():
	plan.region = posmod(plan.map_seed,Course.REGIONS.size()) as Course.Region
	plan.start_site = rng.randi_range(0,2)
	plan.backwards = rng.randf()<.5
	plan.has_bridge = rng.randf()<[.26,.43,.18,.85,.12][plan.region]
	plan.has_lake = rng.randf()<[.28,.25,1.0,.34,.53][plan.region]
	plan.tree_line = [39,17,28,34,19][plan.region]
	plan.shoulder_width = [2.5,2.05,3.3,2.8,3.9][plan.region]
	plan.sun_angle = Vector2(rng.randf_range(-61,-24),rng.randf_range(-170,170))
	plan.fog = rng.randf_range(.002,.005)
	plan.snowfall = rng.randi_range(30,300)
	if plan.region==Region.SNOWFIELD:
		plan.fog = rng.randf_range(.0055,.008)
		plan.snowfall = rng.randi_range(520,820)
	elif plan.region==Region.TIMBER:
		plan.sun_angle.x = -20
	for i in 9:
		# x, z, radius and relief of each surrounding mountain.
		var relief := rng.randf_range(12,32)*(1.55 if plan.region==Region.ALPINE else 1.0)
		plan.mountains.append(Vector4(rng.randf_range(-42,192),rng.randf_range(-189,46),
			rng.randf_range(35,82),relief))

func _layout():
	# Survey the geography first. Any of the three settlements can later
	# become the depot, with the deliveries on either side in travel order.
	var low := rng.randf_range(3,10)
	var high := rng.randf_range(32,46) if plan.region==Region.ALPINE else rng.randf_range(23,36)
	var south := rng.randf_range(4,10) if plan.has_bridge else rng.randf_range(5,22)
	_point(Vector2.ZERO,south)
	_point(Vector2(0,-9))
	if plan.has_bridge:
		var x := rng.randi_range(-12,10)
		plan.deck_x = x
		_point(Vector2(x,-23),3,true)
		_point(Vector2(x,-28))
		_point(Vector2(x,-32))
		_point(Vector2(x,-36))
		_point(Vector2(x,-40))
		_point(Vector2(x,-44))
		_point(Vector2(x,-49),3,true)
	else:
		var bend := rng.randi_range(-27,-10)
		_point(Vector2(bend,-24),rng.randf_range(8,17),true)
		if rng.randf()<.5:
			_point(Vector2(bend-6,-42))
			_point(Vector2(bend+8,-51),rng.randf_range(9,21),true)
		else:
			_point(Vector2(12,-45),low,true)
	var west_lake := Vector2(-rng.randi_range(6,24),-rng.randi_range(66,72))
	_point(west_lake,low,true)
	_point(Vector2(3,-80))
	var cabin := Vector2(rng.randi_range(12,32),-rng.randi_range(95,103))
	_stop(cabin,rng.randf_range(8,14))

	# Both lines start at the logging camp and share a saddle. The longer
	# lift trail trades distance for a shallower climb and a scenic overlook.
	var fork := Vector2(rng.randi_range(39,52),-rng.randi_range(121,127))
	var summit := Vector2(rng.randi_range(102,116),-rng.randi_range(132,140))
	var base := rng.randf_range(12,19)
	var top := high if plan.region==Region.ALPINE else rng.randf_range(11,30)
	_point(cabin.lerp(fork,.56)+Vector2(3,1),NAN,true)
	_point(fork,base)
	var crest := -rng.randi_range(163,183)
	var west := fork.x-rng.randi_range(11,28)
	_point(Vector2(west,-145))
	_point(Vector2(west+6,crest+4),lerpf(base,high,.55))
	if rng.randi()%2:
		_point(Vector2(west+29,crest))
		_point(Vector2(summit.x-27,crest+6),lerpf(high,top,.45))
		_point(summit+Vector2(-24,-12))
	else:
		_point(Vector2(56,crest+12),high)
		_point(Vector2(77,crest))
		_point(summit+Vector2(-10,-29))
	_point(summit,top)
	var a := fork.lerp(summit,.27)+Vector2(0,7)
	var b := fork.lerp(summit,.63)+Vector2(0,rng.randf_range(6,11))
	var branch := [fork,a,b,summit]
	var cut := [[fork,base],[a,lerpf(base,top,.17)],[b,lerpf(base,top,.74)],[summit,top]]

	# A high traverse, a descending turn and a level delivery pad. Vary the
	# width of the valley independently of the pass and the return trail.
	var east := rng.randi_range(150,182)
	var ridge := Vector2(east,-rng.randi_range(118,133))
	_point(Vector2((east+summit.x)*.5,summit.y-9),NAN,true)
	_point(ridge,lerpf(top,high,.65))
	_point(ridge+Vector2(-9,18),NAN,true)
	var lookout := Vector2(east-rng.randi_range(8,27),-rng.randi_range(75,85))
	# Finish the steep descent before turning onto the delivery pad.
	var shelf := rng.randf_range(14,26)
	_point(Vector2(lookout.x-9,-97),shelf+2)
	_stop(lookout,shelf)
	var spur := lookout+Vector2(12,15)
	_point(spur)
	_point(Vector2(lookout.x-6,-46),rng.randf_range(11,23),true)
	var elbow := rng.randi_range(71,99)
	var runout := Vector2(rng.randi_range(124,155),-rng.randi_range(6,20))
	var lake_sites := [runout,ridge]
	if not plan.has_bridge:
		lake_sites.append(west_lake)
	if rng.randf()<.68:
		_point(Vector2(elbow+15,-59))
		_point(Vector2(elbow,-44),low,true)
		lake_sites.append(Vector2(elbow,-44))
		_point(runout.lerp(Vector2(elbow,-44),.48)+Vector2(0,-3),NAN,true)
		_point(runout,rng.randf_range(6,23))
	else:
		# Open valley run instead of an inland switchback.
		_point(runout,rng.randf_range(9,18),true)
	if rng.randi()%2:
		_point(Vector2(runout.x-6,19),NAN,true)
		_point(Vector2(94,32),high*.78)
		_point(Vector2(72,13),NAN,true)
	else:
		_point(Vector2(110,1),NAN,true)
		_point(Vector2(86,-9),high*.64)
		_point(Vector2(71,6),NAN,true)
		_point(Vector2(67,27),NAN,true)
	_point(Vector2(46,rng.randi_range(24,39)),rng.randf_range(6,16),true)
	_point(Vector2(31,12))
	_point(Vector2(14,19),south,true)
	_point(Vector2(2,12))
	plan.stops.append(Vector2.ZERO)
	# Sometimes the mountain pass is mandatory. The choice then moves to
	# the lowlands: follow the looping valley or cut across its eastern lip.
	plan.valley_fork = lake_sites.has(Vector2(elbow,-44)) and plan.region!=Region.ALPINE and rng.randf()<.62
	if plan.valley_fork:
		for i in range(points.find(spur)+1,points.find(runout)):
			plan.gates.erase(points[i])
		plan.gates.append(points[points.find(fork)+2])
		plan.gates.append(points[points.find(fork)+4])
		elevations[spur] = shelf
		var bypass := spur.lerp(runout,.5)+Vector2(12,0)
		branch = [spur,bypass,runout]
		cut = [[spur,shelf],[runout,elevations[runout]]]
		lake_sites.erase(runout)
		lake_sites.erase(Vector2(elbow,-44))
	for p in [Vector2(3,-80),ridge,Vector2(31,12),Vector2(94,32),Vector2(86,-9)]:
		if points.has(p) and rng.randf()<.45:
			plan.gates.append(p)
	if plan.has_lake:
		plan.lake = lake_sites[rng.randi_range(0,lake_sites.size()-1)]
		plan.radii = Vector2(rng.randf_range(16,23),rng.randf_range(13,18))
	plan.towers.clear()
	if not plan.valley_fork and (plan.region==Region.ALPINE or rng.randf()<.18):
		plan.towers = [fork+Vector2(5,-7),Vector2(west+14,crest+15),
			Vector2(67,crest+18),summit+Vector2(-12,-12),summit+Vector2(9,2)]
	_order_run(branch,cut)

func _order_run(branch: Array, cut: Array):
	var start := points.find(plan.stops[plan.start_site])
	var ordered: Array[Vector2] = []
	var anchors := []
	var gates := plan.gates.duplicate()
	var stops := plan.stops.duplicate()
	plan.stops.clear()
	plan.gates.clear()
	if plan.backwards:
		branch.reverse()
		cut.reverse()
	for i in points.size()+1:
		var p := points[posmod(start+(-i if plan.backwards else i),points.size())]
		if elevations.has(p):
			anchors.append([p,elevations[p]])
		if i and p in stops:
			plan.stops.append(p)
			plan.ends.append(plan.gates.size())
		if i==points.size():
			break
		ordered.append(p)
		if p in gates:
			plan.gates.append(p)
		if p==branch[0]:
			plan.fork_gate = plan.gates.size()
		if plan.has_bridge and p==Vector2(plan.deck_x,-32):
			plan.bridge_gate = plan.gates.size()
	plan.survey(ordered,branch,anchors,cut)

# Schedule by travelled distance, including when the depot or direction changes.
# A section occupies about 16 m. Leave a run-up and room to recover between them.
func _sections() -> bool:
	var choices := [Hazard.LEDGES,Hazard.GROVE,Hazard.ICE,Hazard.CREVICE]
	choices.append([Hazard.GROVE,Hazard.LEDGES,Hazard.ICE,Hazard.GROVE,Hazard.CREVICE][plan.region])
	var next := rng.randf_range(16,27)
	var previous := -1
	for i in range(3,plan.road.size()-3):
		var distance := plan.metres[i]
		if distance<next:
			continue
		var p := plan.road[i]
		if plan.basin(p)<1.6 or (plan.has_bridge and p.distance_to(Vector2(plan.deck_x,-36))<17):
			continue
		if p.distance_to(plan.shortcut[0])<12 or p.distance_to(plan.shortcut[-1])<12:
			continue
		if plan.stops.any(func(q): return p.distance_to(q)<16):
			continue
		var near_gate := plan.gates.any(func(q): return p.distance_to(q)<6.5)
		# A tilted lip on the inside of a hairpin can undercut the exit.
		var turn := absf((p-plan.road[i-3]).angle_to(plan.road[i+3]-p))
		var grade := absf(plan.grades[i+1]-plan.grades[i-1])/(plan.metres[i+1]-plan.metres[i-1])
		var options := choices.filter(func(kind):
			if kind==previous:
				return false
			match kind:
				Hazard.ICE: return grade<=.29 and turn<.75 and not near_gate
				Hazard.LEDGES: return grade<=.38 and not near_gate
				Hazard.CREVICE: return turn<.68 and not near_gate
			return true)
		if options.is_empty():
			continue
		var kind: int = options[rng.randi_range(0,options.size()-1)]
		plan.sections.append(Course.Section.new(kind,i,1 if rng.randi()%2 else -1))
		previous = kind
		next = distance+rng.randf_range(33,48)
	# Never accept an empty opening, even on a short, reversed lake leg.
	return not plan.sections.is_empty() and plan.metres[plan.sections[0].index]<=45 and plan.sections[0].index<plan.stations[0]

func _hazards():
	plan.drifts.clear()
	plan.drift_sizes.clear()
	plan.outcrops.clear()
	var powder_count: int = [3,1,2,2,7][plan.region]
	var used: Array[Vector2] = plan.stops.duplicate()
	if plan.has_bridge:
		used.append(Vector2(plan.deck_x,-36))
	for attempt in 120:
		if powder_count==0:
			break
		var p := plan.road[rng.randi_range(5,plan.road.size()-6)]
		if plan.basin(p)<1.8 or used.any(func(q): return p.distance_to(q)<27):
			continue
		var radius := rng.randf_range(10,21)
		if plan.sections.any(func(s): return s.kind==Hazard.ICE and p.distance_to(plan.road[s.index])<radius+8):
			continue
		used.append(p)
		plan.drifts.append(p)
		plan.drift_sizes.append(radius)
		powder_count -= 1
	if plan.region in [Region.TIMBER,Region.FOREST]:
		plan.camps.assign(plan.drifts.slice(0,4))
	plan.branch_names[0] = "Valley loop" if plan.valley_fork else ("Lift trail" if plan.towers else "High trail")
	plan.powder_cut = plan.region in [Region.SNOWFIELD,Region.FOREST] or rng.randf()<.25
	# If the choice comes first, put a slab or the leading edge of a drift
	# within 10 m of the split, even on a long valley shortcut.
	var early := plan.fork_index<plan.sections[0].index
	var entry := 0
	if early:
		var distance := 0.0
		for i in range(1,plan.shortcut.size()):
			distance += plan.shortcut[i].distance_to(plan.shortcut[i-1])
			if distance>(29 if plan.powder_cut else 10):
				break
			entry = i
	if plan.powder_cut:
		plan.branch_names[1] = "Deep powder"
		plan.drifts.append(plan.shortcut[entry if early else plan.shortcut.size()/2])
		plan.drift_sizes.append(21.0)
	else:
		plan.branch_names[1] = "Rock chute"
		if early:
			plan.outcrops.append(plan.shortcut[entry])
		for f in [.26,.36,.46,.58]:
			plan.outcrops.append(plan.shortcut[roundi(f*plan.shortcut.size())])

func _lake_crossing(c: Course) -> bool:
	if c.stops.any(func(p): return c.basin(p)<1.85):
		return false
	for p in c.shortcut:
		if c.basin(p)<2.15:
			return false
	var crossed := false
	for p in c.road:
		if c.basin(p)<1.08:
			crossed = true
			break
	if not crossed:
		return false
	# The ice has to be one crossing. A later trail that only clips the shore
	# tilts the bench and rolls the truck.
	for i in c.road.size():
		if c.basin(c.road[i])>=2.05:
			continue
		var near := false
		for step in range(-14,15):
			if c.basin(c.road[posmod(i+step,c.road.size())])<1.08:
				near = true
				break
		if not near:
			return false
	return true

func valid(c: Course) -> bool:
	# The terrain stamp reaches 33 cells beyond each sample. Keep even the
	# outside of a spline bend inside the bake, not just the control points.
	var bounds := Rect2(Terrain.LOW,Vector2(Terrain.COLS,Terrain.ROWS)*Terrain.STEP).grow(-17)
	if c.length_m<540 or c.length_m>1000 or c.climb_m<26:
		return false
	if c.has_lake and not _lake_crossing(c):
		return false
	if c.has_bridge:
		for p in c.road:
			if p.y<=-30 and p.y>=-42 and absf(p.x-c.deck_x)<8 and absf(p.x-c.deck_x)>.4:
				return false
	if not is_equal_approx(c.grades[0],c.grades[-1]) or not is_equal_approx(c.grades[c.fork_index],c.cut[0]) or not is_equal_approx(c.grades[c.join_index],c.cut[-1]):
		return false
	# A clean recovery needs a straight, unobstructed run before the next
	# objective. The pass must remain optional all the way to the saddle.
	var last := 0
	var gate := 0
	for stage in c.ends.size():
		while gate<c.ends[stage]:
			var index := c.gate_indices[gate]
			if index<=last or c.road[last].distance_to(c.road[index])<10:
				return false
			if index>=c.fork_index and index<=c.join_index:
				return false
			last = index
			gate += 1
		var station := c.stations[stage] if stage<2 else c.road.size()-1
		if station<=last or c.road[last].distance_to(c.road[station])<12:
			return false
		last = station
	for branch in [false,true]:
		var path := c.shortcut if branch else c.road
		var heights := c.cut if branch else c.grades
		var max_grade := .86 if branch else .54
		for i in path.size():
			if not bounds.has_point(path[i]):
				return false
			if i>0 and absf(heights[i]-heights[i-1])>path[i].distance_to(path[i-1])*max_grade:
				return false
			if i>=2 and i+2<path.size():
				var incoming := path[i]-path[i-2]
				var outgoing := path[i+2]-path[i]
				if incoming.length()<1 or absf(incoming.angle_to(outgoing))>1.02:
					return false
	# Reject folds and close passes that could stamp incompatible grades
	# across one another. Only the shared approaches may meet the chute.
	for i in range(0,c.road.size()-1,3):
		var p := c.road[i]
		for j in range(i+10,mini(c.road.size(),c.road.size()+i-10),3):
			if p.distance_squared_to(c.road[j])<64:
				return false
		if absi(i-c.fork_index)>9 and absi(i-c.join_index)>9:
			for j in range(0,c.shortcut.size(),3):
				if p.distance_squared_to(c.shortcut[j])<64:
					return false
	for index in c.stations:
		var pad := c.road[index]+c.road[index].direction_to(c.road[index+1]).orthogonal()*8
		for path: PackedVector2Array in [c.road,c.shortcut]:
			for p in path:
				if pad.distance_squared_to(p)<36:
					return false
	return true
