class_name DishContent
extends RefCounted
## Where things are in one generated dish. Positions and radii in grid cells.

var node_x: PackedFloat32Array = PackedFloat32Array()
var node_y: PackedFloat32Array = PackedFloat32Array()
var node_radius: PackedFloat32Array = PackedFloat32Array()
var node_value: PackedFloat32Array = PackedFloat32Array()
## 1 for a sun bloom, which can be eaten only while it is open.
var node_bloom: PackedByteArray = PackedByteArray()
var rival_x: PackedFloat32Array = PackedFloat32Array()
var rival_y: PackedFloat32Array = PackedFloat32Array()
var rival_radius: PackedFloat32Array = PackedFloat32Array()
var antibiotic_x: PackedFloat32Array = PackedFloat32Array()
var antibiotic_y: PackedFloat32Array = PackedFloat32Array()
var antibiotic_radius: PackedFloat32Array = PackedFloat32Array()
var shade_x: PackedFloat32Array = PackedFloat32Array()
var shade_y: PackedFloat32Array = PackedFloat32Array()
var shade_radius: PackedFloat32Array = PackedFloat32Array()


func node_count() -> int:
	return node_x.size()


func node_position(node: int) -> Vector2:
	return Vector2(node_x[node], node_y[node])


func rival_count() -> int:
	return rival_x.size()


func antibiotic_count() -> int:
	return antibiotic_x.size()


func shade_count() -> int:
	return shade_x.size()


func add_node(x: float, y: float, radius: float, value: float, bloom: bool = false) -> void:
	node_x.append(x)
	node_y.append(y)
	node_radius.append(radius)
	node_value.append(value)
	node_bloom.append(1 if bloom else 0)


func add_rival(x: float, y: float, radius: float) -> void:
	rival_x.append(x)
	rival_y.append(y)
	rival_radius.append(radius)


func add_antibiotic(x: float, y: float, radius: float) -> void:
	antibiotic_x.append(x)
	antibiotic_y.append(y)
	antibiotic_radius.append(radius)


func add_shade(x: float, y: float, radius: float) -> void:
	shade_x.append(x)
	shade_y.append(y)
	shade_radius.append(radius)
