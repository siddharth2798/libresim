extends Control
## Shown instead of the start screen while a packaged game has no scenery (SceneryStore.missing): the menu picture, the name
## and the card that gets it (scenery_first_card.gd). The start screen is built only afterwards, because its maps and airport
## lists read the scenery; then the first launch goes on as usual (the opening story, "Who's flying?"), while further regions
## keep coming in (the autoload Scenery).

const START := "res://ui/menu/start_screen.tscn"
const SCENE := "res://ui/menu/scenery_screen.tscn"
const TopBar := preload("res://ui/menu/start_top_bar.gd")

var loader: SceneryInstall  # the autoload; tests give their own
var card: SceneryFirstCard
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
	MenuMusic.play_in(get_tree())
	set_anchors_preset(PRESET_FULL_RECT)
	theme = MenuTheme.make()
	MenuBackdrop.add(self)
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
	card = SceneryFirstCard.new(loader)
	card.quit_pressed.connect(_quit)
	card.handbook_pressed.connect(top._open_handbook)
	card.go_on.connect(_go_on)
	add_child(card)
	MenuBackdrop.credits(self)  # over the card's dim: the picture behind is licensed map imagery


func _go_on() -> void:
	if went_on:
		return
	went_on = true
	if not dry_run:
		get_tree().change_scene_to_file.call_deferred(START)


func _quit() -> void:
	quits += 1
	if not dry_run:
		GameQuit.quit(get_tree())
