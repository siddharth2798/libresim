class_name MarkdownBbcode
extends RefCounted
## The little Markdown CREDITS.md uses, as RichTextLabel BBCode for the Credits sheet (credits_page.gd): # / ## / ###
## headings (larger, bold, with air above), "==== Title ====" lines (the licence sections load_text adds) as headings,
## **bold**, `code`, [text](url) links as "text (url)", "- " list items as bullets, "---" rules as a blank line.
## Square brackets in the text are escaped, so nothing in the credits can be read as a tag. Pure static, tested.

const SIZES := {1: 26, 2: 21, 3: 18}

static var _bold := RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
static var _code := RegEx.create_from_string("`([^`]+)`")
static var _link := RegEx.create_from_string("\\[([^\\]]+)\\]\\((https?://[^)\\s]+)\\)")
static var _rule_head := RegEx.create_from_string("^=+\\s*(.+?)\\s*=+$")


static func convert(md: String) -> String:
	var out := PackedStringArray()
	for raw in md.split("\n"):
		var line := raw.rstrip(" \t")
		var level := 0
		while level < line.length() and line[level] == "#":
			level += 1
		if level > 0 and level <= 3 and line.length() > level and line[level] == " ":
			out.append(_heading(line.substr(level + 1), level))
			continue
		var rh := _rule_head.search(line.strip_edges())
		if rh != null and line.strip_edges().begins_with("="):
			out.append(_heading(rh.get_string(1), 2))
			continue
		if line.strip_edges() == "---":
			continue  # the next heading brings its own air
		var indent := line.length() - line.lstrip(" ").length()
		var body := line.lstrip(" ")
		if body.begins_with("- "):
			out.append(" ".repeat(indent) + "•  " + inline(body.substr(2)))
		else:
			out.append(" ".repeat(indent) + inline(body))
	return "\n".join(out)


## One line's inline marks: links first (their brackets are Markdown), then the brackets left are escaped, then bold
## and code.
static func inline(t: String) -> String:
	t = _link.sub(t, "$1 ($2)", true)
	t = t.replace("[", "[lb]")
	t = _bold.sub(t, "[b]$1[/b]", true)
	t = _code.sub(t, "[code]$1[/code]", true)
	return t


static func _heading(t: String, level: int) -> String:
	return "\n[font_size=%d][b]%s[/b][/font_size]" % [SIZES[level], inline(t.strip_edges())]
