class_name DayNightCycle
extends Node3D
## Cozy stylized Day/Night lighting, procedural sky, atmospheric fog, and
## lantern/window dusk-to-dawn controller driven by WorldState.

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
		sun_light.shadow_bias = 0.04
		sun_light.shadow_normal_bias = 1.2
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.directional_shadow_max_distance = 120.0
		sun_light.directional_shadow_blend_splits = true
		add_child(sun_light)

	if world_environment == null:
		sky_material = ProceduralSkyMaterial.new()
		sky_material.ground_horizon_color = Color(0.76, 0.68, 0.58)
		sky_material.ground_bottom_color = Color(0.32, 0.30, 0.28)

		var sky: Sky = Sky.new()
		sky.sky_material = sky_material

		environment = Environment.new()
		environment.background_mode = Environment.BG_SKY
		environment.sky = sky
		environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		environment.tonemap_white = 1.15
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		environment.ambient_light_sky_contribution = 0.62
		environment.ambient_light_energy = 0.58
		environment.glow_enabled = true
		environment.glow_intensity = 0.42
		environment.glow_bloom = 0.12
		environment.glow_hdr_threshold = 1.05
		environment.fog_enabled = true
		environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		environment.fog_density = 0.0045
		environment.fog_sky_affect = 0.30

		world_environment = WorldEnvironment.new()
		world_environment.name = "WorldEnvironment"
		world_environment.environment = environment
		add_child(world_environment)


func set_target_zone_mood(blend: float) -> void:
	target_zone_mood_blend = clampf(blend, 0.0, 1.0)


func register_lantern(light: OmniLight3D, base_energy: float = -1.0) -> void:
	if light == null or light in lantern_lights:
		return
	var energy: float = base_energy if base_energy > 0.0 else maxf(1.2, light.light_energy)
	lantern_lights.append(light)
	lantern_base_energies.append(energy)


func register_lanterns(lights: Array[OmniLight3D]) -> void:
	for light: OmniLight3D in lights:
		register_lantern(light)


func register_emissive_material(mat: StandardMaterial3D, base_energy: float = -1.0) -> void:
	if mat == null or mat in emissive_materials:
		return
	var energy: float = base_energy if base_energy > 0.0 else maxf(1.4, mat.emission_energy_multiplier)
	emissive_materials.append(mat)
	emissive_base_energies.append(energy)


func register_emissive_materials(mats: Array[StandardMaterial3D]) -> void:
	for mat: StandardMaterial3D in mats:
		register_emissive_material(mat)


func register_campfire_light(light: OmniLight3D, base_energy: float = -1.0) -> void:
	if light == null or light in campfire_lights:
		return
	var energy: float = base_energy if base_energy > 0.0 else maxf(1.4, light.light_energy)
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

	# 1. Directional sun/moon orientation & color
	# Day runs 05:30 .. 19:30; Night runs 19:30 .. 05:30.
	var sun_color: Color = Color(1.0, 0.96, 0.88)
	var sun_energy: float = 1.15
	var pitch_deg: float = -52.0
	var yaw_deg: float = 35.0

	if h >= 5.5 and h < 19.5:
		var day_t: float = (h - 5.5) / 14.0 # 0.0 dawn -> 0.5 noon (12.5) -> 1.0 dusk
		var arch: float = sin(day_t * PI)
		pitch_deg = -lerpf(18.0, 64.0, arch)
		yaw_deg = lerpf(72.0, -58.0, day_t)

		if h < 7.5:
			# Dawn: soft rose-peach to warm morning gold
			var t: float = (h - 5.5) / 2.0
			sun_color = Color(1.0, 0.68, 0.50).lerp(Color(1.0, 0.88, 0.70), t)
			sun_energy = lerpf(0.30, 0.92, t)
		elif h < 11.0:
			# Morning: warm golden to crisp noon
			var t: float = (h - 7.5) / 3.5
			sun_color = Color(1.0, 0.88, 0.70).lerp(Color(1.0, 0.96, 0.90), t)
			sun_energy = lerpf(0.92, 1.22, t)
		elif h < 15.0:
			# Midday / Noon: crisp soft daylight keeping material colors vivid
			sun_color = Color(1.0, 0.96, 0.90)
			sun_energy = 1.22
		elif h < 17.5:
			# Afternoon: warm honey sunlight
			var t: float = (h - 15.0) / 2.5
			sun_color = Color(1.0, 0.96, 0.90).lerp(Color(1.0, 0.84, 0.60), t)
			sun_energy = lerpf(1.22, 0.95, t)
		else:
			# Dusk: peachy-amber sunset fading into twilight
			var t: float = (h - 17.5) / 2.0
			sun_color = Color(1.0, 0.84, 0.60).lerp(Color(0.96, 0.58, 0.42), clampf(t * 1.2, 0.0, 1.0))
			sun_energy = lerpf(0.95, 0.34, t)
	else:
		# Night moonlight arc
		var night_hour: float = h - 19.5 if h >= 19.5 else h + 4.5
		var night_t: float = clampf(night_hour / 10.0, 0.0, 1.0)
		var moon_arch: float = sin(night_t * PI)
		pitch_deg = -lerpf(28.0, 56.0, moon_arch)
		yaw_deg = lerpf(42.0, -32.0, night_t)
		sun_color = Color(0.50, 0.60, 0.94)
		sun_energy = lerpf(0.24, 0.34, moon_arch)

	# Subtle mysterious cool-sage tint in deep Sunlit Meadow / Briar Overlook
	var meadow_tint: Color = Color(0.88, 0.94, 0.92) if (h >= 6.0 and h < 19.0) else Color(0.46, 0.56, 0.90)
	sun_light.light_color = sun_color.lerp(meadow_tint, mood * 0.28)
	sun_light.light_energy = sun_energy * lerpf(1.0, 0.90, mood)
	sun_light.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)

	# 2. Sky, ambient, and fog transitions
	var day_factor: float = _compute_day_factor(h)
	var warm_sky_top: Color = Color(0.28, 0.54, 0.86)
	var warm_sky_horizon: Color = Color(0.94, 0.82, 0.68)
	var dusk_sky_top: Color = Color(0.24, 0.22, 0.44)
	var dusk_sky_horizon: Color = Color(0.92, 0.58, 0.44)
	var night_sky_top: Color = Color(0.06, 0.09, 0.20)
	var night_sky_horizon: Color = Color(0.16, 0.22, 0.38)

	var sky_top: Color = night_sky_top
	var sky_horizon: Color = night_sky_horizon
	if h >= 5.5 and h < 8.0:
		var t: float = (h - 5.5) / 2.5
		sky_top = night_sky_top.lerp(dusk_sky_top, minf(t * 2.0, 1.0)).lerp(warm_sky_top, maxf(0.0, t * 2.0 - 1.0))
		sky_horizon = night_sky_horizon.lerp(dusk_sky_horizon, minf(t * 2.0, 1.0)).lerp(warm_sky_horizon, maxf(0.0, t * 2.0 - 1.0))
	elif h >= 8.0 and h < 17.0:
		sky_top = warm_sky_top
		sky_horizon = warm_sky_horizon
	elif h >= 17.0 and h < 20.0:
		var t: float = (h - 17.0) / 3.0
		sky_top = warm_sky_top.lerp(dusk_sky_top, minf(t * 2.0, 1.0)).lerp(night_sky_top, maxf(0.0, t * 2.0 - 1.0))
		sky_horizon = warm_sky_horizon.lerp(dusk_sky_horizon, minf(t * 2.0, 1.0)).lerp(night_sky_horizon, maxf(0.0, t * 2.0 - 1.0))

	# Shift sky/fog subtly toward cool dappled forest mist in Sunlit Meadow
	var meadow_horizon: Color = Color(0.68, 0.78, 0.72).lerp(Color(0.14, 0.20, 0.34), 1.0 - day_factor)
	sky_material.sky_top_color = sky_top.lerp(Color(0.20, 0.36, 0.50), mood * 0.25 * day_factor)
	sky_material.sky_horizon_color = sky_horizon.lerp(meadow_horizon, mood * 0.45)
	sky_material.ground_horizon_color = sky_material.sky_horizon_color.darkened(0.18)

	environment.ambient_light_energy = lerpf(0.38, 0.62, day_factor)
	environment.fog_light_color = sky_material.sky_horizon_color.lerp(Color(0.96, 0.86, 0.72), (1.0 - mood) * 0.25 * day_factor)
	environment.fog_density = lerpf(0.0038, 0.0082, mood) + (1.0 - day_factor) * 0.0020

	# 3. Lantern OmniLight3Ds & emissive window/lantern materials (ON 18:00..06:30, OFF day)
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
		# Keep a gentle warm tint in windows during day, glowing brightly at dusk/night
		mat.emission_energy_multiplier = lerpf(0.08, base_e, lantern_factor)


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
	if h >= 19.25 or h < 5.5:
		return 1.0
	if h >= 17.5 and h < 19.25:
		return clampf((h - 17.5) / 1.75, 0.0, 1.0)
	if h >= 5.5 and h < 7.0:
		return clampf(1.0 - (h - 5.5) / 1.5, 0.0, 1.0)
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
