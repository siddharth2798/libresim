extends Node
## The start screen's sheets (ui/menu/sheet_frame.gd, UI plan C 4.4): Saved flights, Controls, Options and Credits over
## the dimmed backdrop with "◀ Main menu", a title and one centred column. Done-when of phase C5: every sheet (every tab
## of Options and Controls) fits a 1280 x 720 window at 150 % UI scale (853 x 480 units) without sideways scrolling.
## The Credits link in the top bar opens the Credits sheet. Scratch paths only.

const WINDOW_150 := Vector2(1280, 720) / 1.5
const SCREEN_MARGIN := 28.0  # start_screen.gd's page margin on each side

var _keep := {}
var _screen: Control


func _open() -> Control:
	_keep = {"skip": Session.skip_menu, "dir": SituationStore.dir, "setup": Session.setup}
	Session.skip_menu = false
	SituationStore.dir = "user://_sheet_frame_saves/"
	_screen = load("res://ui/menu/start_screen.tscn").instantiate()
	_screen.dry_run = true
	add_child(_screen)
	return _screen


func teardown() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.free()
	_screen = null
	if not _keep.is_empty():
		Session.skip_menu = _keep.skip
		SituationStore.dir = _keep.dir
		Session.setup = _keep.setup
		_keep = {}


## The room a page has inside the sheet's column on a screen `units` wide (the panel's and scroll bar's margins off).
func _room(units: float) -> float:
	return SheetFrame.column(units - 2.0 * SCREEN_MARGIN).y - 2.0 * 20.0 - 12.0


func test_column_is_centred_and_capped() -> String:
	var wide := SheetFrame.column(1920.0)
	if wide.y != SheetFrame.MAX_W or absf(wide.x - (1920.0 - SheetFrame.MAX_W) * 0.5) > 0.01:
		return "a wide screen: a %.0f column in the middle, got %s" % [SheetFrame.MAX_W, wide]
	var small := SheetFrame.column(800.0)
	if small.y != 800.0 - 2.0 * SheetFrame.MARGIN or small.x != SheetFrame.MARGIN:
		return "a small screen: the width less the margins, got %s" % [small]
	return ""


## C5 done-when: no sheet, and no tab of one, is wider than the column at 1280 x 720 and 150 %.
func test_every_sheet_fits_1280x720_at_150_percent() -> String:
	var s := _open()
	var room := _room(WINDOW_150.x)
	for id in ["saves", "controls", "options", "credits"]:
		s.go(id)
		var sh: Control = s.screen(id)
		if not (sh is SheetFrame):
			return "%s should be a sheet, is %s" % [id, sh.get_class()]
		var page: Control = sh.pages[0]
		var tabs: MenuTabs = page.get("tabs")
		var ids: Array = tabs.ids() if tabs != null else [""]
		for t in ids:
			if tabs != null:
				tabs.select(t)
			var need := page.get_combined_minimum_size().x
			if need > room:
				return "%s%s needs %.0f units, a 1280 x 720 window at 150 %% gives %.0f" % [id, (" tab " + t) if t != "" else "", need, room]
	return ""


func test_sheet_layout_title_panel_and_main_menu() -> String:
	var sh := SheetFrame.new("Options", "Sound, graphics and flight-control feel.")
	add_child(sh)
	sh.size = Vector2(1200, 700)
	sh._layout()
	var err := ""
	if sh.back_btn.position.x > SheetFrame.MARGIN + 0.5 or sh.back_btn.text.find("Main menu") < 0:
		err = "Main menu top left"
	elif sh.title.position.y < sh.back_btn.position.y + sh.back_btn.get_combined_minimum_size().y:
		err = "the title sits under Main menu"
	elif sh.panel.position.y < sh.prompt.position.y + sh.prompt.get_combined_minimum_size().y:
		err = "the panel sits under the title and its line"
	elif sh.panel.position.y + sh.panel.size.y > sh.size.y + 0.5 or sh.panel.size.x > SheetFrame.MAX_W:
		err = "the panel stays on screen, at most %.0f wide: %s %s" % [SheetFrame.MAX_W, sh.panel.position, sh.panel.size]
	elif sh.scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		err = "a sheet never scrolls sideways"
	var backs := [0]
	sh.back_pressed.connect(func(): backs[0] += 1)
	sh.back_btn.pressed.emit()
	if err == "" and backs[0] != 1:
		err = "Main menu goes back"
	sh.free()
	return err


func test_markdown_to_bbcode() -> String:
	var cases := {
		"# Credits": "\n[font_size=26][b]Credits[/b][/font_size]",
		"### Aircraft": "\n[font_size=18][b]Aircraft[/b][/font_size]",
		"==== UI font ====": "\n[font_size=21][b]UI font[/b][/font_size]",
		"- **Cessna** model": "•  [b]Cessna[/b] model",
		"  - Source: `third_party/c172p/`": "  •  Source: [code]third_party/c172p/[/code]",
		"See [the site](https://example.org/x).": "See the site (https://example.org/x).",
		"a [bracket] stays text": "a [lb]bracket] stays text",
		"a\n---\nb": "a\nb",
	}
	for md in cases:
		var got := MarkdownBbcode.convert(md)
		if got != cases[md]:
			return "'%s' -> '%s', want '%s'" % [md, got, cases[md]]
	return ""


func test_credits_link_opens_the_credits_sheet() -> String:
	var s := _open()
	s.top_bar.buttons[1].pressed.emit()  # Handbook, Credits, Quit
	if s.cur != "credits":
		return "the Credits link should open the Credits sheet, at %s" % s.cur
	var page: Control = s.screen("credits").pages[0]
	if page.text.text.find("Godot Engine") < 0 or page.text.text.find("Fira Sans") < 0:
		return "the sheet carries the credits and licences (Godot, the UI font)"
	var shown: String = page.text.get_parsed_text()
	if shown.contains("**") or shown.contains("\n# ") or shown.contains("\n### ") or not page.text.bbcode_enabled:
		return "screenshot review: the sheet showed the raw Markdown marks; they must be drawn, not printed"
	s.screen("credits").back_btn.pressed.emit()
	return "" if s.cur == "home" else "Main menu returns home"
