extends "res://tests/route.gd"

# Compare identical inputs on the flat trestle, clear of snow drag and grade.
func on_deck(speed: float):
	game.recover()
	game.point = Vector2(3,-36)
	game.heading = 0
	game.speed = speed
	game._position_truck(DT,true)

func run():
	root.add_child(game)
	game.set_physics_process(false)
	game.audio.muted = true
	var results := {}
	for key in Game.Fleet.MODELS:
		game.select_vehicle(key)
		game.action()
		check(game.vehicle==key and game.body.mesh==game.world.models[key],"selected mesh")
		on_deck(0)
		for i in 30:
			game.drive(DT,true,false,0)
		var launch := game.speed
		on_deck(4)
		for i in 20:
			game.drive(DT,true,false,1)
		var turn := game.heading
		on_deck(6)
		for i in 12:
			game.drive(DT,false,true,0)
		var braking := 6-game.speed
		on_deck(0)
		game._position_truck(DT,false,6)
		var risk := game.risk
		on_deck(game.stats.top_speed)
		game.drive(DT,true,false,0)
		check(is_equal_approx(game.speed,game.stats.top_speed),"advertised road speed")
		results[key] = {"launch":launch, "turn":turn, "braking":braking, "risk":risk, "speed":game.speed}
		print(key," ",results[key])
		game.change_route()
	var scout: Dictionary = results.Truck
	var pickup: Dictionary = results.Pickup
	var van: Dictionary = results.Van
	check(pickup.launch>scout.launch and scout.launch>van.launch,"pickup accelerates hardest")
	check(scout.turn>van.turn and van.turn>pickup.turn,"Scout turns tightest")
	check(scout.braking>pickup.braking and pickup.braking>van.braking,"van needs the longest stop")
	check(pickup.risk<scout.risk and scout.risk<van.risk,"higher center of mass raises tip risk")
	check(van.speed>scout.speed and scout.speed>pickup.speed,"van is fastest on the trestle")
	game.audio.stop_loops()
	await create_timer(.16).timeout
	quit(1 if failures else 0)
