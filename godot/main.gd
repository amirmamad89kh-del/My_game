extends Node3D

# AMIR DRIVE 3D — Godot 4.3 standalone Android build.
# The real city and Peugeot 206 GLB files are bundled in res://assets/.

const CITY_PATH := "res://assets/3d-city-downtown-9-high.glb"
const CAR_PATH := "res://assets/peugeot-206(1).glb"
const MAX_SPEED_KMH := 250.0
const ACCELERATION := 23.0
const BRAKE_POWER := 48.0
const ROLLING_DRAG := 5.5
const MAX_STEER := 0.58

var car: CharacterBody3D
var car_visual: Node3D
var camera: Camera3D
var speed_kmh := 0.0
var steering := 0.0
var throttle_pressed := false
var brake_pressed := false
var left_pressed := false
var right_pressed := false
var camera_mode := 0
var gear := 1
var speed_label: Label
var gear_label: Label
var notice_label: Label
var city_root: Node3D
var wheel_nodes: Array[Node3D] = []

func _ready() -> void:
    _setup_environment()
    _load_city()
    _build_road_and_collision()
    _build_car()
    _setup_camera()
    _setup_ui()
    get_viewport().size_changed.connect(_on_viewport_resized)

func _physics_process(delta: float) -> void:
    if not is_instance_valid(car):
        return

    var steer_input := float(right_pressed) - float(left_pressed)
    steering = move_toward(steering, steer_input, delta * 2.8)
    var speed_ratio := clampf(absf(speed_kmh) / MAX_SPEED_KMH, 0.0, 1.0)

    if throttle_pressed:
        speed_kmh = move_toward(speed_kmh, MAX_SPEED_KMH, ACCELERATION * delta)
    else:
        speed_kmh = move_toward(speed_kmh, 0.0, ROLLING_DRAG * delta)
    if brake_pressed:
        speed_kmh = move_toward(speed_kmh, 0.0, BRAKE_POWER * delta)

    var steer_amount := steering * MAX_STEER * (0.35 + speed_ratio * 0.65)
    car.rotate_y(-steer_amount * delta)
    var forward := -car.global_transform.basis.z
    car.velocity.x = forward.x * speed_kmh / 3.6
    car.velocity.z = forward.z * speed_kmh / 3.6
    car.velocity.y -= 22.0 * delta
    car.move_and_slide()

    if car.global_position.y < -4.0:
        car.global_position = Vector3(0, 1, 12)
        car.velocity = Vector3.ZERO
        speed_kmh = 0.0

    _update_camera(delta)
    _update_hud()

func _setup_environment() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    sky.sky_material = ProceduralSkyMaterial.new()
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.62, 0.70, 0.80)
    env.ambient_light_energy = 0.72
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world.environment = env
    add_child(world)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-42, -28, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

func _load_city() -> void:
    if not ResourceLoader.exists(CITY_PATH):
        _show_notice("فایل نقشه شهر پیدا نشد")
        return
    var packed := load(CITY_PATH) as PackedScene
    if packed == null:
        _show_notice("نقشه شهر قابل خواندن نیست")
        return
    city_root = packed.instantiate() as Node3D
    if city_root == null:
        _show_notice("ساختار نقشه نامعتبر است")
        return
    city_root.name = "BundledDowntownCity"
    add_child(city_root)
    # Imported GLB remains at authored scale to preserve the original map.
    city_root.position = Vector3.ZERO

func _build_road_and_collision() -> void:
    var ground := StaticBody3D.new()
    ground.name = "GroundCollision"
    var ground_shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(420, 1, 420)
    ground_shape.shape = box
    ground_shape.position.y = -0.55
    ground.add_child(ground_shape)
    add_child(ground)

    var ground_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(420, 420)
    ground_mesh.mesh = plane
    var grass := StandardMaterial3D.new()
    grass.albedo_color = Color(0.19, 0.29, 0.18)
    grass.roughness = 1.0
    ground_mesh.material_override = grass
    ground_mesh.position.y = -0.58
    add_child(ground_mesh)

    # A compact collision corridor and boundary blocks keep the car on the playable area.
    _add_wall(Vector3(-16, 2, 0), Vector3(1, 4, 220))
    _add_wall(Vector3(16, 2, 0), Vector3(1, 4, 220))
    _add_wall(Vector3(0, 2, -110), Vector3(32, 4, 1))
    _add_wall(Vector3(0, 2, 110), Vector3(32, 4, 1))

func _add_wall(pos: Vector3, size: Vector3) -> void:
    var body := StaticBody3D.new()
    body.position = pos
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    add_child(body)

func _build_car() -> void:
    car = CharacterBody3D.new()
    car.name = "Peugeot206Player"
    car.position = Vector3(0, 1.0, 12)
    car.floor_snap_length = 0.35
    add_child(car)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.85, 1.0, 4.0)
    collision.shape = shape
    collision.position.y = 0.25
    car.add_child(collision)

    if ResourceLoader.exists(CAR_PATH):
        var packed := load(CAR_PATH) as PackedScene
        if packed != null:
            car_visual = packed.instantiate() as Node3D
    if car_visual == null:
        car_visual = _make_fallback_car()
        _show_notice("مدل ۲۰۶ بارگذاری نشد؛ مدل جایگزین فعال شد")
    else:
        car_visual.name = "Peugeot206GLB"
        car_visual.scale = _fit_car_model(car_visual)
    car_visual.position.y = -0.35
    car.add_child(car_visual)

func _fit_car_model(root: Node3D) -> Vector3:
    var meshes := root.find_children("*", "MeshInstance3D", true, false)
    var bounds := AABB()
    var has_bounds := false
    for item in meshes:
        var mesh_instance := item as MeshInstance3D
        if mesh_instance == null or mesh_instance.mesh == null:
            continue
        var local_box := mesh_instance.transform * mesh_instance.get_aabb()
        if not has_bounds:
            bounds = local_box
            has_bounds = true
        else:
            bounds = bounds.merge(local_box)
    if not has_bounds:
        return Vector3.ONE
    var longest := maxf(bounds.size.x, bounds.size.z)
    if longest <= 0.001:
        return Vector3.ONE
    return Vector3.ONE * (4.0 / longest)

func _make_fallback_car() -> Node3D:
    var root := Node3D.new()
    var body := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(1.8, 0.65, 3.7)
    body.mesh = mesh
    var paint := StandardMaterial3D.new()
    paint.albedo_color = Color(0.48, 0.025, 0.075)
    paint.metallic = 0.55
    paint.roughness = 0.28
    body.material_override = paint
    root.add_child(body)
    return root

func _setup_camera() -> void:
    camera = Camera3D.new()
    camera.current = true
    camera.fov = 72.0
    add_child(camera)
    camera.global_position = Vector3(0, 5.2, 20)
    camera.look_at(Vector3(0, 1, 12), Vector3.UP)

func _update_camera(delta: float) -> void:
    if camera_mode == 1:
        var hood_target := car.global_position + Vector3.UP * 1.25 - car.global_transform.basis.z * 0.2
        camera.global_position = camera.global_position.lerp(hood_target, minf(1.0, delta * 6.0))
        camera.look_at(car.global_position - car.global_transform.basis.z * 15.0, Vector3.UP)
    elif camera_mode == 2:
        var cabin_target := car.global_position + Vector3.UP * 1.0 + car.global_transform.basis.x * 0.25
        camera.global_position = camera.global_position.lerp(cabin_target, minf(1.0, delta * 6.0))
        camera.look_at(car.global_position - car.global_transform.basis.z * 12.0, Vector3.UP)
    else:
        var target := car.global_position + car.global_transform.basis.z * 8.5 + Vector3.UP * 4.2
        camera.global_position = camera.global_position.lerp(target, minf(1.0, delta * 4.0))
        camera.look_at(car.global_position + Vector3.UP * 0.8, Vector3.UP)

func _setup_ui() -> void:
    var layer := CanvasLayer.new()
    layer.name = "GameHUD"
    add_child(layer)

    var top := HBoxContainer.new()
    top.anchor_left = 0.0
    top.anchor_right = 1.0
    top.offset_left = 18
    top.offset_top = 14
    top.offset_right = -18
    top.offset_bottom = 66
    top.add_theme_constant_override("separation", 12)
    layer.add_child(top)
    var pause_button := _make_button("منو", Vector2(110, 52))
    pause_button.pressed.connect(_on_pause)
    top.add_child(pause_button)
    var camera_button := _make_button("تغییر دوربین", Vector2(150, 52))
    camera_button.pressed.connect(_on_camera)
    top.add_child(camera_button)

    var speed_panel := PanelContainer.new()
    speed_panel.anchor_left = 0.5
    speed_panel.anchor_right = 0.5
    speed_panel.anchor_top = 1.0
    speed_panel.anchor_bottom = 1.0
    speed_panel.offset_left = -100
    speed_panel.offset_right = 100
    speed_panel.offset_top = -94
    speed_panel.offset_bottom = -12
    layer.add_child(speed_panel)
    var speed_column := VBoxContainer.new()
    speed_column.alignment = BoxContainer.ALIGNMENT_CENTER
    speed_panel.add_child(speed_column)
    speed_label = Label.new()
    speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    speed_label.add_theme_font_size_override("font_size", 25)
    speed_column.add_child(speed_label)
    gear_label = Label.new()
    gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    gear_label.add_theme_font_size_override("font_size", 15)
    speed_column.add_child(gear_label)

    var left_row := HBoxContainer.new()
    left_row.anchor_left = 0.0
    left_row.anchor_top = 1.0
    left_row.anchor_bottom = 1.0
    left_row.offset_left = 18
    left_row.offset_top = -88
    left_row.offset_bottom = -14
    left_row.add_theme_constant_override("separation", 10)
    layer.add_child(left_row)
    _add_hold_button(left_row, "◀", "left")
    _add_hold_button(left_row, "▶", "right")

    var right_column := VBoxContainer.new()
    right_column.anchor_left = 1.0
    right_column.anchor_top = 1.0
    right_column.anchor_bottom = 1.0
    right_column.offset_left = -150
    right_column.offset_top = -154
    right_column.offset_right = -18
    right_column.offset_bottom = -14
    right_column.add_theme_constant_override("separation", 8)
    layer.add_child(right_column)
    _add_hold_button(right_column, "گاز", "gas")
    _add_hold_button(right_column, "ترمز", "brake")

    notice_label = Label.new()
    notice_label.anchor_left = 0.5
    notice_label.anchor_right = 0.5
    notice_label.offset_left = -210
    notice_label.offset_right = 210
    notice_label.offset_top = 76
    notice_label.offset_bottom = 112
    notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    notice_label.add_theme_font_size_override("font_size", 15)
    layer.add_child(notice_label)

func _make_button(caption: String, min_size: Vector2) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = min_size
    button.add_theme_font_size_override("font_size", 17)
    return button

func _add_hold_button(parent: Control, caption: String, action: String) -> void:
    var button := _make_button(caption, Vector2(64, 64))
    button.add_theme_font_size_override("font_size", 20)
    parent.add_child(button)
    button.button_down.connect(func(): _set_control(action, true))
    button.button_up.connect(func(): _set_control(action, false))

func _set_control(action: String, pressed: bool) -> void:
    match action:
        "left": left_pressed = pressed
        "right": right_pressed = pressed
        "gas": throttle_pressed = pressed
        "brake": brake_pressed = pressed

func _update_hud() -> void:
    if speed_label:
        speed_label.text = "%s km/h" % str(int(round(speed_kmh))).pad_zeros(3)
    if gear_label:
        gear = clampi(int(speed_kmh / 48.0) + 1, 1, 5)
        gear_label.text = "دنده %d" % gear

func _show_notice(message: String) -> void:
    if notice_label:
        notice_label.text = message
    else:
        print(message)

func _on_camera() -> void:
    camera_mode = (camera_mode + 1) % 3
    _show_notice(["نمای پشت", "نمای کاپوت", "نمای داخل"][camera_mode])

func _on_pause() -> void:
    throttle_pressed = false
    brake_pressed = false
    left_pressed = false
    right_pressed = false
    get_tree().paused = true
    var dialog := AcceptDialog.new()
    dialog.title = "AMIR DRIVE 3D"
    dialog.dialog_text = "بازی متوقف شد"
    dialog.add_cancel_button("ادامه")
    add_child(dialog)
    dialog.confirmed.connect(func(): get_tree().paused = false)
    dialog.canceled.connect(func(): get_tree().paused = false)
    dialog.popup_centered()

func _on_viewport_resized() -> void:
    if camera:
        camera.current = true
