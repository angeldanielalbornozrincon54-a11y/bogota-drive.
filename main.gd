extends Node3D

const ROAD_LENGTH := 1400.0
const MAX_SPEED := 34.0
const ACCELERATION := 17.0
const BRAKE_FORCE := 25.0
const FRICTION := 7.0

var car: CharacterBody3D
var camera: Camera3D
var speed_label: Label
var interior_view := false
var forward_speed := 0.0

var paint := _material(Color(0.72, 0.12, 0.08), 0.28, 0.35)
var glass := _material(Color(0.12, 0.23, 0.28, 0.72), 0.12, 0.2)
var rubber := _material(Color(0.035, 0.04, 0.045), 0.95)
var trim := _material(Color(0.08, 0.085, 0.09), 0.75)
var seat_material := _material(Color(0.16, 0.13, 0.12), 0.82)
var road_material := _material(Color(0.16, 0.18, 0.19), 0.95)
var sidewalk_material := _material(Color(0.56, 0.55, 0.5), 0.9)
var lane_material := _material(Color(0.88, 0.79, 0.54), 0.75)


func _ready() -> void:
	_setup_input()
	_build_world()
	_build_car()
	_build_camera()
	_build_hud()


func _physics_process(delta: float) -> void:
	var throttle := Input.get_action_strength("accelerate")
	var brake := Input.get_action_strength("brake")
	var steering := Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")

	forward_speed += throttle * ACCELERATION * delta
	forward_speed -= brake * BRAKE_FORCE * delta
	if throttle == 0.0 and brake == 0.0:
		forward_speed = move_toward(forward_speed, 0.0, FRICTION * delta)
	forward_speed = clampf(forward_speed, -MAX_SPEED * 0.35, MAX_SPEED)

	var steering_factor := clampf(absf(forward_speed) / 7.0, 0.0, 1.0)
	car.rotation.y -= steering * steering_factor * signf(forward_speed) * 1.65 * delta
	var forward := -car.global_transform.basis.z
	car.velocity.x = forward.x * forward_speed
	car.velocity.z = forward.z * forward_speed
	car.velocity.y = 0.0
	car.move_and_slide()

	_update_camera(delta)
	speed_label.text = "%03d km/h" % roundi(absf(forward_speed) * 3.6)


func _build_world() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.2, 0.42, 0.68)
	sky_material.sky_horizon_color = Color(0.7, 0.79, 0.83)
	sky_material.ground_bottom_color = Color(0.19, 0.2, 0.19)
	sky_material.ground_horizon_color = Color(0.58, 0.62, 0.6)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.68, 0.74, 0.82)
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.65, 0.73, 0.77)
	environment.fog_density = 0.0015
	world_environment.environment = environment
	add_child(world_environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sunlight.light_energy = 1.05
	sunlight.shadow_enabled = false
	add_child(sunlight)

	var ground := StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)
	_add_box(ground, "GroundMesh", Vector3(180.0, 0.4, ROAD_LENGTH), Vector3(0.0, -0.3, 0.0), _material(Color(0.28, 0.34, 0.28), 1.0))
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(180.0, 0.4, ROAD_LENGTH)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.3
	ground.add_child(ground_collision)

	_add_box(self, "Street", Vector3(14.0, 0.08, ROAD_LENGTH), Vector3(0.0, -0.06, 0.0), road_material)
	_add_box(self, "LeftSidewalk", Vector3(2.2, 0.16, ROAD_LENGTH), Vector3(-8.1, 0.0, 0.0), sidewalk_material)
	_add_box(self, "RightSidewalk", Vector3(2.2, 0.16, ROAD_LENGTH), Vector3(8.1, 0.0, 0.0), sidewalk_material)
	for z in range(-680, 700, 24):
		_add_box(self, "LaneMarking", Vector3(0.16, 0.025, 9.0), Vector3(0.0, 0.0, float(z)), lane_material)

	_build_city_blocks()


func _build_city_blocks() -> void:
	var building_colors := [
		Color(0.69, 0.61, 0.51),
		Color(0.75, 0.72, 0.64),
		Color(0.54, 0.59, 0.58),
		Color(0.72, 0.48, 0.34),
		Color(0.63, 0.66, 0.62)
	]
	for block_index in range(-12, 13):
		var z := float(block_index) * 52.0
		for side in [-1.0, 1.0]:
			var height := 9.0 + float(posmod(block_index * 17 + int(side * 13.0), 5)) * 2.5
			var width := 10.0 + float(posmod(block_index * 7 + 11, 4)) * 2.0
			var x: float = side * (13.5 + width * 0.5)
			var building_material := _material(building_colors[posmod(block_index + int(side), building_colors.size())], 0.85)
			_add_box(self, "BogotaBlock", Vector3(width, height, 30.0), Vector3(x, height * 0.5, z), building_material)
			_add_box(self, "RoofLine", Vector3(width + 0.2, 0.35, 30.2), Vector3(x, height + 0.18, z), _material(Color(0.31, 0.3, 0.28)))
			_add_box(self, "Storefront", Vector3(width * 0.72, 2.4, 0.08), Vector3(x, 1.35, z - 15.05), glass)
			if posmod(block_index, 2) == 0:
				_add_box(self, "FacadeBand", Vector3(width + 0.1, 0.45, 0.12), Vector3(x, 3.0, z - 15.1), _material(Color(0.77, 0.64, 0.39)))


func _build_car() -> void:
	car = CharacterBody3D.new()
	car.name = "PlayerCar"
	car.position = Vector3(0.0, 0.71, 0.0)
	add_child(car)
	var body_collision := CollisionShape3D.new()
	var body_shape := BoxShape3D.new()
	body_shape.size = Vector3(1.8, 1.0, 3.8)
	body_collision.shape = body_shape
	car.add_child(body_collision)

	var model := Node3D.new()
	model.name = "CarModel"
	car.add_child(model)
	_add_box(model, "LowerBody", Vector3(1.9, 0.55, 4.0), Vector3(0.0, -0.05, 0.0), paint)
	_add_box(model, "Hood", Vector3(1.74, 0.34, 1.35), Vector3(0.0, 0.3, -1.18), paint)
	_add_box(model, "Trunk", Vector3(1.72, 0.34, 0.82), Vector3(0.0, 0.3, 1.52), paint)
	_add_box(model, "Roof", Vector3(1.55, 0.16, 1.72), Vector3(0.0, 1.35, 0.05), paint)
	_add_box(model, "Windshield", Vector3(1.48, 0.76, 0.07), Vector3(0.0, 0.98, -0.87), glass, Vector3(-18.0, 0.0, 0.0))
	_add_box(model, "RearWindow", Vector3(1.42, 0.65, 0.07), Vector3(0.0, 1.0, 0.92), glass, Vector3(18.0, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		_add_box(model, "SideWindow", Vector3(0.06, 0.69, 1.28), Vector3(side * 0.81, 1.0, 0.03), glass)
		_add_wheel(model, side, -1.25)
		_add_wheel(model, side, 1.25)
		_add_box(model, "DoorTrim", Vector3(0.08, 0.52, 1.38), Vector3(side * 0.91, 0.48, 0.0), paint)
		_add_box(model, "Headlight", Vector3(0.48, 0.16, 0.07), Vector3(side * 0.48, 0.26, -2.02), _material(Color(0.91, 0.88, 0.68), 0.25))
		_add_box(model, "TailLight", Vector3(0.38, 0.22, 0.08), Vector3(side * 0.58, 0.31, 2.02), _material(Color(0.68, 0.045, 0.025), 0.3))
		_add_box(model, "Seat", Vector3(0.55, 0.56, 0.62), Vector3(side * 0.42, 0.6, -0.04), seat_material)
		_add_box(model, "HeadRest", Vector3(0.35, 0.24, 0.18), Vector3(side * 0.42, 1.0, 0.08), seat_material)
	_add_box(model, "Dashboard", Vector3(1.45, 0.24, 0.45), Vector3(0.0, 0.91, -0.67), trim)
	_add_box(model, "CenterConsole", Vector3(0.36, 0.2, 0.9), Vector3(0.0, 0.55, -0.02), trim)
	_add_cylinder(model, "SteeringColumn", 0.06, 0.42, Vector3(-0.43, 0.94, -0.42), trim, Vector3(70.0, 0.0, 0.0))
	_add_torus(model, "SteeringWheel", 0.27, 0.035, Vector3(-0.43, 1.16, -0.42), trim, Vector3(70.0, 0.0, 0.0))
	_add_box(model, "InstrumentPanel", Vector3(0.42, 0.1, 0.06), Vector3(-0.43, 1.05, -0.67), _material(Color(0.22, 0.48, 0.42), 0.3))
	_add_box(model, "RearViewMirror", Vector3(0.3, 0.08, 0.1), Vector3(0.0, 1.43, -0.68), trim)


func _add_wheel(parent: Node3D, side: float, z_position: float) -> void:
	_add_cylinder(parent, "Tire", 0.43, 0.24, Vector3(side * 0.93, -0.28, z_position), rubber, Vector3(0.0, 0.0, 90.0))
	_add_cylinder(parent, "WheelHub", 0.2, 0.25, Vector3(side * 0.94, -0.28, z_position), _material(Color(0.55, 0.57, 0.58), 0.32), Vector3(0.0, 0.0, 90.0))


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "FollowCamera"
	camera.current = true
	camera.fov = 72.0
	camera.far = 260.0
	add_child(camera)
	camera.global_position = car.global_position + Vector3(0.0, 4.0, 8.5)
	camera.look_at(car.global_position + Vector3(0.0, 0.9, 0.0))


func _update_camera(delta: float) -> void:
	var target_position: Vector3
	var look_target: Vector3
	if interior_view:
		target_position = car.global_transform * Vector3(0.0, 1.43, 0.12)
		look_target = target_position - car.global_transform.basis.z * 9.0 + Vector3(0.0, 0.05, 0.0)
	else:
		target_position = car.global_transform * Vector3(0.0, 3.8, 8.5)
		look_target = car.global_position + Vector3(0.0, 0.85, 0.0)
	camera.global_position = camera.global_position.lerp(target_position, minf(delta * 5.0, 1.0))
	camera.look_at(look_target)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)

	speed_label = Label.new()
	speed_label.text = "000 km/h"
	speed_label.add_theme_font_size_override("font_size", 26)
	speed_label.position = Vector2(22.0, 18.0)
	hud.add_child(speed_label)

	var view_button := _make_button("CABINA", Vector2(132.0, 58.0))
	view_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	view_button.offset_left = -158.0
	view_button.offset_top = 18.0
	view_button.offset_right = -20.0
	view_button.offset_bottom = 76.0
	view_button.pressed.connect(_toggle_camera)
	hud.add_child(view_button)

	var left_button := _make_button("◀", Vector2(82.0, 78.0))
	left_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left_button.offset_left = 22.0
	left_button.offset_top = -104.0
	left_button.offset_right = 104.0
	left_button.offset_bottom = -26.0
	_bind_hold_button(left_button, "steer_left")
	hud.add_child(left_button)

	var right_button := _make_button("▶", Vector2(82.0, 78.0))
	right_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	right_button.offset_left = 116.0
	right_button.offset_top = -104.0
	right_button.offset_right = 198.0
	right_button.offset_bottom = -26.0
	_bind_hold_button(right_button, "steer_right")
	hud.add_child(right_button)

	var brake_button := _make_button("FRENO", Vector2(112.0, 78.0))
	brake_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	brake_button.offset_left = -248.0
	brake_button.offset_top = -104.0
	brake_button.offset_right = -128.0
	brake_button.offset_bottom = -26.0
	_bind_hold_button(brake_button, "brake")
	hud.add_child(brake_button)

	var gas_button := _make_button("ACELERAR", Vector2(120.0, 88.0))
	gas_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gas_button.offset_left = -126.0
	gas_button.offset_top = -112.0
	gas_button.offset_right = -10.0
	gas_button.offset_bottom = -24.0
	_bind_hold_button(gas_button, "accelerate")
	hud.add_child(gas_button)


func _make_button(caption: String, minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = minimum_size
	button.add_theme_font_size_override("font_size", 20)
	return button


func _bind_hold_button(button: Button, action: String) -> void:
	button.button_down.connect(_press_action.bind(action))
	button.button_up.connect(_release_action.bind(action))
	button.tree_exiting.connect(_release_action.bind(action))


func _press_action(action: String) -> void:
	Input.action_press(action)


func _release_action(action: String) -> void:
	Input.action_release(action)


func _toggle_camera() -> void:
	interior_view = not interior_view


func _setup_input() -> void:
	_add_key_action("accelerate", KEY_W)
	_add_key_action("brake", KEY_S)
	_add_key_action("steer_left", KEY_A)
	_add_key_action("steer_right", KEY_D)
	_add_key_action("steer_left", KEY_LEFT)
	_add_key_action("steer_right", KEY_RIGHT)


func _add_key_action(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)


func _add_box(parent: Node3D, object_name: String, size: Vector3, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = object_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.rotation_degrees = rotation
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_cylinder(parent: Node3D, object_name: String, radius: float, height: float, position: Vector3, material: Material, rotation: Vector3) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = object_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.rotation_degrees = rotation
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_torus(parent: Node3D, object_name: String, radius: float, thickness: float, position: Vector3, material: Material, rotation: Vector3) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = object_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 12
	mesh.ring_segments = 10
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.rotation_degrees = rotation
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


func _material(color: Color, roughness: float = 0.72, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
