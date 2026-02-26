extends Node2D

var TitleScreen = load('res://source/gdscript/nodes/screens/title_screen.gd')
var SelectScreen = load('res://source/gdscript/nodes/screens/select_screen.gd')
var VsScreen = load('res://source/gdscript/nodes/screens/vs_screen.gd')
var FightScreen = load('res://source/gdscript/nodes/screens/fight_screen.gd')
var current_screen = null
var routes: Dictionary = {}
var current_route: Object

signal on_route(route, payload)

class Route:
	var name: String
	var transitions: Dictionary

	func _init(route_name: String):
		self.name = route_name
		self.transitions = {}

	func add_transition(route: Route, event: String):
		if transitions.has(event):
			push_error("transition already existis: %s" % [event])
			return
		transitions[event] = route

func _ready():
	var title_route = add_route("title")
	var training_selection_route = add_route("training_selection")
	var vs_route = add_route("vs")
	var fight_route = add_route("fight")

	vs_route.add_transition(fight_route, "done")
	title_route.add_transition(training_selection_route, constants.MENU_TRAINING)
	training_selection_route.add_transition(vs_route, "done")
	fight_route.add_transition(title_route, "done")

	connect("on_route", Callable(self, "on_route_change"))
	start(title_route)

	if OS.get_environment("REPRODUCE_FIGHT") == "1":
		call_deferred("_reproduce_fight")

func handle_menu_action(action):
	trigger(action.id, action)

func handle_done():
	trigger("done")

func on_route_change(route, payload = null):
	var _store = constants.container["store"]

	match route.name:
		"title":
			var screen = TitleScreen.new()
			screen.connect("menu_action", Callable(self, "handle_menu_action"))
			set_current_screen(screen)
		"training_selection":
			show_select_screen(payload)
		"vs":
			var screen = VsScreen.new()
			screen.connect("done", Callable(self, "handle_done"))
			set_current_screen(screen)
		"fight":
			var screen = FightScreen.new()
			screen.connect("done", Callable(self, "handle_done"))
			set_current_screen(screen)
		_:
			push_error("unhandled route: %s" % [route.name])

func show_select_screen(action):
	var store = constants.container["store"]

	store.select_requests = []
	store.character_select_result = []
	store.stage_select_result = []

	if action:
		store.fight_type = action.id
		store.fight_type_text = action.text

		if action.id == 'training':
			store.select_requests = [
				{
					'input': 1,
					'team': 1,
					'role': 'player',
				},
				{
					'input': 1,
					'team': 2,
					'role': 'player',
				},
			]

	var screen = SelectScreen.new()
	screen.connect("done", Callable(self, "handle_done"))
	set_current_screen(screen)

func set_current_screen(screen):
	if current_screen:
		current_screen.queue_free()
	current_screen = screen
	add_child(screen)

func start(initial_route: Route, payload = null):
	set_route(initial_route, payload)

func add_route(route_name: String) -> Route:
	if routes.has(route_name):
		push_warning("route already exists: %s" % [route_name])

	var route = Route.new(route_name)
	routes[route_name] = route
	return route

func trigger(event: String, payload = null):
	var new_route = current_route.transitions.get(event, null)

	if not new_route:
		push_error("invalid route transition: %s, route: %s" % [event, current_route.name])
		return

	set_route(new_route, payload)

func set_route(route, payload = null):
	current_route = route
	emit_signal("on_route", current_route, payload)

# REPRODUCE_FIGHT=1 で起動時、VS を経由して戦闘画面まで自動遷移（エラー再現・ログ取得用）
func _reproduce_fight():
	var kernel_ref = constants.container.get("kernel")
	var store_ref = constants.container.get("store")
	if not kernel_ref or not store_ref:
		return
	var base_path = kernel_ref.base_path
	var CharacterLoader = load("res://source/gdscript/loaders/character_loader.gd").new()
	var def_paths = ["%s/chars/kfm/kfm.def" % base_path, "%s/data/chars/kfm/kfm.def" % base_path, "res://data/chars/kfm/kfm.def"]
	var kfm_def = null
	for p in def_paths:
		if FileAccess.file_exists(p):
			kfm_def = CharacterLoader.load_definition(p)
			break
	if kfm_def == null:
		push_error("REPRODUCE_FIGHT: kfm.def not found")
		return
	store_ref.fight_type = "training"
	store_ref.fight_type_text = "Training"
	store_ref.select_requests = []
	store_ref.character_select_result = [
		{"character": {"definition": kfm_def}, "team": 1, "role": "player"},
		{"character": {"definition": kfm_def}, "team": 2, "role": "player"},
	]
	store_ref.stage_select_result = null
	var stage_paths = ["%s/stages/kfm.def" % base_path, "%s/data/stages/kfm.def" % base_path, "res://data/stages/kfm.def"]
	for p in stage_paths:
		if FileAccess.file_exists(p):
			store_ref.stage_select_path = p
			break
	if store_ref.stage_select_path.is_empty():
		store_ref.stage_select_path = "%s/stages/kfm.def" % base_path
	set_route(routes["vs"])
	call_deferred("_reproduce_fight_go")
func _reproduce_fight_go():
	handle_done()
