# Feature Coverage Matrix

Baseline coverage assessment against `design/gameplay-spec.md`, `design/multiplayer.md`, `design/housing.md`, and `design/settings.md` starting from commit `161bc8d`.

Status legend:
- `done`: Implemented, wired into gameplay, and verified.
- `partial`: Core data or partial vertical-slice implementation exists; full spec features remain.
- `missing`: Not yet implemented.

---

## `design/gameplay-spec.md`

| Section | Status | Implementation / Notes |
|---|---|---|
| Gameplay parameters | partial | `CoopSession` supports up to 4 players (`max_players = 4`), defaults to 2 local players; only `MAIN_ZONE` and `SUNLIT_MEADOW` playable so far (target: 45–90 min Main Story per Zone). |
| First-time player experience | missing | `GameHUD` shows a static controls hint bar; no hybrid gameplay introduction or contextual tutorial hint flow. |
| World and Zone structure — Main Zone | done | `MainZoneBuilder` + `MainZoneDistricts` build 5 seamless interconnected capital districts (Sunlit Plaza & Market Quarter, Canal & Artisan Terrace with twin bridges, Guildhall & Residential Quarter, Training Grounds & PvP Arena, Adventurers' Gate) with 16 lively animal NPCs, shops, workshops, Bank, Guilds, and Homes. |
| World and Zone structure — Zone structure and pacing | partial | `WildZoneBuilder` builds expanded Guided-Open `SUNLIT_MEADOW` (`6` Subzones including `MOSSY_HOLLOW_CAVE` and `WHISPERING_ORCHARD`), `2` Fast Travel Points, secrets, and revisitable respawns; Story Arc 1 Zones 2–11 remain future content. |
| World and Zone structure — World transportation and Fast Travel | done | Physical `fast_travel_wagon`s, `MapUI.open_fast_travel()` World Map travel selection (red player dot, discovered wagons only, caravan travel overlay), `ZoneManager` personal unlocks, and closest-unlocked respawn. |
| World and Zone structure — Story Arc structure and progression | partial | `QuestManager` implements Story Arc 1 `Main Quest` (`mq_whispering_blight`: `msq_1_road_to_meadow` -> `msq_2_briar_overlook`) with Overlook Shrine choice and Side Quests; full 7–11 Zone Story Arc content remains future updates. |
| World and Zone structure — Environment and Level Design Standards | partial | `MainZoneBuilder` + `MainZoneDistricts` and `WildZoneBuilder` provide layered capital districts, twin arched bridges, brook, orchard, cave, and Collapsed Statue landmark; additional Story Arc Zones remain future content. |
| Exploration and quests | done | `QuestManager`, `WildZoneBuilder`, and `ZoneManager` support Main Story Quests, Side Quests, secret markers, general area quest guidance (`get_objective_hint_area()`), and rare story choices via `GroupVoteSystem`. |
| Exploration and quests — NPC dialogue | done | `NPCCharacter` popup speech bubbles for ambient remarks + `DialogueUI` full-screen quest/story dialogue with choices, `SettingsManager` subtitle/speed/auto-advance, and in-game Skip action. |
| Exploration and quests — World Map and Zone Map | done | `MapUI` provides full-screen World Map (faded approximate previews for unexplored Zones) and Zone Map with per-character fog of war, secret revelation, red player dot, and couch vs online pause handling. |
| Exploration and quests — Exploration and quest rewards | done | All quests award Gold + XP (`QuestManager`), chests/secrets yield tiered rewards + Reroll Tokens, and `completed_quests` prevents duplicate one-time quest rewards when helping friends. |
| Exploration and quests — Guilds and Guild Contracts | partial | One `guild_steward` NPC with popup remarks in `MainZoneBuilder`; missing Adventurers'/Merchants'/Tradesfolk Guild halls, repeatable Guild Contracts, and in-world difficulty ratings. |
| Character Creation and stats | done | `CharacterProgression` + `CharacterCreationUI` implement 1–4 player Character Creation (8 cosmetic species, starter weapon, 1 of 10 Active + 1 of 10 Passive Abilities with incompatible choices greyed out, 10 Stat Points, Ready lock), XP leveling (+1 Stat Point/level + periodic Ability Rolls), Story Arc 1 level cap (`20`), and Main-Zone-only Stat Point redistribution. |
| Character Creation and stats — Allocatable Attributes | done | All 15 Attributes defined in `Terms.ATTRIBUTE_KEYS`, stored on `CoopSession.PlayerProfile`, and scaled in `CombatResolver`, `CharacterProgression.compute_derived_stats()`, and `PlayerProfile`. |
| Character Creation and stats — Health regeneration and healing | partial | Passive `health_regen_per_sec` active in `PlayerCharacter` + `CombatResolver.compute_effective_regen()`, 3-charge Healing Potions (45% max HP), safe-zone vs wild-zone refills, and `Mending Bloom` HoT; missing potion capacity upgrades. |
| Character appearance and customization | partial | `AnimalVisual` renders all 8 rounded animal species with distinct 3D models for all 9 `WeaponCategory` values (`SWORD..GRIMOIRE`) and tunics; missing visible armor/hats/cosmetic accessories. |
| Character appearance and customization — Stitching Shop | missing | No Stitching Shop NPC/UI, shared appearance catalog unlocking (item destruction + Gold), or appearance application. |
| Character appearance and customization — Species-changing shop | done | `CharacterProgression.change_species()` + `CharacterCreationUI.open_species_shop()` allow free Main-Zone species changes across `CoopSession.unlocked_species` while preserving all progression, stats, abilities, and gear. |
| Gameplay and combat | done | Responsive isometric movement, Tap Dodge i-frames, zero-Stamina Hold/Toggle Sprint, Block (65% reduction), 0.20s Parry stagger, 3-hit combos, and Stamina-consuming Heavy attacks (`PlayerCharacter.heavy_attack()`, `CombatResolver.compute_heavy_attack_damage()`) verified in `test_movement` & `test_combat_depth`. |
| Gameplay and combat — Enemy respawning and encounter spawning | done | `EncounterManager` + `WorldState.on_zone_left_and_reentered()` respawn regular Zone encounters on re-entry while keeping story bosses permanently defeated, plus dynamic reinforcement wave spawning (`trigger_reinforcement_wave()`). |
| Gameplay and combat — Combat encounter variety | done | `EnemyBase` + `EncounterManager` implement regular, elite (golden crown/aura), large, reinforcement-wave, environmental-hazard (`bramble_patch`, `arcane_crystal`), and multi-phase boss (`briar_warden` Phase 2) encounters across 6 archetypes. |
| Combat Categories and Damage Types | done | `Melee`, `Ranged`, `Magic` Combat Categories, `Physical` + 6 elemental Damage Types, and `Healing` separation implemented in `Terms`, `CombatTypes`, and `CombatResolver`. |
| Combat Categories and Damage Types — Elemental interactions | done | `ElementalInteractions` implements all 6 `CombatTypes.ElementalReactionDef` reactions (Steam Cloud, Electro-Surge, Shatter Freeze, Flare Surge, Molten Crust, Brittle Shatter) with `EventBus.elemental_reaction_triggered` and `CombatVFX`. |
| Combat Categories and Damage Types — Status Effects | done | `Poison` (strictly Status Effect), `Slow`, `Confusion` (movement/targeting disruption + dizzy VFX), and `Healing over Time` fully wired across `StatusComponent`, `PlayerCharacter`, `EnemyBase`, and `ElementalInteractions`. |
| Weapons and ability compatibility | done | Full 9 `WeaponCategory` catalog (`14` weapons), in-Zone `carried_weapons` switching, `CombatTypes.is_weapon_compatible()`, weapon-category locks, and `requires_staff` vs hand-cast rules verified in `test_abilities`. |
| Player abilities — Ability Library and Equipped Abilities | done | `AbilityRollSystem`, `PassiveAbilityEngine`, and `AbilityRollUI` manage permanent `ability_library`, 2 Active + 3 Passive slots, Main-Zone-only loadout edits, and one-time in-Zone New-Ability Swap (`confirm_zone_swap`). |
| Player abilities — Ability Rolls and upgrades | done | `AbilityRollSystem` + `AbilityRollUI` provide non-intrusive 3-option Ability Rolls (`ability_roll_ready` never auto-opens), `Reroll Token` rerolls, linear Ability Levels (`3–5`), and `Final Form` enhancements. |
| Player abilities — Ability Synergies | done | `AbilityRunner` executes all 10 Active Abilities + 10 Passives, Solo Synergies (`Ember Cyclone`, `Seismic Cinder`), Cooperative Synergies (`Blazing Tempest`, `Rime Squall`, `Storm Surge`), and Weapon + Ability elemental interactions. |
| Gear, loot, and crafting | partial | `GearItem`, `InventoryManager`, `MerchantSystem`, and `InventoryShopUI` implement 6 `GearRarity` tiers (`1–6` upgrade levels; `Godlike` always `6`), 100% upgrade success, single `Equipment Passive Effect` per item, cosmetic accessories, Scrap, Sell, and Drop Item; Crafting workshops remain for Step (e). |
| Gear, loot, and crafting — Loot frequency and special rarities | done | `LootTable` implements occasional enemy drops (~18%), chest/boss reward priority, and vastly stronger `Godlike` equipment superseding `Legendary`. |
| Gear, loot, and crafting — Crafting | missing | No recipe discovery, learned recipes, blacksmith/tailor workshops, or crafting UI. |
| Economy and Gold | partial | `MerchantSystem` handles Gold buying/selling/upgrading, materials, Reroll Tokens, and tiered potion refills (`8g` Main Zone, `10g` Fast Travel, `22g` Wild); crafting & housing purchases remain for Steps (e)/(f). |
| Inventory, storage, and saving | done | `InventoryManager`, `SaveManager`, and `InventoryShopUI` implement expandable Regular Inventory, unlimited `materials_inventory`, 5 separate character slots (`0..4`), Main-Zone-only 10-slot shared `Bank`, shared `unlocked_species`/`stitching_catalog`, auto-save, and safe-zone manual save. |
| Training Grounds | partial | Canal Terrace includes physical Training Grounds and `training_dummy` (`Interactable`); missing DPS/crit feedback panel, practice enemies, and risk-free health restoration. |

---

## `design/multiplayer.md`

| Section | Status | Implementation / Notes |
|---|---|---|
| Multiplayer participation | partial | `CoopSession` enforces Main-Zone-only `can_join_party()` and any-time `leave_party()`, with `PlayerInputFrame` and `is_authoritative()` network hooks; missing 1–4 player join/leave UI and live network transport. |
| Cooperative exploration | partial | `CouchCameraRig` dynamically splits/merges for 2 local players; `CoopSession` & `ZoneManager` track personal discoveries; missing 3–4 player camera framing and personal Zone/World Map UI. |
| Loot and item exchange | done | Personal loot via `CoopSession.award_personal_loot()`, `Drop Item` spawning `dropped_item` `Interactable`, and pickup by teammates. |
| Quest and story progression | done | `QuestManager` shares progress across split party members, `GroupVoteSystem` resolves story choices by majority with tie re-voting (`round_number` / `is_tie_revote`), and `completed_quests` prevents duplicate one-time rewards when helping friends. |
| Combat and defeat | done | Downed state, teammate hold-Interact revive, full-party defeat respawn at closest unlocked `FastTravelPoint` with zero Gold/XP/gear penalty, and friendly fire disabled by default. |
| PvP Arena | missing | No PvP Arena subzone in the Main Zone or automatic `allow_friendly_fire` toggle inside arena bounds. |

---

## `design/housing.md`

| Section | Status | Implementation / Notes |
|---|---|---|
| 1. Starting Home | missing | No inn/tavern starting room in the Main Zone or `owned_homes` gameplay system. |
| 2. Home Ownership and Tiers | missing | No purchasable home tiers (Cottage, Townhouse, Manor) or per-character ownership records. |
| 3. Buying, Selling, and Previewing Homes | missing | No property broker UI, physical home previewing, or furniture-free sale validation. |
| 4. Home Customization | missing | No interior/outdoor furniture placement, wall/floor style switching, lighting customization, or furniture vendors/recipes. |
| 5. Collectibles and Interactive Decorations | missing | No collectible display slots or interactive home decorations. |
| 6. Placement Limits | missing | No per-home placement capacity tracking. |
| 7. Personal Storage | missing | No chest-backed Personal Storage UI shared across a character's homes. |
| 8. Multiplayer Housing | missing | No home invitation/visit system or visitor read-only interaction permissions. |

---

## `design/settings.md`

| Section | Status | Implementation / Notes |
|---|---|---|
| General settings | partial | `SettingsManager` persists per-installation config to `user://settings.cfg`; missing per-category/all reset confirmation UI and online non-pausing Settings guard. |
| Controls and sprint options | partial | `SprintMode` (Hold/Toggle), `stick_deadzone`, PS/Xbox/Steam joypads, and P1/P2 keyboard fallback implemented in `InputRouter`; missing full input remapping UI, vibration, sensitivity, and axis inversion. |
| Audio | partial | 5 volume sliders stored in `SettingsManager`; `AudioManager` applies Master/Music/SFX/Ambience; missing Dynamic Range, Mono Audio, Mute When Unfocused, and Dialogue volume mixing. |
| Subtitles and dialogue | done | `DialogueUI` and `GameHUD` honor `subtitles_enabled`, `subtitle_speaker_names`, `subtitle_size`, `subtitle_background`, `dialogue_speed`, `dialogue_auto_advance`, and keep dialogue skipping as an in-game action. |
| Language and localization | missing | English only; no `TranslationServer` localization keys or language selector. |
| Gameplay assistance | partial | `tutorial_hints_enabled` wired to controls bar; missing aim assist, interaction highlight, and extra Hold/Toggle actions. |
| Damage numbers and combat effects | partial | `DamageNumberMode` (All/Crits Only/Off), `screen_shake`, and `flashing_effects` wired; missing damage number size, static/animated toggle, custom colors, live preview, and particle intensity. |
| Camera | partial | Fixed isometric angle (`-42°` pitch, `45°` yaw) and automatic couch split/merge in `CouchCameraRig`; missing solo zoom & smoothness settings. |
| Interface and navigation | partial | `HudLayoutMode` (Full/Minimal) implemented in `GameHUD`; missing per-element HUD toggles, HUD size, quest marker/prompt/item label modes, and menu wraparound. |
| Accessibility | missing | No color vision modes, high contrast mode, UI opacity, text scaling, reduced motion, screen-edge warnings, or extra audio cues. |
| Graphics | missing | No Low/Medium/High/Extreme/Steam Deck/Custom presets, FPS limit, display mode/resolution, render scale, VSync, HDR Auto/On/Off + calibration, or advanced quality toggles. |
| Difficulty | partial | `DifficultyMode.NORMAL` baseline implemented; missing Easy/Hard/Extreme modes and Main-Zone-only difficulty selector. |
| Map screens and pausing | partial | `WorldState.set_paused()` pauses the local SceneTree; missing map screen pause behavior and online/hybrid group pause consensus. |
