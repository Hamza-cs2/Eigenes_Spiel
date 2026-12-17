class_name SettingsMenu
extends Control
## Settings screen (works while paused). Applies immediately, saves to MetaState.settings.
## Keys: volumes{Master,Music,SFX,UI} (0..1), fullscreen, vsync, screen_shake (0..1), damage_numbers, hitstop (FIX4, bool: hit-stop + screen shake on/off, read by GameState), music_style (Audio.MUSIC_STYLES), pixel_perfect
## (bool, default on: whole-number upscaling so every game pixel is the same size = sharp; off = fill the window), locale.

signal closed

const BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"UI"]
const LOCALES: Array[String] = ["en", "de"]
const LOCALE_NAMES: Array[String] = ["English", "Deutsch"]

@onready var sliders: Dictionary = {
	&"Master": %Master, &"Music": %Music, &"SFX": %SFX, &"UI": %UI}
@onready var fullscreen_check: CheckButton = %Fullscreen
@onready var vsync_check: CheckButton = %VSync
@onready var shake_slider: HSlider = %Shake
@onready var dmg_check: CheckButton = %DmgNumbers
@onready var hitstop_check: CheckButton = %Hitstop
@onready var pixel_check: CheckButton = %PixelPerfect
@onready var low_hp_check: CheckButton = %LowHpPulse
@onready var hud_slider: HSlider = %HudScale
@onready var music_option: OptionButton = %MusicStyle
@onready var language_option: OptionButton = %Language
@onready var back_button: Button = %BackButton
@onready var controls_button: Button = %ControlsButton
@onready var keybinds: KeybindMenu = %Keybinds

var _loading := false


## Applies everything saved in MetaState (call once on game start).
static func apply_saved() -> void:
	var s: Dictionary = MetaState.settings
	var vols: Dictionary = s.get("volumes", {})
	for b in BUSES:
		Audio.set_bus_volume(b, float(vols.get(String(b), 1.0)))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if s.get("fullscreen", false) \
			else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if s.get("vsync", true) \
			else DisplayServer.VSYNC_DISABLED)
	apply_scaling()
	var loc: String = str(s.get("locale", ""))
	if loc != "":
		TranslationServer.set_locale(loc)
	Keybinds.apply_saved()


## 0..1 multiplier for camera shake (legacy bool values are accepted).
static func shake_scale() -> float:
	var v: Variant = MetaState.settings.get("screen_shake", 1.0)
	if v is bool:
		return 1.0 if v else 0.0
	return clampf(float(v), 0.0, 1.0)


## FIX4: hit-stop / screen-shake toggle (default on).
static func hitstop_enabled() -> bool:
	return bool(MetaState.settings.get("hitstop", true))


static func pixel_perfect_enabled() -> bool:
	return bool(MetaState.settings.get("pixel_perfect", true))


## Integer upscaling keeps every game pixel the same size. Fractional scaling (e.g. 2.4x on a 1366x768
## screen or in the editor's embedded game view) draws some pixels wider than others = looks blurry.
static func apply_scaling() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if pixel_perfect_enabled() \
				else Window.CONTENT_SCALE_STRETCH_FRACTIONAL


static func damage_numbers_enabled() -> bool:
	return bool(MetaState.settings.get("damage_numbers", true))


func _ready() -> void:
	for l in LOCALE_NAMES:
		language_option.add_item(l)
	for st in Audio.MUSIC_STYLES:
		music_option.add_item("S_MUSIC_" + st.to_upper())
	music_option.item_selected.connect(func(i: int) -> void:
		if not _loading:
			MetaState.set_setting("music_style", Audio.MUSIC_STYLES[i])
			Audio.refresh_music_style())
	for b in BUSES:
		sliders[b].value_changed.connect(_on_volume.bind(b))
	fullscreen_check.toggled.connect(func(on: bool) -> void:
		if not _loading:
			MetaState.set_setting("fullscreen", on)
			_apply_window())
	vsync_check.toggled.connect(func(on: bool) -> void:
		if not _loading:
			MetaState.set_setting("vsync", on)
			apply_saved())
	shake_slider.value_changed.connect(func(v: float) -> void:
		if not _loading:
			MetaState.set_setting("screen_shake", v))
	dmg_check.toggled.connect(func(on: bool) -> void:
		if not _loading:
			MetaState.set_setting("damage_numbers", on))
	hitstop_check.toggled.connect(func(on: bool) -> void:
		if not _loading:
			MetaState.set_setting("hitstop", on))
	hud_slider.value_changed.connect(func(v: float) -> void:
		if not _loading:
			MetaState.set_setting("hud_scale", v)
			get_tree().call_group("hud", "apply_hud_scale"))
	low_hp_check.toggled.connect(func(on: bool) -> void:
		if not _loading:
			MetaState.set_setting("low_hp_pulse", on))
	pixel_check.toggled.connect(func(on: bool) -> void:
		if not _loading:
			MetaState.set_setting("pixel_perfect", on)
			apply_scaling())
	language_option.item_selected.connect(_on_language)
	back_button.pressed.connect(close)
	controls_button.pressed.connect(func() -> void: keybinds.open())
	keybinds.closed.connect(controls_button.grab_focus)
	# U9: W/S walks the list (wrapping), A/D changes sliders / toggles / language, Q / Esc / B = back.
	var order: Array = [sliders[&"Master"], sliders[&"Music"], sliders[&"SFX"], sliders[&"UI"],
			fullscreen_check, vsync_check, shake_slider, dmg_check, language_option, hitstop_check, music_option, hud_slider, low_hp_check, pixel_check, controls_button, back_button]
	MenuNav.link(order)
	for c: Control in [fullscreen_check, vsync_check, dmg_check, hitstop_check, pixel_check, low_hp_check, music_option, language_option]:
		MenuNav.make_lr_adjustable(c)
	var nav := MenuInput.attach(self, self, close, func() -> bool: return not keybinds.visible)
	keybinds.visibility_changed.connect(func() -> void: nav.prompts.visible = not keybinds.visible)
	visibility_changed.connect(func() -> void:
		if visible:
			open())
	open()


## Refreshes controls from MetaState and focuses the first one.
func open() -> void:
	_loading = true
	var vols: Dictionary = MetaState.settings.get("volumes", {})
	for b in BUSES:
		sliders[b].value = float(vols.get(String(b), 1.0))
	fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	vsync_check.button_pressed = bool(MetaState.settings.get("vsync", true))
	shake_slider.value = shake_scale()
	dmg_check.button_pressed = damage_numbers_enabled()
	hitstop_check.button_pressed = hitstop_enabled()
	pixel_check.button_pressed = pixel_perfect_enabled()
	hud_slider.value = float(MetaState.settings.get("hud_scale", 1.0))
	low_hp_check.button_pressed = bool(MetaState.settings.get("low_hp_pulse", true))
	music_option.select(maxi(Audio.MUSIC_STYLES.find(Audio.music_style()), 0))
	var loc := TranslationServer.get_locale().substr(0, 2)
	language_option.select(maxi(LOCALES.find(loc), 0))
	_loading = false
	keybinds.visible = false
	if is_inside_tree() and visible:
		sliders[&"Master"].grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen") and visible:
		# GameState toggles the window on F11; mirror it after it ran.
		get_tree().process_frame.connect(open, CONNECT_ONE_SHOT)


func _on_volume(v: float, bus: StringName) -> void:
	if _loading:
		return
	Audio.set_bus_volume(bus, v)
	var vols: Dictionary = MetaState.settings.get("volumes", {}).duplicate()
	vols[String(bus)] = v
	MetaState.set_setting("volumes", vols)


func _on_language(i: int) -> void:
	if _loading:
		return
	TranslationServer.set_locale(LOCALES[i])
	MetaState.set_setting("locale", LOCALES[i])


func _apply_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if MetaState.settings.get("fullscreen", false) \
			else DisplayServer.WINDOW_MODE_WINDOWED)
