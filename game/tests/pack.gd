extends SceneTree

# Run with --main-pack <release.pck> --script <absolute path to this file>.
func _initialize():
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var vehicle_shader: Shader = load("res://vehicle.gdshader")
	var checks := {
		"Frostline default": game.selected.map_seed==0 and game.world.course.gates.size()==13,
		"Enamel": game.body.material_override.shader==vehicle_shader,
		"Tires": game.wheels.size()==4 and game.wheels.all(func(w):
			return w.material_override.shader==vehicle_shader and w.material_override.get_shader_parameter("wheel")),
		"Woodland": game.world.models.has_all(["BlueSpruce","Lodgepole","Rowan","ShorePine"]),
		"Distinct deliveries": game.parcels.size()==2 and game.parcels[0].mesh!=game.parcels[1].mesh,
		"Coilovers": game.shocks.size()==4 and game.shocks.all(func(shock): return shock.has_method("pose")),
		"Suspension": game.suspension.has_method("settle_wheels"),
		"Audio": game.audio.has_method("spill") and game.audio.has_method("touchdown")
	}
	game.set_physics_process(false)
	var scout_speed: float = game.stats.top_speed
	for key in ["Pickup","Van"]:
		game.select_vehicle(key)
		checks[key] = game.body.mesh==game.world.models[key] and game.body.material_override.shader==vehicle_shader
		checks[key+" speed"] = game.stats.top_speed<scout_speed if key=="Pickup" else game.stats.top_speed>scout_speed
	game.select_map(true)
	await game.action()
	checks["Random map"] = game.world.course==game.generated and game.world.course.map_seed!=0 and game.mode==game.Mode.DRIVING
	checks["Van rack"] = game.vehicle=="Van" and game.parcels[0].position.y>2.2
	print("Loaded scene: ",checks)
	game.audio.stop_loops()
	quit(1 if checks.values().has(false) else 0)
