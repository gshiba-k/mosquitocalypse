extends CanvasLayer

## HUD — Manager layer. Reads HealthComponent / FlowComponent (Systems) and
## GameManager (autoload) and displays them with motion-safe feedback.
## Never shakes the UI (game-ui-design: motion sickness) — world shake is the
## CameraShaker's job. All text carries an outline+shadow and a numeric/label
## backup so tiers/states never rely on color alone (colorblind-safe).

## Constants
const LOW_HP_RATIO: float = 0.25
const HP_BAR_TWEEN: float = 0.15
const FLOW_BAR_TWEEN: float = 0.1
const HP_FLASH_DUR: float = 0.1
const PANEL_PUNCH_DUR: float = 0.12
const COMBO_POP_DUR: float = 0.12
const COMBO_FADE_DUR: float = 0.3
const PANEL_PUNCH_SCALE: float = 1.06
const COMBO_POP_OVERSHOOT: float = 1.25

const HP_COLOR_NORMAL: Color = Color(0.2, 0.85, 0.25, 1.0)
const HP_COLOR_LOW: Color = Color(0.9, 0.15, 0.15, 1.0)

# Combo tiers mirror FlowComponent.COMBO_TIERS multipliers (redundant color + size).
const COMBO_TIERS: Array[Dictionary] = [
	{ "mult": 1.0, "color": Color(1.0, 1.0, 1.0), "scale": 1.0 },
	{ "mult": 1.5, "color": Color(1.0, 0.9, 0.2), "scale": 1.1 },
	{ "mult": 2.0, "color": Color(1.0, 0.55, 0.1), "scale": 1.25 },
	{ "mult": 3.0, "color": Color(1.0, 0.2, 0.15), "scale": 1.45 },
]

## Private vars
var _health: HealthComponent = null
var _flow: FlowComponent = null
var _last_hp: int = -1
var _hp_fill: StyleBoxFlat = null
var _low_hp_active: bool = false
var _hp_bar_tween: Tween = null
var _hp_flash_tween: Tween = null
var _panel_tween: Tween = null
var _low_hp_tween: Tween = null
var _flow_bar_tween: Tween = null
var _flow_glow_tween: Tween = null
var _combo_tween: Tween = null
var _parry_tween: Tween = null

## @onready vars
@onready var _resource_panel: Control = $Root/ResourcePanel
@onready var _health_bar: ProgressBar = $Root/ResourcePanel/HealthRow/HealthBar
@onready var _health_value: Label = $Root/ResourcePanel/HealthRow/HealthValue
@onready var _flow_bar: ProgressBar = $Root/ResourcePanel/FlowRow/FlowBar
@onready var _regen_tag: Label = $Root/ResourcePanel/FlowRow/RegenTag
@onready var _combo: Label = $Root/ComboDisplay
@onready var _kill_counter: Label = $Root/KillCounter
@onready var _wave_label: Label = $Root/WaveLabel
@onready var _parry_label: Label = $Root/ParryLabel

## Lifecycle methods
func _ready() -> void:
	_regen_tag.visible = false
	_combo.visible = false
	_hp_fill = _health_bar.get_theme_stylebox("fill") as StyleBoxFlat

	# Defer one frame so component _ready() (which seeds _current_health) has run
	# before we read initial getters — avoids a 0/0 flash on spawn.
	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		_health = player.get_node_or_null("HealthComponent") as HealthComponent
		_flow = player.get_node_or_null("FlowComponent") as FlowComponent

	_init_health()
	_init_flow()
	_init_kills()
	_init_wave()
	_init_parry()


## Public methods
func set_wave(n: int) -> void:
	_wave_label.text = "WAVE %d" % n


## Private methods — Health
func _init_health() -> void:
	if _health == null:
		return
	_health.health_changed.connect(_on_health_changed)
	var current := _health.get_current_health()
	var max_hp := _health.get_max_health()
	_health_bar.max_value = max_hp
	_health_bar.value = current
	_last_hp = current
	_health_value.text = "%d/%d" % [current, max_hp]
	_apply_low_hp_state(current, max_hp)


func _on_health_changed(current: int, max_hp: int) -> void:
	_health_bar.max_value = max_hp
	if _hp_bar_tween != null and _hp_bar_tween.is_valid():
		_hp_bar_tween.kill()
	_hp_bar_tween = create_tween()
	_hp_bar_tween.tween_property(_health_bar, "value", current, HP_BAR_TWEEN)
	_health_value.text = "%d/%d" % [current, max_hp]

	if current < _last_hp:
		_flash_health()
		_punch_panel()
	_last_hp = current
	_apply_low_hp_state(current, max_hp)


func _flash_health() -> void:
	if _hp_flash_tween != null and _hp_flash_tween.is_valid():
		_hp_flash_tween.kill()
	_health_bar.modulate = Color(3.0, 3.0, 3.0, 1.0)
	_hp_flash_tween = create_tween()
	_hp_flash_tween.tween_property(_health_bar, "modulate", Color.WHITE, HP_FLASH_DUR)


func _punch_panel() -> void:
	# Scale-punch only — never a positional shake (motion-sickness sharp-edge).
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	_resource_panel.pivot_offset = _resource_panel.size * 0.5
	_resource_panel.scale = Vector2(PANEL_PUNCH_SCALE, PANEL_PUNCH_SCALE)
	_panel_tween = create_tween()
	_panel_tween.tween_property(_resource_panel, "scale", Vector2.ONE, PANEL_PUNCH_DUR) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _apply_low_hp_state(current: int, max_hp: int) -> void:
	var ratio := float(current) / float(max_hp) if max_hp > 0 else 0.0
	var low := ratio < LOW_HP_RATIO
	if _hp_fill != null:
		_hp_fill.bg_color = HP_COLOR_LOW if low else HP_COLOR_NORMAL
	if low and not _low_hp_active:
		_start_low_pulse()
	elif not low and _low_hp_active:
		_stop_low_pulse()
	_low_hp_active = low


func _start_low_pulse() -> void:
	if _low_hp_tween != null and _low_hp_tween.is_valid():
		_low_hp_tween.kill()
	_low_hp_tween = create_tween().set_loops()
	_low_hp_tween.tween_property(_health_bar, "modulate:a", 0.55, 0.4)
	_low_hp_tween.tween_property(_health_bar, "modulate:a", 1.0, 0.4)


func _stop_low_pulse() -> void:
	if _low_hp_tween != null and _low_hp_tween.is_valid():
		_low_hp_tween.kill()
	_low_hp_tween = null
	_health_bar.modulate = Color.WHITE


## Private methods — Flow
func _init_flow() -> void:
	if _flow == null:
		return
	_flow.flow_changed.connect(_on_flow_changed)
	_flow.flow_full.connect(_on_flow_full)
	_flow.flow_empty.connect(_on_flow_empty)
	_flow.combo_changed.connect(_on_combo_changed)
	_flow_bar.max_value = _flow.get_max_flow()
	_flow_bar.value = _flow.get_current_flow()


func _on_flow_changed(current: float, max_flow: float) -> void:
	_flow_bar.max_value = max_flow
	if _flow_bar_tween != null and _flow_bar_tween.is_valid():
		_flow_bar_tween.kill()
	_flow_bar_tween = create_tween()
	_flow_bar_tween.tween_property(_flow_bar, "value", current, FLOW_BAR_TWEEN)


func _on_flow_full() -> void:
	_regen_tag.visible = true
	if _flow_glow_tween != null and _flow_glow_tween.is_valid():
		return
	_flow_glow_tween = create_tween().set_loops()
	_flow_glow_tween.tween_property(_flow_bar, "modulate", Color(1.6, 1.6, 1.6, 1.0), 0.5)
	_flow_glow_tween.tween_property(_flow_bar, "modulate", Color.WHITE, 0.5)


func _on_flow_empty() -> void:
	_regen_tag.visible = false
	if _flow_glow_tween != null and _flow_glow_tween.is_valid():
		_flow_glow_tween.kill()
	_flow_glow_tween = null
	_flow_bar.modulate = Color.WHITE


## Private methods — Combo
func _on_combo_changed(streak: int, multiplier: float) -> void:
	if streak <= 0:
		_fade_combo_out()
		return

	_combo.text = "%d×%s!" % [streak, _format_multiplier(multiplier)]
	var tier := _tier_for(multiplier)
	_combo.label_settings.font_color = tier["color"]
	_combo.visible = true
	_combo.modulate.a = 1.0

	var base_scale: float = tier["scale"]
	# Pin the pop to the right edge (right-aligned, near the screen edge) so it grows left.
	_combo.pivot_offset = Vector2(_combo.size.x, _combo.size.y * 0.5)
	if _combo_tween != null and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo.scale = Vector2.ONE * (base_scale * COMBO_POP_OVERSHOOT)
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo, "scale", Vector2.ONE * base_scale, COMBO_POP_DUR) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fade_combo_out() -> void:
	if not _combo.visible:
		return
	if _combo_tween != null and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo, "modulate:a", 0.0, COMBO_FADE_DUR)
	_combo_tween.tween_callback(_combo.hide)


func _tier_for(multiplier: float) -> Dictionary:
	var chosen: Dictionary = COMBO_TIERS[0]
	for tier: Dictionary in COMBO_TIERS:
		if multiplier >= tier["mult"] - 0.01:
			chosen = tier
	return chosen


func _format_multiplier(multiplier: float) -> String:
	if is_equal_approx(multiplier, roundf(multiplier)):
		return "%d" % int(roundf(multiplier))
	return "%.1f" % multiplier


## Private methods — Kills / Wave
func _init_kills() -> void:
	GameManager.kills_changed.connect(_on_kills_changed)
	_kill_counter.text = "KILLS %d" % GameManager.total_kills


func _on_kills_changed(total: int) -> void:
	_kill_counter.text = "KILLS %d" % total


func _init_wave() -> void:
	# Placeholder per brief. The WaveSpawner shipped after this brief, so drive the
	# label live from EventBus.wave_started (1-indexed) via set_wave().
	set_wave(1)
	EventBus.wave_started.connect(_on_wave_started)


func _on_wave_started(wave_number: int, _total_waves: int) -> void:
	set_wave(wave_number)


## Private methods — Parry
func _init_parry() -> void:
	EventBus.enemy_parried.connect(_on_parry)
	_parry_label.visible = false


func _on_parry(_enemy: Node3D, _position: Vector3) -> void:
	_parry_label.visible = true
	_parry_label.modulate.a = 1.0
	_parry_label.pivot_offset = Vector2(
		_parry_label.size.x, _parry_label.size.y * 0.5
	)
	if _parry_tween != null and _parry_tween.is_valid():
		_parry_tween.kill()
	_parry_label.scale = Vector2(1.3, 1.3)
	_parry_tween = create_tween()
	_parry_tween.tween_property(
		_parry_label, "scale", Vector2.ONE, COMBO_POP_DUR
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_parry_tween.tween_interval(0.5)
	_parry_tween.tween_property(
		_parry_label, "modulate:a", 0.0, COMBO_FADE_DUR
	)
	_parry_tween.tween_callback(_parry_label.hide)
