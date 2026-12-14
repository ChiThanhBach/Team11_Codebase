extends Control
## A six-sided die that can tumble before settling on a value.

const Style = preload("res://style.gd")

const PIPS := {
	1: [Vector2(0.5, 0.5)],
	2: [Vector2(0.27, 0.27), Vector2(0.73, 0.73)],
	3: [Vector2(0.27, 0.27), Vector2(0.5, 0.5), Vector2(0.73, 0.73)],
	4: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
	5: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.5, 0.5), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
	6: [Vector2(0.28, 0.22), Vector2(0.28, 0.5), Vector2(0.28, 0.78), Vector2(0.72, 0.22), Vector2(0.72, 0.5), Vector2(0.72, 0.78)],
}

var value: int = 1
var die_size: float = 60.0
var tint: Color = Style.PAPER


func _init(s: float = 60.0, col: Color = Style.PAPER) -> void:
	die_size = s
	tint = col
	custom_minimum_size = Vector2(s, s)
	pivot_offset = Vector2(s, s) / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s: float = die_size
	var sb := Style.box(tint, int(s * 0.18), Style.INK, 2)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	draw_style_box(sb, Rect2(Vector2.ZERO, Vector2(s, s)))
	for p in PIPS[value]:
		draw_circle(p * s, s * 0.085, Style.INK)


func set_value(v: int) -> void:
	value = v
	queue_redraw()


## Tumbles through random faces, then lands on `final`. Await the returned tween's `finished`.
func roll(final: int, duration: float = 0.9) -> Tween:
	var t := create_tween()
	var steps: int = int(duration / 0.07)
	for i in steps:
		t.tween_callback(func():
			value = randi_range(1, 6)
			rotation = randf_range(-0.3, 0.3)
			queue_redraw())
		t.tween_interval(0.07)
	t.tween_callback(func():
		value = final
		rotation = 0.0
		queue_redraw())
	return t
