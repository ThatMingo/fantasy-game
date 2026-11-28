extends Node
## Global typed event bus decoupling combat, world progression, UI/HUD,
## audio, and co-op systems.

signal damage_dealt(target_id: int, packet: CombatTypes.DamagePacket, result: CombatTypes.DamageResult)
signal healing_applied(target_id: int, amount: float, source_player_id: int, world_position: Vector3)
signal synergy_triggered(synergy: CombatTypes.SynergyDef, player_ids: Array[int], world_position: Vector3)
signal player_downed(player_id: int)
signal player_revived(player_id: int, reviver_id: int)
signal party_wiped(respawn_position: Vector3)
signal player_zone_changed(player_id: int, zone_id: Terms.ZoneId, subzone_id: Terms.SubzoneId)
signal fast_travel_unlocked(player_id: int, point_id: String, point_name: String)
signal objective_updated(objective_id: String, title: String, progress: int, target: int, completed: bool)
signal popup_dialogue_requested(npc_id: String, speaker_name: String, line: String, world_position: Vector3)
signal item_dropped(drop_id: String, item_data: Dictionary, world_position: Vector3, dropper_id: int)
signal loot_picked_up(player_id: int, item_data: Dictionary)
signal camera_shake_requested(intensity: float, duration: float)
signal sfx_requested(sfx_id: String, world_position: Vector3)
signal time_of_day_changed(hour: float)
signal pause_toggled(paused: bool, source_player_id: int)
signal notification_banner(title: String, subtitle: String, accent_color: Color)
signal time_fast_forward_toggled(enabled: bool, time_scale: float)
