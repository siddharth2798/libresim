class_name MenuBackdrop
extends RefCounted
## What every menu screen stands on (start_screen.gd, scenery_screen.gd): the picture over Mumbai with its plain shade, and
## the credit line the licensed imagery needs.

const BG := "res://ui/menu/menu_bg.jpg"


static func add(host: Control) -> void:
	if ResourceLoader.exists(BG):
		var bg := TextureRect.new()
		bg.texture = load(BG)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		host.add_child(bg)
	var shade := ColorRect.new()
	shade.color = HomeScrim.BASE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(shade)


## The attribution line (and the F12 credits overlay); no instrument stacks here, so it may use the whole width.
static func credits(host: Control) -> Control:
	var c := Control.new()
	c.set_script(load("res://ui/credits_screen.gd"))
	c.name = "Credits"
	c.set("margin_left", 24.0)
	c.set("margin_right", 24.0)
	host.add_child(c)
	return c
