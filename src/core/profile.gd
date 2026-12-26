class_name Profile
extends RefCounted

## 本地档案: 皮肤搭配与音乐开关. 存在 user://profile.json.

const PATH := "user://profile.json"

var look: Dictionary = {}
var music_on: bool = false


static func load_profile() -> Profile:
	var p := Profile.new()
	p.look = Clothing.resolve_look({})
	if not FileAccess.file_exists(PATH):
		return p
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return p
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		if parsed.get("look") is Dictionary:
			p.look = Clothing.resolve_look(parsed["look"])
		p.music_on = bool(parsed.get("music_on", false))
	return p


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"look": look, "music_on": music_on}, "\t"))