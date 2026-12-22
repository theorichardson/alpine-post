extends SceneTree

# Compare the actual driving meshes at rest and in different light directions.
func _initialize():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.set_process_unhandled_key_input(false)
	game.hud.hide()
	game.snow.hide()
	for view: String in ["front","wheel","rear","chase"]:
		match view:
			"front":
				game.camera.position = game.truck.position+Vector3(3.95,2.66,-4.59)
				game.camera.look_at(game.truck.position+Vector3(0,1.09,0))
				game.camera.fov = 31
			"wheel":
				var center: Vector3 = game.wheels[1].global_position
				game.camera.position = center+Vector3(1.68,.44,-1.26)
				game.camera.look_at(center+Vector3.UP*.13)
				game.camera.fov = 36
			"rear":
				game.truck.rotate_y(PI*.67)
				game.camera.position = game.truck.to_global(Vector3(-3.65,2.72,4.51))
				game.camera.look_at(game.truck.position+Vector3(0,1.07,0))
				game.camera.fov = 32
			"chase":
				game.start()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := "user://vehicle-"+view+".png"
		var result := root.get_texture().get_image().save_png(path)
		if result!=OK:
			push_error("Could not save "+path)
			quit(1)
			return
		print(path," at ",game.camera.position)
	game.audio.stop_loops()
	quit()
