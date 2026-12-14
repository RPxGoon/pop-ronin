extends Control
## A Control that draws itself by calling painter(self). Set animate to redraw every frame.

var painter: Callable
var animate := false
var t := 0.0


func _process(dt: float) -> void:
	if animate and is_visible_in_tree():
		t += dt
		queue_redraw()


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
