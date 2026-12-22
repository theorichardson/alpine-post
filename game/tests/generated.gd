extends "res://tests/route.gd"

const Hazard = Game.Routes.Hazard

func check_sections():
	var c := game.world.course
	var ground := game.world.terrain
	for section in c.sections:
		var k := section.index
		var p := c.road[k]
		var side := (c.road[k+1]-c.road[k-1]).normalized().orthogonal()*section.side
		match section.kind:
			Hazard.ICE:
				check(ground.ice(p) and ground.impact_surface(p)==&"ice","slick patch at "+str(k))
				check(ground.compress(p)==0,"no snow cut through road ice")
			Hazard.LEDGES:
				var high := p+side*.88
				check(ground.impact_surface(high)==&"rock","exposed ledge at "+str(k))
				check(ground.sample(high)>ground.sample(p-side*.88)+.15,"raised tire line at "+str(k))
			Hazard.CREVICE:
				var slot := p+side*3.55
				check(ground.crevice(slot) and ground.sample(slot)<ground.sample(p)-2,"open crevice at "+str(k))
				check(not ground.crevice(p+side*.9),"solid wheel track at "+str(k))
			Hazard.GROVE:
				var trees := 0
				for group in game.world.solids.values():
					for obstacle in group:
						if obstacle.label=="Tree" and p.distance_to(obstacle.center)<8 and ground.distance(obstacle.center)<3.6:
							trees += 1
				check(trees>=2,"close trees at "+str(k))

func run():
	root.add_child(game)
	game.set_physics_process(false)
	game.audio.muted = true
	check(game.selected.map_seed==0,"original course is the default")
	game.select_map(true)
	var first := game.selected
	game.shuffle_map()
	check(first.region!=game.selected.region and game.world.course==game.classic,"shuffle changes region without rebuilding")
	var seeds := OS.get_cmdline_user_args()
	if not seeds.is_empty() and seeds[0] in Game.Fleet.MODELS:
		game.select_vehicle(seeds[0])
		seeds = seeds.slice(1)
	if seeds.is_empty():
		seeds = PackedStringArray(["1","2","3","4","5","17","25","78","322771","859503"])
	for number in seeds:
		game.generated = Game.Routes.new().generate(number.to_int())
		game.select_map(true)
		await game.action()
		var c := game.world.course
		print("Survey ",c.map_seed," ",c.REGIONS[c.region]," ",c.start_site," reversed=",c.backwards,
			" trestle=",c.has_bridge," ice=",c.has_lake," gates=",c.ends," climb=",roundi(c.climb_m))
		check(c==game.selected and game.mode==Game.Mode.DRIVING,"start selected survey")
		check(c.map_seed==number.to_int(),"survey did not require fallback")
		check_sections()
		for path: PackedVector2Array in [c.road,c.shortcut]:
			for p in path:
				check(game.world.resolve(p,2.1)==p,"trail clear of solid obstacles")
		if c.has_bridge:
			game.gate = c.bridge_gate
			game.stage = int(game.gate>=c.ends[0])+int(game.gate>=c.ends[1])
			game.checkpoint = c.gate_indices[game.gate-1]
			game.recover()
			check(game.guide==c.bridge_entry(),"compass points to the approach side of the trestle")
		else:
			check(game.world.terrain.river(Vector2(3,-36))==INF,"no invisible gorge")
		for short in [false,true]:
			game.start()
			check(game.world.course==c,"restart keeps current survey")
			check(game.body.mesh==game.world.models[game.vehicle],"vehicle kept across a new survey")
			follow_route(short)
			check(game.mode==Game.Mode.FINISHED,"return to depot")
		game.change_route()
	game.select_map(false)
	await game.action()
	check(game.world.course==game.classic and game.world.course.gates.size()==13 and game.gate==0 and game.stage==0,"return to Frostline")
	game.audio.stop_loops()
	await create_timer(.16).timeout
	print("Failures: ",failures)
	quit(1 if failures else 0)
