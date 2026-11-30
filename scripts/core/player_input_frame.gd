class_name PlayerInputFrame
extends RefCounted
## Serializable per-player input snapshot supporting Local Couch Play,
## Network Play replication, and deterministic automated testing.

var player_id: int = 0
var seq: int = 0
var move_axis: Vector2 = Vector2.ZERO
var aim_axis: Vector2 = Vector2.ZERO
var attack_pressed: bool = false
var attack_just_pressed: bool = false
var heavy_attack_just_pressed: bool = false
var dodge_just_pressed: bool = false
var dodge_held: bool = false
var sprint_active: bool = false
var block_held: bool = false
var block_just_pressed: bool = false
var ability_1_just_pressed: bool = false
var ability_2_just_pressed: bool = false
var synergy_just_pressed: bool = false
var interact_just_pressed: bool = false
var interact_held: bool = false
var potion_just_pressed: bool = false
var drop_item_just_pressed: bool = false
var weapon_switch_just_pressed: bool = false
var pause_just_pressed: bool = false


func duplicate_frame() -> PlayerInputFrame:
	var copy: PlayerInputFrame = PlayerInputFrame.new()
	copy.player_id = player_id
	copy.seq = seq
	copy.move_axis = move_axis
	copy.aim_axis = aim_axis
	copy.attack_pressed = attack_pressed
	copy.attack_just_pressed = attack_just_pressed
	copy.heavy_attack_just_pressed = heavy_attack_just_pressed
	copy.dodge_just_pressed = dodge_just_pressed
	copy.dodge_held = dodge_held
	copy.sprint_active = sprint_active
	copy.block_held = block_held
	copy.block_just_pressed = block_just_pressed
	copy.ability_1_just_pressed = ability_1_just_pressed
	copy.ability_2_just_pressed = ability_2_just_pressed
	copy.synergy_just_pressed = synergy_just_pressed
	copy.interact_just_pressed = interact_just_pressed
	copy.interact_held = interact_held
	copy.potion_just_pressed = potion_just_pressed
	copy.drop_item_just_pressed = drop_item_just_pressed
	copy.weapon_switch_just_pressed = weapon_switch_just_pressed
	copy.pause_just_pressed = pause_just_pressed
	return copy


func to_dict() -> Dictionary:
	return {
		"player_id": player_id,
		"seq": seq,
		"move_x": move_axis.x,
		"move_y": move_axis.y,
		"aim_x": aim_axis.x,
		"aim_y": aim_axis.y,
		"attack_pressed": attack_pressed,
		"attack_just_pressed": attack_just_pressed,
		"heavy_attack_just_pressed": heavy_attack_just_pressed,
		"dodge_just_pressed": dodge_just_pressed,
		"dodge_held": dodge_held,
		"sprint_active": sprint_active,
		"block_held": block_held,
		"block_just_pressed": block_just_pressed,
		"ability_1_just_pressed": ability_1_just_pressed,
		"ability_2_just_pressed": ability_2_just_pressed,
		"synergy_just_pressed": synergy_just_pressed,
		"interact_just_pressed": interact_just_pressed,
		"interact_held": interact_held,
		"potion_just_pressed": potion_just_pressed,
		"drop_item_just_pressed": drop_item_just_pressed,
		"weapon_switch_just_pressed": weapon_switch_just_pressed,
		"pause_just_pressed": pause_just_pressed,
	}


static func from_dict(data: Dictionary) -> PlayerInputFrame:
	var frame: PlayerInputFrame = PlayerInputFrame.new()
	frame.player_id = int(data.get("player_id", 0))
	frame.seq = int(data.get("seq", 0))
	frame.move_axis = Vector2(float(data.get("move_x", 0.0)), float(data.get("move_y", 0.0)))
	frame.aim_axis = Vector2(float(data.get("aim_x", 0.0)), float(data.get("aim_y", 0.0)))
	frame.attack_pressed = bool(data.get("attack_pressed", false))
	frame.attack_just_pressed = bool(data.get("attack_just_pressed", false))
	frame.heavy_attack_just_pressed = bool(data.get("heavy_attack_just_pressed", false))
	frame.dodge_just_pressed = bool(data.get("dodge_just_pressed", false))
	frame.dodge_held = bool(data.get("dodge_held", false))
	frame.sprint_active = bool(data.get("sprint_active", false))
	frame.block_held = bool(data.get("block_held", false))
	frame.block_just_pressed = bool(data.get("block_just_pressed", false))
	frame.ability_1_just_pressed = bool(data.get("ability_1_just_pressed", false))
	frame.ability_2_just_pressed = bool(data.get("ability_2_just_pressed", false))
	frame.synergy_just_pressed = bool(data.get("synergy_just_pressed", false))
	frame.interact_just_pressed = bool(data.get("interact_just_pressed", false))
	frame.interact_held = bool(data.get("interact_held", false))
	frame.potion_just_pressed = bool(data.get("potion_just_pressed", false))
	frame.drop_item_just_pressed = bool(data.get("drop_item_just_pressed", false))
	frame.weapon_switch_just_pressed = bool(data.get("weapon_switch_just_pressed", false))
	frame.pause_just_pressed = bool(data.get("pause_just_pressed", false))
	return frame
