extends Node3D

# Amir Drive: lightweight 3D free-driving prototype for Android.
# Procedural geometry keeps the project self-contained and avoids paid assets.

var car: CharacterBody3D
var camera: Camera3D
var speed := 0.0
var steering := 0.0
var throttle := 0.0
var braking := false
var handbrake := false
var drift := 0.0
var touch_left := false
var touch_right := false
var touch_gas := false
var touch_brake := false
var touch_handbrake := false
var speed_label: Label
var sun: DirectionalLight3D
var clock := 0.0

const MAX_SPEED := 32.0
const ACCEL := 17.0
const BRAKE := 28.0
const DRAG := 4.5
const STEER := 1.55

func _ready() -> void:
    _setup_world()
    _build_city()
    _build_car()
    _setup_camera()
    _setup_ui()

func _process(delta: float) -> void:
    clock += delta * 0.018
    if is_instance_valid(sun):
        var phase := (sin(clock) + 1.0) * 0.5
        sun.rotation_degrees.x = -20.0 - phase * 48.0
        sun.light_energy = 0.55 + phase * 1.0
    if speed_label:
        speed_label.text = "سرعت  %d km/h" % int(abs(speed) * 3.6)

func _physics_process(delta: float) -> void:
    if not is_instance_valid(car):
        return

    var gas_input := 1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0
    var brake_input := 1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0
    var left_input := 1.0 if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) else 0.0
    var right_input := 1.0 if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) else 0.0
    if touch_gas:
        gas_input = 1.0
    if touch_brake:
        brake_input = 1.0
    if touch_left:
        left_input = 1.0
    if touch_right:
        right_input = 1.0

    var steer_input := right_input - left_input
    var handbrake_now := Input.is_key_pressed(KEY_SPACE) or touch_handbrake

    if gas_input > 0.0:
        speed = move_toward(speed, MAX_SPEED, ACCEL * gas_input * delta)
    else:
        speed = move_toward(speed, 0.0, DRAG * delta)
    if brake_input > 0.0:
        speed = move_toward(speed, 0.0, BRAKE * brake_input * delta)

    var speed_ratio := clamp(abs(speed) / MAX_SPEED, 0.0, 1.0)
    drift = move_toward(drift, 1.0 if handbrake_now else 0.0, delta * 2.5)
    var steer_power := STEER * (0.25 + speed_ratio * 0.75) * (1.0 + drift * 0.35)
    car.rotate_y(-steer_input * steer_power * delta)

    var forward := -car.global_transform.basis.z
    var sideways := car.global_transform.basis.x
    var lateral := sideways * steer_input * drift * speed_ratio * 2.6
    var desired := forward * speed + lateral
    car.velocity.x = desired.x
    car.velocity.z = desired.z
    car.velocity.y -= 24.0 * delta
    car.move_and_slide()

    if car.global_position.y < -5.0:
        car.global_position = Vector3(0, 0.8, 12)
        car.velocity = Vector3.ZERO
        speed = 0.0

    _follow_camera(delta)

func _material(color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    m.metallic = metallic
    return m

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collision := false) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.position = pos
    instance.material_override = mat
    parent.add_child(instance)
    if collision:
        var body := StaticBody3D.new()
        body.position = pos
        var shape_node := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        shape_node.shape = shape
        body.add_child(shape_node)
        parent.add_child(body)
    return instance

func _setup_world() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.sky.sky_material = ProceduralSkyMaterial.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.62, 0.69, 0.78)
    env.ambient_light_energy = 0.7
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world.environment = env
    add_child(world)

    sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-42, -25, 0)
    sun.light_energy = 1.2
    sun.shadow_enabled = false
    add_child(sun)

func _build_city() -> void:
    var grass := _material(Color(0.18, 0.29, 0.19))
    var asphalt := _material(Color(0.10, 0.11, 0.13))
    var concrete := _material(Color(0.43, 0.43, 0.40))
    var line := _material(Color(0.92, 0.82, 0.48))
    _add_box(self, Vector3(260, 1, 260), Vector3(0, -0.65, 0), grass, true)
    _add_box(self, Vector3(18, 0.12, 220), Vector3(0, -0.05, 0), asphalt)
    _add_box(self, Vector3(2.0, 0.18, 220), Vector3(-10, 0, 0), concrete)
    _add_box(self, Vector3(2.0, 0.18, 220), Vector3(10, 0, 0), concrete)
    for z in range(-105, 110, 12):
        _add_box(self, Vector3(0.22, 0.04, 5.2), Vector3(0, 0.04, float(z)), line)

    var palette: Array[Color] = [
        Color(0.55, 0.48, 0.39), Color(0.43, 0.49, 0.53),
        Color(0.63, 0.57, 0.46), Color(0.36, 0.40, 0.43)
    ]
    var glass := _material(Color(0.10, 0.19, 0.25), 0.35, 0.1)
    for side in [-1, 1]:
        for i in range(12):
            var width := 7.0 + float(i % 3)
            var depth := 9.0 + float(i % 4)
            var height := 9.0 + float((i * 7) % 17)
            var z := -88.0 + float(i) * 15.0
            var x := float(side) * (18.0 + width * 0.5)
            var building := Node3D.new()
            building.position = Vector3(x, height * 0.5, z)
            add_child(building)
            _add_box(building, Vector3(width, height, depth), Vector3.ZERO, _material(palette[i % palette.size()]), true)
            for floor_index in range(1, int(height / 3.0)):
                _add_box(building, Vector3(0.08, 1.0, depth * 0.6),
                    Vector3(-float(side) * (width * 0.5 + 0.05), -height * 0.5 + float(floor_index) * 3.0, 0), glass)

    # Mountain ridge in the far distance.
    var mountain_mat := _material(Color(0.25, 0.32, 0.31))
    for i in range(16):
        var mountain := MeshInstance3D.new()
        var prism := PrismMesh.new()
        prism.size = Vector3(20, 20 + float(i % 4) * 4, 24)
        mountain.mesh = prism
        mountain.material_override = mountain_mat
        mountain.position = Vector3(-115 + i * 15, 5, -120)
        add_child(mountain)

func _build_car() -> void:
    car = CharacterBody3D.new()
    car.name = "CherryHatchback"
    car.position = Vector3(0, 0.8, 12)
    add_child(car)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.8, 0.8, 3.7)
    collision.shape = shape
    collision.position.y = 0.1
    car.add_child(collision)

    var cherry := _material(Color(0.48, 0.025, 0.075), 0.3, 0.45)
    var black := _material(Color(0.025, 0.03, 0.04), 0.28, 0.4)
    var glass := _material(Color(0.045, 0.11, 0.15), 0.2, 0.2)
    var tire := _material(Color(0.018, 0.02, 0.023))
    var rim := _material(Color(0.55, 0.58, 0.61), 0.25, 0.8)

    _add_box(car, Vector3(1.85, 0.48, 3.8), Vector3(0, 0.05, 0), cherry)
    _add_box(car, Vector3(1.72, 0.08, 1.05), Vector3(0, 0.31, -1.32), black)
    _add_box(car, Vector3(1.42, 0.55, 1.65), Vector3(0, 0.52, 0.1), glass)
    _add_box(car, Vector3(1.78, 0.12, 0.16), Vector3(0, 0.30, -1.88), black)
    _add_box(car, Vector3(1.78, 0.12, 0.16), Vector3(0, 0.30, 1.88), black)

    for side in [-1, 1]:
        for axle in [-1, 1]:
            var wheel := MeshInstance3D.new()
            var cylinder := CylinderMesh.new()
            cylinder.top_radius = 0.34
            cylinder.bottom_radius = 0.34
            cylinder.height = 0.22
            wheel.mesh = cylinder
            wheel.material_override = tire
            wheel.position = Vector3(float(side) * 0.94, -0.12, float(axle) * 1.22)
            wheel.rotation_degrees.z = 90
            car.add_child(wheel)
            var hub := MeshInstance3D.new()
            var hub_mesh := CylinderMesh.new()
            hub_mesh.top_radius = 0.16
            hub_mesh.bottom_radius = 0.16
            hub_mesh.height = 0.235
            hub.mesh = hub_mesh
            hub.material_override = rim
            hub.position = wheel.position
            hub.rotation_degrees.z = 90
            car.add_child(hub)

    var lamp := _material(Color(1.0, 0.86, 0.56), 0.3, 0.1)
    _add_box(car, Vector3(0.32, 0.12, 0.06), Vector3(-0.58, 0.13, -1.94), lamp)
    _add_box(car, Vector3(0.32, 0.12, 0.06), Vector3(0.58, 0.13, -1.94), lamp)

func _setup_camera() -> void:
    camera = Camera3D.new()
    camera.current = true
    camera.fov = 72
    add_child(camera)
    camera.global_position = Vector3(0, 5.2, 20)
    camera.look_at(Vector3(0, 0.8, 12), Vector3.UP)

func _follow_camera(delta: float) -> void:
    var target := car.global_position + car.global_transform.basis.z * 8.5 + Vector3.UP * 4.2
    camera.global_position = camera.global_position.lerp(target, min(1.0, delta * 4.0))
    camera.look_at(car.global_position + Vector3.UP * 0.8, Vector3.UP)

func _setup_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18, 18)
    layer.add_child(panel)
    speed_label = Label.new()
    speed_label.text = "سرعت  0 km/h"
    speed_label.add_theme_font_size_override("font_size", 22)
    panel.add_child(speed_label)

    var controls := HBoxContainer.new()
    controls.anchor_left = 0.0
    controls.anchor_top = 1.0
    controls.anchor_right = 1.0
    controls.anchor_bottom = 1.0
    controls.offset_left = 16
    controls.offset_top = -86
    controls.offset_right = -16
    controls.offset_bottom = -14
    controls.alignment = BoxContainer.ALIGNMENT_CENTER
    controls.add_theme_constant_override("separation", 12)
    layer.add_child(controls)

    _add_hold_button(controls, "چپ", "left")
    _add_hold_button(controls, "راست", "right")
    _add_hold_button(controls, "گاز", "gas")
    _add_hold_button(controls, "ترمز", "brake")
    _add_hold_button(controls, "دریفت", "handbrake")

func _add_hold_button(parent: HBoxContainer, caption: String, action: String) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(105, 58)
    button.add_theme_font_size_override("font_size", 18)
    parent.add_child(button)
    match action:
        "left":
            button.button_down.connect(func(): touch_left = true)
            button.button_up.connect(func(): touch_left = false)
        "right":
            button.button_down.connect(func(): touch_right = true)
            button.button_up.connect(func(): touch_right = false)
        "gas":
            button.button_down.connect(func(): touch_gas = true)
            button.button_up.connect(func(): touch_gas = false)
        "brake":
            button.button_down.connect(func(): touch_brake = true)
            button.button_up.connect(func(): touch_brake = false)
        "handbrake":
            button.button_down.connect(func(): touch_handbrake = true)
            button.button_up.connect(func(): touch_handbrake = false)
