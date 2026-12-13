class_name DialogPicker
extends RefCounted
## L3: picks conditional dialog / bark lines from data/text/dialog/<id>.json (loaded via DialogBox.load_dialog).
## First variant whose "if" matches wins. No variants -> the file's own "lines"/"choices" are used.
##
## Dialog file:  {"speaker": "KEY", "lines": [...], "choices": [...],          <- fallback (old format)
##                "variants": [{"if": {...}, "lines": ["KEY" | {"speaker","text"}], "random": ["KEY", ...],
##                              "choices": [...], "set_flag": "flag_id"}]}
##   "random": one of these keys is added as the last line (before choices).
##   No "choices" in a variant -> the file's top-level "choices" are used.
## Bark file:    {"barks": [{"if": {...}, "lines": ["KEY", ...], "set_flag": "flag_id"}]}  -> one random key.
##
## Conditions ("if", all must hold, all optional):
##   flag / not_flag: MetaState flag set / not set     min_runs / max_runs, min_deaths / max_deaths, min_clears:
##   MetaState.stats      min_loop / max_loop: GameState.loop (current)      min_best_loop: MetaState best_loop
##   chance: 0..1 random roll


static func matches(cond: Dictionary) -> bool:
	if cond.has("flag") and not MetaState.get_flag(StringName(str(cond["flag"]))):
		return false
	if cond.has("not_flag") and MetaState.get_flag(StringName(str(cond["not_flag"]))):
		return false
	for stat: String in ["runs", "deaths", "clears"]:
		var v := int(MetaState.stats.get(stat, 0))
		if cond.has("min_" + stat) and v < int(cond["min_" + stat]):
			return false
		if cond.has("max_" + stat) and v > int(cond["max_" + stat]):
			return false
	if cond.has("min_loop") and GameState.loop < int(cond["min_loop"]):
		return false
	if cond.has("max_loop") and GameState.loop > int(cond["max_loop"]):
		return false
	if cond.has("min_best_loop") and int(MetaState.stats.get("best_loop", 0)) < int(cond["min_best_loop"]):
		return false
	if cond.has("chance") and randf() >= float(cond["chance"]):
		return false
	return true


static func _first_match(variants: Array) -> Dictionary:
	for v: Variant in variants:
		if v is Dictionary and matches((v as Dictionary).get("if", {})):
			return v
	return {}


static func _apply_flag(v: Dictionary, apply: bool) -> void:
	if apply and v.has("set_flag"):
		MetaState.set_flag(StringName(str(v["set_flag"])))


## Resolves a dialog dict into {lines: [{speaker, text}], choices: [...]} for DialogBox.open_data().
## apply = set the variant's set_flag in MetaState.
static func pick(data: Dictionary, apply := true) -> Dictionary:
	var src := _first_match(data.get("variants", []))
	if src.is_empty():
		src = data
	var speaker := str(data.get("speaker", ""))
	var lines: Array = []
	for l: Variant in src.get("lines", []):
		lines.append(l if l is Dictionary else {"speaker": speaker, "text": str(l)})
	var pool: Array = src.get("random", [])
	if not pool.is_empty():
		lines.append({"speaker": speaker, "text": str(pool[randi() % pool.size()])})
	_apply_flag(src, apply)
	# FIX6: a variant without its own "choices" keeps the file's top-level choices (e.g. "Any advice?").
	return {"lines": lines, "choices": src.get("choices", data.get("choices", []))}


## One bark key from data/text/dialog/<bark_id>.json ("" if none / missing).
static func pick_bark(bark_id: String, apply := true) -> String:
	if bark_id == "" or not FileAccess.file_exists(DialogBox.DIALOG_DIR + bark_id + ".json"):
		return ""
	var v := _first_match(DialogBox.load_dialog(bark_id).get("barks", []))
	var keys: Array = v.get("lines", [])
	if keys.is_empty():
		return ""
	_apply_flag(v, apply)
	return str(keys[randi() % keys.size()])


## All text keys a dialog / bark file uses (for tests and tools).
static func all_keys(data: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var groups: Array = [data]
	groups.append_array(data.get("variants", []))
	groups.append_array(data.get("barks", []))
	if data.has("speaker"):
		out.append(str(data["speaker"]))
	for g: Dictionary in groups:
		for l: Variant in g.get("lines", []):
			if l is Dictionary:
				out.append(str(l.get("speaker", "")))
				out.append(str(l.get("text", "")))
			else:
				out.append(str(l))
		for k: Variant in g.get("random", []):
			out.append(str(k))
		for c: Dictionary in g.get("choices", []):
			out.append(str(c.get("text", "")))
	return out
