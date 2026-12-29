class_name Party
## Stars that fly up when something is finished.


static func burst(on: Node, at: Vector2) -> void:
	var bits := CPUParticles2D.new()
	bits.position = at
	bits.z_index = 60
	bits.one_shot = true
	bits.explosiveness = 0.95
	bits.amount = 40
	bits.lifetime = 1.1
	bits.direction = Vector2.UP
	bits.spread = 180.0
	bits.gravity = Vector2(0, 900)
	bits.initial_velocity_min = 350.0
	bits.initial_velocity_max = 950.0
	bits.texture = CookArt.texture("spark")
	bits.scale_amount_min = 0.4
	bits.scale_amount_max = 1.1
	bits.angle_max = 360.0
	bits.angular_velocity_min = -300.0
	bits.angular_velocity_max = 300.0
	bits.color = Color("ffd23f")
	on.add_child(bits)
	bits.emitting = true
	bits.finished.connect(bits.queue_free)
