class_name Bounds
## 计算物体大小的小工具。


## The size of the box around a collision shape, in the shape node's own space.
static func of_shape(shape_node: CollisionShape3D) -> Vector3:
	if shape_node == null or shape_node.shape == null:
		return Vector3.ONE * 0.5
	var shape := shape_node.shape
	if shape is BoxShape3D:
		return shape.size
	if shape is SphereShape3D:
		return Vector3.ONE * shape.radius * 2.0
	if shape is CylinderShape3D or shape is CapsuleShape3D:
		return Vector3(shape.radius * 2.0, shape.height, shape.radius * 2.0)
	return shape.get_debug_mesh().get_aabb().size


## The first CollisionShape3D directly under a body.
static func first_shape(body: Node) -> CollisionShape3D:
	for child in body.get_children():
		if child is CollisionShape3D:
			return child
	return null
