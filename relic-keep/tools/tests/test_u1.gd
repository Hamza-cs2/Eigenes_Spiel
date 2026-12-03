extends TestCase
## U1: settings menu changes bus volume/MetaState, language, apply_saved restores.


func run() -> void:
	var old_path: String = MetaState.save_path
	var old_settings: Dictionary = MetaState.settings.duplicate(true)
	var old_loc := TranslationServer.get_locale()
	MetaState.save_path = "user://test_u1_meta.json"
	MetaState.reset_defaults()
	var m: SettingsMenu = load("res://scenes/ui/settings_menu.tscn").instantiate()
	add_child(m)
	await wait(0.1)
	m.sliders[&"SFX"].value = 0.5
	check(is_equal_approx(Audio.get_bus_volume(&"SFX"), 0.5), "SFX bus follows slider")
	check(is_equal_approx(float(MetaState.settings["volumes"]["SFX"]), 0.5), "MetaState volume saved")
	m.shake_slider.value = 0.25
	check(is_equal_approx(SettingsMenu.shake_scale(), 0.25), "shake scale")
	m.dmg_check.button_pressed = false
	check(not SettingsMenu.damage_numbers_enabled(), "damage numbers off")
	m.language_option.select(1)
	m.language_option.item_selected.emit(1)
	check(TranslationServer.get_locale().begins_with("de"), "locale de")
	check(tr("S_BACK") == "Zurück", "German text")
	Audio.set_bus_volume(&"SFX", 1.0)
	TranslationServer.set_locale("en")
	SettingsMenu.apply_saved()
	check(is_equal_approx(Audio.get_bus_volume(&"SFX"), 0.5), "apply_saved restores volume")
	check(TranslationServer.get_locale().begins_with("de"), "apply_saved restores locale")
	m.queue_free()
	Audio.set_bus_volume(&"SFX", 1.0)
	TranslationServer.set_locale(old_loc)
	DirAccess.remove_absolute("user://test_u1_meta.json")
	MetaState.save_path = old_path
	MetaState.settings = old_settings
