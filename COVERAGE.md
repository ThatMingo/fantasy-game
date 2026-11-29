# Feature Coverage Matrix

Honest play-tested coverage assessment against `design/gameplay-spec.md`, `design/multiplayer.md`, `design/housing.md`, `design/settings.md`, and Phase 1 visual/gameplay goals.

**Strict status legend (4 allowed values only):**
- `missing` — Not implemented (or placeholder/stub with no playable behavior).
- `code-only` — Code/unit tests exist, but NOT yet verified by live play-testing with simulated controller input and inspected screenshots.
- `playable` — Verified live via simulated controller input and inspected screenshot(s); works end-to-end without blocking bugs.
- `polished` — Verified live via simulated controller input and inspected screenshot(s); meets cozy visual bar (`reference/mood_cozy_plaza.jpg`), zero clipping/glitches, crisp controller UX, and clean runtime logs (`0` errors across all runs and all 13 headless test suites).

---

## Phase 1 Foundation & Visual Polish Checklist

| Area | Status | Screenshot Evidence | Verification Notes |
|---|---|---|---|
| Kenney 3D Asset Pipeline & `CREDITS.md` | polished | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png) | All 11 Kenney CC0 packs imported cleanly via `KenneyAssets` with 0 missing model warnings and full CC0 attribution in `CREDITS.md`. |
| Cute Animal Folk Models & Animations | polished | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png), [02_market_quarter.png](screenshots/phase1/02_market_quarter.png) | Rigged `kenney_mini-characters` bodies + cute ~2-head-tall rounded animal heads, weapons, and animations verified live across Fox, Cat, Badger, Bear, Bunny, and enemy slimes/boss. |
| Day/Night Cycle & Cozy Lighting (`mood_cozy_plaza.jpg`) | polished | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png), [09_dusk_sunlit_plaza.png](screenshots/phase1/09_dusk_sunlit_plaza.png), [10_night_sunlit_plaza.png](screenshots/phase1/10_night_sunlit_plaza.png) | Warm golden-peach sunlight, crisp cool-lavender cast shadows, zero daytime milky haze, and glowing amber lanterns/windows at Dusk & Night. |
| Main Zone — Sunlit Plaza & Market Quarter | polished | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png), [02_market_quarter.png](screenshots/phase1/02_market_quarter.png) | Sandstone cobblestone plaza, carved stone rosette medallion, Kenney stalls, potion cart, slim pennant poles, and bustling animal NPCs; massive improvement over [00_baseline_before.png](screenshots/phase1/00_baseline_before.png). |
| Main Zone — Canal, Bridges & Artisan Terrace | polished | [03_canal_artisan_terrace.png](screenshots/phase1/03_canal_artisan_terrace.png), [03b_canal_and_bridges.png](screenshots/phase1/03b_canal_and_bridges.png) | Shimmering teal canal, clean sandstone arched bridges with zero fence clipping, flower accents, and Artisan Terrace workshops. |
| Main Zone — Guildhall & Residential Quarter | polished | [04_guildhall_quarter.png](screenshots/phase1/04_guildhall_quarter.png) | Two-story timber-framed Kenney buildings with glowing windows, teal roofs, flower boxes, and zero wall Z-fighting. |
| Main Zone — Training Grounds & PvP Arena | polished | [05_training_grounds.png](screenshots/phase1/05_training_grounds.png), [06_pvp_arena.png](screenshots/phase1/06_pvp_arena.png) | Training dummies & live DPS HUD telemetry; circular `mini-arena` PvP Arena with pennant flags and friendly-fire banner. |
| Main Zone — Adventurers' Gate | polished | [07_adventurers_gate.png](screenshots/phase1/07_adventurers_gate.png) | Twin purple-roofed castle towers, wide sunlit archway with clear player visibility, and stone/flower transition to Sunlit Meadow. |
| Sunlit Meadow (Wild Zone & Subzones) | polished | [08a_meadow_caravan_camp.png](screenshots/phase1/08a_meadow_caravan_camp.png), [08b_meadow_whispering_orchard.png](screenshots/phase1/08b_meadow_whispering_orchard.png), [08c_meadow_collapsed_statue.png](screenshots/phase1/08c_meadow_collapsed_statue.png), [08d_meadow_mossy_cave.png](screenshots/phase1/08d_meadow_mossy_cave.png), [08e_meadow_briar_overlook.png](screenshots/phase1/08e_meadow_briar_overlook.png) | Verified Caravan Camp (wagon + clear lantern), Whispering Orchard (trees + apple crates + rune pillar), Collapsed Statue alcove, Mossy Hollow Cave boulders + glowing fungi, and Briar Overlook dry stone boss dais. |
| Enterable Interior — Inn | polished | [20_interior_inn.png](screenshots/phase1/20_interior_inn.png) | Cozy cutaway roofless interior with hearth, dining tables, bar, Innkeeper, and stairs to Starting Home. |
| Enterable Interior — Starting Home (above Inn + Personal Storage) | polished | [21_interior_starting_home.png](screenshots/phase1/21_interior_starting_home.png), [21b_starting_home_personal_storage.png](screenshots/phase1/21b_starting_home_personal_storage.png) | Furnished one-room Starting Home with bed, rug, bookcase, lamp, stairs down to Inn, and controller-interactive `Personal Storage` chest opening Homes & Personal Storage UI. |
| Enterable Interior — Merchant Shop | polished | [22_interior_merchant_shop.png](screenshots/phase1/22_interior_merchant_shop.png) | Stocked shelves, potion table, Merchant Counter; verified physical walk-in from Sunlit Plaza exterior door and walk-out back to exterior doorstep. |
| Enterable Interior — Crafting Workshops | polished | [23_interior_workshop.png](screenshots/phase1/23_interior_workshop.png) | Hearth/forge, Blacksmith Anvil, Tailor Table, garment rack, and Carpenter Bench cleanly navigable. |
| Enterable Interior — Adventurers' Guildhall | polished | [24_interior_adventurers_guild.png](screenshots/phase1/24_interior_adventurers_guild.png) | Banners, hearth, stone pillars, trophy table, Guildmaster, and clearly legible `Adventurers' Contracts` board. |
| Enterable Interior — Merchants' Guildhall | polished | [25_interior_merchants_guild.png](screenshots/phase1/25_interior_merchants_guild.png) | Ledger desk, trade shelves, barrels, Steward, and `Merchants' Contracts` board. |
| Enterable Interior — Tradesfolk Guildhall | polished | [26_interior_tradesfolk_guild.png](screenshots/phase1/26_interior_tradesfolk_guild.png) | Blueprint table, flowers, artisan displays, Steward, and `Tradesfolk Contracts` board. |
| Enterable Interior — Royal Bank | polished | [27_interior_bank.png](screenshots/phase1/27_interior_bank.png) | Stone pillars, vault gate, teller counter, and 10-slot `Shared Bank` chest. |
| Enterable Interior — Stitching Shop | polished | [28_interior_stitching_shop.png](screenshots/phase1/28_interior_stitching_shop.png) | Garment racks, folded clothing tables, boutique mirror, and `Stitching Counter`. |
| Controller-First InputMap & Menu Navigation (PS/Xbox/Steam) | polished | [13_pause_menu.png](screenshots/phase1/13_pause_menu.png), [14_inventory_menu.png](screenshots/phase1/14_inventory_menu.png), [15_character_menu.png](screenshots/phase1/15_character_menu.png), [16_map_menu.png](screenshots/phase1/16_map_menu.png), [17_settings_menu.png](screenshots/phase1/17_settings_menu.png), [10c_xbox_prompts_hud.png](screenshots/phase1/10c_xbox_prompts_hud.png) | All 35 actions mapped in `project.godot` `[input]`; verified pure controller D-pad/L1/R1/Cross/Circle navigation across Pause, Inventory, Character, Map, and Settings + dynamic PlayStation & Xbox prompt glyphs. |
| Controller-Navigable Debug Menu (`Select+Start` / `F12`) | polished | [18_debug_menu_economy.png](screenshots/phase1/18_debug_menu_economy.png), [11_combat_debug_spawns_boss.png](screenshots/phase1/11_combat_debug_spawns_boss.png) | Verified all 6 tabs via controller: Gold/XP/gear grants, recipe/ability/home unlocks, district/interior/subzone teleports, enemy/boss spawns + clean clear (0 projectile errors), time presets, prompt overrides, and couch player controls. |
| Local Couch Co-op (2P/3P Split/Merge Camera) | polished | [12_couch_coop_2p_split.png](screenshots/phase1/12_couch_coop_2p_split.png), [12c_couch_coop_3p.png](screenshots/phase1/12c_couch_coop_3p.png) | Verified 2P split screen, smooth merge back to shared camera, 3P couch player addition (`Bramble` Badger), clean SubViewport shadows, and zero HUD overlap. |

---

## `design/gameplay-spec.md`

| Section | Status | Screenshot Evidence | Implementation / Notes |
|---|---|---|---|
| Gameplay parameters | playable | [12_couch_coop_2p_split.png](screenshots/phase1/12_couch_coop_2p_split.png), [12c_couch_coop_3p.png](screenshots/phase1/12c_couch_coop_3p.png) | `CoopSession` 1–4P couch play verified in `MAIN_ZONE` & `SUNLIT_MEADOW` (Zones 2–11 & live network transport remain future phases). |
| First-time player experience | playable | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png) | Clean controller prompt bar and formatted `Quest: Road to Sunlit Meadow (0/2)` active on start; dedicated onboarding cutscene remains future polish. |
| World and Zone structure — Main Zone | polished | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png), [02_market_quarter.png](screenshots/phase1/02_market_quarter.png), [03_canal_artisan_terrace.png](screenshots/phase1/03_canal_artisan_terrace.png), [04_guildhall_quarter.png](screenshots/phase1/04_guildhall_quarter.png), [07_adventurers_gate.png](screenshots/phase1/07_adventurers_gate.png) | All 5 capital districts + 9 enterable buildings verified live with Kenney 3D architecture and seamless movement. |
| World and Zone structure — Zone structure and pacing | playable | [08a_meadow_caravan_camp.png](screenshots/phase1/08a_meadow_caravan_camp.png), [08e_meadow_briar_overlook.png](screenshots/phase1/08e_meadow_briar_overlook.png) | Guided-Open `SUNLIT_MEADOW` with 6 Subzones and 2 Fast Travel Points verified live; Story Arc 1 Zones 2–11 remain future content. |
| World and Zone structure — World transportation and Fast Travel | code-only | [08a_meadow_caravan_camp.png](screenshots/phase1/08a_meadow_caravan_camp.png), [16_map_menu.png](screenshots/phase1/16_map_menu.png) | Physical Fast Travel wagon and Map UI verified visually; full wagon-to-wagon caravan travel flow pending Phase 2 live test. |
| World and Zone structure — Story Arc structure and progression | code-only | — | Story Arc 1 `mq_whispering_blight` exists in code (Zones 2–11 pending); full quest completion play-through pending Phase 2. |
| World and Zone structure — Environment and Level Design Standards | polished | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png), [03b_canal_and_bridges.png](screenshots/phase1/03b_canal_and_bridges.png), [08c_meadow_collapsed_statue.png](screenshots/phase1/08c_meadow_collapsed_statue.png) | Layered Main Zone districts, canal & bridges, and Sunlit Meadow landmarks meet Phase 1 visual bar. |
| Exploration and quests | playable | [08c_meadow_collapsed_statue.png](screenshots/phase1/08c_meadow_collapsed_statue.png), [08d_meadow_mossy_cave.png](screenshots/phase1/08d_meadow_mossy_cave.png) | District/subzone discovery toasts and hidden secret discoveries (`Ancient Statue Alcove`, `Glowing Fungi Recipe Cache`) verified live; story vote & full quest turn-in pending Phase 2. |
| Exploration and quests — NPC dialogue | code-only | — | `NPCCharacter` speech bubbles and `DialogueUI` exist in code; full NPC conversation live test pending Phase 2. |
| Exploration and quests — World Map and Zone Map | playable | [16_map_menu.png](screenshots/phase1/16_map_menu.png) | Full-screen Zone/World Map opens cleanly via controller `map` action with red player dot, fog of war, and local pause. |
| Exploration and quests — Exploration and quest rewards | code-only | — | `QuestManager` Gold/XP/chests/Reroll Tokens exist in code; live chest loot & quest completion pending Phase 2. |
| Exploration and quests — Guilds and Guild Contracts | code-only | [24_interior_adventurers_guild.png](screenshots/phase1/24_interior_adventurers_guild.png), [25_interior_merchants_guild.png](screenshots/phase1/25_interior_merchants_guild.png), [26_interior_tradesfolk_guild.png](screenshots/phase1/26_interior_tradesfolk_guild.png) | All 3 Guildhalls & contract boards verified visually; contract acceptance/completion flow pending Phase 2. |
| Character Creation and stats | playable | [15_character_menu.png](screenshots/phase1/15_character_menu.png) | Main-Zone Stat Redistribution UI with all 15 Attributes verified via controller; full New-Game Character Creation flow pending Phase 2. |
| Character Creation and stats — Allocatable Attributes | playable | [15_character_menu.png](screenshots/phase1/15_character_menu.png) | All 15 Attributes displayed cleanly and leveling grants `+1` Stat Point/level (verified Lv.1 -> Lv.4 = 13 Stat Points). |
| Character Creation and stats — Health regeneration and healing | code-only | — | Passive regen, 3-charge Healing Potions, and `Mending Bloom` exist in code (potion capacity upgrades missing). |
| Character appearance and customization | playable | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png), [12c_couch_coop_3p.png](screenshots/phase1/12c_couch_coop_3p.png) | Cute Kenney-rigged animal species & weapons verified live; visible armor/hats/cosmetic accessories remain future work. |
| Character appearance and customization — Stitching Shop | code-only | [28_interior_stitching_shop.png](screenshots/phase1/28_interior_stitching_shop.png) | Physical Stitching Shop interior verified; cataloging & applying appearance live flow pending Phase 2. |
| Character appearance and customization — Species-changing shop | code-only | — | `CharacterProgression.change_species()` + `CharacterCreationUI` exist in code; live species swap test pending Phase 2. |
| Gameplay and combat | playable | [11_combat_debug_spawns_boss.png](screenshots/phase1/11_combat_debug_spawns_boss.png) | Controller movement, attack, dodge, enemy combat engagement, downed state, and clean projectile handling (0 errors) verified live; full parry/combo/heavy combat feel test pending Phase 2. |
| Gameplay and combat — Enemy respawning and encounter spawning | code-only | — | `EncounterManager` + `WorldState` respawn & reinforcement waves exist in code; live zone-reentry test pending Phase 2. |
| Gameplay and combat — Combat encounter variety | playable | [08e_meadow_briar_overlook.png](screenshots/phase1/08e_meadow_briar_overlook.png), [11_combat_debug_spawns_boss.png](screenshots/phase1/11_combat_debug_spawns_boss.png) | Regular, elite (golden crown), environmental hazard, and Briar Warden Boss verified visually in live combat. |
| Combat Categories and Damage Types | code-only | — | `Melee`/`Ranged`/`Magic`, `Physical` + 6 elements, and `Healing` exist in code; full combat verification pending Phase 2. |
| Combat Categories and Damage Types — Elemental interactions | code-only | — | 6 elemental reactions in `ElementalInteractions` + `CombatVFX`; live combat reaction test pending Phase 2. |
| Combat Categories and Damage Types — Status Effects | code-only | — | Poison, Slow, Confusion, HoT in `StatusComponent`; live status verification pending Phase 2. |
| Weapons and ability compatibility | code-only | — | 9 `WeaponCategory` catalog and compatibility locks exist in code; live weapon-swap test pending Phase 2. |
| Player abilities — Ability Library and Equipped Abilities | code-only | — | `AbilityRollSystem` + `PassiveAbilityEngine` exist in code; live ability swap/loadout test pending Phase 2. |
| Player abilities — Ability Rolls and upgrades | code-only | [02_market_quarter.png](screenshots/phase1/02_market_quarter.png) | Non-intrusive `Ability Roll Ready!` badge verified on level-up; live roll selection & Reroll Token test pending Phase 2. |
| Player abilities — Ability Synergies | code-only | — | Solo and Cooperative Synergies in `AbilityRunner`; live synergy activation test pending Phase 2. |
| Gear, loot, and crafting | code-only | [14_inventory_menu.png](screenshots/phase1/14_inventory_menu.png) | Inventory UI verified on controller; live upgrade/scrap/drop/equip flow pending Phase 2. |
| Gear, loot, and crafting — Loot frequency and special rarities | code-only | — | `LootTable` enemy drops & chest/boss priority exist in code; live loot drop test pending Phase 2. |
| Gear, loot, and crafting — Crafting | code-only | [23_interior_workshop.png](screenshots/phase1/23_interior_workshop.png) | Workshop interior & recipe unlock verified; live crafting UI flow pending Phase 2. |
| Economy and Gold | playable | [14_inventory_menu.png](screenshots/phase1/14_inventory_menu.png), [22_interior_merchant_shop.png](screenshots/phase1/22_interior_merchant_shop.png) | Gold balance updates live on HUD & Inventory; Merchant Shop interior verified; buy/sell transactions pending Phase 2. |
| Inventory, storage, and saving | playable | [14_inventory_menu.png](screenshots/phase1/14_inventory_menu.png), [27_interior_bank.png](screenshots/phase1/27_interior_bank.png), [21b_starting_home_personal_storage.png](screenshots/phase1/21b_starting_home_personal_storage.png) | Inventory tabs, Royal Bank interior, Starting Home Personal Storage UI, and Pause Save Game button verified; save/reload round-trip pending Phase 2. |
| Training Grounds | playable | [05_training_grounds.png](screenshots/phase1/05_training_grounds.png) | Training Grounds area, dummies, and live DPS HUD badge verified live; active dummy combat DPS test pending Phase 2. |

---

## `design/multiplayer.md`

| Section | Status | Screenshot Evidence | Implementation / Notes |
|---|---|---|---|
| Multiplayer participation | playable | [12c_couch_coop_3p.png](screenshots/phase1/12c_couch_coop_3p.png) | 1–4P couch player add/remove verified via Debug Menu; dedicated lobby UI & live network transport remain future phases. |
| Cooperative exploration | polished | [12_couch_coop_2p_split.png](screenshots/phase1/12_couch_coop_2p_split.png), [12c_couch_coop_3p.png](screenshots/phase1/12c_couch_coop_3p.png) | `CouchCameraRig` dynamic 2P split & merge and 3P couch rendering verified live with crisp SubViewport shadows and clean HUD. |
| Loot and item exchange | code-only | — | Personal loot & `Drop Item` interactables exist in code; live 2P drop/pickup test pending Phase 2. |
| Quest and story progression | code-only | — | Shared progress & `GroupVoteSystem` exist in code; live 2P story vote test pending Phase 2. |
| Combat and defeat | playable | [08e_meadow_briar_overlook.png](screenshots/phase1/08e_meadow_briar_overlook.png), [11_combat_debug_spawns_boss.png](screenshots/phase1/11_combat_debug_spawns_boss.png) | Downed state banner (`Approach & Hold △!`) and zero-penalty full-party respawn (`Party Revived — Regrouped at Fast Travel Point with no penalty`) verified live! |
| PvP Arena | playable | [06_pvp_arena.png](screenshots/phase1/06_pvp_arena.png) | PvP Arena visual enclosure & `Friendly Fire Active (No Rewards/XP)` HUD banner verified live; 2P duel test pending Phase 2. |

---

## `design/housing.md`

| Section | Status | Screenshot Evidence | Implementation / Notes |
|---|---|---|---|
| 1. Starting Home | polished | [21_interior_starting_home.png](screenshots/phase1/21_interior_starting_home.png), [21b_starting_home_personal_storage.png](screenshots/phase1/21b_starting_home_personal_storage.png) | Permanent Starting Home above the Inn (`Hearthstone Inn Room — OWNED`, 12-item limit) verified live via walk-in and Homes UI. |
| 2. Home Ownership and Tiers | playable | [21b_starting_home_personal_storage.png](screenshots/phase1/21b_starting_home_personal_storage.png) | All 4 tiered properties (`Hearthstone Inn Room`, `Canal Terrace Cottage`, `Guildhall Townhouse`, `Sunlit Hill Manor`) displayed cleanly in Homes UI; purchase/garden placement live test pending Phase 2. |
| 3. Buying, Selling, and Previewing Homes | code-only | [21b_starting_home_personal_storage.png](screenshots/phase1/21b_starting_home_personal_storage.png) | Preview/Buy buttons rendered cleanly; end-to-end buy/sell restriction flow pending Phase 2. |
| 4. Home Customization | code-only | [21b_starting_home_personal_storage.png](screenshots/phase1/21b_starting_home_personal_storage.png) | Wall/Floor/Lighting style controls rendered; live furniture placement & style cycling test pending Phase 2. |
| 5. Collectibles and Interactive Decorations | code-only | — | `HousingSystem.interact_with_decoration()` exists in code; live interactive decoration test pending Phase 2. |
| 6. Placement Limits | code-only | — | Per-tier capacities (`12`/`24`/`36`/`60`) enforced in `HousingSystem`; live cap test pending Phase 2. |
| 7. Personal Storage | playable | [21_interior_starting_home.png](screenshots/phase1/21_interior_starting_home.png), [21b_starting_home_personal_storage.png](screenshots/phase1/21b_starting_home_personal_storage.png) | Physical `Personal Storage` chest inside Starting Home opens Homes & Personal Storage UI cleanly via controller `Interact`. |
| 8. Multiplayer Housing | code-only | — | Instanced visit logic exists in `HousingSystem`; live 2P visit permission test pending Phase 2. |

---

## `design/settings.md`

| Section | Status | Screenshot Evidence | Implementation / Notes |
|---|---|---|---|
| General settings | playable | [17_settings_menu.png](screenshots/phase1/17_settings_menu.png) | Installation-wide `SettingsUI` opens from Pause Menu, navigates via controller D-pad/L1/R1, and saves/closes cleanly via Circle/B. |
| Controls and sprint options | playable | [13_pause_menu.png](screenshots/phase1/13_pause_menu.png), [10c_xbox_prompts_hud.png](screenshots/phase1/10c_xbox_prompts_hud.png) | Full `[input]` gamepad+keyboard InputMap, Hold/Toggle sprint, and PlayStation/Xbox/Steam/Keyboard prompt auto-switching verified live; full live key-capture rebinding remains lightweight. |
| Audio | playable | [17_settings_menu.png](screenshots/phase1/17_settings_menu.png) | All 5 volume sliders, Dynamic Range, Mono Audio, and Mute When Unfocused verified visually in Audio tab; OS mono/unfocused hooks partial. |
| Subtitles and dialogue | code-only | — | `DialogueUI` & `SettingsManager` subtitle options exist in code; live dialogue subtitle test pending Phase 2. |
| Language and localization | code-only | — | English default & selector exist; localization tables missing. |
| Gameplay assistance | code-only | — | Aim Assist, Interaction Highlight, Tutorial Hints exist in code; live toggle test pending Phase 2. |
| Damage numbers and combat effects | code-only | — | Damage number modes, custom colors, live preview exist in code; live preview test pending Phase 2. |
| Camera | polished | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png), [12_couch_coop_2p_split.png](screenshots/phase1/12_couch_coop_2p_split.png) | Fixed isometric camera framing, crisp shadows, and dynamic 1–4P split/merge verified live. |
| Interface and navigation | polished | [01_sunlit_plaza.png](screenshots/phase1/01_sunlit_plaza.png), [13_pause_menu.png](screenshots/phase1/13_pause_menu.png), [14_inventory_menu.png](screenshots/phase1/14_inventory_menu.png) | Controller-first focus visuals, L1/R1 tab cycling, clean single-row controller prompt bar, and wraparound verified live. |
| Accessibility | code-only | — | Color vision modes, high contrast, text scale exist in code; live visual toggle test pending Phase 2. |
| Graphics | code-only | — | Presets, FPS limits, HDR settings exist in code; Steam Deck & Windows testing pending. |
| Difficulty | code-only | — | Normal mode & Main-Zone lock exist in code; Easy/Hard/Extreme planned later. |
| Map screens and pausing | playable | [13_pause_menu.png](screenshots/phase1/13_pause_menu.png), [16_map_menu.png](screenshots/phase1/16_map_menu.png) | Local single-player/couch pause on Pause Menu and Map open verified via controller. |
