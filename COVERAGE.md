# Feature Coverage Matrix

Current implementation coverage assessment against `design/gameplay-spec.md`, `design/multiplayer.md`, `design/housing.md`, and `design/settings.md` (wired in `scripts/main.gd` and verified across 13 headless test suites).

Status legend:
- `done`: Implemented, wired into gameplay, and verified.
- `partial`: Core data or partial vertical-slice implementation exists; full spec features remain.
- `missing`: Not yet implemented.

---

## `design/gameplay-spec.md`

| Section | Status | Implementation / Notes |
|---|---|---|
| Gameplay parameters | partial | `CoopSession` supports 1–4 players (`max_players = 4`), wired through `CouchCameraRig` and `Main`; `MAIN_ZONE` and `SUNLIT_MEADOW` are playable (Zones 2–11 & live network transport pending). |
| First-time player experience | partial | `GameHUD` provides toggleable `tutorial_hints_enabled` controls bar and `Main` starts `msq_1_road_to_meadow` naturally; dedicated guided onboarding sequence remains future polish. |
| World and Zone structure — Main Zone | done | `MainZoneBuilder` + `MainZoneDistricts` build 5 seamless interconnected capital districts (Sunlit Plaza & Market Quarter, Canal & Artisan Terrace with twin bridges, Guildhall & Residential Quarter, Training Grounds & PvP Arena, Adventurers' Gate) with 16 lively animal NPCs, shops, workshops, Bank, Guilds, and Homes. |
| World and Zone structure — Zone structure and pacing | partial | `WildZoneBuilder` builds expanded Guided-Open `SUNLIT_MEADOW` (`6` Subzones including `MOSSY_HOLLOW_CAVE` and `WHISPERING_ORCHARD`), `2` Fast Travel Points, secrets, and revisitable respawns; Story Arc 1 Zones 2–11 remain future content. |
| World and Zone structure — World transportation and Fast Travel | done | Physical `fast_travel_wagon`s, `MapUI.open_fast_travel()` World Map travel selection (red player dot, discovered wagons only, caravan travel overlay), `ZoneManager` personal unlocks, and closest-unlocked respawn. |
| World and Zone structure — Story Arc structure and progression | partial | `QuestManager` implements Story Arc 1 `Main Quest` (`mq_whispering_blight`: `msq_1_road_to_meadow` -> `msq_2_briar_overlook`) with Overlook Shrine choice and Side Quests; full 7–11 Zone Story Arc content remains future updates. |
| World and Zone structure — Environment and Level Design Standards | partial | `MainZoneBuilder` + `MainZoneDistricts` and `WildZoneBuilder` provide layered capital districts, twin arched bridges, brook, orchard, cave, and Collapsed Statue landmark; additional Story Arc Zones remain future content. |
| Exploration and quests | done | `QuestManager`, `WildZoneBuilder`, and `ZoneManager` support Main Story Quests, Side Quests, secret markers, general area quest guidance (`get_objective_hint_area()`), and rare story choices via `GroupVoteSystem`. |
| Exploration and quests — NPC dialogue | done | `NPCCharacter` popup speech bubbles for ambient remarks + `DialogueUI` full-screen quest/story dialogue with choices, `SettingsManager` subtitle/speed/auto-advance, and in-game Skip action. |
| Exploration and quests — World Map and Zone Map | done | `MapUI` provides full-screen World Map (faded approximate previews for unexplored Zones) and Zone Map with per-character fog of war, secret revelation, red player dot, and couch vs online pause handling. |
| Exploration and quests — Exploration and quest rewards | done | All quests award Gold + XP (`QuestManager`), chests/secrets yield tiered rewards + Reroll Tokens, and `completed_quests` prevents duplicate one-time quest rewards when helping friends. |
| Exploration and quests — Guilds and Guild Contracts | done | `GuildSystem` + `LifeSystemsUI` implement voluntary Adventurers'/Merchants'/Tradesfolk Guild membership, minor guild lore, repeatable Main Zone Guild Contracts, and in-world difficulty advisories. |
| Character Creation and stats | done | `CharacterProgression` + `CharacterCreationUI` implement 1–4 player Character Creation (8 cosmetic species, starter weapon, 1 of 10 Active + 1 of 10 Passive Abilities with incompatible choices greyed out, 10 Stat Points, Ready lock), XP leveling (+1 Stat Point/level + periodic Ability Rolls), Story Arc 1 level cap (`20`), and Main-Zone-only Stat Point redistribution. |
| Character Creation and stats — Allocatable Attributes | done | All 15 Attributes defined in `Terms.ATTRIBUTE_KEYS`, stored on `CoopSession.PlayerProfile`, and scaled in `CombatResolver`, `CharacterProgression.compute_derived_stats()`, and `PlayerProfile`. |
| Character Creation and stats — Health regeneration and healing | partial | Passive `health_regen_per_sec` active in `PlayerCharacter` + `CombatResolver.compute_effective_regen()`, 3-charge Healing Potions (45% max HP), safe-zone vs wild-zone refills, and `Mending Bloom` HoT; missing potion capacity upgrades. |
| Character appearance and customization | partial | `AnimalVisual` renders all 8 rounded animal species with distinct 3D models for all 9 `WeaponCategory` values (`SWORD..GRIMOIRE`) and tunics; missing visible armor/hats/cosmetic accessories. |
| Character appearance and customization — Stitching Shop | done | `StitchingShop` + `LifeSystemsUI` implement Main-Zone appearance cataloging (item destruction + Gold into shared `CoopSession.stitching_catalog`) and Gold appearance application matching slot & `WeaponCategory` while preserving stats. |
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
| Gear, loot, and crafting | done | `GearItem`, `InventoryManager`, `MerchantSystem`, `CraftingSystem`, and UIs implement 6 `GearRarity` tiers (`1–6` upgrade levels; `Godlike` always `6`), 100% upgrade success, single `Equipment Passive Effect`, cosmetics, Scrap, Sell, Drop Item, and recipe crafting. |
| Gear, loot, and crafting — Loot frequency and special rarities | done | `LootTable` implements occasional enemy drops (~18%), chest/boss reward priority, and vastly stronger `Godlike` equipment superseding `Legendary`. |
| Gear, loot, and crafting — Crafting | done | `CraftingSystem` + `LifeSystemsUI` provide 19 character-bound recipes (`Common..Legendary`, excluding `Godlike`) at Main Zone blacksmith/tailor/carpenter workshops with zero crafting-level grind. |
| Economy and Gold | done | Balanced Gold economy across `MerchantSystem` (gear, upgrades, materials, Reroll Tokens, tiered potion refills), `CraftingSystem`, `StitchingShop`, `GuildSystem`, and `HousingSystem`. |
| Inventory, storage, and saving | done | `InventoryManager`, `SaveManager`, and `InventoryShopUI` implement expandable Regular Inventory, unlimited `materials_inventory`, 5 separate character slots (`0..4`), Main-Zone-only 10-slot shared `Bank`, shared `unlocked_species`/`stitching_catalog`, auto-save, and safe-zone manual save. |
| Training Grounds | done | `ArenaTrainingSystem`, `MainZoneBuilder`, `LifeSystemsUI`, and `GameHUD` implement risk-free HP protection (`>= 1.0`), full-HP exit heal, live DPS/total/crit readout, discovered-only testing guard, and zero rewards. |

---

## `design/multiplayer.md`

| Section | Status | Implementation / Notes |
|---|---|---|
| Multiplayer participation | partial | `CoopSession` enforces Main-Zone-only `can_join_party()` and any-time `leave_party()`, with `PlayerInputFrame` and `is_authoritative()` network hooks; missing 1–4 player join/leave UI and live network transport. |
| Cooperative exploration | done | `CouchCameraRig` dynamically splits/merges across 1–4 local players (solo zoom, 2P split, 3P 2x2 + party radar, 4P 4-quadrant split) while `MapUI` & `ZoneManager` track personal fog of war and discoveries per character. |
| Loot and item exchange | done | Personal loot via `CoopSession.award_personal_loot()`, `Drop Item` spawning `dropped_item` `Interactable`, and pickup by teammates. |
| Quest and story progression | done | `QuestManager` shares progress across split party members, `GroupVoteSystem` resolves story choices by majority with tie re-voting (`round_number` / `is_tie_revote`), and `completed_quests` prevents duplicate one-time rewards when helping friends. |
| Combat and defeat | done | Downed state, teammate hold-Interact revive, full-party defeat respawn at closest unlocked `FastTravelPoint` with zero Gold/XP/gear penalty, and friendly fire disabled by default. |
| PvP Arena | done | `ArenaTrainingSystem`, `MainZoneBuilder`, `ZoneManager`, and `GameHUD` implement the Main Zone PvP Arena (`allow_friendly_fire = true`, free-form combinations, party revive only, zero XP/Gold/loot rewards). |

---

## `design/housing.md`

| Section | Status | Implementation / Notes |
|---|---|---|
| 1. Starting Home | done | `HousingSystem.ensure_starting_home()` grants permanent unsellable `starting_inn_room` above the Main Zone inn with 12-item interior placement limit. |
| 2. Home Ownership and Tiers | done | `HousingSystem` supports multiple per-character homes across tiered plots (`starting_inn_room`, `cottage_canal`, `townhouse_guild`, `manor_hill`) with outdoor gardens on all higher tiers and no structural upgrades. |
| 3. Buying, Selling, and Previewing Homes | done | `HousingSystem` + `LifeSystemsUI` allow browsing/previewing physical plots in the Main Zone, buying with Gold, and selling purchased homes only after removing all furniture. |
| 4. Home Customization | done | `HousingSystem` + `LifeSystemsUI` support placing/moving/removing interior & garden furnishings, wall/floor/lighting styles, and purchasing or crafting furnishings. |
| 5. Collectibles and Interactive Decorations | done | `HousingSystem.interact_with_decoration()` supports interactive collectibles and indoor/outdoor display placement. |
| 6. Placement Limits | done | Per-tier placement capacities (`12`/`24`/`36`/`60`) enforced in `HousingSystem`; wall/floor/lighting styles do not consume placement slots. |
| 7. Personal Storage | done | `HousingSystem.get_personal_storage()`, `deposit_to_personal_storage()`, and `withdraw_from_personal_storage()` share one character-specific storage across all owned homes, separate from the 10-slot Bank. |
| 8. Multiplayer Housing | done | `HousingSystem` supports per-owner instanced visits via `invite_visitor()` / `enter_home()` with interactive-only visitor permissions (cannot edit furnishings or access Personal Storage). |

---

## `design/settings.md`

| Section | Status | Implementation / Notes |
|---|---|---|
| General settings | done | `SettingsManager` persists per-installation config to `user://settings.cfg`; `SettingsUI` provides per-category and Reset All actions behind an explicit confirmation dialog without affecting character saves. |
| Controls and sprint options | partial | `SprintMode` (Hold/Toggle), `stick_deadzone`, PS/Xbox/Steam joypads, P1/P2 keyboard fallback, `SettingsUI` vibration/sensitivity/bindings display & reset work; full live key-capture rebinding UI remains lightweight. |
| Audio | partial | All 5 volume sliders, `DynamicRangeMode`, `Mono Audio`, and `Mute When Unfocused` exist in `SettingsManager` + `SettingsUI`; `AudioManager` mixes Music/SFX/Ambience (OS-level mono/unfocused hooks partial). |
| Subtitles and dialogue | done | `DialogueUI` and `GameHUD` honor `subtitles_enabled`, `subtitle_speaker_names`, `subtitle_size`, `subtitle_background`, `dialogue_speed`, `dialogue_auto_advance`, and keep dialogue skipping as an in-game action. |
| Language and localization | partial | `SettingsManager.language` defaults to `"en"` with `SettingsUI` selector; full string localization tables remain future work. |
| Gameplay assistance | done | `SettingsManager` + `SettingsUI` expose `Aim Assist` (`Off/Low/Medium/High`), `Interaction Highlight`, `Tutorial Hints`, and Hold/Toggle options. |
| Damage numbers and combat effects | done | `DamageNumberMode` (All/Crits Only/Off), size, `Animated/Static`, custom colors, `Live Preview` widget in `SettingsUI`, `Screen Shake`, `Flashing Effects`, and `Particle Intensity` implemented. |
| Camera | done | Fixed isometric angle (`-42°` pitch, `45°` yaw), solo zoom + smoothness in `SettingsUI`, and automatic 1–4 player dynamic split/merge in `CouchCameraRig`. |
| Interface and navigation | done | `HudLayoutMode` (`Full`/`Minimal`), HUD scale, element toggles, quest markers, interaction prompts, item labels, and menu wraparound in `SettingsManager`, `SettingsUI`, and `GameHUD`. |
| Accessibility | done | `ColorVisionMode` (`Normal/Protanopia/Deuteranopia/Tritanopia`), `High Contrast`, `UI Opacity`, `UI Text Scale`, `Reduced Motion`, `Reduce Repeated Presses`, `Screen-Edge Warnings`, and `Additional Audio Cues`. |
| Graphics | partial | `SettingsManager` + `SettingsUI` expose all presets (`Low/Medium/High/Extreme/Steam Deck/Custom`), FPS limits (`30..240/Unlimited`), Display Modes, Render Scale (`50%–200%`), VSync, HDR (`Auto/On/Off` + calibration), and quality tiers; hardware testing on Steam Deck & Windows remains pending. |
| Difficulty | done | `DifficultyMode.NORMAL` baseline implemented and `SettingsUI` locks Difficulty changes outside `MAIN_ZONE` with clear feedback (`Easy`/`Hard`/`Extreme` remain planned post-playtest modes). |
| Map screens and pausing | done | `WorldState.set_paused()` and `MapUI` implement local single-player/couch pause on map/menu open while preserving non-pausing online/hybrid mode behavior. |
