## 战斗特效与动态编排控制器（client 表现层）。
## 通过监听全局 Signals 统一驱动：
## - 我方 / 敌方攻击动态（预警脉冲、蓄力、定向突进、多角度剑光/爪击、轻顿帧、弹性回位）
## - Buff / Debuff 动态（上升光柱/下压暗环、图标弹跳、彩色状态飘字）
## - 出牌 / 洗牌 / 消耗动态（卡牌残影飞出释放并弧线飞入弃牌堆/消耗堆、洗牌飞牌流）
## - 受击闪白、后坐挤压、护盾波纹、碎盾碎片、击杀爆发与微震屏
extends Node2D
class_name CombatVfxController

const HIT_FLASH_SHADER: Shader = preload("res://client/vfx/hit_flash.gdshader")

var _shake_target: Control = null
var _draw_pile_btn: Control = null
var _discard_pile_btn: Control = null
var _exhaust_pile_btn: Control = null

var _shake_base_offset_left: float = 0.0
var _shake_base_offset_top: float = 0.0
var _shake_base_offset_right: float = 0.0
var _shake_base_offset_bottom: float = 0.0
var _shake_time_left: float = 0.0
var _shake_duration: float = 0.0
var _shake_intensity: float = 0.0

var _highlighted_enemy: Enemy = null
var _highlight_tween: Tween = null
var _slash_angle_index: int = 0
var _hitstop_active: bool = false


## 程序化 2D 爆发节点（支持受击、剑光、爪击、护盾、碎盾、Buff 光柱、Debuff 暗环、能量轨迹）。
class ProceduralBurst extends Node2D:
	var kind: String = "hit"
	var primary_color: Color = Color(1.0, 0.4, 0.25, 1.0)
	var secondary_color: Color = Color(1.0, 0.92, 0.72, 1.0)
	var duration: float = 0.32
	var elapsed: float = 0.0
	var max_radius: float = 78.0
	var slash_angle: float = -0.55
	var target_offset: Vector2 = Vector2.ZERO
	var sparks: Array[Dictionary] = []

	func _ready() -> void:
		if kind in ["hit", "kill", "shatter", "block", "buff_aura", "debuff_hex"]:
			var count: int = 10
			if kind == "kill":
				count = 16
			elif kind in ["block", "buff_aura", "debuff_hex"]:
				count = 9
			for i in range(count):
				var angle: float = (TAU / float(count)) * float(i) + randf_range(-0.22, 0.22)
				sparks.append({
					"dir": Vector2.from_angle(angle),
					"speed": randf_range(0.65, 1.25) * max_radius,
					"length": randf_range(12.0, 26.0),
					"width": randf_range(2.2, 4.2),
					"x_off": randf_range(-42.0, 42.0),
					"y_off": randf_range(-18.0, 26.0),
					"rise": randf_range(52.0, 96.0),
					"size": randf_range(3.5, 6.5),
				})

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(elapsed / duration, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
		var alpha: float = 1.0 - pow(t, 1.6)

		match kind:
			"hit", "kill":
				var ring_r: float = lerpf(14.0, max_radius, ease_out)
				draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 32, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.75), lerpf(6.0, 1.2, t), true)
				var dir_v: Vector2 = Vector2.from_angle(slash_angle)
				var slash_len: float = lerpf(26.0, max_radius * 1.18, ease_out)
				var s1: Vector2 = -dir_v * slash_len
				var e1: Vector2 = dir_v * slash_len
				draw_line(s1, e1, Color(primary_color.r, primary_color.g, primary_color.b, alpha), lerpf(11.0, 1.5, t), true)
				draw_line(s1 * 0.78, e1 * 0.78, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), lerpf(4.8, 0.8, t), true)
				for s in sparks:
					var d: Vector2 = s["dir"]
					var dist: float = s["speed"] * ease_out
					draw_line(d * dist, d * (dist + s["length"] * (1.0 - t * 0.6)), Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), s["width"] * (1.0 - t * 0.5), true)

			"player_slash":
				var arc_r: float = lerpf(42.0, max_radius * 1.1, ease_out)
				var start_a: float = slash_angle - 1.15 + t * 0.45
				var end_a: float = slash_angle + 1.15 + t * 0.15
				draw_arc(Vector2.ZERO, arc_r, start_a, end_a, 24, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.85), lerpf(16.0, 2.0, t), true)
				draw_arc(Vector2.ZERO, arc_r * 0.92, start_a + 0.12, end_a - 0.12, 20, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), lerpf(6.5, 1.0, t), true)

			"enemy_claw":
				var dir_v: Vector2 = Vector2.from_angle(slash_angle)
				var perp: Vector2 = Vector2(-dir_v.y, dir_v.x)
				var prog: float = clampf(t * 2.2, 0.0, 1.0)
				var len_half: float = max_radius * 0.85
				for idx in [-1, 0, 1]:
					var lane_off: Vector2 = perp * (float(idx) * 20.0)
					var p_start: Vector2 = lane_off - dir_v * len_half
					var p_end: Vector2 = lane_off + dir_v * lerpf(-len_half, len_half, prog)
					draw_line(p_start, p_end, Color(primary_color.r, primary_color.g, primary_color.b, alpha), lerpf(9.0, 2.0, t), true)
					draw_line(p_start, p_end, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha * 0.85), lerpf(3.2, 0.6, t), true)

			"buff_aura":
				var col_w: float = lerpf(54.0, 18.0, ease_out)
				var col_h: float = lerpf(40.0, 145.0, ease_out)
				var rect := Rect2(-col_w * 0.5, -col_h + 36.0, col_w, col_h)
				draw_rect(rect, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.28), true)
				var ring_r: float = lerpf(24.0, max_radius, ease_out)
				draw_arc(Vector2(0.0, 22.0 - ease_out * 32.0), ring_r, 0.0, TAU, 32, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.85), lerpf(5.0, 1.2, t), true)
				for s in sparks:
					var pos := Vector2(s["x_off"], s["y_off"] - s["rise"] * ease_out)
					var sz: float = s["size"] * (1.0 - t * 0.45)
					var diamond := PackedVector2Array([
						pos + Vector2(0, -sz),
						pos + Vector2(sz * 0.7, 0),
						pos + Vector2(0, sz),
						pos + Vector2(-sz * 0.7, 0),
					])
					draw_colored_polygon(diamond, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha))

			"debuff_hex":
				var ring_r: float = lerpf(max_radius * 1.15, 22.0, ease_out)
				draw_arc(Vector2(0.0, -28.0 + ease_out * 36.0), ring_r, 0.0, TAU, 6, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.9), lerpf(6.0, 2.0, t), true)
				for s in sparks:
					var pos := Vector2(s["x_off"], -42.0 + s["rise"] * 0.85 * ease_out)
					var sz: float = s["size"] * (1.0 - t * 0.4)
					draw_line(pos - Vector2(sz, sz), pos + Vector2(sz, sz), Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), 2.4, true)
					draw_line(pos - Vector2(-sz, sz), pos + Vector2(-sz, sz), Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), 2.4, true)

			"shield":
				var r1: float = lerpf(26.0, max_radius, ease_out)
				var r2: float = lerpf(16.0, max_radius * 0.72, ease_out)
				draw_arc(Vector2.ZERO, r1, 0.0, TAU, 36, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.85), lerpf(6.0, 1.5, t), true)
				draw_arc(Vector2.ZERO, r2, 0.0, TAU, 28, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha * 0.6), lerpf(3.0, 0.8, t), true)

			"block":
				var r: float = lerpf(22.0, max_radius * 0.9, ease_out)
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.9), lerpf(7.0, 1.5, t), true)
				for s in sparks:
					var d: Vector2 = s["dir"]
					var dist: float = s["speed"] * ease_out
					draw_line(d * dist, d * (dist + s["length"] * 0.7), Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), 3.0, true)

			"shatter":
				for s in sparks:
					var d: Vector2 = s["dir"]
					var dist: float = s["speed"] * ease_out
					var c: Vector2 = d * dist + Vector2(0.0, 28.0 * t * t)
					var perp: Vector2 = Vector2(-d.y, d.x)
					var sz: float = 8.0 * (1.0 - t * 0.5)
					var shard := PackedVector2Array([
						c + d * sz,
						c + perp * (sz * 0.6),
						c - d * (sz * 0.7),
						c - perp * (sz * 0.6),
					])
					draw_colored_polygon(shard, Color(primary_color.r, primary_color.g, primary_color.b, alpha))

			"streak":
				var head: Vector2 = target_offset * ease_out
				var tail_t: float = clampf((t - 0.18) / 0.82, 0.0, 1.0)
				var tail_ease: float = 1.0 - pow(1.0 - tail_t, 2.5)
				var tail: Vector2 = target_offset * tail_ease
				draw_line(tail, head, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.45), 14.0, true)
				draw_line(tail, head, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), 5.0, true)
				draw_circle(head, lerpf(10.0, 3.0, t), Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha))


## 出牌残影与洗牌飞牌残影节点。
class CardGhost extends Node2D:
	var accent_color: Color = Color(1.0, 0.78, 0.35, 1.0)
	var card_size: Vector2 = Vector2(96.0, 128.0)

	func _draw() -> void:
		var half: Vector2 = card_size * 0.5
		var outer := Rect2(-half - Vector2(4, 4), card_size + Vector2(8, 8))
		var inner := Rect2(-half, card_size)
		draw_rect(outer, Color(accent_color.r, accent_color.g, accent_color.b, 0.38), true)
		draw_rect(inner, Color(0.14, 0.13, 0.18, 0.92), true)
		draw_rect(inner, accent_color, false, 3.0)
		draw_rect(Rect2(-half + Vector2(10, 10), Vector2(card_size.x - 20, card_size.y * 0.45)), Color(accent_color.r, accent_color.g, accent_color.b, 0.22), true)


func setup(shake_target: Control, draw_btn: Control = null, discard_btn: Control = null, exhaust_btn: Control = null) -> void:
	_shake_target = shake_target
	_draw_pile_btn = draw_btn
	_discard_pile_btn = discard_btn
	_exhaust_pile_btn = exhaust_btn
	if _shake_target:
		_shake_base_offset_left = _shake_target.offset_left
		_shake_base_offset_top = _shake_target.offset_top
		_shake_base_offset_right = _shake_target.offset_right
		_shake_base_offset_bottom = _shake_target.offset_bottom


func _ready() -> void:
	z_index = 180
	Signals.combatant_damaged.connect(_on_combatant_damaged)
	Signals.combatant_attacked.connect(_on_combatant_attacked)
	Signals.combatant_status_applied.connect(_on_combatant_status_applied)
	Signals.combatant_block_added.connect(_on_combatant_block_added)
	Signals.combatant_blocked.connect(_on_combatant_blocked)
	Signals.combatant_block_broken.connect(_on_combatant_block_broken)
	Signals.enemy_killed.connect(_on_enemy_killed)
	Signals.card_play_started.connect(_on_card_play_started)
	Signals.card_deck_shuffled.connect(_on_card_deck_shuffled)
	Signals.card_discarded.connect(_on_card_discarded)
	Signals.card_exhausted.connect(_on_card_exhausted)
	Signals.combat_ended.connect(_on_combat_ended)
	Signals.run_ended.connect(_on_combat_ended)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if _shake_time_left <= 0.0 or not is_instance_valid(_shake_target):
		return
	_shake_time_left = maxf(0.0, _shake_time_left - delta)
	if _shake_time_left <= 0.0:
		_restore_shake_offsets()
		return
	var ratio: float = _shake_time_left / maxf(0.001, _shake_duration)
	var amp: float = _shake_intensity * ratio
	var dx: float = randf_range(-amp, amp)
	var dy: float = randf_range(-amp, amp)
	_shake_target.offset_left = _shake_base_offset_left + dx
	_shake_target.offset_right = _shake_base_offset_right + dx
	_shake_target.offset_top = _shake_base_offset_top + dy
	_shake_target.offset_bottom = _shake_base_offset_bottom + dy


func trigger_screen_shake(intensity: float = 8.0, duration: float = 0.18) -> void:
	if not is_instance_valid(_shake_target):
		return
	if _shake_time_left <= 0.0:
		_shake_base_offset_left = _shake_target.offset_left
		_shake_base_offset_top = _shake_target.offset_top
		_shake_base_offset_right = _shake_target.offset_right
		_shake_base_offset_bottom = _shake_target.offset_bottom
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_time_left = maxf(_shake_time_left, duration)


func play_card_cast_streak(origin_global: Vector2, target_global: Vector2, color: Color = Color(1.0, 0.78, 0.35, 1.0)) -> void:
	var burst := ProceduralBurst.new()
	burst.kind = "streak"
	burst.primary_color = color
	burst.secondary_color = Color(1.0, 0.97, 0.88, 1.0)
	burst.duration = 0.22
	burst.position = to_local(origin_global)
	burst.target_offset = to_local(target_global) - burst.position
	add_child(burst)


func play_card_cast_ghost(origin_global: Vector2, target_global: Vector2, card_data: CardData) -> void:
	var accent: Color = _get_card_accent(card_data)
	var ghost := CardGhost.new()
	ghost.accent_color = accent
	ghost.position = to_local(origin_global)
	ghost.scale = Vector2(0.92, 0.92)
	add_child(ghost)

	var is_attack: bool = card_data != null and card_data.card_type == CardData.CARD_TYPES.ATTACK
	var is_exhaust: bool = card_data != null and card_data.card_exhausts
	var dest_pile: Control = _exhaust_pile_btn if is_exhaust else _discard_pile_btn
	var mid_pos: Vector2 = to_local(target_global) if is_attack else (ghost.position + Vector2(0.0, -140.0))

	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "scale", Vector2(1.16, 1.16), 0.09)
	tw.chain().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(ghost, "position", mid_pos, 0.16)
	tw.tween_property(ghost, "rotation_degrees", randf_range(-14.0, 14.0), 0.16)
	if is_instance_valid(dest_pile) and not is_attack:
		var pile_pos: Vector2 = to_local(_get_control_center(dest_pile))
		tw.chain().set_parallel(true)
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(ghost, "position", pile_pos, 0.18)
		tw.tween_property(ghost, "scale", Vector2(0.22, 0.22), 0.18)
		tw.tween_property(ghost, "modulate:a", 0.0, 0.18)
	else:
		tw.tween_property(ghost, "scale", Vector2(0.45, 0.45), 0.16)
		tw.tween_property(ghost, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(ghost.queue_free)


func set_enemy_target_highlight(enemy: Enemy) -> void:
	if _highlighted_enemy == enemy:
		return
	_clear_enemy_highlight()
	if not is_instance_valid(enemy) or not enemy.is_alive():
		return
	_highlighted_enemy = enemy
	if is_instance_valid(enemy.sprite):
		_highlight_tween = create_tween()
		_highlight_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_highlight_tween.tween_property(enemy.sprite, "scale", Vector2(1.09, 1.09), 0.12)
		enemy.sprite.modulate = Color(1.18, 1.06, 0.96, 1.0)


func clear_enemy_target_highlight() -> void:
	_clear_enemy_highlight()


func _clear_enemy_highlight() -> void:
	if _highlight_tween and _highlight_tween.is_valid():
		_highlight_tween.kill()
	_highlight_tween = null
	if is_instance_valid(_highlighted_enemy) and is_instance_valid(_highlighted_enemy.sprite):
		var spr: Sprite2D = _highlighted_enemy.sprite
		spr.modulate = Color(1.0, 1.0, 1.0, 1.0)
		var reset_tw: Tween = create_tween()
		reset_tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		reset_tw.tween_property(spr, "scale", Vector2.ONE, 0.1)
	_highlighted_enemy = null


func _on_combatant_attacked(attacker: BaseCombatant, targets: Array) -> void:
	if not is_instance_valid(attacker) or not is_instance_valid(attacker.sprite):
		return

	var attacker_center: Vector2 = _get_combatant_center(attacker)
	var first_target: BaseCombatant = null
	for t in targets:
		if is_instance_valid(t) and t is BaseCombatant:
			first_target = t
			break

	var is_player: bool = attacker is Player
	var lunge_dir: Vector2 = Vector2.UP if is_player else Vector2.DOWN
	if is_instance_valid(first_target):
		var delta_vec: Vector2 = _get_combatant_center(first_target) - attacker_center
		if delta_vec.length_squared() > 4.0:
			lunge_dir = delta_vec.normalized()

	var spr: Sprite2D = attacker.sprite
	if not is_player:
		var intent_node := attacker.get_node_or_null("Visible/Intent") as Control
		if is_instance_valid(intent_node):
			intent_node.pivot_offset = intent_node.size * 0.5
			var intent_tw: Tween = create_tween()
			intent_tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			intent_tw.tween_property(intent_node, "scale", Vector2(1.38, 1.38), 0.10)
			intent_tw.tween_property(intent_node, "scale", Vector2.ONE, 0.18)

	var pull_dist: float = 16.0 if is_player else 20.0
	var lunge_dist: float = 42.0 if is_player else 50.0
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "offset", -lunge_dir * pull_dist, 0.07)
	tw.tween_property(spr, "scale", Vector2(1.12, 0.88), 0.07)
	tw.chain().set_parallel(true)
	tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "offset", lunge_dir * lunge_dist, 0.08)
	tw.tween_property(spr, "scale", Vector2(0.88, 1.16), 0.08)
	tw.chain().set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "offset", Vector2.ZERO, 0.22)
	tw.tween_property(spr, "scale", Vector2.ONE, 0.22)

	if is_instance_valid(first_target):
		var target_center: Vector2 = _get_combatant_center(first_target)
		var angle_table: Array[float] = [-0.65, 0.65, -0.20, 0.35]
		var chosen_angle: float = angle_table[_slash_angle_index % angle_table.size()]
		_slash_angle_index += 1
		if is_player:
			_spawn_burst("player_slash", target_center, Color(1.0, 0.72, 0.28, 1.0), Color(1.0, 0.98, 0.86, 1.0), 0.24, 86.0, chosen_angle)
		else:
			_spawn_burst("enemy_claw", target_center, Color(1.0, 0.22, 0.24, 1.0), Color(1.0, 0.85, 0.80, 1.0), 0.28, 82.0, 0.72)


func _on_combatant_status_applied(combatant: BaseCombatant, status_effect_data: StatusEffectData, charge_delta: int) -> void:
	if not is_instance_valid(combatant) or status_effect_data == null or charge_delta == 0:
		return

	var center: Vector2 = _get_combatant_center(combatant)
	var is_debuff: bool = status_effect_data.status_effect_type == StatusEffectData.STATUS_EFFECT_TYPES.DEBUFF
	var is_gain: bool = charge_delta > 0

	if is_gain:
		if is_debuff:
			_spawn_burst("debuff_hex", center, Color(0.86, 0.24, 0.62, 1.0), Color(1.0, 0.58, 0.78, 1.0), 0.44, 78.0)
			_play_hit_flash(combatant, Color(0.85, 0.30, 0.72, 1.0), 0.20)
			_spawn_status_text(center + Vector2(0.0, -52.0), "+%d %s" % [charge_delta, status_effect_data.status_effect_name], Color(1.0, 0.45, 0.72, 1.0))
		else:
			_spawn_burst("buff_aura", center, Color(0.35, 0.88, 0.96, 1.0), Color(1.0, 0.92, 0.48, 1.0), 0.46, 76.0)
			_play_hit_flash(combatant, Color(0.58, 0.94, 1.0, 1.0), 0.18)
			_spawn_status_text(center + Vector2(0.0, -52.0), "+%d %s" % [charge_delta, status_effect_data.status_effect_name], Color(0.55, 0.96, 0.76, 1.0))
	else:
		_spawn_status_text(center + Vector2(0.0, -44.0), "%d %s" % [charge_delta, status_effect_data.status_effect_name], Color(0.82, 0.84, 0.90, 0.92))

	var sid: String = status_effect_data.object_id
	if combatant.status_id_to_status_effects.has(sid):
		for se in combatant.status_id_to_status_effects[sid]:
			if is_instance_valid(se):
				se.pivot_offset = se.size * 0.5
				se.scale = Vector2(1.45, 1.45)
				var pop_tw: Tween = create_tween()
				pop_tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				pop_tw.tween_property(se, "scale", Vector2.ONE, 0.24)


func _on_combatant_damaged(combatant: BaseCombatant, unblocked_damage: int) -> void:
	if not is_instance_valid(combatant):
		return
	var center: Vector2 = _get_combatant_center(combatant)
	var is_player: bool = combatant is Player
	_play_hit_flash(combatant, Color(1.0, 0.35, 0.30, 1.0) if is_player else Color(1.0, 0.96, 0.90, 1.0))
	_play_hit_recoil(combatant, 1.0 if is_player else -1.0)
	var angle: float = [-0.55, 0.55, -0.25, 0.35][_slash_angle_index % 4]
	_slash_angle_index += 1
	_spawn_burst("hit", center, Color(1.0, 0.32, 0.22, 1.0), Color(1.0, 0.92, 0.70, 1.0), 0.30, clampf(58.0 + float(unblocked_damage) * 2.2, 62.0, 115.0), angle)
	var shake_amp: float = clampf(4.5 + float(unblocked_damage) * 0.45, 5.0, 14.0)
	if is_player:
		shake_amp *= 1.25
	trigger_screen_shake(shake_amp, 0.18)
	if unblocked_damage >= 8:
		_trigger_hitstop(0.032)


func _on_combatant_block_added(combatant: BaseCombatant) -> void:
	if not is_instance_valid(combatant):
		return
	var center: Vector2 = _get_combatant_center(combatant)
	_spawn_burst("shield", center, Color(0.32, 0.76, 1.0, 1.0), Color(0.82, 0.96, 1.0, 1.0), 0.34, 82.0)
	if is_instance_valid(combatant.block):
		var base_scale: Vector2 = Vector2(0.25, 0.25)
		combatant.block.scale = base_scale * 1.45
		var tw: Tween = create_tween()
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(combatant.block, "scale", base_scale, 0.22)


func _on_combatant_blocked(combatant: BaseCombatant, _damage_blocked: int) -> void:
	if not is_instance_valid(combatant):
		return
	var center: Vector2 = _get_combatant_center(combatant)
	_play_hit_flash(combatant, Color(0.55, 0.88, 1.0, 1.0), 0.14)
	_spawn_burst("block", center, Color(0.35, 0.82, 1.0, 1.0), Color(0.92, 0.98, 1.0, 1.0), 0.28, 74.0)
	trigger_screen_shake(3.5, 0.10)


func _on_combatant_block_broken(combatant: BaseCombatant) -> void:
	if not is_instance_valid(combatant):
		return
	var center: Vector2 = _get_combatant_center(combatant)
	_spawn_burst("shatter", center, Color(0.42, 0.84, 1.0, 1.0), Color(0.95, 0.99, 1.0, 1.0), 0.38, 92.0)
	trigger_screen_shake(7.0, 0.16)


func _on_enemy_killed(enemy: Enemy) -> void:
	if not is_instance_valid(enemy):
		return
	if _highlighted_enemy == enemy:
		_clear_enemy_highlight()
	var center: Vector2 = _get_combatant_center(enemy)
	_spawn_burst("kill", center, Color(1.0, 0.45, 0.20, 1.0), Color(1.0, 0.92, 0.55, 1.0), 0.46, 128.0)
	trigger_screen_shake(11.0, 0.24)
	_trigger_hitstop(0.045)


func _on_card_play_started(card_play_request: CardPlayRequest) -> void:
	if card_play_request == null or card_play_request.card_data == null:
		return
	var accent: Color = _get_card_accent(card_play_request.card_data)
	var is_attack: bool = card_play_request.card_data.card_type == CardData.CARD_TYPES.ATTACK
	if is_instance_valid(card_play_request.selected_target):
		var target_center: Vector2 = _get_combatant_center(card_play_request.selected_target)
		_spawn_burst("hit" if is_attack else "shield", target_center, accent, Color(1.0, 0.96, 0.88, 1.0), 0.24, 54.0)


func _on_card_deck_shuffled(is_reshuffle: bool) -> void:
	if not is_reshuffle:
		return
	if not is_instance_valid(_discard_pile_btn) or not is_instance_valid(_draw_pile_btn):
		return
	var start_pos: Vector2 = to_local(_get_control_center(_discard_pile_btn))
	var end_pos: Vector2 = to_local(_get_control_center(_draw_pile_btn))
	for i in range(5):
		var mini := CardGhost.new()
		mini.accent_color = Color(0.86, 0.78, 0.55, 1.0)
		mini.card_size = Vector2(40.0, 54.0)
		mini.position = start_pos
		mini.scale = Vector2(0.55, 0.55)
		add_child(mini)
		var tw: Tween = create_tween()
		tw.tween_interval(float(i) * 0.04)
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(mini, "position", end_pos, 0.24)
		tw.tween_property(mini, "rotation_degrees", -360.0, 0.24)
		tw.tween_property(mini, "modulate:a", 0.0, 0.24)
		tw.chain().tween_callback(mini.queue_free)
	_pulse_control(_draw_pile_btn)


func _on_card_discarded(_card: CardData, _is_manual: bool) -> void:
	_pulse_control(_discard_pile_btn)


func _on_card_exhausted(_card: CardData) -> void:
	if is_instance_valid(_exhaust_pile_btn):
		_pulse_control(_exhaust_pile_btn)
		_spawn_burst("debuff_hex", _get_control_center(_exhaust_pile_btn), Color(0.76, 0.35, 0.92, 1.0), Color(0.95, 0.72, 1.0, 1.0), 0.34, 48.0)


func _on_combat_ended() -> void:
	_clear_enemy_highlight()
	_shake_time_left = 0.0
	_restore_shake_offsets()
	Engine.time_scale = 1.0
	_hitstop_active = false


func _trigger_hitstop(real_seconds: float) -> void:
	if _hitstop_active or DisplayServer.get_name() == "headless":
		return
	_hitstop_active = true
	Engine.time_scale = 0.18
	var timer := get_tree().create_timer(real_seconds, true, false, true)
	timer.timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		_hitstop_active = false)


func _spawn_status_text(global_pos: Vector2, text_str: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08, 0.95))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = to_local(global_pos) - Vector2(90.0, 16.0)
	lbl.custom_minimum_size = Vector2(180.0, 32.0)
	lbl.pivot_offset = Vector2(90.0, 16.0)
	lbl.scale = Vector2(0.65, 0.65)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2(1.08, 1.08), 0.16)
	tw.tween_property(lbl, "position:y", lbl.position.y - 36.0, 0.65)
	tw.chain().set_parallel(true)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(lbl, "position:y", lbl.position.y - 62.0, 0.35)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(lbl.queue_free)


func _pulse_control(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2(1.16, 1.16), 0.08)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.14)


func _spawn_burst(kind: String, global_pos: Vector2, primary: Color, secondary: Color, duration: float, max_radius: float, slash_angle: float = -0.55) -> void:
	var burst := ProceduralBurst.new()
	burst.kind = kind
	burst.primary_color = primary
	burst.secondary_color = secondary
	burst.duration = duration
	burst.max_radius = max_radius
	burst.slash_angle = slash_angle
	burst.position = to_local(global_pos)
	add_child(burst)


func _play_hit_flash(combatant: BaseCombatant, color: Color, duration: float = 0.18) -> void:
	if not is_instance_valid(combatant.sprite):
		return
	var spr: Sprite2D = combatant.sprite
	var mat := spr.material as ShaderMaterial
	if mat == null or mat.shader != HIT_FLASH_SHADER:
		mat = ShaderMaterial.new()
		mat.shader = HIT_FLASH_SHADER
		spr.material = mat
	mat.set_shader_parameter("flash_color", color)
	mat.set_shader_parameter("flash_amount", 0.92)
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(spr) and spr.material == mat:
			mat.set_shader_parameter("flash_amount", v), 0.92, 0.0, duration)


func _play_hit_recoil(combatant: BaseCombatant, dir_y: float) -> void:
	if not is_instance_valid(combatant.sprite):
		return
	var spr: Sprite2D = combatant.sprite
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "offset", Vector2(randf_range(-10.0, 10.0), dir_y * 12.0), 0.06)
	tw.tween_property(spr, "scale", Vector2(1.12, 0.88), 0.06)
	tw.chain().set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "offset", Vector2.ZERO, 0.18)
	tw.tween_property(spr, "scale", Vector2.ONE, 0.18)


func _get_card_accent(card_data: CardData) -> Color:
	if card_data == null:
		return Color(1.0, 0.78, 0.35, 1.0)
	if card_data.card_type == CardData.CARD_TYPES.ATTACK:
		return Color(1.0, 0.42, 0.28, 1.0)
	if card_data.card_type == CardData.CARD_TYPES.SKILL:
		return Color(0.36, 0.78, 1.0, 1.0)
	if card_data.card_type == CardData.CARD_TYPES.POWER:
		return Color(1.0, 0.84, 0.34, 1.0)
	return Color(0.82, 0.74, 0.95, 1.0)


func _get_combatant_center(combatant: BaseCombatant) -> Vector2:
	if is_instance_valid(combatant.sprite):
		return combatant.sprite.global_position
	return combatant.global_position + combatant.size * 0.5


func _get_control_center(ctrl: Control) -> Vector2:
	var rect: Rect2 = ctrl.get_global_rect()
	return rect.position + rect.size * 0.5


func _restore_shake_offsets() -> void:
	if not is_instance_valid(_shake_target):
		return
	_shake_target.offset_left = _shake_base_offset_left
	_shake_target.offset_top = _shake_base_offset_top
	_shake_target.offset_right = _shake_base_offset_right
	_shake_target.offset_bottom = _shake_base_offset_bottom
