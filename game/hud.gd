extends Control

const Fleet = preload("res://fleet.gd")
const INK = Color("203b3b")
const PAPER = Color("fff3d4")
const HONEY = Color("ffbe56")
const BEARINGS = ["N","NE","E","SE","S","SW","W","NW"]
const LIGHT = Color("faf5df")
const SHADOW = Color("142e31")
var game
var bold := SystemFont.new()
var medium := SystemFont.new()
var button := Rect2()
var secondary := Rect2()
var vehicles: Array[Rect2] = []
var classic := Rect2()
var random_map := Rect2()
var shuffle := Rect2()
var change := Rect2()
var view := Rect2()
var hover := false

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for font in [bold,medium]:
		font.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Arial"])
	bold.font_weight = 900
	medium.font_weight = 600

func _gui_input(event: InputEvent):
	if game.mode in [game.Mode.DRIVING,game.Mode.LOADING]:
		return
	if event is InputEventMouseMotion:
		hover = button.has_point(event.position)
		mouse_default_cursor_shape = CURSOR_ARROW
		for rect in [button,secondary,classic,random_map,shuffle,change,view]+vehicles:
			if rect.has_point(event.position):
				mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		for i in vehicles.size():
			if vehicles[i].has_point(event.position):
				game.select_vehicle(Fleet.MODELS.keys()[i])
				return
		if button.has_point(event.position):
			game.action()
		elif classic.has_point(event.position) or random_map.has_point(event.position):
			game.select_map(random_map.has_point(event.position))
		elif shuffle.has_point(event.position):
			game.shuffle_map()
		elif change.has_point(event.position):
			game.change_route()
		elif view.has_point(event.position):
			game.toggle_view()
		elif secondary.has_point(event.position):
			if game.mode==game.Mode.PAUSED:
				game.start()
			else:
				get_tree().quit()

func _panel(rect: Rect2, radius: int, color: Color):
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style,rect)

func _text(text: String,p: Vector2,sz: int,col: Color,center := false,strong := true):
	var font := bold if strong else medium
	if center:
		p.x -= font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*.5
	draw_string(font,p.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func _mail(p: Vector2, color: Color, flap: Color, s := 1.0):
	_panel(Rect2(p-Vector2(15,10)*s,Vector2(30,20)*s),3,color)
	draw_polyline(PackedVector2Array([p+Vector2(-14,-8)*s,p+Vector2(0,2)*s,p+Vector2(14,-8)*s]),flap,2.4*s,true)

func _action(p: Vector2, label: String):
	button = Rect2(p,Vector2(242,59))
	_panel(Rect2(p+Vector2(0,4),button.size),16,SHADOW)
	_panel(button,16,PAPER if hover else HONEY)
	_text(label,p+Vector2(24,38),22,INK)
	var q := p+Vector2(206,30)
	draw_line(q-Vector2(10,0),q+Vector2(9,0),INK,3,true)
	draw_polyline(PackedVector2Array([q+Vector2(2,-8),q+Vector2(10,0),q+Vector2(2,8)]),INK,3,true)

func _vehicle_picker(p: Vector2):
	_panel(Rect2(p,Vector2(354,87)),17,Color(SHADOW,.94))
	var keys := Fleet.MODELS.keys()
	for i in keys.size():
		var rect := Rect2(p+Vector2(5+i*116,5),Vector2(112,44))
		vehicles.append(rect)
		var model: Dictionary = Fleet.MODELS[keys[i]]
		var active: bool = game.vehicle==keys[i]
		if active or rect.has_point(get_local_mouse_position()):
			_panel(rect,12,PAPER if active else Color(PAPER,.14))
		draw_circle(rect.get_center()-Vector2(36,0),7,model.paint,true,-1,true)
		_text(model.label,rect.get_center()+Vector2(10,6),18,INK if active else LIGHT,true)
	_text("%d km/h"%roundi(game.stats.top_speed*3.6),p+Vector2(52,72),16,HONEY,true)
	draw_line(p+Vector2(102,57),p+Vector2(102,76),Color(PAPER,.35))
	_text(game.stats.summary,p+Vector2(226,72),16,LIGHT,true,false)

func _map_picker(p: Vector2):
	var generated: bool = game.selected!=game.classic
	classic = Rect2(p+Vector2(5,5),Vector2(170,44))
	random_map = Rect2(p+Vector2(179,5),Vector2(170,44))
	_panel(Rect2(p,Vector2(354,54)),17,Color(SHADOW,.94))
	for rect: Rect2 in [classic,random_map]:
		var active := (rect==random_map)==generated
		if active or rect.has_point(get_local_mouse_position()):
			_panel(rect,12,PAPER if active else Color(PAPER,.14))
		_text("Random map" if rect==random_map else "Frostline Pass",
			rect.get_center()+Vector2(0,6),18,INK if active else LIGHT,true)
	if not generated:
		return
	var c = game.selected
	var origin := Vector2(size.x-284,38)
	_panel(Rect2(origin,Vector2(246,360)),20,Color(SHADOW,.94))
	var center := origin+Vector2(123,0)
	_text(c.REGIONS[c.region],center+Vector2(0,31),21,PAPER,true)
	_text("Route #%06d"%c.map_seed,center+Vector2(0,52),14,Color(LIGHT,.82),true,false)
	var bounds := Rect2(Vector2.ZERO,Vector2.ZERO)
	for q in c.road:
		bounds = bounds.expand(q)
	var scale_factor := 166.0/maxf(bounds.size.x,bounds.size.y)
	var offset := center+Vector2(0,155)-bounds.get_center()*scale_factor
	if c.has_lake:
		var shore := PackedVector2Array()
		for i in 40:
			shore.append(offset+(c.lake+c.radii*Vector2.from_angle(i*TAU/40))*scale_factor)
		draw_colored_polygon(shore,Color("548faa"))
	var line := PackedVector2Array()
	for q in c.road:
		line.append(offset+q*scale_factor)
	draw_polyline(line,LIGHT,2.5,true)
	var ice := Color("78d8ed")
	for section in c.sections:
		if section.kind==c.Hazard.ICE:
			var k: int = section.index
			draw_polyline(line.slice(k-3,k+4),ice,4,true)
	if c.has_bridge:
		var deck := offset+Vector2(c.deck_x,-36)*scale_factor
		for x in [-3,3]:
			draw_line(deck+Vector2(x,-7),deck+Vector2(x,7),HONEY,2,true)
	for i in range(0,c.shortcut.size()-3,5):
		draw_line(offset+c.shortcut[i]*scale_factor,offset+c.shortcut[i+3]*scale_factor,HONEY,2,true)
	for q in c.stops:
		var marker: Vector2 = offset+q*scale_factor
		draw_circle(marker,6,SHADOW,true,-1,true)
		draw_circle(marker,4,HONEY,true,-1,true)
	var arrow := line[0].direction_to(line[5])
	var side := arrow.orthogonal()*6
	draw_circle(line[0],9,SHADOW,true,-1,true)
	draw_colored_polygon(PackedVector2Array([line[0]+arrow*9,line[0]-arrow*5+side,line[0]-arrow*5-side]),Color("70d6af"))
	var features := PackedStringArray()
	if c.has_bridge:
		features.append("Trestle")
	if c.has_lake:
		features.append("Lake")
	features.append(c.branch_names[1])
	_text("  ·  ".join(features),center+Vector2(0,266),15,HONEY,true)
	_text("%d gates   •   %d m   •   ↑%d m"%[c.gates.size(),roundi(c.length_m),roundi(c.climb_m)],
		center+Vector2(0,289),15,LIGHT,true,false)
	shuffle = Rect2(origin+Vector2(13,304),Vector2(220,43))
	_panel(shuffle,12,Color(PAPER,.24 if shuffle.has_point(get_local_mouse_position()) else .11))
	_text("Shuffle map   ·   N",shuffle.get_center()+Vector2(0,6),17,HONEY,true)

func _draw():
	var center := size*.5
	vehicles.clear()
	classic = Rect2()
	random_map = Rect2()
	shuffle = Rect2()
	change = Rect2()
	view = Rect2()
	var driving: bool = game.mode==game.Mode.DRIVING
	if driving:
		mouse_default_cursor_shape = CURSOR_ARROW
		_drive_hud()
		return
	if game.mode==game.Mode.LOADING:
		mouse_default_cursor_shape = CURSOR_ARROW
		draw_rect(Rect2(Vector2.ZERO,size),Color(SHADOW,.78))
		_mail(center-Vector2(0,22),HONEY,INK,1.38)
		_text("Preparing route…",center+Vector2(0,36),25,PAPER,true)
		return
	if game.mode==game.Mode.TITLE:
		var p := Vector2(size.x*.066,center.y-234)
		var shade := Color(.039,.12,.126,.81)
		var clear := Color(shade,0.0)
		draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x*.54,0),Vector2(size.x*.54,size.y),Vector2(0,size.y)]),
			PackedColorArray([shade,clear,clear,shade]))
		_mail(p+Vector2(22,-35),HONEY,INK,1.38)
		for i in 3:
			draw_line(p+Vector2(55,-44+i*9),p+Vector2(109-i*13,-44+i*9),HONEY,4,true)
		_text("Alpine",p+Vector2(2,93),96,SHADOW)
		_text("Post",p+Vector2(2,188),119,SHADOW)
		_text("Alpine",p+Vector2(0,86),96,PAPER)
		_text("Post",p+Vector2(0,181),119,PAPER)
		_vehicle_picker(p+Vector2(0,217))
		_map_picker(p+Vector2(0,314))
		_action(p+Vector2(0,391),"Start route")
		view = Rect2(p+Vector2(251,391),Vector2(103,59))
		_panel(view,16,Color(SHADOW,.94))
		if view.has_point(get_local_mouse_position()):
			_panel(view,16,Color(PAPER,.14))
		_text("View  ·  V",view.get_center()+Vector2(0,-6),14,HONEY,true)
		_text("First person" if game.first_person else "Chase",view.get_center()+Vector2(0,16),15,LIGHT,true)
		secondary = Rect2(29,size.y-67,102,48)
		_text("Quit",Vector2(49,size.y-34),18,LIGHT,false,false)
		_text("1–3   Vehicle      ← →   Map      Return   Drive",Vector2(147,size.y-34),17,LIGHT,false,false)
		return
	var paused: bool = game.mode==game.Mode.PAUSED
	draw_rect(Rect2(Vector2.ZERO,size),Color(.038,.101,.106,.52))
	_panel(Rect2(center-Vector2(245,197),Vector2(490,394)),27,INK)
	var route: String = "Route #%06d"%game.selected.map_seed if game.selected.map_seed else "Frostline Pass"
	_text(route,center+Vector2(0,-133),19,HONEY,true)
	_text("Route paused" if paused else "Route complete!",center+Vector2(0,-70),42,PAPER,true)
	if paused:
		_text("WASD   Drive     •     Space   Crawl     •     E   Winch",center+Vector2(0,-29),17,LIGHT,true,false)
		_text("V   Camera     •     Tab   Scout     •     R   Recover",center+Vector2(0,-1),17,LIGHT,true,false)
		_text("Right drag   Look around cab     •     M   Sound",center+Vector2(0,27),17,LIGHT,true,false)
	else:
		_text("Both parcels delivered.",center+Vector2(0,-18),21,LIGHT,true,false)
		_text("%d clean gates   •   %d rollovers"%[game.clean_gates,game.rolls],center+Vector2(0,14),19,HONEY,true,false)
	_action(center+Vector2(-121,56),"Resume" if paused else "Drive again")
	secondary = Rect2(center+Vector2(-179,132),Vector2(166,47))
	change = Rect2(center+Vector2(0,132),Vector2(185,47))
	for rect: Rect2 in [secondary,change]:
		var label := "Map & vehicle  ·  C" if rect==change else ("Restart route" if paused else "Quit")
		_text(label,rect.get_center()+Vector2(0,6),17,HONEY if rect.has_point(get_local_mouse_position()) else PAPER,true,false)

func _drive_hud():
	var center := Vector2(roundf(size.x*.5),38)
	var tint := Color(SHADOW,.86)
	if game.tumble and game.tumble.overturned:
		var label := "Flipped" if game.drops.is_empty() else "Flipped · Cargo spilled"
		_panel(Rect2(center-Vector2(202,22),Vector2(404,44)),16,tint)
		_text(label+"    •    R to recover",center+Vector2(0,6),16,HONEY,true)
		return
	_panel(Rect2(center-Vector2(304,22),Vector2(608,44)),16,tint)
	for x in [-148,148]:
		draw_line(center+Vector2(x,-11),center+Vector2(x,11),Color(PAPER,.28))
	var toward: Vector2 = game.guide-game.point
	_drive_stats(center-Vector2(226,0))
	_compass(center,toward)
	_objective(center+Vector2(226,0),toward.length())

func _drive_stats(p: Vector2):
	var status := ""
	if game.tumble:
		if game.tumble.submerged:
			status = "Gorge · Towing out"
		else:
			status = "Tipping" if game.tumble.panel_contact or game.tumble.wheel_mask else "Airborne"
	elif game.blocked_by and absf(game.speed)<.9:
		status = game.blocked_by.label+(" · W forward" if game.blocked_reverse else " · S reverse")
	elif game.airtime>.10:
		status = "Airborne"
	elif game.lift_angle!=0 and game.suspension.contacts<=2:
		status = "Wheel lift · Ease off"
	elif game.risk>.78:
		status = "Tip risk · Ease off"
	elif game.winch.hint!="":
		status = game.winch.hint
	elif game.powered and game.suspension.pitch>.43 and absf(game.speed)<1.2:
		status = "Steep · E to winch" if game.crawling else "Steep · Hold Space"
	elif game.notice_left>0:
		status = game.notice
	if status!="":
		_text(status,p+Vector2(0,5),14,HONEY,true,false)
		return
	var speed := str(roundi(absf(game.speed)*3.6))
	var width := bold.get_string_size(speed,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
	_text(speed,p+Vector2(-40-width,7),20,PAPER)
	var unit := "REV" if game.speed<0 else ("LOW" if game.crawling else "km/h")
	_text(unit,p+Vector2(-36,5),13,LIGHT if unit=="km/h" else HONEY,false,false)
	var clock := p+Vector2(16,0)
	draw_arc(clock,6,0,TAU,24,LIGHT,1.5,true)
	draw_polyline(PackedVector2Array([clock+Vector2(0,-4),clock,clock+Vector2(3,1)]),LIGHT,1.5,true)
	var seconds := floori(game.time_driving)
	_text("%d:%02d"%[floori(seconds/60.0),seconds%60],p+Vector2(28,5),15,PAPER,false,false)

func _compass(p: Vector2,toward: Vector2):
	# Zero is straight ahead of the truck, even while the camera orbits it.
	var heading := wrapf(rad_to_deg(game.heading),0,360)
	var delta := rad_to_deg(game.forward(game.heading).angle_to(toward))
	var marker := clampf(delta,-65,65)*2
	var first := floori(heading/7.5)
	for tick in range(first-9,first+11):
		var x := (tick*7.5-heading)*2
		var fade := 1.0-smoothstep(106,138,absf(x))
		if tick%6==0:
			var label: String = BEARINGS[posmod(roundi(tick/6.0),8)]
			_text(label,p+Vector2(x,-1),13,Color(PAPER,fade),true)
		if absf(x-marker)>9:
			var h := 8 if tick%3==0 else 4
			draw_line(p+Vector2(x,13-h),p+Vector2(x,13),Color(LIGHT,fade*.72),1.5,true)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-5,-20),p+Vector2(5,-20),p+Vector2(0,-15)]),PAPER)
	var q := p+Vector2(marker,9)
	if absf(delta)>65:
		var side := Vector2(signf(delta)*5,0)
		draw_colored_polygon(PackedVector2Array([q-side+Vector2(0,-6),q+side,q-side+Vector2(0,6)]),HONEY)
	else:
		draw_colored_polygon(PackedVector2Array([q+Vector2.UP*6,q+Vector2.RIGHT*6,q+Vector2.DOWN*6,q+Vector2.LEFT*6]),HONEY)

func _objective(p: Vector2,distance: float):
	var flag := p-Vector2(59,0)
	if not game.drops.is_empty():
		_mail(flag+Vector2(6,0),PAPER,INK,.6)
		_text("×%d"%game.drops.size() if distance>7 else "Slow",flag+Vector2(21,5),15,PAPER)
	elif game.needs_gate():
		draw_line(flag+Vector2(0,-8),flag+Vector2(0,8),PAPER,2,true)
		draw_colored_polygon(PackedVector2Array([flag+Vector2(0,-8),flag+Vector2(13,-4),flag+Vector2(0,1)]),PAPER)
		_text("%d/%d"%[game.gate+1,game.world.course.gates.size()],flag+Vector2(19,5),15,PAPER)
	else:
		_mail(flag+Vector2(6,0),PAPER,INK,.6)
		var destination: String = ["Cabin","Ridge","Depot"][game.stage]
		_text(destination if distance>4 else "Stop",flag+Vector2(21,5),14,PAPER)
		if game.hold>0:
			var start := flag+Vector2(0,14)
			draw_line(start,start+Vector2(116*game.hold/game.DELIVERY_TIME,0),HONEY,2)
	_text("%d m"%roundi(distance),p+Vector2(39,6),17,HONEY,true)
