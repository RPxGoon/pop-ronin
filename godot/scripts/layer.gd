extends Node2D
## A drawing layer. It calls painter(self) whenever it redraws.
## Layers let one script draw at several depths, and with additive glow
## (see make_additive) for neon light.

var painter: Callable


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)


static func create(parent: Node, paint: Callable, additive: bool = false, z: int = 0) -> Node2D:
	var l: Node2D = load("res://scripts/layer.gd").new()
	l.painter = paint
	l.z_index = z
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		l.material = m
	parent.add_child(l)
	return l
