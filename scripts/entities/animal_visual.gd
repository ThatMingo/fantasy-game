class_name AnimalVisual
extends Node3D
## Stylized low-poly 3D two-head-tall rounded animal character renderer
## with species-distinct features, held weapons, co-op ground ring, and
## procedural fluid animations.

var species: Terms.SpeciesId = Terms.SpeciesId.FOX
var is_slime_mode: bool = false
var is_elite_warden: bool = false
var is_elite_unit: bool = false
var current_weapon_id: String = ""
var current_weapon_category: int = -1

var root_pivot: Node3D = null
var body_pivot: Node3D = null
var head_pivot: Node3D = null
var tail_pivot: Node3D = null
var arm_l_pivot: Node3D = null
var arm_r_pivot: Node3D = null
var leg_l_pivot: Node3D = null
var leg_r_pivot: Node3D = null
var hand_r_mount: Node3D = null
var hand_l_mount: Node3D = null
var weapon_root: Node3D = null
var shield_visual: Node3D = null
var ground_ring: MeshInstance3D = null
var dizzy_pivot: Node3D = null
var telegraph_ring: MeshInstance3D = null

var _fur_material: StandardMaterial3D = null
var _tunic_material: StandardMaterial3D = null
var _accent_material: StandardMaterial3D = null
var _ring_material: StandardMaterial3D = null
var _telegraph_material: StandardMaterial3D = null
var _base_fur_color: Color = Color.WHITE
var _base_tunic_color: Color = Color.WHITE

var _anim_time: float = 0.0
var _attack_timer: float = 0.0
var _attack_duration: float = 0.28
var _attack_combo_step: int = 1
var _dodge_timer: float = 0.0
var _dodge_duration: float = 0.26
var _hurt_timer: float = 0.0
var _wave_timer: float = 0.0
var _telegraph_active: bool = false
var _telegraph_color: Color = Color(1.0, 0.72, 0.22)
var _body_base_y: float = 0.34
var _head_base_y: float = 0.34
var _build_width_scale: float = 1.0
var _build_height_scale: float = 1.0


func _ready() -> void:
	if root_pivot == null:
		setup_species(species)


func setup_species(
	p_species: Terms.SpeciesId,
	p_tunic_color: Color = Color(0.28, 0.44, 0.32),
	p_accent_color: Color = Color(0.95, 0.52, 0.24),
	show_ground_ring: bool = false,
	p_is_elite: bool = false,
	p_is_bandit: bool = false
) -> void:
	species = p_species
	is_slime_mode = false
	is_elite_warden = p_is_elite
	is_elite_unit = p_is_elite
	_clear_children()

	_apply_species_proportions(species, p_is_elite)
	_base_fur_color = _get_species_fur_color(species, p_is_bandit, p_is_elite)
	_base_tunic_color = p_tunic_color

	_fur_material = MeshFactory.make_matte_material(_base_fur_color, 0.86, 0.0)
	_tunic_material = MeshFactory.make_matte_material(_base_tunic_color, 0.88, 0.0)
	_accent_material = MeshFactory.make_matte_material(p_accent_color, 0.78, 0.05)

	root_pivot = Node3D.new()
	root_pivot.name = "RootPivot"
	add_child(root_pivot)

	if show_ground_ring:
		_build_ground_ring(p_accent_color)

	_build_telegraph_ring()

	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0.0, _body_base_y, 0.0)
	body_pivot.scale = Vector3(_build_width_scale, _build_height_scale, _build_width_scale)
	root_pivot.add_child(body_pivot)

	# Compact medieval adventurer tunic & cloak
	var torso_mesh: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_capsule(0.22, 0.42, 10, 4),
		_tunic_material,
		"Torso"
	)
	body_pivot.add_child(torso_mesh)

	var tunic_skirt: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(0.21, 0.26, 0.16, 10),
		_tunic_material,
		"TunicSkirt"
	)
	tunic_skirt.position = Vector3(0.0, -0.10, 0.0)
	body_pivot.add_child(tunic_skirt)

	var belt_mat: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.32, 0.20, 0.12))
	var belt_mesh: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(0.225, 0.225, 0.06, 10),
		belt_mat,
		"Belt"
	)
	belt_mesh.position = Vector3(0.0, -0.03, 0.0)
	body_pivot.add_child(belt_mesh)

	var buckle_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.92, 0.78, 0.34), 0.38, 0.4)
	var buckle: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(0.07, 0.06, 0.04)),
		buckle_mat,
		"BeltBuckle"
	)
	buckle.position = Vector3(0.0, -0.03, -0.22)
	body_pivot.add_child(buckle)

	# Cozy scarf/cape collar
	var scarf_mesh: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(0.20, 0.24, 0.09, 10),
		_accent_material,
		"Scarf"
	)
	scarf_mesh.position = Vector3(0.0, 0.17, 0.0)
	body_pivot.add_child(scarf_mesh)

	var cape_mesh: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(0.26, 0.26, 0.06)),
		_accent_material,
		"Cloak"
	)
	cape_mesh.position = Vector3(0.0, 0.03, 0.21)
	cape_mesh.rotation_degrees = Vector3(10.0, 0.0, 0.0)
	body_pivot.add_child(cape_mesh)

	# Oversized rounded head (two-head-tall proportions)
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, _head_base_y, 0.0)
	body_pivot.add_child(head_pivot)

	var head_mesh: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_sphere(0.31, 12, 8),
		_fur_material,
		"Head"
	)
	head_mesh.scale = Vector3(1.06, 0.96, 1.0)
	head_pivot.add_child(head_mesh)

	_build_face(p_is_bandit)
	_build_species_head_features(species, p_is_elite)
	_build_tail(species)
	_build_limbs()
	_build_dizzy_stars()
	if p_is_elite:
		_build_elite_crown_and_aura()
	if p_is_elite:
		_build_elite_crown_and_aura()

	if not current_weapon_id.is_empty():
		set_weapon(current_weapon_id)


func setup_slime(
	base_color: Color = Color(0.40, 0.72, 0.34),
	leaf_color: Color = Color(0.22, 0.54, 0.24),
	p_is_elite: bool = false
) -> void:
	is_slime_mode = true
	is_elite_warden = false
	is_elite_unit = p_is_elite
	_clear_children()

	_base_fur_color = base_color
	_base_tunic_color = leaf_color
	_fur_material = MeshFactory.make_matte_material(base_color, 0.55, 0.02)
	_tunic_material = MeshFactory.make_foliage_material(leaf_color)
	_accent_material = MeshFactory.make_matte_material(Color(0.86, 0.72, 0.30), 0.7, 0.0)

	root_pivot = Node3D.new()
	root_pivot.name = "RootPivot"
	add_child(root_pivot)

	_build_telegraph_ring()

	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0.0, 0.30, 0.0)
	root_pivot.add_child(body_pivot)

	var slime_dome: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_sphere(0.36, 12, 8),
		_fur_material,
		"SlimeBody"
	)
	slime_dome.scale = Vector3(1.12, 0.85, 1.08)
	body_pivot.add_child(slime_dome)

	var moss_cap: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_sphere(0.28, 10, 6),
		_tunic_material,
		"MossCap"
	)
	moss_cap.position = Vector3(0.0, 0.14, 0.02)
	moss_cap.scale = Vector3(1.0, 0.55, 1.0)
	body_pivot.add_child(moss_cap)

	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.06, -0.04)
	body_pivot.add_child(head_pivot)

	# Leafy sprout tuft on top
	var stem: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(0.025, 0.035, 0.16, 6),
		_tunic_material,
		"LeafStem"
	)
	stem.position = Vector3(0.0, 0.34, 0.04)
	head_pivot.add_child(stem)

	var leaf_l: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(0.14, 0.03, 0.08)),
		_tunic_material,
		"LeafLeft"
	)
	leaf_l.position = Vector3(-0.08, 0.40, 0.04)
	leaf_l.rotation_degrees = Vector3(0.0, 0.0, 22.0)
	head_pivot.add_child(leaf_l)

	var leaf_r: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(0.14, 0.03, 0.08)),
		_tunic_material,
		"LeafRight"
	)
	leaf_r.position = Vector3(0.08, 0.40, 0.04)
	leaf_r.rotation_degrees = Vector3(0.0, 0.0, -22.0)
	head_pivot.add_child(leaf_r)

	# Cute eyes on front of slime
	var eye_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.10, 0.08, 0.10), 0.2, 0.0)
	var shine_mat: StandardMaterial3D = MeshFactory.make_emissive_material(Color.WHITE, 0.8, 0.2)
	for side: int in [-1, 1]:
		var eye: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.05, 8, 6),
			eye_mat,
			"SlimeEye" + str(side)
		)
		eye.position = Vector3(0.13 * float(side), 0.02, -0.32)
		head_pivot.add_child(eye)
		var shine: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.018, 6, 4),
			shine_mat,
			"SlimeEyeShine" + str(side)
		)
		shine.position = Vector3(0.13 * float(side) + 0.015, 0.04, -0.36)
		head_pivot.add_child(shine)

	_build_dizzy_stars()
	if p_is_elite:
		_build_elite_crown_and_aura()


func set_accent_ring(enabled: bool, color: Color = Color(0.95, 0.52, 0.24)) -> void:
	if enabled and ground_ring == null and root_pivot != null:
		_build_ground_ring(color)
	if ground_ring != null:
		ground_ring.visible = enabled
		if _ring_material != null:
			_ring_material.albedo_color = Color(color.r, color.g, color.b, 0.72)
			_ring_material.emission = color


func set_weapon(weapon_id: String) -> void:
	current_weapon_id = weapon_id
	current_weapon_category = -1
	if hand_r_mount == null:
		return
	for child: Node in hand_r_mount.get_children():
		child.queue_free()
	weapon_root = null

	if weapon_id.is_empty() or weapon_id == "none":
		return

	weapon_root = Node3D.new()
	weapon_root.name = "WeaponRoot"
	hand_r_mount.add_child(weapon_root)

	var wood_mat: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.46, 0.30, 0.18))
	var iron_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.70, 0.74, 0.78), 0.35, 0.55)
	var weapon_def: CombatTypes.WeaponDef = CombatTypes.get_weapon(weapon_id)

	if weapon_id == "club" or weapon_id == "enemy_club":
		current_weapon_category = int(Terms.WeaponCategory.GREATSWORD)
		var club_head: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_cylinder(0.08, 0.035, 0.48, 7),
			wood_mat,
			"Club"
		)
		club_head.position = Vector3(0.0, 0.24, 0.0)
		weapon_root.add_child(club_head)
		weapon_root.rotation_degrees = Vector3(-35.0, 0.0, 0.0)
		return

	if weapon_id == "spear" or weapon_id == "enemy_spear":
		current_weapon_category = int(Terms.WeaponCategory.SPEAR)
		_build_weapon_category_mesh(Terms.WeaponCategory.SPEAR, Color(0.76, 0.78, 0.84), false, wood_mat, iron_mat)
		weapon_root.rotation_degrees = Vector3(-35.0, 0.0, 0.0)
		return

	if weapon_def != null:
		current_weapon_category = int(weapon_def.weapon_category)
		var is_emissive: bool = weapon_def.damage_type != Terms.DamageType.PHYSICAL
		_build_weapon_category_mesh(weapon_def.weapon_category, weapon_def.accent_color, is_emissive, wood_mat, iron_mat, weapon_def.id)
	else:
		var fallback_blade: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_box(Vector3(0.06, 0.38, 0.025)),
			iron_mat,
			"DefaultWeapon"
		)
		fallback_blade.position = Vector3(0.0, 0.24, 0.0)
		weapon_root.add_child(fallback_blade)

	# Angle weapon slightly forward so it reads clearly from isometric camera
	weapon_root.rotation_degrees = Vector3(-35.0, 0.0, 0.0)


func get_weapon_category_name() -> String:
	if current_weapon_category < 0:
		return ""
	return Terms.weapon_category_name(current_weapon_category as Terms.WeaponCategory)


func _build_weapon_category_mesh(
	category: Terms.WeaponCategory,
	accent_color: Color,
	is_emissive: bool,
	wood_mat: StandardMaterial3D,
	iron_mat: StandardMaterial3D,
	weapon_id: String = ""
) -> void:
	var cat_node: Node3D = Node3D.new()
	cat_node.name = "WeaponCategory_" + Terms.weapon_category_name(category)
	weapon_root.add_child(cat_node)

	var accent_mat: StandardMaterial3D = (
		MeshFactory.make_emissive_material(accent_color, 1.35, 0.30)
		if is_emissive
		else MeshFactory.make_matte_material(accent_color, 0.45, 0.35)
	)
	var blade_mat: StandardMaterial3D = accent_mat if is_emissive else iron_mat

	match category:
		Terms.WeaponCategory.SWORD:
			var hilt: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.025, 0.025, 0.18, 6),
				wood_mat,
				"SwordHilt"
			)
			hilt.position = Vector3(0.0, 0.05, 0.0)
			cat_node.add_child(hilt)

			var guard: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.18, 0.04, 0.05)),
				wood_mat if weapon_id == "oak_sword" else iron_mat,
				"SwordGuard"
			)
			guard.position = Vector3(0.0, 0.14, 0.0)
			cat_node.add_child(guard)

			var blade: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.075, 0.44, 0.028)),
				blade_mat,
				"SwordBlade"
			)
			blade.position = Vector3(0.0, 0.36, 0.0)
			cat_node.add_child(blade)

		Terms.WeaponCategory.GREATSWORD:
			var grip: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.030, 0.032, 0.28, 6),
				wood_mat,
				"GreatswordGrip"
			)
			grip.position = Vector3(0.0, 0.08, 0.0)
			cat_node.add_child(grip)

			var wide_guard: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.28, 0.055, 0.07)),
				iron_mat,
				"GreatswordGuard"
			)
			wide_guard.position = Vector3(0.0, 0.22, 0.0)
			cat_node.add_child(wide_guard)

			var heavy_blade: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.13, 0.68, 0.038)),
				blade_mat,
				"GreatswordBlade"
			)
			heavy_blade.position = Vector3(0.0, 0.56, 0.0)
			cat_node.add_child(heavy_blade)

		Terms.WeaponCategory.DAGGER:
			var d_hilt: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.020, 0.020, 0.12, 6),
				wood_mat,
				"DaggerHilt"
			)
			d_hilt.position = Vector3(0.0, 0.03, 0.0)
			cat_node.add_child(d_hilt)

			var d_guard: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.11, 0.028, 0.04)),
				iron_mat,
				"DaggerGuard"
			)
			d_guard.position = Vector3(0.0, 0.09, 0.0)
			cat_node.add_child(d_guard)

			var d_blade: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.042, 0.28, 4),
				blade_mat,
				"DaggerBlade"
			)
			d_blade.position = Vector3(0.0, 0.23, 0.0)
			cat_node.add_child(d_blade)

		Terms.WeaponCategory.SPEAR:
			var shaft: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.024, 0.024, 0.92, 6),
				wood_mat,
				"SpearShaft"
			)
			shaft.position = Vector3(0.0, 0.26, 0.0)
			cat_node.add_child(shaft)

			var collar: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.038, 0.038, 0.06, 6),
				accent_mat,
				"SpearCollar"
			)
			collar.position = Vector3(0.0, 0.68, 0.0)
			cat_node.add_child(collar)

			var tip: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.065, 0.24, 6),
				blade_mat,
				"SpearTip"
			)
			tip.position = Vector3(0.0, 0.82, 0.0)
			cat_node.add_child(tip)

		Terms.WeaponCategory.BOW:
			var limb_mat: StandardMaterial3D = accent_mat if weapon_id == "frost_longbow" else wood_mat
			var bow_arc: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.04, 0.56, 0.04)),
				limb_mat,
				"BowLimbs"
			)
			bow_arc.position = Vector3(0.0, 0.16, -0.06)
			cat_node.add_child(bow_arc)

			var tip_top: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.035, 0.14, 0.035)),
				limb_mat,
				"BowTipTop"
			)
			tip_top.position = Vector3(0.0, 0.45, -0.02)
			tip_top.rotation_degrees = Vector3(32.0, 0.0, 0.0)
			cat_node.add_child(tip_top)

			var tip_bot: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.035, 0.14, 0.035)),
				limb_mat,
				"BowTipBot"
			)
			tip_bot.position = Vector3(0.0, -0.13, -0.02)
			tip_bot.rotation_degrees = Vector3(-32.0, 0.0, 0.0)
			cat_node.add_child(tip_bot)

			var string_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.90, 0.86, 0.76), 0.7, 0.0)
			var bowstring: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.008, 0.008, 0.58, 4),
				string_mat,
				"Bowstring"
			)
			bowstring.position = Vector3(0.0, 0.16, 0.02)
			cat_node.add_child(bowstring)

		Terms.WeaponCategory.CROSSBOW:
			var stock: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.06, 0.07, 0.42)),
				wood_mat,
				"CrossbowStock"
			)
			stock.position = Vector3(0.0, 0.08, -0.10)
			stock.rotation_degrees = Vector3(35.0, 0.0, 0.0)
			cat_node.add_child(stock)

			var prod: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.42, 0.035, 0.045)),
				iron_mat,
				"CrossbowProd"
			)
			prod.position = Vector3(0.0, 0.19, -0.24)
			cat_node.add_child(prod)

			var bolt: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.026, 0.24, 4),
				iron_mat,
				"CrossbowBolt"
			)
			bolt.position = Vector3(0.0, 0.20, -0.26)
			bolt.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
			cat_node.add_child(bolt)

		Terms.WeaponCategory.STAFF:
			var s_shaft: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.026, 0.030, 0.86, 6),
				wood_mat,
				"StaffShaft"
			)
			s_shaft.position = Vector3(0.0, 0.25, 0.0)
			cat_node.add_child(s_shaft)

			var orb: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_sphere(0.088, 8, 6),
				accent_mat,
				"StaffOrb"
			)
			orb.position = Vector3(0.0, 0.72, 0.0)
			cat_node.add_child(orb)

		Terms.WeaponCategory.WAND:
			var w_handle: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.018, 0.024, 0.36, 6),
				wood_mat,
				"WandShaft"
			)
			w_handle.position = Vector3(0.0, 0.14, 0.0)
			cat_node.add_child(w_handle)

			var w_crystal: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.045, 0.14, 5),
				accent_mat,
				"WandCrystal"
			)
			w_crystal.position = Vector3(0.0, 0.38, 0.0)
			cat_node.add_child(w_crystal)

		Terms.WeaponCategory.GRIMOIRE:
			var cover_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.24, 0.20, 0.34), 0.72, 0.15)
			var page_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.94, 0.90, 0.80), 0.88, 0.0)
			var cover: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.24, 0.28, 0.06)),
				cover_mat,
				"GrimoireCover"
			)
			cover.position = Vector3(0.0, 0.12, -0.06)
			cat_node.add_child(cover)

			var pages: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.20, 0.24, 0.075)),
				page_mat,
				"GrimoirePages"
			)
			pages.position = Vector3(0.01, 0.12, -0.06)
			cat_node.add_child(pages)

			var sigil: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.10, 0.10, 0.085)),
				accent_mat,
				"GrimoireSigil"
			)
			sigil.position = Vector3(0.0, 0.12, -0.06)
			sigil.rotation_degrees = Vector3(0.0, 0.0, 45.0)
			cat_node.add_child(sigil)


func play_attack(combo_step: int = 1) -> void:
	_attack_combo_step = clampi(combo_step, 1, 3)
	_attack_duration = 0.28
	_attack_timer = _attack_duration


func play_heavy_attack() -> void:
	_attack_combo_step = 4
	_attack_duration = 0.42
	_attack_timer = _attack_duration


func play_dodge() -> void:
	_dodge_timer = _dodge_duration


func play_hurt() -> void:
	_hurt_timer = 0.22


func play_interact_wave() -> void:
	_wave_timer = 0.75


func set_telegraph(active: bool, color: Color = Color(1.0, 0.72, 0.22)) -> void:
	_telegraph_active = active
	_telegraph_color = color
	if telegraph_ring != null:
		telegraph_ring.visible = active
		if _telegraph_material != null:
			_telegraph_material.albedo_color = Color(color.r, color.g, color.b, 0.75)
			_telegraph_material.emission = color


func update_animation(delta: float, state: Dictionary) -> void:
	if root_pivot == null or body_pivot == null:
		return

	_anim_time += delta
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_dodge_timer = maxf(0.0, _dodge_timer - delta)
	_hurt_timer = maxf(0.0, _hurt_timer - delta)
	_wave_timer = maxf(0.0, _wave_timer - delta)

	var speed_ratio: float = float(state.get("speed_ratio", 0.0))
	var is_sprinting: bool = bool(state.get("is_sprinting", false))
	var is_blocking: bool = bool(state.get("is_blocking", false))
	var is_downed: bool = bool(state.get("is_downed", false))
	var is_confused: bool = bool(state.get("is_confused", false))

	# Hurt flash (respecting SettingsManager.flashing_effects)
	_update_hurt_tint()

	if dizzy_pivot != null:
		dizzy_pivot.visible = is_downed or is_confused
		if is_downed or is_confused:
			dizzy_pivot.rotation.y += delta * 3.8

	if is_downed:
		root_pivot.position = Vector3(0.0, 0.14, 0.0)
		root_pivot.rotation_degrees = Vector3(72.0, 0.0, 14.0)
		root_pivot.scale = Vector3(1.05, 0.92, 1.05)
		body_pivot.position.y = _body_base_y
		if head_pivot != null:
			head_pivot.rotation_degrees = Vector3(12.0, sin(_anim_time * 3.2) * 14.0, 0.0)
		if arm_l_pivot != null:
			arm_l_pivot.rotation_degrees = Vector3(20.0, 0.0, -35.0)
		if arm_r_pivot != null:
			arm_r_pivot.rotation_degrees = Vector3(20.0, 0.0, 35.0)
		return

	# Dodge squash-dash roll
	if _dodge_timer > 0.0:
		var t: float = 1.0 - (_dodge_timer / _dodge_duration)
		var squash_arc: float = sin(t * PI)
		root_pivot.position = Vector3(0.0, squash_arc * 0.16, 0.0)
		root_pivot.rotation_degrees = Vector3(-t * 360.0, 0.0, 0.0)
		root_pivot.scale = Vector3(1.0 + squash_arc * 0.16, 1.0 - squash_arc * 0.22, 1.0 + squash_arc * 0.16)
		return

	root_pivot.position = Vector3.ZERO
	root_pivot.rotation_degrees = Vector3.ZERO
	root_pivot.scale = Vector3.ONE

	# Idle breathing vs walk/sprint bob
	var move_freq: float = 13.0 if is_sprinting else 9.0
	var move_amp: float = clampf(speed_ratio, 0.0, 1.5)
	var bob_y: float = abs(sin(_anim_time * move_freq)) * 0.085 * move_amp
	var idle_breath: float = sin(_anim_time * 2.6) * 0.02
	body_pivot.position.y = _body_base_y + bob_y + idle_breath
	var forward_lean: float = -14.0 * clampf(move_amp, 0.0, 1.3)
	if _telegraph_active:
		forward_lean = 16.0
		var pulse: float = 1.0 + sin(_anim_time * 18.0) * 0.08
		root_pivot.scale = Vector3(pulse, 1.0 / pulse, pulse)
	body_pivot.rotation_degrees = Vector3(forward_lean, 0.0, 0.0)

	if is_slime_mode:
		var squash: float = 1.0 + sin(_anim_time * (8.5 if move_amp > 0.1 else 3.2)) * (0.14 if move_amp > 0.1 else 0.04)
		body_pivot.scale = Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash))
		if _attack_timer > 0.0:
			var lunge_t: float = sin((1.0 - _attack_timer / _attack_duration) * PI)
			body_pivot.position.z = -lunge_t * 0.30
			body_pivot.position.y += lunge_t * 0.22
		else:
			body_pivot.position.z = 0.0
		return

	# Limb swings
	var limb_swing: float = sin(_anim_time * move_freq) * 34.0 * clampf(move_amp, 0.0, 1.2)
	if leg_l_pivot != null:
		leg_l_pivot.rotation_degrees = Vector3(limb_swing, 0.0, 0.0)
	if leg_r_pivot != null:
		leg_r_pivot.rotation_degrees = Vector3(-limb_swing, 0.0, 0.0)

	if tail_pivot != null:
		tail_pivot.rotation_degrees = Vector3(-18.0, sin(_anim_time * 5.0) * 16.0, 0.0)

	if head_pivot != null:
		var nod: float = sin(_anim_time * 2.6) * 3.0
		head_pivot.rotation_degrees = Vector3(nod - forward_lean * 0.4, 0.0, 0.0)

	# Block stance
	if shield_visual != null:
		shield_visual.visible = is_blocking

	if is_blocking:
		if arm_l_pivot != null:
			arm_l_pivot.rotation_degrees = Vector3(-68.0, 38.0, -18.0)
		if arm_r_pivot != null:
			arm_r_pivot.rotation_degrees = Vector3(-35.0, -15.0, 12.0)
		body_pivot.position.y -= 0.05
		return

	# Wave animation (NPC greeting)
	if _wave_timer > 0.0 and arm_l_pivot != null:
		arm_l_pivot.rotation_degrees = Vector3(-115.0, 0.0, sin(_anim_time * 14.0) * 24.0 - 20.0)
	elif arm_l_pivot != null:
		arm_l_pivot.rotation_degrees = Vector3(-limb_swing * 0.85, 0.0, -8.0)

	# Attack 3-hit swing / thrust
	if _attack_timer > 0.0 and arm_r_pivot != null:
		var prog: float = 1.0 - (_attack_timer / _attack_duration)
		var swing_curve: float = sin(prog * PI)
		match _attack_combo_step:
			1:
				arm_r_pivot.rotation_degrees = Vector3(-65.0 * swing_curve, lerpf(-60.0, 75.0, prog), 25.0)
				body_pivot.rotation_degrees.y = lerpf(-18.0, 22.0, prog)
			2:
				arm_r_pivot.rotation_degrees = Vector3(-75.0 * swing_curve, lerpf(70.0, -70.0, prog), -20.0)
				body_pivot.rotation_degrees.y = lerpf(20.0, -20.0, prog)
			3:
				arm_r_pivot.rotation_degrees = Vector3(lerpf(-135.0, 25.0, prog), 0.0, 0.0)
				body_pivot.rotation_degrees.x = -18.0 * swing_curve
			_:
				arm_r_pivot.rotation_degrees = Vector3(lerpf(-155.0, 38.0, prog), lerpf(-35.0, 35.0, prog), 15.0)
				body_pivot.rotation_degrees.x = -26.0 * swing_curve
	elif arm_r_pivot != null:
		if _telegraph_active:
			arm_r_pivot.rotation_degrees = Vector3(-125.0, 0.0, 20.0)
		else:
			arm_r_pivot.rotation_degrees = Vector3(limb_swing * 0.85, 0.0, 8.0)


func _update_hurt_tint() -> void:
	if _fur_material == null:
		return
	if _hurt_timer > 0.0:
		if SettingsManager.flashing_effects:
			_fur_material.albedo_color = _base_fur_color.lerp(Color(1.0, 0.42, 0.36), 0.65)
		else:
			_fur_material.albedo_color = _base_fur_color.darkened(0.2)
		if body_pivot != null:
			body_pivot.rotation_degrees.x += 12.0
	elif _telegraph_active and SettingsManager.flashing_effects:
		var t_mix: float = 0.35 + 0.25 * sin(_anim_time * 20.0)
		_fur_material.albedo_color = _base_fur_color.lerp(_telegraph_color, t_mix)
	else:
		_fur_material.albedo_color = _base_fur_color


func _apply_species_proportions(p_species: Terms.SpeciesId, p_is_elite: bool) -> void:
	_build_width_scale = 1.0
	_build_height_scale = 1.0
	match p_species:
		Terms.SpeciesId.BEAR:
			_build_width_scale = 1.15
			_build_height_scale = 1.04
		Terms.SpeciesId.BADGER:
			_build_width_scale = 1.10
			_build_height_scale = 0.96
		Terms.SpeciesId.RABBIT:
			_build_width_scale = 0.92
			_build_height_scale = 1.02
		Terms.SpeciesId.CAT:
			_build_width_scale = 0.94
			_build_height_scale = 1.00
		Terms.SpeciesId.OWL:
			_build_width_scale = 1.08
			_build_height_scale = 0.98
		Terms.SpeciesId.BOAR:
			_build_width_scale = 1.18
			_build_height_scale = 1.02
		Terms.SpeciesId.STAG:
			_build_width_scale = 1.04
			_build_height_scale = 1.16 if p_is_elite else 1.08
		Terms.SpeciesId.FOX:
			_build_width_scale = 0.98
			_build_height_scale = 1.00
	_body_base_y = 0.34 * _build_height_scale
	_head_base_y = 0.34


func _get_species_fur_color(p_species: Terms.SpeciesId, p_is_bandit: bool, p_is_elite: bool) -> Color:
	if p_is_bandit:
		return Color(0.54, 0.44, 0.38)
	if p_is_elite and p_species == Terms.SpeciesId.STAG:
		return Color(0.42, 0.34, 0.26)
	return Terms.species_default_color(p_species)


func _build_face(p_is_bandit: bool) -> void:
	var eye_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.09, 0.08, 0.11), 0.18, 0.0)
	var shine_mat: StandardMaterial3D = MeshFactory.make_emissive_material(Color.WHITE, 0.9, 0.1)
	var blush_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.96, 0.56, 0.56), 0.85, 0.0)
	var cream_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.95, 0.90, 0.82), 0.85, 0.0)
	var nose_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.14, 0.10, 0.10), 0.4, 0.0)

	for side: int in [-1, 1]:
		var eye: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.044, 8, 6),
			eye_mat,
			"Eye" + str(side)
		)
		eye.position = Vector3(0.115 * float(side), 0.03, -0.275)
		head_pivot.add_child(eye)

		var shine: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.015, 6, 4),
			shine_mat,
			"EyeShine" + str(side)
		)
		shine.position = Vector3(0.115 * float(side) + 0.014, 0.045, -0.312)
		head_pivot.add_child(shine)

		if not p_is_bandit:
			var blush: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_sphere(0.038, 6, 4),
				blush_mat,
				"Blush" + str(side)
			)
			blush.scale = Vector3(1.2, 0.65, 0.4)
			blush.position = Vector3(0.17 * float(side), -0.045, -0.255)
			head_pivot.add_child(blush)

	if p_is_bandit:
		var mask_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.18, 0.16, 0.22), 0.85, 0.0)
		var mask: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_box(Vector3(0.36, 0.10, 0.12)),
			mask_mat,
			"BanditMask"
		)
		mask.position = Vector3(0.0, 0.03, -0.25)
		head_pivot.add_child(mask)

	if species == Terms.SpeciesId.OWL:
		var beak_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.94, 0.70, 0.24), 0.65, 0.0)
		var beak: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_cone(0.055, 0.12, 6),
			beak_mat,
			"OwlBeak"
		)
		beak.position = Vector3(0.0, -0.03, -0.32)
		beak.rotation_degrees = Vector3(-95.0, 0.0, 0.0)
		head_pivot.add_child(beak)
	else:
		var snout: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.095, 8, 6),
			cream_mat,
			"Snout"
		)
		snout.scale = Vector3(1.15, 0.78, 1.05)
		snout.position = Vector3(0.0, -0.065, -0.275)
		head_pivot.add_child(snout)

		var nose: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.032, 6, 4),
			nose_mat,
			"Nose"
		)
		nose.position = Vector3(0.0, -0.035, -0.365)
		head_pivot.add_child(nose)


func _build_species_head_features(p_species: Terms.SpeciesId, p_is_elite: bool) -> void:
	var cream_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.96, 0.90, 0.82), 0.85, 0.0)
	var dark_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.18, 0.16, 0.18), 0.85, 0.0)

	match p_species:
		Terms.SpeciesId.FOX:
			for side: int in [-1, 1]:
				var ear: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.095, 0.24, 6),
					_fur_material,
					"FoxEar" + str(side)
				)
				ear.position = Vector3(0.19 * float(side), 0.28, 0.0)
				ear.rotation_degrees = Vector3(0.0, 0.0, -18.0 * float(side))
				head_pivot.add_child(ear)
				var inner: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.055, 0.14, 5),
					cream_mat,
					"FoxInnerEar" + str(side)
				)
				inner.position = Vector3(0.19 * float(side), 0.25, -0.04)
				inner.rotation_degrees = Vector3(0.0, 0.0, -18.0 * float(side))
				head_pivot.add_child(inner)
		Terms.SpeciesId.CAT:
			for side: int in [-1, 1]:
				var ear: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.085, 0.18, 5),
					_fur_material,
					"CatEar" + str(side)
				)
				ear.position = Vector3(0.18 * float(side), 0.27, -0.02)
				ear.rotation_degrees = Vector3(0.0, 0.0, -22.0 * float(side))
				head_pivot.add_child(ear)
		Terms.SpeciesId.BEAR:
			for side: int in [-1, 1]:
				var ear: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_sphere(0.09, 8, 6),
					_fur_material,
					"BearEar" + str(side)
				)
				ear.position = Vector3(0.23 * float(side), 0.24, 0.0)
				head_pivot.add_child(ear)
		Terms.SpeciesId.RABBIT:
			for side: int in [-1, 1]:
				var ear: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_capsule(0.058, 0.34, 8, 4),
					_fur_material,
					"RabbitEar" + str(side)
				)
				var tilt_z: float = -8.0 if side < 0 else 18.0
				var tilt_x: float = 0.0 if side < 0 else -12.0
				ear.position = Vector3(0.13 * float(side), 0.38, 0.02)
				ear.rotation_degrees = Vector3(tilt_x, 0.0, tilt_z)
				head_pivot.add_child(ear)
		Terms.SpeciesId.BADGER:
			for side: int in [-1, 1]:
				var ear: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_sphere(0.072, 8, 6),
					dark_mat,
					"BadgerEar" + str(side)
				)
				ear.position = Vector3(0.22 * float(side), 0.22, 0.0)
				head_pivot.add_child(ear)
				var stripe: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_box(Vector3(0.075, 0.18, 0.06)),
					dark_mat,
					"BadgerStripe" + str(side)
				)
				stripe.position = Vector3(0.12 * float(side), 0.05, -0.25)
				head_pivot.add_child(stripe)
		Terms.SpeciesId.OWL:
			for side: int in [-1, 1]:
				var tuft: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.065, 0.15, 5),
					_fur_material,
					"OwlTuft" + str(side)
				)
				tuft.position = Vector3(0.20 * float(side), 0.25, 0.0)
				tuft.rotation_degrees = Vector3(0.0, 0.0, -32.0 * float(side))
				head_pivot.add_child(tuft)
		Terms.SpeciesId.BOAR:
			for side: int in [-1, 1]:
				var ear: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.065, 0.14, 5),
					_fur_material,
					"BoarEar" + str(side)
				)
				ear.position = Vector3(0.22 * float(side), 0.22, 0.02)
				ear.rotation_degrees = Vector3(0.0, 0.0, -35.0 * float(side))
				head_pivot.add_child(ear)
				var tusk: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.028, 0.12, 5),
					cream_mat,
					"BoarTusk" + str(side)
				)
				tusk.position = Vector3(0.08 * float(side), -0.08, -0.34)
				tusk.rotation_degrees = Vector3(-25.0, 0.0, 14.0 * float(side))
				head_pivot.add_child(tusk)
			var mane: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.08, 0.14, 0.26)),
				dark_mat,
				"BoarMane"
			)
			mane.position = Vector3(0.0, 0.28, 0.06)
			head_pivot.add_child(mane)
		Terms.SpeciesId.STAG:
			var antler_mat: StandardMaterial3D = (
				MeshFactory.make_emissive_material(Color(0.36, 0.92, 0.56), 1.6, 0.35)
				if p_is_elite
				else MeshFactory.make_wood_material(Color(0.58, 0.44, 0.30))
			)
			for side: int in [-1, 1]:
				var ear: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.06, 0.16, 5),
					_fur_material,
					"StagEar" + str(side)
				)
				ear.position = Vector3(0.23 * float(side), 0.18, 0.04)
				ear.rotation_degrees = Vector3(0.0, 0.0, -55.0 * float(side))
				head_pivot.add_child(ear)

				var main_horn: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cylinder(0.024, 0.036, 0.36, 6),
					antler_mat,
					"AntlerMain" + str(side)
				)
				main_horn.position = Vector3(0.16 * float(side), 0.38, 0.02)
				main_horn.rotation_degrees = Vector3(0.0, 0.0, -24.0 * float(side))
				head_pivot.add_child(main_horn)

				var prong: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cylinder(0.016, 0.024, 0.18, 5),
					antler_mat,
					"AntlerProng" + str(side)
				)
				prong.position = Vector3(0.24 * float(side), 0.44, -0.04)
				prong.rotation_degrees = Vector3(-25.0, 0.0, -45.0 * float(side))
				head_pivot.add_child(prong)


func _build_tail(p_species: Terms.SpeciesId) -> void:
	tail_pivot = Node3D.new()
	tail_pivot.name = "TailPivot"
	tail_pivot.position = Vector3(0.0, -0.10, 0.21)
	body_pivot.add_child(tail_pivot)

	var cream_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.96, 0.91, 0.84), 0.85, 0.0)
	match p_species:
		Terms.SpeciesId.FOX:
			var tail: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_capsule(0.085, 0.30, 8, 4),
				_fur_material,
				"FoxTail"
			)
			tail.position = Vector3(0.0, 0.06, 0.12)
			tail.rotation_degrees = Vector3(58.0, 0.0, 0.0)
			tail_pivot.add_child(tail)
			var tip: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_sphere(0.08, 8, 6),
				cream_mat,
				"FoxTailTip"
			)
			tip.position = Vector3(0.0, 0.14, 0.24)
			tail_pivot.add_child(tip)
		Terms.SpeciesId.CAT:
			var cat_tail: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_capsule(0.036, 0.34, 6, 4),
				_fur_material,
				"CatTail"
			)
			cat_tail.position = Vector3(0.0, 0.12, 0.11)
			cat_tail.rotation_degrees = Vector3(35.0, 0.0, 0.0)
			tail_pivot.add_child(cat_tail)
		Terms.SpeciesId.RABBIT, Terms.SpeciesId.BEAR, Terms.SpeciesId.STAG:
			var pom: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_sphere(0.075, 8, 6),
				cream_mat if p_species == Terms.SpeciesId.RABBIT else _fur_material,
				"PomTail"
			)
			pom.position = Vector3(0.0, 0.02, 0.06)
			tail_pivot.add_child(pom)
		_:
			var short_tail: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.055, 0.16, 6),
				_fur_material,
				"ShortTail"
			)
			short_tail.position = Vector3(0.0, 0.03, 0.07)
			short_tail.rotation_degrees = Vector3(75.0, 0.0, 0.0)
			tail_pivot.add_child(short_tail)


func _build_limbs() -> void:
	var boot_mat: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.30, 0.20, 0.14))

	arm_l_pivot = Node3D.new()
	arm_l_pivot.name = "ArmLPivot"
	arm_l_pivot.position = Vector3(-0.24, 0.12, 0.0)
	body_pivot.add_child(arm_l_pivot)

	var arm_l: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_capsule(0.06, 0.20, 6, 4),
		_fur_material,
		"ArmL"
	)
	arm_l.position = Vector3(0.0, -0.09, 0.0)
	arm_l_pivot.add_child(arm_l)

	hand_l_mount = Node3D.new()
	hand_l_mount.name = "HandLMount"
	hand_l_mount.position = Vector3(0.0, -0.18, -0.05)
	arm_l_pivot.add_child(hand_l_mount)

	# Stylized buckler shown while blocking
	shield_visual = Node3D.new()
	shield_visual.name = "ShieldVisual"
	shield_visual.visible = false
	hand_l_mount.add_child(shield_visual)
	var shield_plate: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_cylinder(0.16, 0.16, 0.04, 8),
		MeshFactory.make_wood_material(Color(0.56, 0.40, 0.24)),
		"ShieldPlate"
	)
	shield_plate.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	shield_visual.add_child(shield_plate)

	arm_r_pivot = Node3D.new()
	arm_r_pivot.name = "ArmRPivot"
	arm_r_pivot.position = Vector3(0.24, 0.12, 0.0)
	body_pivot.add_child(arm_r_pivot)

	var arm_r: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_capsule(0.06, 0.20, 6, 4),
		_fur_material,
		"ArmR"
	)
	arm_r.position = Vector3(0.0, -0.09, 0.0)
	arm_r_pivot.add_child(arm_r)

	hand_r_mount = Node3D.new()
	hand_r_mount.name = "HandRMount"
	hand_r_mount.position = Vector3(0.0, -0.18, -0.05)
	arm_r_pivot.add_child(hand_r_mount)

	leg_l_pivot = Node3D.new()
	leg_l_pivot.name = "LegLPivot"
	leg_l_pivot.position = Vector3(-0.10, -0.18, 0.0)
	body_pivot.add_child(leg_l_pivot)

	var leg_l: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_capsule(0.065, 0.18, 6, 4),
		boot_mat,
		"LegL"
	)
	leg_l.position = Vector3(0.0, -0.08, 0.0)
	leg_l_pivot.add_child(leg_l)

	leg_r_pivot = Node3D.new()
	leg_r_pivot.name = "LegRPivot"
	leg_r_pivot.position = Vector3(0.10, -0.18, 0.0)
	body_pivot.add_child(leg_r_pivot)

	var leg_r: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_capsule(0.065, 0.18, 6, 4),
		boot_mat,
		"LegR"
	)
	leg_r.position = Vector3(0.0, -0.08, 0.0)
	leg_r_pivot.add_child(leg_r)


func _build_ground_ring(color: Color) -> void:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.49
	torus.rings = 16
	torus.ring_segments = 6

	_ring_material = StandardMaterial3D.new()
	_ring_material.albedo_color = Color(color.r, color.g, color.b, 0.72)
	_ring_material.emission_enabled = true
	_ring_material.emission = color
	_ring_material.emission_energy_multiplier = 0.75
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.roughness = 0.5

	ground_ring = MeshFactory.make_mesh_instance(
		torus,
		_ring_material,
		"AccentGroundRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	ground_ring.position = Vector3(0.0, 0.03, 0.0)
	ground_ring.scale = Vector3(1.0, 0.2, 1.0)
	root_pivot.add_child(ground_ring)


func _build_telegraph_ring() -> void:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.54
	torus.outer_radius = 0.65
	torus.rings = 16
	torus.ring_segments = 6

	_telegraph_material = StandardMaterial3D.new()
	_telegraph_material.albedo_color = Color(1.0, 0.72, 0.22, 0.75)
	_telegraph_material.emission_enabled = true
	_telegraph_material.emission = Color(1.0, 0.68, 0.18)
	_telegraph_material.emission_energy_multiplier = 1.6
	_telegraph_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	telegraph_ring = MeshFactory.make_mesh_instance(
		torus,
		_telegraph_material,
		"TelegraphRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	telegraph_ring.position = Vector3(0.0, 0.05, 0.0)
	telegraph_ring.scale = Vector3(1.0, 0.25, 1.0)
	telegraph_ring.visible = false
	root_pivot.add_child(telegraph_ring)


func _build_dizzy_stars() -> void:
	dizzy_pivot = Node3D.new()
	dizzy_pivot.name = "DizzyPivot"
	dizzy_pivot.position = Vector3(0.0, 1.15, 0.0)
	dizzy_pivot.visible = false
	add_child(dizzy_pivot)

	var star_mat: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.88, 0.34), 1.4, 0.3)
	for i: int in range(3):
		var angle: float = float(i) * (TAU / 3.0)
		var star: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_sphere(0.045, 6, 4),
			star_mat,
			"DizzyStar" + str(i)
		)
		star.position = Vector3(cos(angle) * 0.24, 0.0, sin(angle) * 0.24)
		dizzy_pivot.add_child(star)


func _build_elite_crown_and_aura() -> void:
	var gold_mat: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.84, 0.24), 1.45, 0.32)
	if head_pivot != null:
		var crown: Node3D = Node3D.new()
		crown.name = "EliteCrown"
		crown.position = Vector3(0.0, 0.31, 0.0)
		head_pivot.add_child(crown)

		var band: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_cylinder(0.14, 0.15, 0.05, 8),
			gold_mat,
			"CrownBand"
		)
		crown.add_child(band)

		for i: int in range(5):
			var angle: float = float(i) * (TAU / 5.0)
			var spike: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.032, 0.11, 4),
				gold_mat,
				"CrownSpike_" + str(i)
			)
			spike.position = Vector3(cos(angle) * 0.12, 0.07, sin(angle) * 0.12)
			crown.add_child(spike)

	if root_pivot != null:
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.56
		torus.outer_radius = 0.66
		torus.rings = 16
		torus.ring_segments = 6

		var aura_mat: StandardMaterial3D = StandardMaterial3D.new()
		aura_mat.albedo_color = Color(1.0, 0.84, 0.24, 0.72)
		aura_mat.emission_enabled = true
		aura_mat.emission = Color(1.0, 0.82, 0.20)
		aura_mat.emission_energy_multiplier = 1.25
		aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

		var aura: MeshInstance3D = MeshFactory.make_mesh_instance(
			torus,
			aura_mat,
			"EliteAuraRing",
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		aura.position = Vector3(0.0, 0.04, 0.0)
		aura.scale = Vector3(1.0, 0.22, 1.0)
		root_pivot.add_child(aura)


func _clear_children() -> void:
	for child: Node in get_children():
		child.queue_free()
	root_pivot = null
	body_pivot = null
	head_pivot = null
	tail_pivot = null
	arm_l_pivot = null
	arm_r_pivot = null
	leg_l_pivot = null
	leg_r_pivot = null
	hand_r_mount = null
	hand_l_mount = null
	weapon_root = null
	shield_visual = null
	ground_ring = null
	dizzy_pivot = null
	telegraph_ring = null
