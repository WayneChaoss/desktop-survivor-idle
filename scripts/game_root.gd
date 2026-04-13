extends Node2D

const FIELD_RECT := Rect2(Vector2(18, 72), Vector2(1244, 630))
const CORE_POS := Vector2(640, 392)
const WAVE_TARGET := 10
const BOSS_TIME_LIMIT := 25.0

const TEMPLATE_PUSH := "push"
const TEMPLATE_FARM := "farm"
const TEMPLATE_BOSS := "boss"

const ROSTER_ORDER := ["wand_hunter", "bible_keeper", "ember_mage"]

const UNIT_DEFS := {
	"wand_hunter": {
		"color": Color(0.89, 0.93, 1.0, 1.0),
		"accent": Color(0.42, 0.72, 1.0, 1.0),
		"base_rate": 0.58,
		"damage": 19.0,
		"range": 58.0,
		"move_speed": 212.0,
		"preferred_range": 18.0,
		"attack_style": "melee",
		"body_radius": 17.0,
		"unlock_cost": 36,
		"upgrade_cost": 16,
		"start_angle": 0.2
	},
	"bible_keeper": {
		"color": Color(0.91, 0.88, 0.72, 1.0),
		"accent": Color(0.95, 0.74, 0.34, 1.0),
		"base_rate": 1.18,
		"damage": 23.0,
		"range": 248.0,
		"move_speed": 158.0,
		"preferred_range": 138.0,
		"attack_style": "ranged",
		"body_radius": 16.0,
		"unlock_cost": 78,
		"upgrade_cost": 28,
		"start_angle": PI
	},
	"ember_mage": {
		"color": Color(0.98, 0.78, 0.64, 1.0),
		"accent": Color(1.0, 0.42, 0.26, 1.0),
		"base_rate": 0.92,
		"damage": 26.0,
		"range": 380.0,
		"move_speed": 148.0,
		"preferred_range": 246.0,
		"attack_style": "ranged",
		"body_radius": 16.0,
		"unlock_cost": 220,
		"upgrade_cost": 44,
		"start_angle": 1.7
	}
}

var stage := 1
var wave := 1
var level := 1
var xp := 0
var xp_to_next := 32
var gold := 0
var materials := 0
var click_damage := 12
var click_level := 1

var phase := "wave"
var strategy_template := TEMPLATE_PUSH
var total_spawned := 0
var wave_spawn_target := 10
var wave_kills := 0
var spawn_timer := 0.0
var boss_timer := 0.0
var next_enemy_id := 1
var wave_elapsed := 0.0
var recent_wave_times: Array = []
var auto_boss_enabled := false
var auto_boss_failures := 0

var roster: Dictionary = {}
var allies: Array = []
var enemies: Array = []
var shots: Array = []
var hit_flashes: Array = []
var damage_numbers: Array = []
var coin_drops: Array = []
var flying_coins: Array = []
var slash_trails: Array = []
var death_bursts: Array = []
var slash_hit_cooldowns: Dictionary = {}
var has_last_slash_pos := false
var last_slash_pos := Vector2.ZERO
var screen_shake_time := 0.0
var screen_shake_strength := 0.0

var resource_label: Label
var stage_label: Label
var status_label: Label
var boss_button: Button
var push_button: Button
var farm_button: Button
var boss_mode_button: Button
var auto_boss_button: Button
var language_button: Button
var click_label: Label
var click_upgrade_button: Button
var templates_label: Label
var roster_title_label: Label
var unit_name_labels: Dictionary = {}
var unit_stat_labels: Dictionary = {}
var unit_action_buttons: Dictionary = {}
var battle_view


func _ready() -> void:
	_seed_roster()
	_sync_allies_from_roster()
	_build_battle_view()
	_build_ui()
	GameLocalization.language_changed.connect(_on_language_changed)
	_refresh_language()
	_start_wave(stage, wave)
	set_process(true)


func _process(delta: float) -> void:
	_update_phase(delta)
	_update_allies(delta)
	_update_enemies(delta)
	_update_shots(delta)
	_update_flashes(delta)
	_update_damage_numbers(delta)
	_update_coin_pickups(delta)
	_update_slash_state(delta)
	_update_death_bursts(delta)
	_update_screen_shake(delta)
	_refresh_battle_view()
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		last_slash_pos = event.position
		has_last_slash_pos = true
		return
	if event is InputEventMouseMotion:
		if not has_last_slash_pos:
			last_slash_pos = event.position
			has_last_slash_pos = true
			return
		if last_slash_pos.distance_to(event.position) > 160.0:
			last_slash_pos = event.position
			return
		_handle_slash_damage(last_slash_pos, event.position)
		last_slash_pos = event.position


func _build_battle_view() -> void:
	battle_view = preload("res://scripts/battle_view.gd").new()
	add_child(battle_view)
	move_child(battle_view, 0)


func _refresh_battle_view() -> void:
	if battle_view == null:
		return
	battle_view.field_rect = FIELD_RECT
	battle_view.core_pos = CORE_POS
	var ally_draw_data: Array = []
	for ally in allies:
		var unit_id := String(ally["id"])
		var def: Dictionary = UNIT_DEFS.get(unit_id, {})
		ally_draw_data.append({
			"pos": _ally_position(ally),
			"body_radius": float(def.get("body_radius", 16.0)),
			"color": Color(def.get("color", Color.WHITE)),
			"accent": Color(def.get("accent", Color.WHITE)),
			"level": int(ally.get("level", 1)),
			"facing": Vector2(ally.get("facing", Vector2.RIGHT)),
			"attack_style": String(def.get("attack_style", "")),
			"attack_time": float(ally.get("attack_time", 0.0))
		})
	battle_view.allies = ally_draw_data
	battle_view.enemies = enemies.duplicate(true)
	battle_view.shots = shots.duplicate(true)
	battle_view.hit_flashes = hit_flashes.duplicate(true)
	battle_view.damage_numbers = damage_numbers.duplicate(true)
	battle_view.coin_drops = coin_drops.duplicate(true)
	battle_view.flying_coins = flying_coins.duplicate(true)
	battle_view.slash_trails = slash_trails.duplicate(true)
	battle_view.death_bursts = death_bursts.duplicate(true)
	battle_view.queue_redraw()


func _seed_roster() -> void:
	roster.clear()
	for unit_id in ROSTER_ORDER:
		roster[unit_id] = {
			"unlocked": false,
			"level": 0
		}


func _sync_allies_from_roster() -> void:
	var existing := {}
	for ally in allies:
		existing[String(ally["id"])] = ally

	var next_allies: Array = []
	for unit_id in ROSTER_ORDER:
		var state: Dictionary = roster.get(unit_id, {})
		if not bool(state.get("unlocked", false)):
			continue
		var ally: Dictionary = existing.get(unit_id, {})
		if ally.is_empty():
			var def: Dictionary = UNIT_DEFS.get(unit_id, {})
			var start_offset := Vector2.RIGHT.rotated(float(def["start_angle"])) * (24.0 + float(next_allies.size()) * 22.0)
			ally = {
				"id": unit_id,
				"pos": CORE_POS + start_offset,
				"facing": Vector2.RIGHT.rotated(float(def["start_angle"])),
				"cooldown": 0.2 + float(next_allies.size()) * 0.12,
				"level": int(state.get("level", 1)),
				"attack_time": 0.0
			}
		else:
			ally["level"] = int(state.get("level", ally["level"]))
		next_allies.append(ally)
	allies = next_allies


func _build_ui() -> void:
	var stage_panel := PanelContainer.new()
	stage_panel.position = Vector2(462, 10)
	stage_panel.custom_minimum_size = Vector2(356, 76)
	stage_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.09, 0.12, 0.92), Color(0.42, 0.49, 0.58, 0.85)))
	add_child(stage_panel)

	var stage_margin := MarginContainer.new()
	stage_margin.add_theme_constant_override("margin_left", 14)
	stage_margin.add_theme_constant_override("margin_top", 10)
	stage_margin.add_theme_constant_override("margin_right", 14)
	stage_margin.add_theme_constant_override("margin_bottom", 10)
	stage_panel.add_child(stage_margin)

	var stage_box := VBoxContainer.new()
	stage_box.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_box.add_theme_constant_override("separation", 2)
	stage_margin.add_child(stage_box)

	stage_label = _make_label(20, Color(0.97, 0.88, 0.66, 1.0))
	stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label = _make_label(12, Color(0.94, 0.95, 0.98, 0.92))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_box.add_child(stage_label)
	stage_box.add_child(status_label)

	var controls_panel := PanelContainer.new()
	controls_panel.position = Vector2(16, 632)
	controls_panel.custom_minimum_size = Vector2(470, 72)
	controls_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.08, 0.10, 0.9), Color(0.45, 0.35, 0.24, 0.84)))
	add_child(controls_panel)

	var controls_margin := MarginContainer.new()
	controls_margin.add_theme_constant_override("margin_left", 12)
	controls_margin.add_theme_constant_override("margin_top", 12)
	controls_margin.add_theme_constant_override("margin_right", 12)
	controls_margin.add_theme_constant_override("margin_bottom", 12)
	controls_panel.add_child(controls_margin)

	var controls_box := VBoxContainer.new()
	controls_box.add_theme_constant_override("separation", 6)
	controls_margin.add_child(controls_box)

	templates_label = _make_label(14, Color(0.95, 0.83, 0.50, 1.0))
	controls_box.add_child(templates_label)

	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 8)
	controls_box.add_child(buttons_row)

	push_button = _make_button("")
	push_button.pressed.connect(func() -> void: _set_template(TEMPLATE_PUSH))
	buttons_row.add_child(push_button)

	farm_button = _make_button("")
	farm_button.pressed.connect(func() -> void: _set_template(TEMPLATE_FARM))
	buttons_row.add_child(farm_button)

	boss_mode_button = _make_button("")
	boss_mode_button.pressed.connect(func() -> void: _set_template(TEMPLATE_BOSS))
	buttons_row.add_child(boss_mode_button)

	auto_boss_button = _make_button("")
	auto_boss_button.pressed.connect(_on_auto_boss_toggled)
	buttons_row.add_child(auto_boss_button)

	var gold_panel := PanelContainer.new()
	gold_panel.position = Vector2(968, 14)
	gold_panel.custom_minimum_size = Vector2(284, 96)
	gold_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.12, 0.10, 0.06, 0.95), Color(0.88, 0.72, 0.34, 0.9)))
	add_child(gold_panel)

	var gold_margin := MarginContainer.new()
	gold_margin.add_theme_constant_override("margin_left", 14)
	gold_margin.add_theme_constant_override("margin_top", 10)
	gold_margin.add_theme_constant_override("margin_right", 14)
	gold_margin.add_theme_constant_override("margin_bottom", 10)
	gold_panel.add_child(gold_margin)

	var gold_box := VBoxContainer.new()
	gold_box.add_theme_constant_override("separation", 4)
	gold_margin.add_child(gold_box)

	resource_label = _make_label(24, Color(1.0, 0.92, 0.58, 1.0))
	resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold_box.add_child(resource_label)

	click_label = _make_label(13, Color(0.94, 0.95, 1.0, 0.92))
	click_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold_box.add_child(click_label)

	click_upgrade_button = _make_button("")
	click_upgrade_button.custom_minimum_size = Vector2(188, 30)
	click_upgrade_button.pressed.connect(_on_click_upgrade_pressed)
	gold_box.add_child(click_upgrade_button)

	var roster_panel := PanelContainer.new()
	roster_panel.position = Vector2(968, 118)
	roster_panel.custom_minimum_size = Vector2(284, 538)
	roster_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.09, 0.12, 0.94), Color(0.34, 0.46, 0.58, 0.88)))
	add_child(roster_panel)

	var roster_margin := MarginContainer.new()
	roster_margin.add_theme_constant_override("margin_left", 12)
	roster_margin.add_theme_constant_override("margin_top", 12)
	roster_margin.add_theme_constant_override("margin_right", 12)
	roster_margin.add_theme_constant_override("margin_bottom", 12)
	roster_panel.add_child(roster_margin)

	var roster_box := VBoxContainer.new()
	roster_box.add_theme_constant_override("separation", 8)
	roster_margin.add_child(roster_box)

	roster_title_label = _make_label(16, Color(0.93, 0.84, 0.64, 1.0))
	roster_box.add_child(roster_title_label)

	for unit_id in ROSTER_ORDER:
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.12, 0.14, 0.18, 0.95), Color(0.30, 0.38, 0.50, 0.85), 12))
		roster_box.add_child(row_panel)

		var row_margin := MarginContainer.new()
		row_margin.add_theme_constant_override("margin_left", 10)
		row_margin.add_theme_constant_override("margin_top", 8)
		row_margin.add_theme_constant_override("margin_right", 10)
		row_margin.add_theme_constant_override("margin_bottom", 8)
		row_panel.add_child(row_margin)

		var row_box := HBoxContainer.new()
		row_box.alignment = BoxContainer.ALIGNMENT_CENTER
		row_box.add_theme_constant_override("separation", 6)
		row_margin.add_child(row_box)

		var info_box := VBoxContainer.new()
		info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_box.add_theme_constant_override("separation", 4)
		row_box.add_child(info_box)

		var name_label := _make_label(16, Color(0.96, 0.97, 1.0, 1.0))
		var stat_label := _make_label(12, Color(0.81, 0.87, 0.95, 0.94))
		info_box.add_child(name_label)
		info_box.add_child(stat_label)
		unit_name_labels[unit_id] = name_label
		unit_stat_labels[unit_id] = stat_label

		var action_button := _make_button("")
		action_button.custom_minimum_size = Vector2(108, 36)
		action_button.pressed.connect(func() -> void: _on_unit_action_pressed(unit_id))
		row_box.add_child(action_button)
		unit_action_buttons[unit_id] = action_button

	boss_button = _make_button("")
	boss_button.position = Vector2(525, 90)
	boss_button.custom_minimum_size = Vector2(230, 40)
	boss_button.visible = false
	boss_button.pressed.connect(_on_boss_pressed)
	add_child(boss_button)

	language_button = _make_button("")
	language_button.position = Vector2(1110, 666)
	language_button.custom_minimum_size = Vector2(142, 34)
	language_button.pressed.connect(func() -> void: GameLocalization.toggle_language())
	add_child(language_button)


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(96, 34)
	button.add_theme_stylebox_override("normal", _panel_style(Color(0.16, 0.15, 0.18, 0.96), Color(0.84, 0.72, 0.44, 0.78), 12))
	button.add_theme_stylebox_override("hover", _panel_style(Color(0.22, 0.19, 0.22, 0.96), Color(0.94, 0.80, 0.46, 0.88), 12))
	button.add_theme_stylebox_override("pressed", _panel_style(Color(0.10, 0.09, 0.10, 0.96), Color(0.84, 0.72, 0.44, 0.78), 12))
	button.add_theme_color_override("font_color", Color(0.97, 0.97, 0.98, 1.0))
	return button


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.5))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


func _panel_style(fill: Color, border: Color, radius: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	style.shadow_size = 6
	return style


func _start_wave(new_stage: int, new_wave: int) -> void:
	stage = new_stage
	wave = new_wave
	phase = "wave"
	total_spawned = 0
	wave_kills = 0
	wave_spawn_target = 8 + (wave - 1) * 2 + (stage - 1) * 2
	spawn_timer = 0.3
	boss_timer = 0.0
	wave_elapsed = 0.0
	boss_button.visible = false
	enemies.clear()
	shots.clear()
	hit_flashes.clear()
	damage_numbers.clear()
	coin_drops.clear()
	flying_coins.clear()
	slash_trails.clear()
	death_bursts.clear()
	slash_hit_cooldowns.clear()


func _enter_farm_state() -> void:
	phase = "farm"
	spawn_timer = 0.4
	boss_button.visible = true


func _start_boss_challenge() -> void:
	phase = "boss"
	boss_timer = BOSS_TIME_LIMIT
	boss_button.visible = false
	enemies.clear()
	shots.clear()
	hit_flashes.clear()
	damage_numbers.clear()
	coin_drops.clear()
	flying_coins.clear()
	slash_trails.clear()
	death_bursts.clear()
	slash_hit_cooldowns.clear()
	_spawn_boss()


func _complete_stage() -> void:
	materials += 2 + stage
	gold += 18 + stage * 6
	auto_boss_failures = 0
	stage += 1
	wave = 1
	_start_wave(stage, wave)


func _fail_boss() -> void:
	phase = "farm"
	auto_boss_failures += 1
	boss_button.visible = true
	enemies.clear()
	shots.clear()
	hit_flashes.clear()
	damage_numbers.clear()
	coin_drops.clear()
	flying_coins.clear()
	slash_trails.clear()
	death_bursts.clear()
	slash_hit_cooldowns.clear()


func _update_phase(delta: float) -> void:
	match phase:
		"wave":
			wave_elapsed += delta
			spawn_timer -= delta
			if spawn_timer <= 0.0 and total_spawned < wave_spawn_target:
				_spawn_enemy(false)
				total_spawned += 1
				spawn_timer = maxf(0.32, 1.08 - float(wave - 1) * 0.028 - float(stage - 1) * 0.018)
			if total_spawned >= wave_spawn_target and enemies.is_empty():
				gold += _wave_clear_gold_bonus()
				_record_wave_time(wave_elapsed)
				if wave < WAVE_TARGET:
					_start_wave(stage, wave + 1)
				else:
					_enter_farm_state()
		"farm":
			if auto_boss_enabled and _should_auto_start_boss():
				_start_boss_challenge()
				return
			spawn_timer -= delta
			if spawn_timer <= 0.0:
				_spawn_enemy(false, true)
				spawn_timer = 0.9
		"boss":
			boss_timer -= delta
			if boss_timer <= 0.0:
				_fail_boss()
			elif enemies.is_empty():
				_complete_stage()


func _update_allies(delta: float) -> void:
	for ally in allies:
		ally["attack_time"] = maxf(float(ally.get("attack_time", 0.0)) - delta, 0.0)
		var cooldown := float(ally["cooldown"]) - delta
		var target: Dictionary = _pick_target(ally)
		_update_ally_movement(ally, target, delta)
		if cooldown > 0.0:
			ally["cooldown"] = cooldown
			continue
		if target.is_empty():
			ally["cooldown"] = 0.12
			continue
		var ally_pos := _ally_position(ally)
		var attack_range := _ally_attack_range(ally)
		if ally_pos.distance_to(Vector2(target["pos"])) > attack_range:
			ally["cooldown"] = 0.08
			continue
		_fire_from_ally(ally, target)
		ally["cooldown"] = _ally_interval(ally)


func _update_enemies(delta: float) -> void:
	for enemy in enemies:
		var to_core := CORE_POS - Vector2(enemy["pos"])
		if to_core.length() > 4.0:
			enemy["progress"] = 1.0 - clampf(to_core.length() / 640.0, 0.0, 1.0)
			enemy["pos"] = Vector2(enemy["pos"]) + to_core.normalized() * float(enemy["speed"]) * delta


func _update_shots(delta: float) -> void:
	var surviving: Array = []
	for shot in shots:
		shot["lifetime"] = float(shot["lifetime"]) - delta
		if float(shot["lifetime"]) <= 0.0:
			continue
		shot["pos"] = Vector2(shot["pos"]) + Vector2(shot["vel"]) * delta
		var hit_enemy: Dictionary = _find_hit_enemy(Vector2(shot["pos"]), float(shot["radius"]))
		if not hit_enemy.is_empty():
			var damage := float(shot["damage"])
			hit_enemy["hp"] = float(hit_enemy["hp"]) - damage
			_spawn_hit_feedback(Vector2(hit_enemy["pos"]), damage, bool(hit_enemy["boss"]), "ranged")
			if float(hit_enemy["hp"]) <= 0.0:
				_on_enemy_killed(hit_enemy)
			continue
		surviving.append(shot)
	shots = surviving


func _update_flashes(delta: float) -> void:
	var next_flashes: Array = []
	for flash in hit_flashes:
		flash["time"] = float(flash["time"]) - delta
		if float(flash["time"]) > 0.0:
			next_flashes.append(flash)
	hit_flashes = next_flashes


func _update_damage_numbers(delta: float) -> void:
	var next_numbers: Array = []
	for number in damage_numbers:
		number["time"] = float(number["time"]) - delta
		if float(number["time"]) <= 0.0:
			continue
		number["pos"] = Vector2(number["pos"]) + Vector2(number["velocity"]) * delta
		number["velocity"] = Vector2(number["velocity"]) * 0.9
		next_numbers.append(number)
	damage_numbers = next_numbers


func _update_coin_pickups(delta: float) -> void:
	var mouse_pos := get_viewport().get_mouse_position()
	var remaining_drops: Array = []
	for drop in coin_drops:
		var drop_pos := Vector2(drop["pos"])
		var pickup_radius := float(drop.get("radius", 16.0))
		if mouse_pos.distance_to(drop_pos) <= pickup_radius:
			_spawn_flying_coin(drop_pos, int(drop["value"]))
		else:
			remaining_drops.append(drop)
	coin_drops = remaining_drops

	var remaining_flying: Array = []
	var target := _gold_target_position()
	for coin in flying_coins:
		coin["time"] = float(coin["time"]) + delta
		var duration := float(coin["duration"])
		var t := clampf(float(coin["time"]) / duration, 0.0, 1.0)
		var start := Vector2(coin["start"])
		var control := Vector2(coin["control"])
		var pos := start.lerp(control, t).lerp(control.lerp(target, t), t)
		coin["pos"] = pos
		if t >= 1.0:
			gold += int(coin["value"])
		else:
			remaining_flying.append(coin)
	flying_coins = remaining_flying


func _update_slash_state(delta: float) -> void:
	var next_cooldowns := {}
	for enemy_id in slash_hit_cooldowns.keys():
		var time_left := float(slash_hit_cooldowns[enemy_id]) - delta
		if time_left > 0.0:
			next_cooldowns[enemy_id] = time_left
	slash_hit_cooldowns = next_cooldowns

	var next_trails: Array = []
	for trail in slash_trails:
		trail["time"] = float(trail["time"]) - delta
		if float(trail["time"]) > 0.0:
			next_trails.append(trail)
	slash_trails = next_trails


func _update_screen_shake(delta: float) -> void:
	if battle_view == null:
		return
	screen_shake_time = maxf(screen_shake_time - delta, 0.0)
	if screen_shake_time <= 0.0:
		screen_shake_strength = 0.0
		battle_view.position = Vector2.ZERO
		return
	var intensity := screen_shake_strength * (screen_shake_time / 0.12)
	battle_view.position = Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))


func _update_death_bursts(delta: float) -> void:
	var next_bursts: Array = []
	for burst in death_bursts:
		burst["time"] = float(burst["time"]) - delta
		if float(burst["time"]) > 0.0:
			next_bursts.append(burst)
	death_bursts = next_bursts


func _pick_target(ally: Dictionary):
	var best: Dictionary = {}
	var best_score := -INF
	var ally_pos := _ally_position(ally)
	var ally_range := _ally_attack_range(ally) + 140.0
	for enemy in enemies:
		var dist := ally_pos.distance_to(Vector2(enemy["pos"]))
		if dist > ally_range:
			continue
		var score := 0.0
		match strategy_template:
			TEMPLATE_FARM:
				score = -dist + (100.0 if not bool(enemy["boss"]) else -120.0)
			TEMPLATE_BOSS:
				score = -dist + (220.0 if bool(enemy["boss"]) else -20.0)
			_:
				score = -dist + float(enemy["progress"]) * 25.0
		if score > best_score:
			best_score = score
			best = enemy
	return best


func _update_ally_movement(ally: Dictionary, target: Dictionary, delta: float) -> void:
	var ally_pos := _ally_position(ally)
	if not _is_safe_vector(ally_pos):
		ally["pos"] = CORE_POS
		ally["facing"] = Vector2.RIGHT
		ally_pos = CORE_POS
	var desired := CORE_POS
	var speed := _ally_move_speed(ally)
	if target.is_empty():
		if ally_pos.distance_to(CORE_POS) > 72.0:
			desired = CORE_POS
		else:
			return
	else:
		var target_pos := Vector2(target["pos"])
		var to_target := target_pos - ally_pos
		var distance := to_target.length()
		if distance > 0.001:
			ally["facing"] = to_target.normalized()
		var preferred_range := _ally_preferred_range(ally)
		if _ally_attack_style(ally) == "melee":
			desired = target_pos - Vector2(ally["facing"]) * maxf(preferred_range, 8.0)
		else:
			if distance > preferred_range + 20.0:
				desired = target_pos - Vector2(ally["facing"]) * preferred_range
			elif distance < preferred_range - 42.0:
				desired = ally_pos - Vector2(ally["facing"]) * 48.0
			else:
				desired = ally_pos
	var to_desired := desired - ally_pos
	if to_desired.length() <= 2.0:
		return
	var step := minf(speed * delta, to_desired.length())
	var next_pos := _clamp_to_field(ally_pos + to_desired.normalized() * step)
	if _is_safe_vector(next_pos):
		ally["pos"] = next_pos


func _ally_interval(ally: Dictionary) -> float:
	var base := float(UNIT_DEFS[String(ally["id"])]["base_rate"])
	var level_bonus := 1.0 - minf(float(ally["level"]) - 1.0, 10.0) * 0.03
	match strategy_template:
		TEMPLATE_PUSH:
			return maxf(0.2, base * 0.82 * level_bonus)
		TEMPLATE_FARM:
			return maxf(0.22, base * 1.02 * level_bonus)
		TEMPLATE_BOSS:
			return maxf(0.2, base * 0.9 * level_bonus)
		_:
			return maxf(0.2, base * level_bonus)


func _fire_from_ally(ally: Dictionary, target: Dictionary) -> void:
	var origin := _ally_position(ally)
	var target_pos := Vector2(target["pos"])
	var dir := (target_pos - origin).normalized()
	ally["facing"] = dir
	var shot_damage := _ally_damage(String(ally["id"]), int(ally["level"]))
	if strategy_template == TEMPLATE_BOSS and bool(target["boss"]):
		shot_damage *= 1.35
	elif strategy_template == TEMPLATE_FARM and not bool(target["boss"]):
		shot_damage *= 1.12
	if _ally_attack_style(ally) == "melee":
		target["hp"] = float(target["hp"]) - shot_damage
		ally["attack_time"] = 0.22
		_spawn_hit_feedback(Vector2(target["pos"]), shot_damage, bool(target["boss"]), "melee")
		if float(target["hp"]) <= 0.0:
			_on_enemy_killed(target)
		return
	shots.append({
		"pos": origin,
		"vel": dir * 560.0,
		"damage": shot_damage,
		"radius": 10.0,
		"lifetime": 1.1,
		"color": Color(UNIT_DEFS[String(ally["id"])]["accent"])
	})


func _ally_position(ally: Dictionary) -> Vector2:
	var pos := Vector2(ally.get("pos", CORE_POS))
	return pos if _is_safe_vector(pos) else CORE_POS


func _spawn_enemy(is_boss: bool, farm_spawn: bool = false) -> void:
	var pos := _edge_spawn_position()
	var hp := 22.0 + float(stage - 1) * 5.0 + float(wave - 1) * 3.0
	var speed := 24.0 + float(stage - 1) * 2.0 + float(wave - 1) * 1.5
	if farm_spawn:
		hp *= 0.76
		speed *= 0.92
	if is_boss:
		hp = 460.0 + float(stage - 1) * 155.0
		speed = 16.0 + float(stage - 1) * 0.7
	enemies.append({
		"id": next_enemy_id,
		"pos": pos,
		"hp": hp,
		"max_hp": hp,
		"speed": speed,
		"boss": is_boss,
		"progress": 0.0
	})
	next_enemy_id += 1


func _spawn_boss() -> void:
	_spawn_enemy(true, false)


func _edge_spawn_position() -> Vector2:
	var side := randi() % 4
	match side:
		0:
			return Vector2(randf_range(FIELD_RECT.position.x + 24.0, FIELD_RECT.end.x - 24.0), FIELD_RECT.position.y + 12.0)
		1:
			return Vector2(randf_range(FIELD_RECT.position.x + 24.0, FIELD_RECT.end.x - 24.0), FIELD_RECT.end.y - 12.0)
		2:
			return Vector2(FIELD_RECT.position.x + 12.0, randf_range(FIELD_RECT.position.y + 24.0, FIELD_RECT.end.y - 24.0))
		_:
			return Vector2(FIELD_RECT.end.x - 12.0, randf_range(FIELD_RECT.position.y + 24.0, FIELD_RECT.end.y - 24.0))


func _find_hit_enemy(pos: Vector2, hit_radius: float):
	for enemy in enemies:
		if pos.distance_to(Vector2(enemy["pos"])) <= hit_radius + (18.0 if bool(enemy["boss"]) else 10.0):
			return enemy
	return {}


func _on_enemy_killed(enemy: Dictionary) -> void:
	_spawn_death_burst(Vector2(enemy["pos"]), bool(enemy["boss"]))
	enemies.erase(enemy)
	_spawn_gold_drop(Vector2(enemy["pos"]), _enemy_gold_reward(bool(enemy["boss"])), bool(enemy["boss"]))
	if bool(enemy["boss"]):
		xp += 40 + stage * 8
	else:
		xp += 4 + wave + int(floor(float(stage - 1) * 0.5))
	if phase == "wave":
		wave_kills += 1
	_process_level_up()


func _process_level_up() -> void:
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(round(float(xp_to_next) * 1.18 + 6.0))


func _refresh_ui() -> void:
	resource_label.text = GameLocalization.format_text("resource_summary", [gold])
	click_label.text = GameLocalization.format_text("click_summary", [_current_click_damage()])
	click_upgrade_button.text = GameLocalization.format_text("click_upgrade_cost", [_click_upgrade_cost()])
	click_upgrade_button.disabled = gold < _click_upgrade_cost()
	stage_label.text = GameLocalization.format_text("stage_summary", [stage, wave, WAVE_TARGET])
	if allies.is_empty():
		status_label.text = GameLocalization.tr_text("status_no_units")
		boss_button.text = GameLocalization.format_text("challenge_boss", [stage])
		push_button.disabled = strategy_template == TEMPLATE_PUSH
		farm_button.disabled = strategy_template == TEMPLATE_FARM
		boss_mode_button.disabled = strategy_template == TEMPLATE_BOSS
		auto_boss_button.disabled = phase == "boss"
		_refresh_roster_ui()
		return
	match phase:
		"wave":
			status_label.text = GameLocalization.format_text("status_wave", [wave_kills, wave_spawn_target])
		"farm":
			status_label.text = _farm_status_text()
		"boss":
			status_label.text = GameLocalization.format_text("status_boss", [boss_timer])
	boss_button.text = GameLocalization.format_text("challenge_boss", [stage])
	push_button.disabled = strategy_template == TEMPLATE_PUSH
	farm_button.disabled = strategy_template == TEMPLATE_FARM
	boss_mode_button.disabled = strategy_template == TEMPLATE_BOSS
	auto_boss_button.disabled = phase == "boss"
	_refresh_roster_ui()


func _refresh_roster_ui() -> void:
	for unit_id in ROSTER_ORDER:
		var state: Dictionary = roster.get(unit_id, {})
		var unlocked: bool = bool(state.get("unlocked", false))
		var name_label: Label = unit_name_labels.get(unit_id)
		var stat_label: Label = unit_stat_labels.get(unit_id)
		var action_button: Button = unit_action_buttons.get(unit_id)
		var title: String = GameLocalization.unit_title(unit_id)
		if unlocked:
			name_label.text = "%s  %s" % [title, GameLocalization.format_text("unit_level", [int(state.get("level", 1))])]
			stat_label.text = GameLocalization.format_text("unit_stats", [_ally_damage(unit_id, int(state.get("level", 1))), _preview_interval(unit_id, int(state.get("level", 1)))])
			var upgrade_cost: int = _upgrade_cost(unit_id)
			action_button.text = GameLocalization.format_text("upgrade_cost", [upgrade_cost])
			action_button.disabled = gold < upgrade_cost
		else:
			name_label.text = GameLocalization.format_text("unit_locked", [title])
			var unlock_cost: int = _unlock_cost(unit_id)
			stat_label.text = GameLocalization.format_text("unlock_hint", [unlock_cost])
			action_button.text = GameLocalization.format_text("unlock_cost", [unlock_cost])
			action_button.disabled = gold < unlock_cost


func _refresh_language() -> void:
	templates_label.text = GameLocalization.tr_text("strategy_templates")
	roster_title_label.text = GameLocalization.tr_text("roster_title")
	push_button.text = GameLocalization.tr_text("template_push")
	farm_button.text = GameLocalization.tr_text("template_farm")
	boss_mode_button.text = GameLocalization.tr_text("template_boss")
	auto_boss_button.text = _auto_boss_button_text()
	language_button.text = GameLocalization.tr_text("switch_language")
	_refresh_ui()


func _on_language_changed(_language_code: String) -> void:
	_refresh_language()


func _set_template(new_template: String) -> void:
	strategy_template = new_template


func _on_boss_pressed() -> void:
	if phase == "farm":
		_start_boss_challenge()


func _on_auto_boss_toggled() -> void:
	auto_boss_enabled = not auto_boss_enabled
	auto_boss_button.text = _auto_boss_button_text()


func _on_click_upgrade_pressed() -> void:
	var cost := _click_upgrade_cost()
	if gold < cost:
		return
	gold -= cost
	click_level += 1


func _on_unit_action_pressed(unit_id: String) -> void:
	var state: Dictionary = roster.get(unit_id, {})
	if bool(state.get("unlocked", false)):
		var cost := _upgrade_cost(unit_id)
		if gold < cost:
			return
		gold -= cost
		state["level"] = int(state.get("level", 1)) + 1
	else:
		var unlock_cost := _unlock_cost(unit_id)
		if gold < unlock_cost:
			return
		gold -= unlock_cost
		state["unlocked"] = true
		state["level"] = 1
	roster[unit_id] = state
	_sync_allies_from_roster()


func _handle_slash_damage(from_pos: Vector2, to_pos: Vector2) -> void:
	if not FIELD_RECT.has_point(from_pos) and not FIELD_RECT.has_point(to_pos):
		return
	if from_pos.distance_to(to_pos) < 8.0:
		return
	slash_trails.append({
		"start": from_pos,
		"end": to_pos,
		"time": 0.12,
		"duration": 0.12,
		"color": Color(1.0, 0.93, 0.74, 0.42)
	})
	var damage := float(_current_click_damage())
	for enemy in enemies:
		var enemy_id := int(enemy["id"])
		if slash_hit_cooldowns.has(enemy_id):
			continue
		var radius := 28.0 if bool(enemy["boss"]) else 18.0
		if _distance_point_to_segment(Vector2(enemy["pos"]), from_pos, to_pos) > radius:
			continue
		enemy["hp"] = float(enemy["hp"]) - damage
		_spawn_hit_feedback(Vector2(enemy["pos"]), damage, bool(enemy["boss"]), "melee")
		slash_hit_cooldowns[enemy_id] = 0.14
		if float(enemy["hp"]) <= 0.0:
			_on_enemy_killed(enemy)


func _record_wave_time(value: float) -> void:
	recent_wave_times.append(value)
	if recent_wave_times.size() > 3:
		recent_wave_times.pop_front()


func _spawn_hit_feedback(pos: Vector2, damage: float, is_boss: bool, hit_style: String) -> void:
	hit_flashes.append({
		"pos": pos,
		"time": 0.16 if not is_boss else 0.22,
		"duration": 0.16 if not is_boss else 0.22,
		"radius": 18.0 if not is_boss else 26.0,
		"color": Color(1.0, 0.92, 0.66, 0.22) if not is_boss else Color(1.0, 0.74, 0.46, 0.26),
		"style": hit_style
	})
	damage_numbers.append({
		"pos": pos + Vector2(randf_range(-8.0, 8.0), randf_range(-18.0, -10.0)),
		"velocity": Vector2(randf_range(-12.0, 12.0), randf_range(-54.0, -42.0)),
		"time": 0.48 if not is_boss else 0.62,
		"duration": 0.48 if not is_boss else 0.62,
		"text": str(int(round(damage))),
		"color": Color(1.0, 0.93, 0.72, 1.0) if not is_boss else Color(1.0, 0.78, 0.50, 1.0),
		"font_size": 16 if not is_boss else 22,
		"pop": 7.0 if not is_boss else 11.0,
		"drift": randf_range(-6.0, 6.0)
	})
	if hit_style == "melee":
		screen_shake_time = 0.12 if not is_boss else 0.16
		screen_shake_strength = 3.0 if not is_boss else 4.5


func _spawn_gold_drop(pos: Vector2, total_value: int, is_boss: bool) -> void:
	var count := 3 if is_boss else 1
	var remaining: int = total_value
	for index in range(count):
		var share: int = int(remaining / (count - index))
		remaining -= share
		coin_drops.append({
			"pos": _clamp_to_field(pos + Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0))),
			"value": share,
			"radius": 18.0,
			"phase": randf_range(0.0, TAU)
		})


func _spawn_flying_coin(start_pos: Vector2, value: int) -> void:
	var target := _gold_target_position()
	var mid := start_pos.lerp(target, 0.45) + Vector2(randf_range(-18.0, 18.0), -54.0)
	flying_coins.append({
		"start": start_pos,
		"control": mid,
		"pos": start_pos,
		"time": 0.0,
		"duration": 0.42,
		"value": value
	})


func _gold_target_position() -> Vector2:
	if resource_label == null:
		return Vector2(1110.0, 48.0)
	var rect := resource_label.get_global_rect()
	return rect.position + rect.size * 0.5


func _spawn_death_burst(pos: Vector2, is_boss: bool) -> void:
	var shard_count := 7 if not is_boss else 12
	var shards: Array = []
	for _i in range(shard_count):
		var angle := randf_range(0.0, TAU)
		shards.append({
			"dir": Vector2.RIGHT.rotated(angle),
			"distance": randf_range(18.0, 42.0) if not is_boss else randf_range(28.0, 62.0),
			"width": randf_range(2.0, 4.0) if not is_boss else randf_range(3.0, 5.0),
			"color": Color(0.86, 0.24, 0.24, 0.92) if not is_boss else Color(1.0, 0.64, 0.30, 0.96)
		})
	death_bursts.append({
		"pos": pos,
		"time": 0.26 if not is_boss else 0.4,
		"duration": 0.26 if not is_boss else 0.4,
		"radius": 16.0 if not is_boss else 30.0,
		"color": Color(0.56, 0.14, 0.14, 0.8) if not is_boss else Color(0.94, 0.42, 0.18, 0.9),
		"boss": is_boss,
		"shards": shards
	})
	screen_shake_time = maxf(screen_shake_time, 0.1 if not is_boss else 0.18)
	screen_shake_strength = maxf(screen_shake_strength, 3.5 if not is_boss else 6.0)


func _average_wave_time() -> float:
	if recent_wave_times.is_empty():
		return INF
	var total := 0.0
	for value in recent_wave_times:
		total += float(value)
	return total / float(recent_wave_times.size())


func _predicted_boss_hp() -> float:
	return 520.0 + float(stage - 1) * 180.0


func _predicted_boss_dps() -> float:
	var total := 0.0
	for ally in allies:
		var unit_id := String(ally["id"])
		var damage := _ally_damage(unit_id, int(ally["level"]))
		if strategy_template == TEMPLATE_BOSS:
			damage *= 1.35
		var interval := _ally_interval(ally)
		total += damage / maxf(interval, 0.1)
	return total


func _estimated_boss_time() -> float:
	return _predicted_boss_hp() / maxf(_predicted_boss_dps(), 1.0)


func _should_auto_start_boss() -> bool:
	if auto_boss_failures >= 3:
		return false
	if recent_wave_times.size() < 3:
		return false
	var avg_wave_time := _average_wave_time()
	if avg_wave_time > 18.0:
		return false
	return _estimated_boss_time() <= BOSS_TIME_LIMIT * 0.8


func _auto_boss_button_text() -> String:
	return GameLocalization.tr_text("auto_boss_on") if auto_boss_enabled else GameLocalization.tr_text("auto_boss_off")


func _farm_status_text() -> String:
	if not auto_boss_enabled or recent_wave_times.is_empty():
		return GameLocalization.tr_text("status_farm")
	var values := [_average_wave_time(), _estimated_boss_time(), auto_boss_failures]
	if _should_auto_start_boss():
		return GameLocalization.format_text("status_farm_auto_ready", values)
	return GameLocalization.format_text("status_farm_auto_wait", values)


func _ally_damage(unit_id: String, unit_level: int) -> float:
	var growth := 5.0 if unit_id == "wand_hunter" else 4.0
	if unit_id == "ember_mage":
		growth = 5.5
	return float(UNIT_DEFS[unit_id]["damage"]) + float(maxi(unit_level - 1, 0)) * growth


func _current_click_damage() -> int:
	return int(round(click_damage + float(click_level - 1) * 9.0))


func _click_upgrade_cost() -> int:
	var cost := 24.0
	for tier in range(maxi(click_level - 1, 0)):
		if tier < 5:
			cost *= 1.28
		elif tier < 10:
			cost *= 1.36
		else:
			cost *= 1.44
	return int(round(cost))


func _distance_point_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var ab_len_sq := ab.length_squared()
	if ab_len_sq <= 0.001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	var closest := a + ab * t
	return point.distance_to(closest)


func _ally_attack_style(ally: Dictionary) -> String:
	return String(UNIT_DEFS[String(ally["id"])]["attack_style"])


func _ally_move_speed(ally: Dictionary) -> float:
	return float(UNIT_DEFS[String(ally["id"])]["move_speed"]) + float(ally["level"]) * 3.0


func _ally_preferred_range(ally: Dictionary) -> float:
	return float(UNIT_DEFS[String(ally["id"])]["preferred_range"])


func _ally_attack_range(ally: Dictionary) -> float:
	var unit_id := String(ally["id"])
	if _ally_attack_style(ally) == "melee":
		return float(UNIT_DEFS[unit_id]["range"]) + float(ally["level"]) * 5.0
	return float(UNIT_DEFS[unit_id]["range"]) + float(ally["level"]) * 9.0


func _clamp_to_field(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, FIELD_RECT.position.x + 18.0, FIELD_RECT.end.x - 18.0),
		clampf(pos.y, FIELD_RECT.position.y + 18.0, FIELD_RECT.end.y - 18.0)
	)


func _is_safe_vector(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y)


func _unlock_cost(unit_id: String) -> int:
	return int(UNIT_DEFS[unit_id]["unlock_cost"])


func _upgrade_cost(unit_id: String) -> int:
	var state: Dictionary = roster.get(unit_id, {})
	var unit_level: int = int(state.get("level", 1))
	var base_cost := float(UNIT_DEFS[unit_id]["upgrade_cost"])
	var cost := base_cost
	for tier in range(maxi(unit_level - 1, 0)):
		if tier < 5:
			cost *= 1.2
		elif tier < 10:
			cost *= 1.3
		else:
			cost *= 1.4
	return int(round(cost))


func _enemy_gold_reward(is_boss: bool) -> int:
	if is_boss:
		return 72 + stage * 16
	var reward := 4 + stage
	reward += int(floor(float(wave - 1) / 2.0))
	if phase == "farm":
		reward += maxi(stage / 2, 1)
	return reward


func _wave_clear_gold_bonus() -> int:
	return 10 + stage * 4 + wave * 2


func _preview_interval(unit_id: String, unit_level: int) -> float:
	var ally := {
		"id": unit_id,
		"level": unit_level
	}
	return _ally_interval(ally)


func _unlocked_unit_count() -> int:
	var count := 0
	for unit_id in ROSTER_ORDER:
		var state: Dictionary = roster.get(unit_id, {})
		if bool(state.get("unlocked", false)):
			count += 1
	return count


func _draw_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color(0.05, 0.06, 0.07, 1.0), true)
	draw_rect(FIELD_RECT, Color(0.12, 0.16, 0.12, 1.0), true)


func _draw_paths() -> void:
	return


func _draw_core() -> void:
	draw_circle(CORE_POS, 32.0, Color(0.90, 0.73, 0.32, 1.0))


func _draw_allies() -> void:
	for ally in allies:
		var def: Dictionary = UNIT_DEFS.get(String(ally["id"]), {})
		var pos := _ally_position(ally)
		var body_radius := float(def["body_radius"])
		draw_circle(pos + Vector2(0.0, 12.0), 15.0, Color(0.02, 0.02, 0.03, 0.28))
		draw_circle(pos, body_radius, Color(def["color"]))
		draw_circle(pos + Vector2(0.0, -4.0), body_radius * 0.45, Color(def["accent"]))
		draw_arc(pos, body_radius + 7.0, -PI / 2.0, -PI / 2.0 + TAU * minf(float(ally["level"]) / 10.0, 1.0), 18, Color(1.0, 1.0, 1.0, 0.66), 2.0)


func _draw_enemies() -> void:
	for enemy in enemies:
		var pos := Vector2(enemy["pos"])
		var body_radius := 24.0 if bool(enemy["boss"]) else 12.0
		var body_color := Color(0.54, 0.19, 0.19, 1.0) if not bool(enemy["boss"]) else Color(0.44, 0.15, 0.58, 1.0)
		draw_circle(pos + Vector2(0.0, body_radius + 7.0), body_radius * 0.92, Color(0.02, 0.02, 0.03, 0.24))
		draw_circle(pos, body_radius, body_color)
		var hp_ratio := clampf(float(enemy["hp"]) / float(enemy["max_hp"]), 0.0, 1.0)
		var bar := Rect2(pos + Vector2(-22.0, -body_radius - 18.0), Vector2(44.0, 5.0))
		if bool(enemy["boss"]):
			bar = Rect2(pos + Vector2(-34.0, -body_radius - 22.0), Vector2(68.0, 6.0))
		draw_rect(bar.grow(1.0), Color(0.02, 0.02, 0.03, 0.9))
		draw_rect(bar, Color(0.20, 0.10, 0.12, 0.92))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * hp_ratio, bar.size.y)), Color(0.92, 0.30, 0.30, 0.95))


func _draw_shots() -> void:
	for shot in shots:
		var pos := Vector2(shot["pos"])
		draw_circle(pos, 6.0, Color(shot["color"]))
