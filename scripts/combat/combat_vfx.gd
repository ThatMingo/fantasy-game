class_name CombatVFX
extends RefCounted
## Static factory creating restrained, readable low-poly 3D combat effects
## (Sephiria-inspired, clean for 4-player co-op). Auto-fades and frees cleanly.


class VFXBurst extends Node3D:
	var duration: float = 0.35
	var elapsed: float = 0.0
	var start_scale: Vector3 = Vector3.ONE * 0.5
	var end_scale: Vector3 = Vector3.ONE * 1.3
	var spin_speed: float = 0.0
	var rise_speed: float = 0.0
	var materials: Array[StandardMaterial3D] = []
	var base_alphas: Array[float] = []
	var base_energies: Array[float] = []

	func register_material(mat: StandardMaterial3D) -> void:
		materials.append(mat)
		base_alphas.append(mat.albedo_color.a)
		base_energies.append(mat.emission_energy_multiplier)

	func _process(delta: float) -> void:
		elapsed += delta
		var t: float = clampf(elapsed / maxf(0.01, duration), 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - t, 2.0)
		scale = start_scale.lerp(end_scale, ease_out)
		if spin_speed != 0.0:
			rotation.y += spin_speed * delta
		if rise_speed != 0.0:
			position.y += rise_speed * delta

		var fade: float = 1.0 - t
		for i: int in range(materials.size()):
			var mat: StandardMaterial3D = materials[i]
			var c: Color = mat.albedo_color
			c.a = base_alphas[i] * fade
			mat.albedo_color = c
			if mat.emission_enabled:
				mat.emission_energy_multiplier = base_energies[i] * fade

		if elapsed >= duration:
			queue_free()


static func _get_settings_manager() -> Node:
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null("SettingsManager")
	return null


static func _make_vfx_material(color: Color, alpha: float = 0.85, emission_energy: float = 1.4) -> StandardMaterial3D:
	var settings_mgr: Node = _get_settings_manager()
	var allow_flash: bool = bool(settings_mgr.get("flashing_effects")) if settings_mgr != null else true
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if allow_flash and emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_energy
	return mat


static func _attach_vfx(parent: Node, burst: VFXBurst, world_pos: Vector3) -> VFXBurst:
	if parent != null and is_instance_valid(parent):
		parent.add_child(burst)
		if burst.is_inside_tree():
			burst.global_position = world_pos
		else:
			burst.position = world_pos
	else:
		burst.position = world_pos
	return burst


static func spawn_slash_arc(
	parent: Node,
	world_pos: Vector3,
	facing: Vector3,
	color: Color = Color(1.0, 0.90, 0.65),
	radius: float = 1.8
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_SlashArc"
	burst.duration = 0.22
	burst.start_scale = Vector3(0.7, 1.0, 0.7)
	burst.end_scale = Vector3(1.18, 1.0, 1.18)
	burst.spin_speed = 4.5

	var flat: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	burst.rotation.y = atan2(-flat.x, -flat.z)

	var mat: StandardMaterial3D = _make_vfx_material(color, 0.88, 1.45)
	burst.register_material(mat)

	for i: int in range(-3, 4):
		var angle: float = float(i) * 0.28
		var seg: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_box(Vector3(0.32, 0.055, 0.20)),
			mat,
			"ArcSeg_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		seg.position = Vector3(sin(angle) * radius * 0.74, 0.85, -cos(angle) * radius * 0.74)
		seg.rotation.y = -angle
		burst.add_child(seg)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_fire_wave(
	parent: Node,
	world_pos: Vector3,
	facing: Vector3,
	radius: float = 3.2
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_FireWave"
	burst.duration = 0.42
	burst.start_scale = Vector3(0.45, 0.8, 0.45)
	burst.end_scale = Vector3(1.15, 1.25, 1.15)
	burst.rise_speed = 0.45

	var flat: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	burst.rotation.y = atan2(-flat.x, -flat.z)

	var mat: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.48, 0.16), 0.88, 1.65)
	burst.register_material(mat)

	var ring: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(radius * 0.85, radius * 0.95, 0.14, 12),
		mat,
		"FlameRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	ring.position = Vector3(0.0, 0.2, -radius * 0.25)
	burst.add_child(ring)

	for i: int in range(5):
		var angle: float = (float(i) - 2.0) * 0.36
		var plume: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_cone(0.24, 0.75, 5),
			mat,
			"FlamePlume_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		plume.position = Vector3(sin(angle) * radius * 0.65, 0.45, -cos(angle) * radius * 0.65)
		burst.add_child(plume)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_wind_vortex(
	parent: Node,
	world_pos: Vector3,
	radius: float = 3.0
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_WindVortex"
	burst.duration = 0.48
	burst.start_scale = Vector3(0.55, 0.7, 0.55)
	burst.end_scale = Vector3(1.2, 1.1, 1.2)
	burst.spin_speed = 9.0

	var mat: StandardMaterial3D = _make_vfx_material(Color(0.54, 0.94, 0.76), 0.76, 1.25)
	burst.register_material(mat)

	for i: int in range(4):
		var angle: float = float(i) * (TAU * 0.25)
		var blade: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_box(Vector3(radius * 0.65, 0.08, 0.22)),
			mat,
			"WindBlade_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		blade.position = Vector3(cos(angle) * radius * 0.52, 0.5 + float(i % 2) * 0.35, sin(angle) * radius * 0.52)
		blade.rotation.y = -angle + 0.5
		burst.add_child(blade)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_healing_bloom(
	parent: Node,
	world_pos: Vector3,
	radius: float = 4.2
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_HealingBloom"
	burst.duration = 0.75
	burst.start_scale = Vector3(0.65, 0.8, 0.65)
	burst.end_scale = Vector3(1.08, 1.15, 1.08)
	burst.spin_speed = 1.6
	burst.rise_speed = 0.65

	var ring_mat: StandardMaterial3D = _make_vfx_material(Terms.healing_color(), 0.55, 1.15)
	var petal_mat: StandardMaterial3D = _make_vfx_material(Color(0.74, 1.0, 0.76), 0.85, 1.35)
	burst.register_material(ring_mat)
	burst.register_material(petal_mat)

	var disc: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(radius * 0.9, radius * 0.9, 0.05, 16),
		ring_mat,
		"BloomRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	disc.position = Vector3(0.0, 0.08, 0.0)
	burst.add_child(disc)

	for i: int in range(6):
		var angle: float = float(i) * (TAU / 6.0)
		var petal: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_box(Vector3(0.24, 0.06, 0.38)),
			petal_mat,
			"Petal_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		petal.position = Vector3(cos(angle) * radius * 0.58, 0.55, sin(angle) * radius * 0.58)
		petal.rotation.y = -angle
		petal.rotation.x = 0.35
		burst.add_child(petal)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_parry_spark(parent: Node, world_pos: Vector3) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_ParrySpark"
	burst.duration = 0.25
	burst.start_scale = Vector3.ONE * 0.35
	burst.end_scale = Vector3.ONE * 1.25
	burst.spin_speed = 6.0

	var mat: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.92, 0.42), 0.95, 2.2)
	burst.register_material(mat)

	for i: int in range(4):
		var ray: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_box(Vector3(1.15, 0.08, 0.08)),
			mat,
			"Spark_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		ray.rotation.z = float(i) * (PI * 0.25)
		burst.add_child(ray)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_hit_spark(
	parent: Node,
	world_pos: Vector3,
	color: Color = Color.WHITE,
	is_crit: bool = false
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_HitSpark"
	burst.duration = 0.20 if not is_crit else 0.30
	var s: float = 1.38 if is_crit else 0.88
	burst.start_scale = Vector3.ONE * (0.42 * s)
	burst.end_scale = Vector3.ONE * (1.15 * s)
	burst.spin_speed = 5.0 if is_crit else 2.5

	var mat: StandardMaterial3D = _make_vfx_material(color, 0.92, 2.0 if is_crit else 1.25)
	burst.register_material(mat)

	var core: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_sphere(0.22, 6, 4),
		mat,
		"SparkCore",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	burst.add_child(core)

	var ray_count: int = 4 if is_crit else 2
	for i: int in range(ray_count):
		var ray: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_box(Vector3(0.75 if is_crit else 0.48, 0.06, 0.06)),
			mat,
			"SparkRay_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		ray.rotation.z = float(i) * (PI / float(ray_count))
		ray.rotation.y = float(i) * 0.65
		burst.add_child(ray)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_synergy_burst(
	parent: Node,
	world_pos: Vector3,
	synergy_id: String,
	radius: float = 5.0
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_Synergy_" + synergy_id
	burst.duration = 0.65
	burst.start_scale = Vector3(0.45, 0.65, 0.45)
	burst.end_scale = Vector3(1.15, 1.25, 1.15)
	burst.spin_speed = 7.5
	burst.rise_speed = 0.35

	var primary: Color = Color(1.0, 0.56, 0.20)
	var secondary: Color = Color(0.56, 0.94, 0.76)
	match synergy_id:
		"ember_cyclone", "blazing_tempest":
			primary = Color(1.0, 0.50, 0.18)
			secondary = Color(0.58, 0.96, 0.76)
		"seismic_cinder":
			primary = Color(0.96, 0.46, 0.16)
			secondary = Color(0.86, 0.70, 0.42)
		"rime_squall":
			primary = Color(0.55, 0.90, 1.0)
			secondary = Color(0.75, 0.98, 0.88)
		"storm_surge":
			primary = Color(0.38, 0.78, 1.0)
			secondary = Color(1.0, 0.90, 0.32)

	var mat_a: StandardMaterial3D = _make_vfx_material(primary, 0.82, 1.85)
	var mat_b: StandardMaterial3D = _make_vfx_material(secondary, 0.76, 1.45)
	burst.register_material(mat_a)
	burst.register_material(mat_b)

	var outer_ring: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(radius * 0.92, radius, 0.14, 14),
		mat_a,
		"SynergyRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	outer_ring.position = Vector3(0.0, 0.16, 0.0)
	burst.add_child(outer_ring)

	for i: int in range(6):
		var angle: float = float(i) * (TAU / 6.0)
		var pillar: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_cone(0.32, 1.35, 5),
			mat_a if (i % 2 == 0) else mat_b,
			"SynergySpire_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		pillar.position = Vector3(cos(angle) * radius * 0.64, 0.68, sin(angle) * radius * 0.64)
		pillar.rotation.z = 0.18
		burst.add_child(pillar)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_elemental_reaction(
	parent: Node,
	world_pos: Vector3,
	reaction: CombatTypes.ElementalReactionDef
) -> Node3D:
	if reaction == null:
		return null
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_Reaction_" + reaction.id
	burst.duration = 0.55
	burst.start_scale = Vector3(0.45, 0.55, 0.45)
	burst.end_scale = Vector3(1.18, 1.22, 1.18)
	burst.spin_speed = 5.5
	burst.rise_speed = 0.35 if reaction.id == "steam_cloud" else 0.15

	var r_color: Color = reaction.accent_color
	var mat_main: StandardMaterial3D = _make_vfx_material(r_color, 0.80, 1.65)
	var mat_sec: StandardMaterial3D = _make_vfx_material(r_color.lightened(0.25), 0.72, 1.35)
	burst.register_material(mat_main)
	burst.register_material(mat_sec)

	var ring: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(reaction.radius * 0.72, reaction.radius * 0.82, 0.10, 14),
		mat_main,
		"ReactionRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	ring.position = Vector3(0.0, 0.12, 0.0)
	burst.add_child(ring)

	match reaction.id:
		"steam_cloud":
			for i: int in range(5):
				var angle: float = float(i) * (TAU / 5.0)
				var puff: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_sphere(0.48, 7, 5),
					mat_sec,
					"SteamPuff_" + str(i),
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				puff.position = Vector3(cos(angle) * reaction.radius * 0.35, 0.48 + float(i % 2) * 0.28, sin(angle) * reaction.radius * 0.35)
				burst.add_child(puff)
		"electro_surge":
			for i: int in range(6):
				var angle: float = float(i) * (TAU / 6.0)
				var bolt: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_box(Vector3(0.14, 1.15, 0.14)),
					mat_main,
					"SurgeBolt_" + str(i),
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				bolt.position = Vector3(cos(angle) * reaction.radius * 0.45, 0.65, sin(angle) * reaction.radius * 0.45)
				bolt.rotation = Vector3(0.25, angle, 0.30)
				burst.add_child(bolt)
		"shatter_freeze", "brittle_shatter":
			for i: int in range(6):
				var angle: float = float(i) * (TAU / 6.0)
				var shard: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.26, 0.95, 5),
					mat_main if i % 2 == 0 else mat_sec,
					"Shard_" + str(i),
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				shard.position = Vector3(cos(angle) * reaction.radius * 0.48, 0.48, sin(angle) * reaction.radius * 0.48)
				shard.rotation.z = -0.35
				shard.rotation.y = -angle
				burst.add_child(shard)
		_:
			for i: int in range(5):
				var angle: float = float(i) * (TAU / 5.0)
				var plume: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.30, 0.90, 6),
					mat_main if i % 2 == 0 else mat_sec,
					"FlarePlume_" + str(i),
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				plume.position = Vector3(cos(angle) * reaction.radius * 0.50, 0.45, sin(angle) * reaction.radius * 0.50)
				burst.add_child(plume)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_lightning_arc(
	parent: Node,
	from_pos: Vector3,
	to_pos: Vector3,
	color: Color = Color(1.0, 0.90, 0.32)
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_LightningArc"
	burst.duration = 0.24
	burst.start_scale = Vector3.ONE
	burst.end_scale = Vector3(1.05, 1.05, 1.05)

	var mat: StandardMaterial3D = _make_vfx_material(color, 0.92, 2.1)
	burst.register_material(mat)

	var delta_vec: Vector3 = to_pos - from_pos
	var length: float = maxf(0.2, delta_vec.length())
	var mid: Vector3 = (from_pos + to_pos) * 0.5 + Vector3(0.0, 0.75, 0.0)

	var beam: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(0.11, 0.11, length)),
		mat,
		"ArcBeam",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	if delta_vec.length_squared() > 0.001:
		var flat: Vector3 = Vector3(delta_vec.x, 0.0, delta_vec.z)
		if flat.length_squared() > 0.001:
			beam.rotation.y = atan2(-flat.x, -flat.z)
	burst.add_child(beam)

	return _attach_vfx(parent, burst, mid)


static func spawn_heavy_strike(
	parent: Node,
	world_pos: Vector3,
	facing: Vector3,
	color: Color = Color(1.0, 0.84, 0.42),
	radius: float = 2.4
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_HeavyStrike"
	burst.duration = 0.34
	burst.start_scale = Vector3(0.55, 0.9, 0.55)
	burst.end_scale = Vector3(1.22, 1.05, 1.22)

	var flat: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	burst.rotation.y = atan2(-flat.x, -flat.z)

	var mat: StandardMaterial3D = _make_vfx_material(color, 0.88, 1.75)
	burst.register_material(mat)

	var ring: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(radius * 0.72, radius * 0.85, 0.10, 12),
		mat,
		"HeavyImpactRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	ring.position = Vector3(0.0, 0.14, -radius * 0.45)
	burst.add_child(ring)

	var cleave: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(radius * 1.15, 0.12, 0.32)),
		mat,
		"HeavyCleaveBar",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	cleave.position = Vector3(0.0, 0.82, -radius * 0.55)
	burst.add_child(cleave)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_shockwave_ring(
	parent: Node,
	world_pos: Vector3,
	color: Color = Color(0.84, 0.50, 0.96),
	radius: float = 4.2
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_ShockwaveRing"
	burst.duration = 0.45
	burst.start_scale = Vector3(0.25, 1.0, 0.25)
	burst.end_scale = Vector3(1.15, 1.0, 1.15)

	var mat: StandardMaterial3D = _make_vfx_material(color, 0.82, 1.7)
	burst.register_material(mat)

	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = maxf(0.4, radius * 0.78)
	torus.outer_radius = radius
	torus.rings = 18
	torus.ring_segments = 6

	var ring: MeshInstance3D = MeshFactory.make_mesh_instance(
		torus,
		mat,
		"ShockwaveTorus",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	ring.position = Vector3(0.0, 0.18, 0.0)
	ring.scale = Vector3(1.0, 0.35, 1.0)
	burst.add_child(ring)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_hazard_pulse(
	parent: Node,
	world_pos: Vector3,
	color: Color = Color(0.56, 0.84, 0.34),
	radius: float = 2.4
) -> Node3D:
	return spawn_shockwave_ring(parent, world_pos, color, radius)


static func spawn_dodge_puff(
	parent: Node,
	world_pos: Vector3,
	facing: Vector3,
	color: Color = Color(0.94, 0.90, 0.82)
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_DodgePuff"
	burst.duration = 0.26
	burst.start_scale = Vector3.ONE * 0.55
	burst.end_scale = Vector3.ONE * 1.25
	burst.rise_speed = 0.35

	var flat: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	burst.rotation.y = atan2(-flat.x, -flat.z)

	var mat: StandardMaterial3D = _make_vfx_material(color, 0.68, 0.35)
	burst.register_material(mat)

	for i: int in range(3):
		var puff: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.18 - float(i) * 0.025, 6, 4),
			mat,
			"DustPuff_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		puff.position = Vector3((float(i) - 1.0) * 0.22, 0.22 + float(i % 2) * 0.08, 0.22 + float(i) * 0.14)
		burst.add_child(puff)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_defeat_puff(
	parent: Node,
	world_pos: Vector3,
	color: Color = Color(0.88, 0.82, 0.70)
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_DefeatPuff"
	burst.duration = 0.40
	burst.start_scale = Vector3.ONE * 0.50
	burst.end_scale = Vector3.ONE * 1.40
	burst.rise_speed = 0.65
	burst.spin_speed = 2.8

	var mat_puff: StandardMaterial3D = _make_vfx_material(color.lightened(0.25), 0.78, 0.45)
	var mat_star: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.90, 0.46), 0.90, 1.55)
	burst.register_material(mat_puff)
	burst.register_material(mat_star)

	for i: int in range(5):
		var angle: float = float(i) * (TAU / 5.0)
		var puff: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.24, 6, 5),
			mat_puff,
			"DefeatPuff_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		puff.position = Vector3(cos(angle) * 0.36, 0.42 + float(i % 2) * 0.18, sin(angle) * 0.36)
		burst.add_child(puff)

	var star: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_sphere(0.18, 6, 4),
		mat_star,
		"DefeatSparkle",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	star.position = Vector3(0.0, 0.65, 0.0)
	burst.add_child(star)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_telegraph_ring(
	parent: Node,
	world_pos: Vector3,
	color: Color = Color(1.0, 0.46, 0.24),
	radius: float = 2.6,
	duration: float = 0.55
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_TelegraphRing"
	burst.duration = maxf(0.18, duration)
	burst.start_scale = Vector3(0.45, 1.0, 0.45)
	burst.end_scale = Vector3(1.0, 1.0, 1.0)

	var mat: StandardMaterial3D = _make_vfx_material(color, 0.52, 1.25)
	burst.register_material(mat)

	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = maxf(0.35, radius * 0.84)
	torus.outer_radius = radius
	torus.rings = 20
	torus.ring_segments = 6

	var ring: MeshInstance3D = MeshFactory.make_mesh_instance(
		torus,
		mat,
		"TelegraphGroundRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	ring.position = Vector3(0.0, 0.06, 0.0)
	ring.scale = Vector3(1.0, 0.22, 1.0)
	burst.add_child(ring)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_sprint_dust(
	parent: Node,
	world_pos: Vector3,
	facing: Vector3
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_SprintDust"
	burst.duration = 0.22
	burst.start_scale = Vector3.ONE * 0.45
	burst.end_scale = Vector3.ONE * 1.05
	burst.rise_speed = 0.30

	var flat: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	burst.rotation.y = atan2(-flat.x, -flat.z)

	var mat: StandardMaterial3D = _make_vfx_material(Color(0.92, 0.86, 0.74), 0.48, 0.12)
	burst.register_material(mat)

	for i: int in range(2):
		var puff: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.11 - float(i) * 0.02, 5, 4),
			mat,
			"StepDust_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		puff.position = Vector3((float(i) - 0.5) * 0.16, 0.10, 0.18 + float(i) * 0.10)
		burst.add_child(puff)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_level_up_burst(
	parent: Node,
	world_pos: Vector3
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_LevelUp"
	burst.duration = 0.85
	burst.start_scale = Vector3(0.55, 0.65, 0.55)
	burst.end_scale = Vector3(1.25, 1.35, 1.25)
	burst.spin_speed = 3.2
	burst.rise_speed = 0.85

	var mat_gold: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.88, 0.34), 0.90, 1.75)
	var mat_warm: StandardMaterial3D = _make_vfx_material(Color(1.0, 0.96, 0.72), 0.85, 1.45)
	burst.register_material(mat_gold)
	burst.register_material(mat_warm)

	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 0.96
	torus.rings = 18
	torus.ring_segments = 6

	var ring: MeshInstance3D = MeshFactory.make_mesh_instance(
		torus,
		mat_gold,
		"LevelRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	ring.position = Vector3(0.0, 0.12, 0.0)
	ring.scale = Vector3(1.0, 0.25, 1.0)
	burst.add_child(ring)

	for i: int in range(6):
		var angle: float = float(i) * (TAU / 6.0)
		var star: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_cone(0.11, 0.42, 4),
			mat_gold if (i % 2 == 0) else mat_warm,
			"LevelSpark_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		star.position = Vector3(cos(angle) * 0.68, 0.55 + float(i % 2) * 0.22, sin(angle) * 0.68)
		burst.add_child(star)

	return _attach_vfx(parent, burst, world_pos)


static func spawn_celebration_sparkle(
	parent: Node,
	world_pos: Vector3,
	color: Color = Color(1.0, 0.86, 0.36)
) -> Node3D:
	var burst: VFXBurst = VFXBurst.new()
	burst.name = "VFX_CelebrationSparkle"
	burst.duration = 0.62
	burst.start_scale = Vector3.ONE * 0.45
	burst.end_scale = Vector3.ONE * 1.30
	burst.spin_speed = 4.2
	burst.rise_speed = 0.72

	var mat_main: StandardMaterial3D = _make_vfx_material(color, 0.90, 1.65)
	var mat_mint: StandardMaterial3D = _make_vfx_material(Color(0.62, 0.98, 0.78), 0.82, 1.35)
	burst.register_material(mat_main)
	burst.register_material(mat_mint)

	for i: int in range(6):
		var angle: float = float(i) * (TAU / 6.0)
		var spark: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.10, 6, 4),
			mat_main if (i % 2 == 0) else mat_mint,
			"Sparkle_" + str(i),
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		spark.position = Vector3(cos(angle) * 0.52, 0.45 + float(i % 3) * 0.16, sin(angle) * 0.52)
		burst.add_child(spark)

	return _attach_vfx(parent, burst, world_pos)
