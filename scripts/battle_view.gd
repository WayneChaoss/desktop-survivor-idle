extends Node2D

const TEX_PLAYER_IDLE := preload("res://assets/art/characters/chr_player_inquisitor_idle.png")
const TEX_PLAYER_IDLE_01 := preload("res://assets/art/characters/chr_player_inquisitor_idle_01.png")
const TEX_PLAYER_IDLE_02 := preload("res://assets/art/characters/chr_player_inquisitor_idle_02.png")
const TEX_PLAYER_WALK_01 := preload("res://assets/art/characters/chr_player_inquisitor_walk_01.png")
const TEX_PLAYER_WALK_02 := preload("res://assets/art/characters/chr_player_inquisitor_walk_02.png")
const TEX_ENEMY_GRUNT := preload("res://assets/art/enemies/enemy_grunt_heretic.png")
const TEX_ENEMY_GRUNT_WALK_01 := preload("res://assets/art/enemies/enemy_grunt_heretic_walk_01.png")
const TEX_ENEMY_GRUNT_WALK_02 := preload("res://assets/art/enemies/enemy_grunt_heretic_walk_02.png")
const TEX_ENEMY_BOSS := preload("res://assets/art/enemies/enemy_elite_eye.png")
const TEX_GRASS_01 := preload("res://assets/art/environment/env_tile_grass_01.png")
const TEX_GRASS_02 := preload("res://assets/art/environment/env_tile_grass_02.png")
const TEX_GRASS_03 := preload("res://assets/art/environment/env_tile_grass_03.png")
const TEX_PATH_01 := preload("res://assets/art/environment/env_tile_path_01.png")
const TEX_PATH_02 := preload("res://assets/art/environment/env_tile_path_02.png")

var field_rect := Rect2()
var core_pos := Vector2.ZERO
var allies: Array = []
var enemies: Array = []
var shots: Array = []
var hit_flashes: Array = []
var damage_numbers: Array = []
var coin_drops: Array = []
var flying_coins: Array = []
var slash_trails: Array = []
var death_bursts: Array = []


func _draw() -> void:
	_draw_background()
	_draw_core()
	_draw_enemies()
	_draw_allies()
	_draw_shots()
	_draw_coin_drops()
	_draw_flying_coins()
	_draw_slash_trails()
	_draw_hit_flashes()
	_draw_death_bursts()
	_draw_damage_numbers()


func _draw_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color(0.05, 0.06, 0.07, 1.0), true)
	var tile_size := Vector2(32.0, 32.0)
	var grass_textures := [TEX_GRASS_01, TEX_GRASS_02, TEX_GRASS_03]
	for y in range(int(ceil(field_rect.size.y / tile_size.y))):
		for x in range(int(ceil(field_rect.size.x / tile_size.x))):
			var tile_pos := field_rect.position + Vector2(x * tile_size.x, y * tile_size.y)
			var texture: Texture2D = grass_textures[(x + y) % grass_textures.size()]
			draw_texture_rect(texture, Rect2(tile_pos, tile_size), false)
	var horiz := Rect2(Vector2(field_rect.position.x + 54.0, core_pos.y - 34.0), Vector2(field_rect.size.x - 108.0, 68.0))
	var vert := Rect2(Vector2(core_pos.x - 42.0, field_rect.position.y + 44.0), Vector2(84.0, field_rect.size.y - 88.0))
	_draw_tiled_rect(TEX_PATH_01, horiz, tile_size)
	_draw_tiled_rect(TEX_PATH_02, vert, tile_size)


func _draw_core() -> void:
	draw_circle(core_pos, 46.0, Color(0.15, 0.18, 0.24, 1.0))
	draw_circle(core_pos, 32.0, Color(0.90, 0.73, 0.32, 1.0))
	draw_arc(core_pos, 56.0, 0.0, TAU, 32, Color(0.94, 0.84, 0.52, 0.52), 3.0)


func _draw_allies() -> void:
	var frame_index := int(Time.get_ticks_msec() / 180) % 2
	for ally in allies:
		var pos := Vector2(ally.get("pos", core_pos))
		var body_radius := float(ally.get("body_radius", 16.0))
		var level := float(ally.get("level", 1))
		var facing := Vector2(ally.get("facing", Vector2.RIGHT))
		if facing.length() <= 0.001:
			facing = Vector2.RIGHT
		facing = facing.normalized()
		var side := Vector2(-facing.y, facing.x)
		var accent_color := Color(ally.get("accent", Color.WHITE))
		var sprite: Texture2D = TEX_PLAYER_IDLE
		if String(ally.get("attack_style", "")) == "melee" and float(ally.get("attack_time", 0.0)) > 0.0:
			sprite = TEX_PLAYER_IDLE_02
		else:
			sprite = TEX_PLAYER_WALK_01 if frame_index == 0 else TEX_PLAYER_WALK_02
		draw_circle(pos + Vector2(0.0, 12.0), 15.0, Color(0.02, 0.02, 0.03, 0.28))
		var body_draw_pos := pos
		if String(ally.get("attack_style", "")) == "melee" and float(ally.get("attack_time", 0.0)) > 0.0:
			var lunge_ratio := clampf(float(ally["attack_time"]) / 0.22, 0.0, 1.0)
			body_draw_pos += facing * (6.0 + lunge_ratio * 8.0)
		_draw_sprite_centered(sprite, body_draw_pos, Vector2(34.0, 34.0), Color(ally.get("color", Color.WHITE)))
		draw_line(body_draw_pos, body_draw_pos + facing * (body_radius + 8.0), Color(1.0, 1.0, 1.0, 0.18), 2.0)
		draw_arc(body_draw_pos, body_radius + 7.0, -PI / 2.0, -PI / 2.0 + TAU * minf(level / 10.0, 1.0), 18, Color(1.0, 1.0, 1.0, 0.66), 2.0)
		if String(ally.get("attack_style", "")) == "melee" and float(ally.get("attack_time", 0.0)) > 0.0:
			var swing_ratio := clampf(float(ally["attack_time"]) / 0.22, 0.0, 1.0)
			var slash_center := body_draw_pos + facing * (body_radius + 14.0)
			var outer_start := slash_center + side * 18.0 - facing * 6.0
			var outer_end := slash_center - side * 18.0 + facing * 16.0
			var inner_start := slash_center + side * 10.0 - facing * 2.0
			var inner_end := slash_center - side * 10.0 + facing * 11.0
			var slash_color := Color(1.0, 0.93, 0.72, 0.18 + swing_ratio * 0.42)
			var core_color := Color(accent_color)
			core_color.a = 0.28 + swing_ratio * 0.52
			draw_line(outer_start, outer_end, slash_color, 8.0)
			draw_line(inner_start, inner_end, core_color, 4.0)
			draw_circle(body_draw_pos + facing * (body_radius + 10.0), 5.0 + swing_ratio * 4.0, Color(1.0, 0.96, 0.82, 0.16 + swing_ratio * 0.22))


func _draw_enemies() -> void:
	var frame_index := int(Time.get_ticks_msec() / 220) % 2
	for enemy in enemies:
		var pos := Vector2(enemy["pos"])
		var body_radius := 24.0 if bool(enemy["boss"]) else 12.0
		draw_circle(pos + Vector2(0.0, body_radius + 7.0), body_radius * 0.92, Color(0.02, 0.02, 0.03, 0.24))
		if bool(enemy["boss"]):
			_draw_sprite_centered(TEX_ENEMY_BOSS, pos, Vector2(42.0, 42.0))
		else:
			var sprite := TEX_ENEMY_GRUNT_WALK_01 if frame_index == 0 else TEX_ENEMY_GRUNT_WALK_02
			_draw_sprite_centered(sprite, pos, Vector2(30.0, 30.0))
		var hp_ratio := clampf(float(enemy["hp"]) / float(enemy["max_hp"]), 0.0, 1.0)
		var bar := Rect2(pos + Vector2(-22.0, -body_radius - 18.0), Vector2(44.0, 5.0))
		if bool(enemy["boss"]):
			bar = Rect2(pos + Vector2(-34.0, -body_radius - 22.0), Vector2(68.0, 6.0))
		draw_rect(bar.grow(1.0), Color(0.02, 0.02, 0.03, 0.9))
		draw_rect(bar, Color(0.20, 0.10, 0.12, 0.92))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * hp_ratio, bar.size.y)), Color(0.92, 0.30, 0.30, 0.95))


func _draw_shots() -> void:
	for shot in shots:
		draw_circle(Vector2(shot["pos"]), 6.0, Color(shot["color"]))


func _draw_coin_drops() -> void:
	var tick := float(Time.get_ticks_msec()) * 0.001
	for drop in coin_drops:
		var pos := Vector2(drop["pos"])
		var bob := sin(tick * 5.0 + float(drop.get("phase", 0.0))) * 2.0
		var draw_pos := pos + Vector2(0.0, bob)
		draw_circle(draw_pos + Vector2(0.0, 6.0), 8.0, Color(0.05, 0.04, 0.02, 0.26))
		draw_circle(draw_pos, 7.0, Color(0.96, 0.78, 0.18, 1.0))
		draw_circle(draw_pos + Vector2(-1.0, -1.0), 4.0, Color(1.0, 0.92, 0.48, 0.95))
		draw_arc(draw_pos, 8.0, 0.0, TAU, 18, Color(0.58, 0.36, 0.04, 0.85), 1.5)


func _draw_flying_coins() -> void:
	for coin in flying_coins:
		var pos := Vector2(coin["pos"])
		draw_circle(pos, 6.5, Color(0.98, 0.82, 0.24, 1.0))
		draw_circle(pos + Vector2(-1.0, -1.0), 3.5, Color(1.0, 0.95, 0.58, 0.95))


func _draw_slash_trails() -> void:
	for trail in slash_trails:
		var alpha := clampf(float(trail["time"]) / float(trail["duration"]), 0.0, 1.0)
		var color := Color(trail["color"])
		color.a *= alpha
		var start := Vector2(trail["start"])
		var end := Vector2(trail["end"])
		var dir := (end - start).normalized()
		if dir.length() <= 0.001:
			dir = Vector2.RIGHT
		var side := Vector2(-dir.y, dir.x)
		var offset := side * 4.0
		draw_line(start - offset, end - offset * 0.3, Color(1.0, 0.74, 0.32, alpha * 0.18), 10.0)
		draw_line(start + offset, end + offset * 0.3, Color(1.0, 0.84, 0.48, alpha * 0.28), 8.0)
		draw_line(start, end, color, 7.0)
		draw_line(start, end, Color(1.0, 0.97, 0.84, alpha * 0.58), 3.0)
		draw_circle(end, 3.0 + alpha * 3.0, Color(1.0, 0.96, 0.86, alpha * 0.35))


func _draw_hit_flashes() -> void:
	for flash in hit_flashes:
		var alpha := clampf(float(flash["time"]) / float(flash["duration"]), 0.0, 1.0)
		var color := Color(flash["color"])
		color.a *= alpha
		var pos := Vector2(flash["pos"])
		var burst := float(flash["radius"]) * (1.2 - alpha * 0.35)
		if String(flash.get("style", "")) == "melee":
			draw_circle(pos, burst * 0.34, Color(1.0, 0.96, 0.82, alpha * 0.22))
			draw_line(pos + Vector2(-16.0, -13.0) * alpha, pos + Vector2(18.0, 15.0) * alpha, color, 6.0)
			draw_line(pos + Vector2(12.0, -14.0) * alpha, pos + Vector2(-14.0, 16.0) * alpha, color, 4.0)
			draw_line(pos + Vector2(-20.0, 0.0) * alpha, pos + Vector2(20.0, 0.0) * alpha, Color(1.0, 0.90, 0.62, alpha * 0.34), 3.0)
		else:
			draw_circle(pos, burst * 0.52, color)
			draw_circle(pos, burst * 0.28, Color(1.0, 0.96, 0.84, alpha * 0.24))
			for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(pos + dir * 3.0, pos + dir * burst * 0.7, Color(1.0, 0.88, 0.58, alpha * 0.28), 2.0)


func _draw_death_bursts() -> void:
	for burst in death_bursts:
		var alpha := clampf(float(burst["time"]) / float(burst["duration"]), 0.0, 1.0)
		var age := 1.0 - alpha
		var pos := Vector2(burst["pos"])
		var color := Color(burst["color"])
		color.a = alpha * 0.72
		draw_circle(pos, float(burst["radius"]) * (0.42 + age * 0.9), color)
		draw_circle(pos, float(burst["radius"]) * (0.16 + age * 0.35), Color(1.0, 0.96, 0.88, alpha * 0.28))
		for shard in burst["shards"]:
			var dir := Vector2(shard["dir"])
			var distance := float(shard["distance"]) * age
			var shard_pos := pos + dir * distance
			var shard_color := Color(shard["color"])
			shard_color.a = alpha * 0.78
			draw_line(shard_pos - dir * 4.0, shard_pos + dir * 6.0, shard_color, float(shard["width"]))
		if bool(burst.get("boss", false)):
			draw_arc(pos, float(burst["radius"]) * (0.9 + age * 0.7), 0.0, TAU, 24, Color(1.0, 0.78, 0.48, alpha * 0.36), 3.0)


func _draw_damage_numbers() -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	for number in damage_numbers:
		var alpha := clampf(float(number["time"]) / float(number["duration"]), 0.0, 1.0)
		var age := 1.0 - alpha
		var color := Color(number["color"])
		color.a = alpha
		var shadow := Color(0.02, 0.02, 0.03, alpha * 0.7)
		var pos := Vector2(number["pos"]) + Vector2(float(number.get("drift", 0.0)) * age * 0.18, 0.0)
		var text := String(number["text"])
		var base_font_size := int(number["font_size"])
		var pop := float(number.get("pop", 0.0))
		var font_size := int(round(base_font_size + sin(minf(age, 0.35) / 0.35 * PI) * pop))
		draw_string(font, pos + Vector2(2.0, 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_size, shadow)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_size, color)
		draw_string(font, pos + Vector2(0.0, -1.0), text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, max(font_size - 4, 8), Color(1.0, 0.98, 0.88, alpha * 0.24))


func _draw_tiled_rect(texture: Texture2D, rect: Rect2, tile_size: Vector2) -> void:
	for y in range(int(ceil(rect.size.y / tile_size.y))):
		for x in range(int(ceil(rect.size.x / tile_size.x))):
			var tile_pos := rect.position + Vector2(x * tile_size.x, y * tile_size.y)
			draw_texture_rect(texture, Rect2(tile_pos, tile_size), false)


func _draw_sprite_centered(texture: Texture2D, center: Vector2, size: Vector2, modulate: Color = Color.WHITE) -> void:
	if texture == null:
		return
	draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, modulate)
