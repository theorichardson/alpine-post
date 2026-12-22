extends SceneTree

const Routes = preload("res://routes.gd")

func challenges(plan: Routes.Course) -> bool:
	if plan.sections.is_empty():
		return false
	var first := plan.sections[0].index
	if first>=plan.stations[0] or plan.metres[first]>45:
		return false
	var last := -1
	var kinds := {}
	for s in plan.sections:
		var p := plan.road[s.index]
		if s.kind==last or plan.stops.any(func(q): return p.distance_to(q)<16):
			return false
		last = s.kind
		kinds[s.kind] = true
	if kinds.size()<3:
		return false
	if plan.fork_index<first:
		var distance := plan.metres[plan.fork_index]
		for i in range(1,plan.shortcut.size()):
			var q := plan.shortcut[i]
			distance += q.distance_to(plan.shortcut[i-1])
			if q in plan.outcrops or (plan.powder_cut and q.distance_to(plan.drifts[-1])<plan.drift_sizes[-1]):
				return distance<=45
		return false
	return true

func _initialize():
	var generator := Routes.new()
	var unique := {}
	var openings := {}
	var crossings := {}
	var first_hazards := {}
	var forks := {}
	var valley_forks := 0
	var gate_counts := {}
	var lake_legs := {}
	var climbs := Vector2(INF,-INF)
	var shortest := INF
	var longest := 0.0
	for number in range(1,501):
		var plan := generator.generate(number)
		if plan==null or plan.map_seed!=number or not generator.valid(plan) or not challenges(plan):
			printerr("Invalid route for seed ",number)
			quit(1)
			return
		unique[hash(plan.road)] = true
		var kind := plan.sections[0].kind
		first_hazards[kind] = first_hazards.get(kind,0)+1
		openings[[plan.start_site,plan.backwards]] = true
		var water := [plan.has_bridge,plan.has_lake]
		crossings[water] = crossings.get(water,0)+1
		var fork_leg := int(plan.fork_gate>=plan.ends[0])+int(plan.fork_gate>=plan.ends[1])
		forks[[fork_leg,plan.branch_names[1]]] = true
		valley_forks += int(plan.valley_fork)
		gate_counts[plan.gates.size()] = true
		if plan.has_lake:
			var at := plan.road.find(plan.lake)
			lake_legs[int(at>=plan.stations[0])+int(at>=plan.stations[1])] = true
		climbs.x = minf(climbs.x,plan.climb_m)
		climbs.y = maxf(climbs.y,plan.climb_m)
		shortest = minf(shortest,plan.length_m)
		longest = maxf(longest,plan.length_m)
		if number%50==0:
			var replay := generator.generate(number)
			var details := func(s): return [s.kind,s.index,s.side]
			if replay.sections.map(details)!=plan.sections.map(details) or replay.road!=plan.road or replay.grades!=plan.grades or replay.shortcut!=plan.shortcut or replay.drifts!=plan.drifts or replay.mountains!=plan.mountains:
				printerr("Seed did not reproduce: ",number)
				quit(1)
				return
	print("500 surveys: ",unique.size()," distinct, ",roundi(shortest),"–",roundi(longest)," m")
	print("Openings: ",openings.size()," bridge/ice: ",crossings," fork combinations: ",forks.size(),
		" lake legs: ",lake_legs.size()," climb range: ",climbs)
	print("Valley bypasses: ",valley_forks," gate counts: ",gate_counts.keys())
	print("First hazards within 45 m: ",first_hazards)
	var varied := first_hazards.size()==4 and openings.size()==6 and crossings.size()==4 and forks.size()==6 and lake_legs.size()==3
	varied = varied and valley_forks>=40 and gate_counts.size()>=4
	quit(0 if unique.size()==500 and varied and climbs.y-climbs.x>25 else 1)
