extends Node2D

var UiMenu = load('res://source/gdscript/nodes/ui/menu.gd')
var BackgroundGroup = load('res://source/gdscript/nodes/ui/background_group.gd')

signal menu_action(action)

var title_info = null
var menu_item_font = null
var menu_item_active_font = null
var background_definition = null
var kernel = null
var animations: Dictionary

func _init():
    kernel = constants.container["kernel"]
    var motif = kernel.get_motif()
    title_info = motif.title_info
    background_definition = motif.backgrounds.get("title", {}) if motif.backgrounds else {}
    animations = motif.animations

    setup_background()
    setup_menu()

func setup_menu():
    menu_item_font = kernel.get_motif_font(title_info.menu_item_font)
    menu_item_active_font = kernel.get_motif_font(title_info.menu_item_active_font)

    # Fallback: show title from motif (e.g. "M.U.G.E.N") when fonts/sprites are not loaded (Godot 4)
    var motif = kernel.get_motif()
    var title_name = motif.info.name if motif and motif.info and motif.info.name else "M.U.G.E.N (Godot 4)"
    var menu_name = title_info.menu_itemname_training if title_info.menu_itemname_training else "TRAINING"

    var title_layer = CanvasLayer.new()
    title_layer.name = "TitleFallbackLayer"
    title_layer.layer = 10

    var root = Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.set_anchor(SIDE_LEFT, 0.0)
    root.set_anchor(SIDE_TOP, 0.0)
    root.set_anchor(SIDE_RIGHT, 1.0)
    root.set_anchor(SIDE_BOTTOM, 1.0)
    root.set_offset(SIDE_LEFT, 0)
    root.set_offset(SIDE_TOP, 0)
    root.set_offset(SIDE_RIGHT, 0)
    root.set_offset(SIDE_BOTTOM, 0)

    var center = CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_CENTER)
    center.set_offset(SIDE_LEFT, -200)
    center.set_offset(SIDE_TOP, -80)
    center.set_offset(SIDE_RIGHT, 200)
    center.set_offset(SIDE_BOTTOM, 80)

    var vbox = VBoxContainer.new()
    vbox.add_theme_constant_override("separation", 16)

    var title_lbl = Label.new()
    title_lbl.name = "FallbackTitle"
    title_lbl.text = title_name
    title_lbl.add_theme_color_override("font_color", Color.BLACK)
    title_lbl.add_theme_font_size_override("font_size", 48)
    title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(title_lbl)

    var subtitle_lbl = Label.new()
    subtitle_lbl.text = menu_name
    subtitle_lbl.add_theme_color_override("font_color", Color.DIM_GRAY)
    subtitle_lbl.add_theme_font_size_override("font_size", 24)
    subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(subtitle_lbl)

    var hint_lbl = Label.new()
    hint_lbl.text = "Sprites/sounds need GDExtension. Add game data to res://data for full UI."
    hint_lbl.add_theme_color_override("font_color", Color.GRAY)
    hint_lbl.add_theme_font_size_override("font_size", 14)
    hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint_lbl.custom_minimum_size.x = 400
    vbox.add_child(hint_lbl)

    center.add_child(vbox)
    root.add_child(center)
    title_layer.add_child(root)

    var menu = UiMenu.new()
    menu.position = title_info.menu_pos * kernel.get_scale()
    menu.item_spacing = title_info.menu_item_spacing * kernel.get_scale()
    menu.window_margins_y = title_info.menu_window_margins_y * kernel.get_scale()
    menu.window_visibleitems = title_info.menu_window_visibleitems
    menu.default_font = menu_item_font
    menu.active_font = menu_item_active_font
    menu.cursor_visible = title_info.menu_boxcursor_visible
    menu.cursor_move_snd = title_info.cursor_move_snd
    menu.cursor_done_snd = title_info.cursor_done_snd
    var coords = title_info.menu_boxcursor_coords
    if coords.size() >= 4:
        menu.cursor_box = Rect2(coords[0], coords[1], coords[2] - coords[0], coords[3] - coords[1])
    else:
        menu.cursor_box = Rect2(0, 0, 0, 0)
    menu.actions = [
        # {"id": constants.MENU_ARCADE, "text": title_info.menu_itemname_arcade},
        # {"id": constants.MENU_VERSUS, "text": title_info.menu_itemname_versus},
        # {"id": constants.MENU_TEAMARCADE, "text": title_info.menu_itemname_teamarcade},
        # {"id": constants.MENU_TEAMVERSUS, "text": title_info.menu_itemname_teamversus},
        # {"id": constants.MENU_TEAMCOOP, "text": title_info.menu_itemname_teamcoop},
        # {"id": constants.MENU_SURVIVAL, "text": title_info.menu_itemname_survival},
        # {"id": constants.MENU_SURVIVALCOOP, "text": title_info.menu_itemname_survivalcoop},
        {"id": constants.MENU_TRAINING, "text": title_info.menu_itemname_training},
        # {"id": constants.MENU_WATCH, "text": title_info.menu_itemname_watch},
        {"id": constants.MENU_OPTIONS, "text": title_info.menu_itemname_options},
        # {"id": constants.MENU_EXIT, "text": title_info.menu_itemname_exit},
    ]
    menu.setup()
    menu.connect("on_action", Callable(self, "dispatch_menu_action"))

    add_child(menu)
    add_child(title_layer)

func setup_background():
    var background_group = BackgroundGroup.new()
    background_group.setup(background_definition, kernel.get_sprite_bundle(), animations)

    add_child(background_group)

func dispatch_menu_action(action):
    emit_signal("menu_action", action)
