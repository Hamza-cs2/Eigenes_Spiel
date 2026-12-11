class_name PickupVisual
extends Sprite2D
## G3: the look of every world pickup (relic, weapon/skill, blueprint, shop offer, defense relic).
## Shows the content's icon (Icons.of) scaled to `world_size`, a rarity-coloured outline (shader) and a
## soft glow behind it, and bobs gently. Swap pickup art in ONE place: this scene + the icon PNGs.
## Use: `$Icon.show_content(res)` or `$Icon.show_icon(texture, color)`.

## Size of the icon in the world (px); the texture is scaled to fit.
@export var world_size := 32.0
## Bob height (px) and speed (rad/s). 0 = no bob (owner moves it itself).
@export var bob_amplitude := 2.0
@export var bob_speed := 3.0
## Glow alpha behind the icon.
@export var glow_alpha := 0.35

## Outline + glow colour (set by show_icon/show_content, or in the scene for fixed loot).
@export var outline_color := Color.WHITE

@onready var glow: Sprite2D = $Glow

var _base_y := 0.0
var _time := 0.0


func _ready() -> void:
	_base_y = position.y
	_time = randf() * TAU
	_apply_color()
	if texture:
		_fit()


## Icon + rarity colour of any content resource (ItemData, WeaponData, SkillData, ...).
func show_content(res: Resource) -> void:
	show_icon(Icons.of(res), Icons.rarity_color(res))


func show_icon(tex: Texture2D, color: Color) -> void:
	texture = tex
	outline_color = color
	if is_node_ready():
		_apply_color()
	_fit()


func _apply_color() -> void:
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter("outline_color", outline_color)
	glow.modulate = Color(outline_color, glow_alpha)


func _fit() -> void:
	if texture == null:
		return
	var s := world_size / float(maxi(texture.get_width(), texture.get_height()))
	scale = Vector2(s, s)


func _process(delta: float) -> void:
	_time += delta
	if bob_amplitude > 0.0:
		position.y = _base_y + sin(_time * bob_speed) * bob_amplitude
	if is_instance_valid(glow):
		glow.rotation += delta * 0.5
