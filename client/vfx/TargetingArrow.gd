## 战斗指向性瞄准线组件。
## 负责绘制从卡牌中心到目标/指针的二次贝塞尔弧线、流动能量箭头和目标锁定准星。
extends Node2D
class_name TargetingArrow

const CURVE_SEGMENTS: int = 24
const IDLE_COLOR: Color = Color(0.96, 0.80, 0.36, 0.92)
const IDLE_GLOW: Color = Color(1.0, 0.88, 0.50, 0.28)
const LOCKED_COLOR: Color = Color(1.0, 0.32, 0.24, 0.98)
const LOCKED_GLOW: Color = Color(1.0, 0.42, 0.32, 0.34)

var _active: bool = false
var _origin_global: Vector2 = Vector2.ZERO
var _target_global: Vector2 = Vector2.ZERO
var _locked_enemy: Enemy = null
var _anim_time: float = 0.0


func _ready() -> void:
	z_index = 200
	visible = false
	set_process(false)


func begin_targeting(origin_global: Vector2, pointer_global: Vector2, locked_enemy: Enemy = null) -> void:
	_active = true
	_origin_global = origin_global
	_target_global = pointer_global
	_locked_enemy = locked_enemy
	visible = true
	set_process(true)
	queue_redraw()


func update_targeting(origin_global: Vector2, pointer_global: Vector2, locked_enemy: Enemy = null) -> void:
	if not _active:
		begin_targeting(origin_global, pointer_global, locked_enemy)
		return
	_origin_global = origin_global
	_target_global = pointer_global
	_locked_enemy = locked_enemy
	queue_redraw()


func end_targeting() -> void:
	_active = false
	_locked_enemy = null
	visible = false
	set_process(false)
	queue_redraw()


func is_targeting() -> bool:
	return _active


func _process(delta: float) -> void:
	if not _active:
		return
	_anim_time += delta
	queue_redraw()


func _draw() -> void:
	if not _active:
		return

	var has_lock: bool = is_instance_valid(_locked_enemy) and _locked_enemy.is_alive()
	var end_global: Vector2 = _target_global
	if has_lock:
		end_global = _locked_enemy.sprite.global_position

	var p0: Vector2 = to_local(_origin_global)
	var p2: Vector2 = to_local(end_global)
	var dist: float = p0.distance_to(p2)
	if dist < 8.0:
		return

	var mid: Vector2 = (p0 + p2) * 0.5
	var arch_lift: float = clampf(dist * 0.28, 48.0, 170.0)
	var p1: Vector2 = mid + Vector2(0.0, -arch_lift)

	var main_color: Color = LOCKED_COLOR if has_lock else IDLE_COLOR
	var glow_color: Color = LOCKED_GLOW if has_lock else IDLE_GLOW

	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(CURVE_SEGMENTS + 1)
	for i in range(CURVE_SEGMENTS + 1):
		var t: float = float(i) / float(CURVE_SEGMENTS)
		pts[i] = _quad_bezier(p0, p1, p2, t)

	# 外发光底线 + 主弧线
	draw_polyline(pts, glow_color, 13.0, true)
	draw_polyline(pts, main_color, 4.5, true)

	# 沿贝塞尔曲线流动的能量节点
	var dot_count: int = 7
	var phase: float = fmod(_anim_time * 1.6, 1.0)
	for i in range(dot_count):
		var t: float = fmod((float(i) / float(dot_count)) + phase / float(dot_count), 1.0)
		if t < 0.06 or t > 0.94:
			continue
		var pos: Vector2 = _quad_bezier(p0, p1, p2, t)
		var radius: float = lerpf(3.2, 6.2, t)
		draw_circle(pos, radius + 2.5, glow_color)
		draw_circle(pos, radius, Color(1.0, 0.97, 0.88, 0.95))

	# 终点动态箭头
	var tangent: Vector2 = (p2 - pts[CURVE_SEGMENTS - 1]).normalized()
	if tangent.length_squared() < 0.001:
		tangent = Vector2.UP
	var perp: Vector2 = Vector2(-tangent.y, tangent.x)
	var head_len: float = 24.0 if has_lock else 20.0
	var head_half_w: float = 13.0 if has_lock else 11.0
	var tip: Vector2 = p2 + tangent * 4.0
	var back: Vector2 = tip - tangent * head_len
	var arrow_poly := PackedVector2Array([
		tip,
		back + perp * head_half_w,
		back + tangent * 5.0,
		back - perp * head_half_w,
	])
	draw_colored_polygon(arrow_poly, main_color)
	draw_polyline(PackedVector2Array([arrow_poly[0], arrow_poly[1], arrow_poly[2], arrow_poly[3], arrow_poly[0]]), Color(1.0, 0.96, 0.88, 0.9), 2.0, true)

	# 锁定敌人时的四角脉冲准星
	if has_lock:
		var pulse: float = 1.0 + sin(_anim_time * 8.0) * 0.08
		var r: float = 64.0 * pulse
		draw_arc(p2, r, 0.0, TAU, 36, glow_color, 5.0, true)
		var bracket_len: float = 16.0
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var c: Vector2 = p2 + corner * (r * 0.88)
			draw_line(c, c - Vector2(corner.x * bracket_len, 0.0), main_color, 3.5, true)
			draw_line(c, c - Vector2(0.0, corner.y * bracket_len), main_color, 3.5, true)


func _quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return (inv * inv) * p0 + (2.0 * inv * t) * p1 + (t * t) * p2
