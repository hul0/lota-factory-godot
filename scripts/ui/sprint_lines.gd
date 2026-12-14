extends Control
class_name SprintLines

var intensity: float = 0.0
var _phase: float = 0.0


func set_intensity(value: float) -> void:
	intensity = clampf(value, 0.0, 1.0)
	visible = intensity > 0.02


func _process(delta: float) -> void:
	if not visible:
		return
	_phase += delta * 18.0
	queue_redraw()


func _draw() -> void:
	if intensity <= 0.02:
		return
	var sz := size
	var center := sz * 0.5
	var max_r := center.length()
	var count := 20
	for i in count:
		var angle := (float(i) / float(count)) * TAU + sin(_phase + float(i)) * 0.03
		var dir := Vector2(cos(angle), sin(angle))
		var inner_len := max_r * lerpf(0.72, 0.56, intensity) + sin(_phase * 1.3 + float(i) * 2.1) * 24.0
		var p1 := center + dir * inner_len
		var p2 := center + dir * (max_r * 1.05)
		draw_line(p1, p2, Color(0.92, 0.97, 1.0, intensity * 0.24), 2.5)
