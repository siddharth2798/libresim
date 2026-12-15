extends Control
## Shown instead of the start screen while a packaged game has no scenery (SceneryStore.missing): the menu picture, the name,
## Quit, and the card that gets it (scenery_card.gd). The start screen is built only afterwards, because its maps and airport
## lists read the scenery; then the first launch goes on as usual (the opening story, "Who's flying?").

const START := "res://ui/menu/start_screen.tscn"
const SCENE := "res://ui/menu/scenery_screen.tscn"
const BG := "res://ui/menu/menu_bg.jpg"
const TopBar := preload("res://ui/menu/start_top_bar.gd")

var install: SceneryInstall
var card: SceneryCard
var dry_run := false  # tests: note what would happen instead of leaving
var went_on := false
var quits := 0


## Go there instead, when the scenery is missing. True: the caller stops building.
static func detour(tree: SceneTree) -> bool:
	if not SceneryStore.missing():
		return false
	tree.change_scene_to_file.call_deferred(SCENE)
	return true


func _ready() -> void:
	BusyOverlay.dismiss(get_tree())
	AudioSettings.apply()
	set_anchors_preset(PRESET_FULL_RECT)
	theme = MenuTheme.make()
	var bg := TextureRect.new()
	bg.texture = load(BG)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = HomeScrim.BASE
	shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shade)
	var m := MarginContainer.new()
	m.set_anchors_preset(PRESET_TOP_WIDE)
	for side in ["left", "right", "top"]:
		m.add_theme_constant_override("margin_" + side, 28)
	add_child(m)
	var top: HBoxContainer = TopBar.new()
	m.add_child(top)
	top.set_home(false)
	for b in top.buttons:
		b.visible = false  # Quit is on the card; Handbook and Credits belong to the start screen
	if install == null:
		install = SceneryInstall.new()
	install.changed.connect(_on_install)
	add_child(install)
	card = SceneryCard.new(install)
	card.quit_pressed.connect(_quit)
	card.handbook_pressed.connect(top._open_handbook)
	add_child(card)
	var credits := Control.new()  # over the card's dim: the picture behind is licensed map imagery
	credits.set_script(load("res://ui/credits_screen.gd"))
	credits.name = "Credits"
	credits.set("margin_left", 24.0)
	credits.set("margin_right", 24.0)
	add_child(credits)


func _on_install() -> void:
	if install.state != "done":
		return
	went_on = true
	if not dry_run:
		get_tree().change_scene_to_file.call_deferred(START)


func _quit() -> void:
	quits += 1
	if not dry_run:
		GameQuit.quit(get_tree())
