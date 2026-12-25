extends Node2D

const WORLD_SIZE := Vector2(1800, 1100)
const PLAYER_SPEED := 230.0
const PLAYER_RADIUS := 13.0
const COIN_COUNT := 14
const ENEMY_COUNT := 5

var player_pos := Vector2(260, 260)
var player_hp := 3
var coins := 0
var best_score := 0
var enemies: Array[Dictionary] = []
var coin_positions: Array[Vector2] = []
var portal_rect := Rect2(1580, 880, 90, 90)
var game_state := "menu" # menu, playing, paused, game_over, won
var camera_offset := Vector2.ZERO
var touch_direction := Vector2.ZERO
var invulnerable := 0.0
var message_time := 0.0
var message := ""

const BTN_UP := Rect2(86, 350, 58, 58)
const BTN_DOWN := Rect2(86, 470, 58, 58)
const BTN_LEFT := Rect2(26, 410, 58, 58)
const BTN_RIGHT := Rect2(146, 410, 58, 58)
const ACTION_BTN := Rect2(820, 408, 112, 92)
const PAUSE_BTN := Rect2(884, 18, 58, 48)

func _ready() -> void:
	randomize()
	_load_best_score()
	_new_world()
	get_viewport().size_changed.connect(queue_redraw)
	queue_redraw()

func _new_world() -> void:
	player_pos = Vector2(260, 260)
	player_hp = 3
	coins = 0
	invulnerable = 0.0
	coin_positions.clear()
	enemies.clear()
	for i in range(COIN_COUNT):
		coin_positions.append(Vector2(randf_range(180, 1650), randf_range(150, 940)))
	for i in range(ENEMY_COUNT):
		enemies.append({
			"pos": Vector2(randf_range(500, 1500), randf_range(250, 850)),
			"speed": randf_range(65, 95),
			"phase": randf() * TAU
		})
	game_state = "playing"
	message = "Cari portal dan kumpulkan koin!"
	message_time = 2.5

func _process(delta: float) -> void:
	if game_state != "playing":
		queue_redraw()
		return

	invulnerable = maxf(0.0, invulnerable - delta)
	message_time = maxf(0.0, message_time - delta)

	var direction := _get_movement_direction()
	if direction.length() > 1.0:
		direction = direction.normalized()

	player_pos += direction * PLAYER_SPEED * delta
	player_pos.x = clampf(player_pos.x, 30, WORLD_SIZE.x - 30)
	player_pos.y = clampf(player_pos.y, 30, WORLD_SIZE.y - 30)

	for i in range(coin_positions.size() - 1, -1, -1):
		if player_pos.distance_to(coin_positions[i]) < 31:
			coin_positions.remove_at(i)
			coins += 1
			message = "+1 koin!"
			message_time = 0.8

	for enemy in enemies:
		var epos: Vector2 = enemy["pos"]
		var to_player := player_pos - epos
		if to_player.length() > 1:
			epos += to_player.normalized() * float(enemy["speed"]) * delta
		enemy["pos"] = epos
		enemy["phase"] = float(enemy["phase"]) + delta * 5.0
		if invulnerable <= 0.0 and player_pos.distance_to(epos) < 27:
			player_hp -= 1
			invulnerable = 1.25
			message = "Aduh! Kamu terkena monster."
			message_time = 1.2
			if player_hp <= 0:
				game_state = "game_over"
				_save_best_score()
				break

	if portal_rect.has_point(player_pos):
		game_state = "won"
		_save_best_score()
		message = "Level selesai!"
		message_time = 3.0

	camera_offset = player_pos - get_viewport_rect().size / 2
	camera_offset.x = clampf(camera_offset.x, 0, WORLD_SIZE.x - 960)
	camera_offset.y = clampf(camera_offset.y, 0, WORLD_SIZE.y - 540)
	queue_redraw()

func _get_movement_direction() -> Vector2:
	var d := touch_direction
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		d.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		d.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d.y += 1
	return d

func _draw() -> void:
	var view := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), Color("#172b25"))
	if game_state == "menu":
		_draw_menu(view)
		return

	_draw_world()
	_draw_hud()
	if game_state == "playing":
		_draw_controls()
	elif game_state == "paused":
		_draw_overlay("PAUSED", "Ketuk LANJUT untuk bermain")
	elif game_state == "game_over":
		_draw_overlay("GAME OVER", "Koin terkumpul: %d" % coins)
	elif game_state == "won":
		_draw_overlay("LEVEL SELESAI!", "Kamu berhasil menemukan portal!  Koin: %d" % coins)

func _draw_world() -> void:
	var tile := 48
	var start_x := int(floor(camera_offset.x / tile)) * tile
	var start_y := int(floor(camera_offset.y / tile)) * tile
	for x in range(start_x, int(camera_offset.x + 1000), tile):
		for y in range(start_y, int(camera_offset.y + 580), tile):
			var world_x := x
			var world_y := y
			var shade := ((world_x / tile) + (world_y / tile)) % 2
			var c := Color("#39764b") if shade == 0 else Color("#347047")
			draw_rect(Rect2(Vector2(x, y) - camera_offset, Vector2(tile, tile)), c)
			if (world_x * 7 + world_y * 3) % 11 == 0:
				draw_rect(Rect2(Vector2(x + 12, y + 14) - camera_offset, Vector2(4, 4)), Color("#6fa65b"))

	# Decorative trees.
	for i in range(36):
		var tx := float((i * 197 + 80) % int(WORLD_SIZE.x))
		var ty := float((i * 283 + 90) % int(WORLD_SIZE.y))
		if Vector2(tx, ty).distance_to(player_pos) > 65:
			_draw_tree(Vector2(tx, ty) - camera_offset)

	# Portal.
	var pr := Rect2(portal_rect.position - camera_offset, portal_rect.size)
	draw_rect(pr, Color("#563b85"))
	draw_rect(pr.grow(-8), Color("#a77aff"))
	draw_rect(pr.grow(-19), Color("#25233f"))
	draw_rect(Rect2(pr.position + Vector2(33, 16), Vector2(24, 58)), Color("#d8b8ff"))

	for cp in coin_positions:
		var p := cp - camera_offset
		draw_rect(Rect2(p + Vector2(-7, -7), Vector2(14, 14)), Color("#9c641e"))
		draw_rect(Rect2(p + Vector2(-5, -9), Vector2(10, 18)), Color("#ffd34e"))
		draw_rect(Rect2(p + Vector2(-2, -5), Vector2(3, 7)), Color("#fff0a6"))

	for enemy in enemies:
		var p: Vector2 = enemy["pos"] - camera_offset
		draw_rect(Rect2(p + Vector2(-13, -12), Vector2(26, 24)), Color("#562c43"))
		draw_rect(Rect2(p + Vector2(-10, -15), Vector2(20, 8)), Color("#a84e60"))
		draw_rect(Rect2(p + Vector2(-8, -2), Vector2(5, 5)), Color.WHITE)
		draw_rect(Rect2(p + Vector2(3, -2), Vector2(5, 5)), Color.WHITE)
		draw_rect(Rect2(p + Vector2(-6, -1), Vector2(2, 3)), Color.BLACK)
		draw_rect(Rect2(p + Vector2(5, -1), Vector2(2, 3)), Color.BLACK)

	_draw_player(player_pos - camera_offset)

func _draw_tree(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(-5, 5), Vector2(10, 20)), Color("#68452d"))
	draw_rect(Rect2(p + Vector2(-20, -16), Vector2(40, 30)), Color("#1e5037"))
	draw_rect(Rect2(p + Vector2(-15, -24), Vector2(30, 25)), Color("#286c43"))
	draw_rect(Rect2(p + Vector2(-7, -18), Vector2(7, 7)), Color("#4e9a54"))

func _draw_player(p: Vector2) -> void:
	if invulnerable > 0 and int(Time.get_ticks_msec() / 100) % 2 == 0:
		return
	draw_rect(Rect2(p + Vector2(-11, -13), Vector2(22, 25)), Color("#293d82"))
	draw_rect(Rect2(p + Vector2(-9, -20), Vector2(18, 13)), Color("#f1bd91"))
	draw_rect(Rect2(p + Vector2(-10, -23), Vector2(20, 7)), Color("#633e2b"))
	draw_rect(Rect2(p + Vector2(-5, -15), Vector2(3, 3)), Color("#20202b"))
	draw_rect(Rect2(p + Vector2(3, -15), Vector2(3, 3)), Color("#20202b"))
	draw_rect(Rect2(p + Vector2(-10, 10), Vector2(8, 7)), Color("#3a2946"))
	draw_rect(Rect2(p + Vector2(2, 10), Vector2(8, 7)), Color("#3a2946"))

func _draw_hud() -> void:
	draw_rect(Rect2(12, 12, 260, 76), Color(0.04, 0.07, 0.08, 0.82))
	_draw_text("PIXEL ADVENTURE", Vector2(25, 36), 18, Color("#f8e8b0"))
	_draw_text("Koin: %d" % coins, Vector2(25, 61), 17, Color("#ffd34e"))
	_draw_text("HP: " + "♥ ".repeat(player_hp), Vector2(135, 61), 17, Color("#ff8b9b"))
	_draw_button(PAUSE_BTN, "Ⅱ", Color("#263b43"))

func _draw_controls() -> void:
	_draw_button(BTN_UP, "▲", Color(0.08, 0.12, 0.16, 0.78))
	_draw_button(BTN_DOWN, "▼", Color(0.08, 0.12, 0.16, 0.78))
	_draw_button(BTN_LEFT, "◀", Color(0.08, 0.12, 0.16, 0.78))
	_draw_button(BTN_RIGHT, "▶", Color(0.08, 0.12, 0.16, 0.78))
	_draw_button(ACTION_BTN, "AKSI", Color(0.28, 0.16, 0.36, 0.88))

func _draw_button(r: Rect2, label: String, color: Color) -> void:
	draw_rect(r, Color(0, 0, 0, 0.35))
	draw_rect(r.grow(-3), color)
	_draw_text(label, r.position + Vector2(r.size.x / 2 - 12, r.size.y / 2 + 9), 23, Color.WHITE)

func _draw_menu(view: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), Color("#172b25"))
	for i in range(20):
		var p := Vector2((i * 173) % 960, (i * 97) % 540)
		draw_rect(Rect2(p, Vector2(28, 28)), Color("#28583c"))
	_draw_text("PIXEL ADVENTURE", Vector2(255, 175), 44, Color("#ffe29a"))
	_draw_text("Jelajahi hutan, kumpulkan koin, temukan portal!", Vector2(225, 220), 18, Color.WHITE)
	_draw_button(Rect2(365, 285, 230, 72), "MULAI", Color("#7650a8"))
	_draw_text("Keyboard: WASD / tombol panah", Vector2(330, 405), 16, Color("#d1e2d3"))
	_draw_text("Android: gunakan tombol di layar", Vector2(330, 432), 16, Color("#d1e2d3"))

func _draw_overlay(title: String, subtitle: String) -> void:
	var view := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.02, 0.03, 0.05, 0.78))
	_draw_text(title, Vector2(view.x / 2 - 145, 205), 38, Color("#ffe29a"))
	_draw_text(subtitle, Vector2(view.x / 2 - 180, 250), 18, Color.WHITE)
	_draw_button(Rect2(view.x / 2 - 115, 295, 230, 66), "MAIN LAGI", Color("#7650a8"))
	if game_state == "paused":
		_draw_button(Rect2(view.x / 2 - 115, 295, 230, 66), "LANJUT", Color("#39764b"))

func _draw_text(value: String, pos: Vector2, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_handle_touch_press(event.position)
		else:
			touch_direction = Vector2.ZERO
	elif event is InputEventScreenDrag:
		_update_touch_direction(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_touch_press(event.position)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_touch_direction(event.position)

func _handle_touch_press(p: Vector2) -> void:
	if game_state == "menu":
		if Rect2(365, 285, 230, 72).has_point(p):
			_new_world()
		return
	if game_state == "game_over" or game_state == "won":
		if Rect2(0, 0, 960, 540).has_point(p):
			_new_world()
		return
	if game_state == "paused":
		if Rect2(365, 295, 230, 66).has_point(p):
			game_state = "playing"
		return
	if PAUSE_BTN.has_point(p):
		game_state = "paused"
		touch_direction = Vector2.ZERO
		return
	_update_touch_direction(p)

func _update_touch_direction(p: Vector2) -> void:
	touch_direction = Vector2.ZERO
	if BTN_UP.has_point(p): touch_direction.y = -1
	if BTN_DOWN.has_point(p): touch_direction.y = 1
	if BTN_LEFT.has_point(p): touch_direction.x = -1
	if BTN_RIGHT.has_point(p): touch_direction.x = 1

func _save_best_score() -> void:
	if coins > best_score:
		best_score = coins
		var f := FileAccess.open("user://save.cfg", FileAccess.WRITE)
		if f:
			f.store_32(best_score)
			f.close()

func _load_best_score() -> void:
	if FileAccess.file_exists("user://save.cfg"):
		var f := FileAccess.open("user://save.cfg", FileAccess.READ)
		if f:
			best_score = f.get_32()
			f.close()
