extends SceneTree

const Game = preload("res://main.gd")
var game := Game.new()

func _initialize():
	call_deferred("run")

func capture(label: String):
	for frame in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("user://map-"+label+".png")

func click(rect: Rect2):
	var event := InputEventMouseButton.new()
	event.position = rect.get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	game.hud._gui_input(event)

func press(key: Key):
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	game._unhandled_key_input(event)

func run():
	root.add_child(game)
	game.set_physics_process(false)
	game.audio.muted = true
	await capture("classic")
	assert(game.vehicle=="Truck" and game.hud.vehicles.size()==3)
	click(game.hud.vehicles[1])
	assert(game.body.mesh==game.world.models.Pickup and game.parcels[0].position.y<1.2)
	await capture("pickup")
	press(KEY_3)
	assert(game.body.mesh==game.world.models.Van and game.parcels[0].position.y>2.2)
	await capture("van")
	click(game.hud.random_map)
	await process_frame
	await process_frame
	var first := game.selected
	click(game.hud.shuffle)
	assert(game.selected!=first and game.selected!=game.classic)
	var args := OS.get_cmdline_user_args()
	game.generated = Game.Routes.new().generate(322771 if args.is_empty() else args[0].to_int())
	game.select_map(true)
	await capture("preview")
	click(game.hud.button)
	for i in 10:
		await process_frame
		if game.mode==Game.Mode.DRIVING:
			break
	assert(game.mode==Game.Mode.DRIVING and game.world.course==game.generated)
	press(KEY_1)
	assert(game.vehicle=="Van" and game.parcels[1].position.y>2.2)
	await capture("start-%d"%game.selected.region)
	game.gate = game.selected.fork_gate
	game.stage = int(game.gate>=game.selected.ends[0])+int(game.gate>=game.selected.ends[1])
	game.checkpoint = game.selected.gate_indices[game.gate-1] if game.gate else 0
	if game.stage:
		game.checkpoint = maxi(game.checkpoint,game.selected.stations[game.stage-1])
	game.recover()
	await capture("pass")
	game.mode = Game.Mode.PAUSED
	await capture("paused")
	click(game.hud.change)
	assert(game.mode==Game.Mode.TITLE and game.selected==game.generated)
	assert(game.vehicle=="Van")
	await capture("return")
	press(KEY_1)
	assert(game.body.mesh==game.world.models.Truck and game.parcels[1].position.y<1.2)
	game.audio.stop_loops()
	await create_timer(.16).timeout
	quit()
