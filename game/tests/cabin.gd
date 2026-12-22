extends "res://tests/route.gd"

func press(key: Key):
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	game._unhandled_key_input(event)

func check_view(inside: bool):
	var cab := game.cabin
	check(cab.visible==inside,"cab visibility")
	if inside:
		check(game.camera.global_position.is_equal_approx(cab.eye.global_position),"driver's seat follows chassis")
		check(game.body.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"windshield unobstructed")
		check(cab.mirror_camera.global_basis.z.dot(game.body.global_basis.z)<-.95,"mirror faces rear")
	else:
		check(game.camera.position.distance_to(game.truck.position)>3,"outside camera")
		check(game.body.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"exterior visible")
		check(cab.rear.render_target_update_mode==SubViewport.UPDATE_DISABLED,"mirror off outside")

func run():
	root.add_child(game)
	game.set_physics_process(false)
	game.audio.muted = true
	check(not game.first_person,"chase by default")
	press(KEY_V)
	check(game.first_person,"choose first person before starting")
	var seats := []
	for key in Game.Fleet.MODELS:
		game.select_vehicle(key)
		check_view(false)
		game.action()
		check_view(true)
		var cab := game.cabin
		var seat := cab.eye.position
		check(not seats.has(seat),"vehicle-specific eye point")
		seats.append(seat)
		for i in 16:
			game.drive(DT,true,false,1,true)
			game._follow(DT)
		check_view(true)
		check((cab.wheel_rest.inverse()*cab.wheel.basis).x.y<0,"right turns clockwise")
		check(cab.speedometer.rotation_degrees.z<105 and cab.gear.rotation.z<0,"speed and low gear")
		check(is_equal_approx(cab.bank.rotation.z,-atan(game.suspension.roll)),"bank gauge counters body roll")
		var drag := InputEventMouseMotion.new()
		drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
		drag.relative = Vector2(160,10)
		game._input(drag)
		game._follow(0)
		check(game.camera.global_basis.z.dot(game.body.global_basis.x)<-.5,"look right")
		game._follow(1)
		check(cab.look.length()<.001,"recenter")
		press(KEY_V)
		check_view(false)
		press(KEY_V)
		check_view(true)
		Input.action_press("ui_focus_next")
		game._follow(1)
		check_view(false)
		Input.action_release("ui_focus_next")
		game._follow(DT)
		check_view(true)
		press(KEY_P)
		press(KEY_V)
		check(game.mode==Game.Mode.PAUSED and game.first_person,"pause preserves view")
		press(KEY_P)
		game._release_chassis(game.body.global_transform.translated_local(Game.Tumble.CENTER),DT)
		check_view(false)
		game.tumble.overturned = true
		press(KEY_R)
		check_view(true)
		check(cab.wheel.basis.is_equal_approx(cab.wheel_rest),"steering reset on recovery")
		for i in 6:
			game.drive(DT,false,true,-1)
		game._follow(DT)
		check(cab.gear.rotation.z>0 and (cab.wheel_rest.inverse()*cab.wheel.basis).x.y>0,"reverse and left turn")
		game.change_route()
		check_view(false)
	game.audio.stop_loops()
	await create_timer(.16).timeout
	print("Cabin failures: ",failures)
	quit(1 if failures else 0)
