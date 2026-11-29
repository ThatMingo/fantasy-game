class_name DayNightCycle
extends Node3D
## Cozy stylized Day/Night lighting, procedural sky, atmospheric fog, and
## lantern/window dusk-to-dawn controller driven by WorldState.
## Tuned for warm golden-peach sunlight, cool-lavender cast shadows, crisp
## soft shadows, and glowing amber lanterns/windows at dusk & night.

@export var auto_advance: bool = true

var sun_light: DirectionalLight3D = null
var world_environment: WorldEnvironment = null
var environment: Environment = null
var sky_material: ProceduralSkyMaterial = null

var lantern_lights: Array[OmniLight3D] = []
var lantern_base_energies: Array[float] = []
var emissive_materials: Array[StandardMaterial3D] = []
var emissive_base_energies: Array[float] = []
var campfire_lights: Array[OmniLight3D] = []
var campfire_base_energies: Array[float] = []

var current_zone_mood_blend: float = 0.0
var target_zone_mood_blend: float = 0.0
var _flicker_time: float = 0.0


func _get_world_state() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("WorldState")
	return null


func _ready() -> void:
	_ensure_rig()
	var ws: Node = _get_world_state()
	var initial_hour: float = float(ws.get("time_of_day")) if ws != null else 9.5
	apply_time_of_day(initial_hour, current_zone_mood_blend)


func _process(delta: float) -> void:
	_ensure_rig()
	_flicker_time += delta
	current_zone_mood_blend = lerpf(current_zone_mood_blend, target_zone_mood_blend, clampf(delta * 2.5, 0.0, 1.0))

	var ws: Node = _get_world_state()
	if ws != null:
		if auto_advance and not bool(ws.get("is_paused")):
			ws.call("advance_time", delta)
		apply_time_of_day(float(ws.get("time_of_day")), current_zone_mood_blend)
	else:
		apply_time_of_day(9.5, current_zone_mood_blend)

	_update_campfire_flicker()


func _ensure_rig() -> void:
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "SunMoonDirectionalLight"
		sun_light.shadow_enabled = true
		sun_light.shadow_bias = 0.025
		sun_light.shadow_normal_bias = 0.85
		sun_light.shadow_blur = 1.35
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.directional_shadow_max_distance = 110.0
		sun_light.directional_shadow_blend_splits = true
		add_child(sun_light)

	if world_environment == null:
		sky_material = ProceduralSkyMaterial.new()
		sky_material.sky_curve = 0.14
		sky_material.ground_curve = 0.08
		sky_material.ground_horizon_color = Color(0.78, 0.68, 0.80)
		sky_material.ground_bottom_color = Color(0.50, 0.44, 0.68)

		var sky: Sky = Sky.new()
		sky.sky_material = sky_material

		environment = Environment.new()
		environment.background_mode = Environment.BG_SKY
		environment.sky = sky
		environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		environment.tonemap_white = 1.25
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		environment.ambient_light_color = Color(0.46, 0.38, 0.76)
		environment.ambient_light_sky_contribution = 0.55
		environment.ambient_light_energy = 0.38
		environment.glow_enabled = true
		environment.glow_intensity = 0.42
		environment.glow_bloom = 0.04
		environment.glow_hdr_threshold = 1.15
		environment.adjustment_enabled = true
		environment.adjustment_saturation = 1.18
		environment.adjustment_contrast = 1.09
		environment.adjustment_brightness = 1.00
		environment.fog_enabled = true
		environment.fog_mode = Environment.FOG_MODE_DEPTH
		environment.fog_depth_begin = 42.0
		environment.fog_depth_end = 155.0
		environment.fog_density = 0.22
		environment.fog_sky_affect = 0.22

		world_environment = WorldEnvironment.new()
		world_environment.name = "WorldEnvironment"
		world_environment.environment = environment
		add_child(world_environment)


func set_time_of_day(hour: float) -> void:
	var wrapped: float = fposmod(hour, 24.0)
	var ws: Node = _get_world_state()
	if ws != null:
		ws.set("time_of_day", wrapped)
	apply_time_of_day(wrapped, current_zone_mood_blend)


func get_time_of_day() -> float:
	var ws: Node = _get_world_state()
	if ws != null:
		return float(ws.get("time_of_day"))
	return 9.5


func get_phase_name(hour: float = -1.0) -> String:
	var h: float = fposmod(hour if hour >= 0.0 else get_time_of_day(), 24.0)
	if h >= 5.5 and h < 7.5:
		return "Dawn"
	if h >= 7.5 and h < 11.0:
		return "Morning"
	if h >= 11.0 and h < 14.5:
		return "Noon"
	if h >= 14.5 and h < 17.5:
		return "Afternoon"
	if h >= 17.5 and h < 19.5:
		return "Dusk"
	return "Night"


func set_target_zone_mood(blend: float) -> void:
	target_zone_mood_blend = clampf(blend, 0.0, 1.0)


func register_lantern(light: OmniLight3D, base_energy: float = -1.0) -> void:
	if light == null or light in lantern_lights:
		return
	var energy: float = base_energy if base_energy > 0.0 else maxf(1.4, light.light_energy)
	lantern_lights.append(light)
	lantern_base_energies.append(energy)


func register_lanterns(lights: Array[OmniLight3D]) -> void:
	for light: OmniLight3D in lights:
		register_lantern(light)


func register_emissive_material(mat: StandardMaterial3D, base_energy: float = -1.0) -> void:
	if mat == null or mat in emissive_materials:
		return
	var energy: float = base_energy if base_energy > 0.0 else maxf(1.5, mat.emission_energy_multiplier)
	emissive_materials.append(mat)
	emissive_base_energies.append(energy)


func register_emissive_materials(mats: Array[StandardMaterial3D]) -> void:
	for mat: StandardMaterial3D in mats:
		register_emissive_material(mat)


func register_campfire_light(light: OmniLight3D, base_energy: float = -1.0) -> void:
	if light == null or light in campfire_lights:
		return
	var energy: float = base_energy if base_energy > 0.0 else maxf(1.5, light.light_energy)
	campfire_lights.append(light)
	campfire_base_energies.append(energy)


func clear_registered_lights() -> void:
	lantern_lights.clear()
	lantern_base_energies.clear()
	emissive_materials.clear()
	emissive_base_energies.clear()
	campfire_lights.clear()
	campfire_base_energies.clear()


func apply_time_of_day(hour: float, zone_mood_blend: float = 0.0) -> void:
	_ensure_rig()
	var h: float = fposmod(hour, 24.0)
	var mood: float = clampf(zone_mood_blend, 0.0, 1.0)
	current_zone_mood_blend = mood

	# 1. Directional sun/moon orientation & warm cozy palette
	# Day runs 05:30 .. 19:30; Night runs 19:30 .. 05:30.
	var sun_color: Color = Color(1.0, 0.94, 0.84)
	var sun_energy: float = 1.20
	var pitch_deg: float = -50.0
	var yaw_deg: float = 35.0

	if h >= 5.5 and h < 19.5:
		var day_t: float = (h - 5.5) / 14.0
		var arch: float = sin(day_t * PI)
		pitch_deg = -lerpf(20.0, 62.0, arch)
		yaw_deg = lerpf(68.0, -56.0, day_t)

		if h < 7.5:
			# Dawn: rose-peach rising into warm sunlit gold
			var t: float = (h - 5.5) / 2.0
			sun_color = Color(1.0, 0.64, 0.48).lerp(Color(1.0, 0.86, 0.66), t)
			sun_energy = lerpf(0.42, 1.18, t)
		elif h < 11.0:
			# Morning: signature cozy sunlit golden-peach plaza light
			var t: float = (h - 7.5) / 3.5
			sun_color = Color(1.0, 0.86, 0.66).lerp(Color(1.0, 0.94, 0.84), t)
			sun_energy = lerpf(1.18, 1.42, t)
		elif h < 14.5:
			# Noon: bright, warm ivory daylight keeping colors vivid
			sun_color = Color(1.0, 0.94, 0.84)
			sun_energy = 1.42
		elif h < 17.5:
			# Afternoon: honey-gold afternoon warmth
			var t: float = (h - 14.5) / 3.0
			sun_color = Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.80, 0.54), t)
			sun_energy = lerpf(1.42, 1.12, t)
		else:
			# Dusk: warm coral-amber sunset into twilight
			var t: float = (h - 17.5) / 2.0
			sun_color = Color(1.0, 0.80, 0.54).lerp(Color(0.98, 0.54, 0.40), clampf(t * 1.15, 0.0, 1.0))
			sun_energy = lerpf(1.12, 0.40, t)
	else:
		# Night moonlight arc (crisp periwinkle-lavender so paths & characters stay readable)
		var night_hour: float = h - 19.5 if h >= 19.5 else h + 4.5
		var night_t: float = clampf(night_hour / 10.0, 0.0, 1.0)
		var moon_arch: float = sin(night_t * PI)
		pitch_deg = -lerpf(30.0, 56.0, moon_arch)
		yaw_deg = lerpf(42.0, -32.0, night_t)
		sun_color = Color(0.58, 0.64, 0.96)
		sun_energy = lerpf(0.28, 0.40, moon_arch)

	# Subtle cool-sage forest tint in deep Sunlit Meadow / Briar Overlook
	var meadow_tint: Color = Color(0.88, 0.95, 0.90) if (h >= 6.0 and h < 19.0) else Color(0.50, 0.60, 0.92)
	sun_light.light_color = sun_color.lerp(meadow_tint, mood * 0.25)
	sun_light.light_energy = sun_energy * lerpf(1.0, 0.92, mood)
	sun_light.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)

	# 2. Sky, cool-lavender shadow ambient, and warm atmospheric fog
	var day_factor: float = _compute_day_factor(h)
	var warm_sky_top: Color = Color(0.30, 0.54, 0.88)
	var warm_sky_horizon: Color = Color(0.96, 0.82, 0.70)
	var warm_ground_horizon: Color = Color(0.76, 0.64, 0.80)
	var warm_ground_bottom: Color = Color(0.40, 0.34, 0.64)
	var warm_shadow_ambient: Color = Color(0.46, 0.38, 0.76)

	var dusk_sky_top: Color = Color(0.30, 0.24, 0.52)
	var dusk_sky_horizon: Color = Color(0.96, 0.60, 0.48)
	var dusk_ground_horizon: Color = Color(0.72, 0.46, 0.62)
	var dusk_ground_bottom: Color = Color(0.36, 0.28, 0.52)
	var dusk_shadow_ambient: Color = Color(0.56, 0.40, 0.70)

	var night_sky_top: Color = Color(0.08, 0.11, 0.25)
	var night_sky_horizon: Color = Color(0.20, 0.24, 0.44)
	var night_ground_horizon: Color = Color(0.18, 0.20, 0.38)
	var night_ground_bottom: Color = Color(0.12, 0.14, 0.30)
	var night_shadow_ambient: Color = Color(0.26, 0.30, 0.58)

	var sky_top: Color = night_sky_top
	var sky_horizon: Color = night_sky_horizon
	var ground_horizon: Color = night_ground_horizon
	var ground_bottom: Color = night_ground_bottom
	var shadow_ambient: Color = night_shadow_ambient

	if h >= 5.5 and h < 8.0:
		var t: float = (h - 5.5) / 2.5
		var t1: float = minf(t * 2.0, 1.0)
		var t2: float = maxf(0.0, t * 2.0 - 1.0)
		sky_top = night_sky_top.lerp(dusk_sky_top, t1).lerp(warm_sky_top, t2)
		sky_horizon = night_sky_horizon.lerp(dusk_sky_horizon, t1).lerp(warm_sky_horizon, t2)
		ground_horizon = night_ground_horizon.lerp(dusk_ground_horizon, t1).lerp(warm_ground_horizon, t2)
		ground_bottom = night_ground_bottom.lerp(dusk_ground_bottom, t1).lerp(warm_ground_bottom, t2)
		shadow_ambient = night_shadow_ambient.lerp(dusk_shadow_ambient, t1).lerp(warm_shadow_ambient, t2)
	elif h >= 8.0 and h < 17.0:
		sky_top = warm_sky_top
		sky_horizon = warm_sky_horizon
		ground_horizon = warm_ground_horizon
		ground_bottom = warm_ground_bottom
		shadow_ambient = warm_shadow_ambient
	elif h >= 17.0 and h < 20.0:
		var t: float = (h - 17.0) / 3.0
		var t1: float = minf(t * 2.0, 1.0)
		var t2: float = maxf(0.0, t * 2.0 - 1.0)
		sky_top = warm_sky_top.lerp(dusk_sky_top, t1).lerp(night_sky_top, t2)
		sky_horizon = warm_sky_horizon.lerp(dusk_sky_horizon, t1).lerp(night_sky_horizon, t2)
		ground_horizon = warm_ground_horizon.lerp(dusk_ground_horizon, t1).lerp(night_ground_horizon, t2)
		ground_bottom = warm_ground_bottom.lerp(dusk_ground_bottom, t1).lerp(night_ground_bottom, t2)
		shadow_ambient = warm_shadow_ambient.lerp(dusk_shadow_ambient, t1).lerp(night_shadow_ambient, t2)

	var meadow_horizon: Color = Color(0.68, 0.80, 0.74).lerp(Color(0.16, 0.22, 0.38), 1.0 - day_factor)
	sky_material.sky_top_color = sky_top.lerp(Color(0.24, 0.42, 0.58), mood * 0.25 * day_factor)
	sky_material.sky_horizon_color = sky_horizon.lerp(meadow_horizon, mood * 0.42)
	sky_material.ground_horizon_color = ground_horizon.lerp(meadow_horizon.darkened(0.08), mood * 0.35)
	sky_material.ground_bottom_color = ground_bottom

	environment.ambient_light_color = shadow_ambient
	environment.ambient_light_energy = lerpf(0.36, 0.38, day_factor)
	environment.glow_bloom = lerpf(0.08, 0.03, day_factor)
	environment.fog_light_color = sky_material.sky_horizon_color.lerp(Color(0.98, 0.86, 0.72), (1.0 - mood) * 0.24 * day_factor)
	environment.fog_depth_begin = lerpf(42.0, 26.0, mood) - (1.0 - day_factor) * 6.0
	environment.fog_depth_end = lerpf(155.0, 95.0, mood)
	environment.fog_density = lerpf(0.20, 0.36, mood) + (1.0 - day_factor) * 0.14

	# 3. Warm glowing amber lanterns & windows at dusk/night
	var lantern_factor: float = compute_lantern_factor(h)
	for i: int in range(lantern_lights.size()):
		var light: OmniLight3D = lantern_lights[i]
		if not is_instance_valid(light):
			continue
		var base_e: float = lantern_base_energies[i]
		var next_e: float = base_e * lantern_factor
		light.light_energy = next_e
		light.visible = next_e > 0.01

	for i: int in range(emissive_materials.size()):
		var mat: StandardMaterial3D = emissive_materials[i]
		if mat == null:
			continue
		var base_e: float = emissive_base_energies[i]
		mat.emission_energy_multiplier = lerpf(0.14, base_e, lantern_factor)


func _update_campfire_flicker() -> void:
	for i: int in range(campfire_lights.size()):
		var light: OmniLight3D = campfire_lights[i]
		if not is_instance_valid(light):
			continue
		var base_e: float = campfire_base_energies[i]
		var wave: float = sin(_flicker_time * 7.5 + float(i) * 1.9) * 0.14 + sin(_flicker_time * 13.0) * 0.08
		light.light_energy = maxf(0.4, base_e + wave)


static func compute_lantern_factor(hour: float) -> float:
	var h: float = fposmod(hour, 24.0)
	if h >= 19.0 or h < 5.75:
		return 1.0
	if h >= 17.0 and h < 19.0:
		return clampf((h - 17.0) / 2.0, 0.0, 1.0)
	if h >= 5.75 and h < 7.25:
		return clampf(1.0 - (h - 5.75) / 1.5, 0.0, 1.0)
	return 0.0


static func _compute_day_factor(hour: float) -> float:
	var h: float = fposmod(hour, 24.0)
	if h >= 7.5 and h <= 17.5:
		return 1.0
	if h >= 5.5 and h < 7.5:
		return (h - 5.5) / 2.0
	if h > 17.5 and h <= 19.5:
		return 1.0 - (h - 17.5) / 2.0
	return 0.0
