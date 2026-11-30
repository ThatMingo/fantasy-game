# Fantasy Game — Gameplay Design

## Gameplay parameters

- **Zone duration:** Each Zone contains approximately **45–90 minutes of Main Story gameplay**, excluding optional content.
- **Players:** **1–4**, solo or cooperative, through local couch play or network play.

## First-time player experience

- The game uses a **hybrid introduction**: a short, natural introduction teaches essential controls and mechanics through gameplay rather than a lengthy, intrusive tutorial.
- Players gain freedom to explore early, while more advanced mechanics are introduced gradually through play.
- Optional tutorial hints remain available.

## World and Zone structure

- The game uses a **zoned open-world structure**.

### Main Zone

- The **Main Zone** contains merchants, buying/selling, upgrading, resting, obtaining quests, and other activities.
- The Main Zone is both a functional hub and a bustling, explorable capital with distinct districts, daily life, optional activities, discoveries, secrets, and a selection of quests within the city.
- The Main Zone is generally **very safe**. Regular combat does not occur in public areas; limited, relatively easy combat encounters may take place in enclosed or isolated locations as part of specific quests or activities, without undermining the city's welcoming atmosphere.

### Zone structure and pacing

- Zones are **Guided-Open**: each Zone has a clear Main Objective, with freedom to explore beyond the main route, visit optional locations, and undertake additional activities.
- Zones can be large and contain Subzones: buildings, caves, structures, off-path locations, and other areas. A Subzone can be a single room or a large complex. Some are optional.
- **Zone scale and richness:** Zones represent substantial geographical areas of the game world, not single screens, tiny rooms, or small environments artificially extended with obstacles.
- Each Zone should feel expansive, rich, detailed, and thoughtfully designed. Prioritize environmental complexity, meaningful locations, varied layouts, and content density over sheer map size.
- **Zone pacing:** Main Story duration must not be artificially extended through unnecessarily long travel routes, repetitive encounters, empty environments, or filler objectives. Exploration and movement should feel purposeful while allowing peaceful, atmospheric moments and natural breathing room.
- Zones are **persistent and revisitable**. After the main storyline, they can contain further activities such as Guild Contracts, hunts, optional dungeons, resources, or new quests.
- Completing a Zone's Main Objective **does not force the player to leave**. Players can continue exploring and return to the Main Zone when they choose.

### World transportation and Fast Travel

- **World transportation:** Roads connect cities, villages, and other locations. Caravans, merchants, traders, and other travelers use this network; not every place sees frequent traffic. Travel should feel like part of the world's daily life.
- **Between Zones:** Transitions use a themed loading animation representing travel, such as players riding in a caravan.
- **Within a Zone:** Movement is seamless, without loading screens.
- **Subzones:** Entering Subzones ordinarily requires no loading screen; exceptionally large or technically demanding Subzones may use one when justified by performance.
- **Fast Travel:** Caravan routes, camps, and villages let players bypass parts of previously explored Zones. Physical wagons or carts serve as Fast Travel access points.
- Interacting with a wagon opens the **World Map** in travel-selection mode. The player's current position is shown as a **red dot**, and discovered wagon locations appear as travel destinations.
- Wagon locations become available for Fast Travel when discovered. Undiscovered wagons are not automatically revealed. The World Map and caravan travel map are the same underlying map.
- Each Zone has a **maximum of 4 Fast Travel Points**: one at the start of the Zone, with any remaining points spread evenly throughout it.
- Fast Travel Points are safe areas such as camps or villages, with a few NPCs and structures such as tents or buildings. They may offer Side Quests, merchants, and other interactions.
- A Fast Travel Point is unlocked when the character enters it for the first time.
- When all players are defeated, they respawn at the unlocked Fast Travel Point closest to their current objective, without placing them ahead of their current gameplay progress or allowing them to bypass unfinished objectives or encounters.

### Story Arc structure and progression

- **Story Arc scope:** Each Story Arc is a complete adventure containing **7–11 Zones** and **8–16 hours of Main Story content**, excluding optional content. The Main Story duration requirement applies individually to every Story Arc, including Story Arc 1.
- Zone objectives may include rescue, collection, investigation, and other quest types.
- **Main Quest structure:** Each Story Arc has one overarching Main Quest, consisting of interconnected Main Story Quests that advance its narrative.
- **Quest progression:** Players generally follow one Main Story Quest at a time, although multiple may occasionally be active when narratively appropriate. The Main Quest progresses naturally through story events, discoveries, and relevant NPC interactions.
- **Main Zone involvement:** Story Arcs generally begin in the Main Zone. Returning to the Main Zone should occur when the story calls for it, rather than being mandatory between Main Story Quests.
- Additional quests and activities can be found through exploration, NPCs, locations, and events.
- Each Story Arc should include enough quests, exploration, and optional activities from the outset to provide substantial play even after its main story is finished. Finishing an arc does not require a separate endgame system or newly unlocked post-arc content. Future updates can add further Story Arcs.

### Environment and Level Design Standards

- **Intentional world layout:** All Zones must be designed as believable places rather than gameplay boxes populated with objects. Geography, terrain, architecture, vegetation, roads, paths, and landmarks must form coherent environments. Every major area should have a recognizable identity and purpose within the world.

- **Natural environment design:** Forests, meadows, beaches, mountains, valleys, rivers, lakes, wetlands, caves, and other natural environments must feel like thoughtfully crafted landscapes, not flat surfaces decorated with randomly placed environmental assets. Terrain shapes, elevation, vegetation, water, rock formations, clearings, and other natural features should form believable, interconnected environments with their own character.

- **Geographical coherence:** Natural features should relate logically to one another. Rivers follow terrain, coastlines shape nearby landscapes, vegetation responds to the surrounding environment, and paths develop naturally through traversable areas. Environmental transitions should feel convincing rather than abruptly switching between unrelated terrain types. Fantasy environments may depart from real-world geography when their unusual characteristics are intentional and internally coherent.

- **Natural exploration and variety:** Wilderness should contain meaningful geographical variation, such as clearings, dense vegetation, elevation changes, overlooks, sheltered areas, natural passages, distinctive formations, and hidden locations where appropriate. Avoid uniform terrain, repetitive tree placement, randomly scattered rocks, and artificial obstacle arrangements used merely to make an area appear complex. Natural environments should reward observation and exploration without requiring constant activities or discoveries.

- **Functional settlement design:** Cities, villages, ports, camps, and other settlements must reflect how their inhabitants live and work. Buildings, streets, markets, docks, workshops, homes, and public spaces should be organized according to their functions, geography, and natural movement patterns—not placed randomly to fill empty space.

- **Spatial hierarchy:** Large environments should have recognizable primary routes, secondary paths, landmarks, distinct subareas, meaningful destinations, and opportunities for exploration. Their arrangement should feel natural to the environment rather than following an artificial grid, repetitive corridor pattern, or collection of isolated rooms.

- **Richness over size:** Environmental depth should come from varied terrain, architecture where appropriate, meaningful locations, layered scenery, environmental details, discoveries, and thoughtful use of space. Large empty areas, unnecessarily long connecting routes, artificial obstacles, and repetitive filler must not be used to create the illusion of scale or extend gameplay duration.

- **Deliberate asset placement:** Reusing environmental assets is expected, but obvious copy-paste patterns, identical arrangements, mechanically repeated decoration clusters, and uniform spacing must be avoided. Variation should come from purposeful composition and environmental context, not merely randomizing object positions.

- **Natural boundaries and transitions:** Playable boundaries must fit the geography and architecture of the world. Avoid arbitrary rectangular borders, unexplained walls, artificial-looking terrain barriers, and abrupt environmental cutoffs. Areas should suggest a coherent world extending beyond the playable space, even where separate Zones require transitions.

- **Atmosphere and breathing room:** Not every space needs combat, loot, or interaction. Peaceful forest paths, open meadows, scenic coastlines, quiet streets, and other atmospheric areas are valuable when they enhance the sense of place. Richness does not require constant activity, maximum object density, or clutter.

- **Appropriate structure:** These principles apply according to the environment's purpose. A building interior may be a single room, a dungeon may contain corridors, and a forest may have stretches of quiet wilderness. Such elements are acceptable when they belong naturally to the environment. They must not become the default construction method for entire Zones.

## Exploration and quests

- Exploration offers hidden chests, secret passages, collectibles, hidden rooms, environmental puzzles, interactive mechanisms, and optional challenges. Puzzles add variety without dominating the game.
- **Quest guidance** highlights general objective areas on the map rather than always revealing exact targets. Some objectives require investigation, clues, or exploration, without leaving players needlessly lost.
- **Side Quests and quest completion:** Side Quests are optional quests separate from the Main Quest. Main Story Quests and regular Side Quests are one-time experiences per character; Guild Contracts remain repeatable.
- Most quests have defined outcomes. **Rare, meaningful choices** can affect NPCs, relationships, story outcomes, or parts of the world; extensive branching is not the norm.

### NPC dialogue

- **Popup dialogue:** Interacting with an NPC who has no relevant quest or story dialogue displays a small speech bubble with a short line of dialogue or monologue, such as an everyday remark. It does not open a dedicated dialogue screen.
- **Full-screen dialogue:** Interacting with an NPC who has relevant quest or story dialogue opens a dedicated full-screen dialogue presentation for the conversation. A closer view of the NPC with a dedicated dialogue box is a possible presentation; the exact visual layout remains open.

### World Map and Zone Map

- **World Map and Zone Map discovery:** Both maps combine approximate prior knowledge with exploration-based revelation. Unexplored areas show faded, simplified, approximate previews—as though the character has heard about them but does not know their precise layouts or details.
- Exploration progressively clears **fog of war** and reveals accurate terrain, paths, structures, landmarks, and other details. Revealed information remains visible permanently.
- The **Zone Map** uses this same approach at a detailed local scale, preserving classic fog of war alongside approximate previews of unexplored areas.
- The **World Map** progressively gains detail, lines, color, landmarks, roads, and geographical features as players discover the larger world.
- Secrets and hidden or undiscovered locations are not automatically disclosed by either map's approximate previews; they become visible through discovery.
- Players use two full-screen maps: a **World Map** showing the world's Zones and a more detailed **Zone Map** for the current Zone.
- Map exploration and discoveries are tracked separately for each character, including in multiplayer.

### Exploration and quest rewards

- Exploration should provide a mixture of **common rewards** (Gold, XP, crafting materials, consumables, and occasional equipment), **valuable rewards** (rare equipment, crafting recipes, cosmetics, and other meaningful items), and **exceptional rewards** (Ability Rolls, permanent unlocks, exceptionally rare treasures, and other special discoveries).
- Players should not always know what they will find. Hidden locations, secrets, puzzles, and optional challenges can offer particularly exciting rewards without making every discovery equally valuable.
- **Every quest awards Gold and XP as its basic completion rewards** to eligible characters. Quests may also provide additional rewards suited to their difficulty, purpose, or significance. Helping with a quest already completed does not grant its one-time rewards again.

### Guilds and Guild Contracts

- Multiple **distinct guilds** exist in the world. Each is an independent organization representing specific professions, interests, or activities, somewhat like a professional association or union in a medieval fantasy setting.
- **Guild membership is voluntary.** People may practice a profession whether or not they belong to its guild. Contracts reflect the purpose and responsibilities of the guild offering them.
- **Adventurers' Guild:** Represents adventurers, explorers, fighters, and related pursuits. Its contracts focus on combat, exploration, and adventuring tasks.
- **Merchants' Guild:** Represents merchants, traders, commerce, and the movement of goods. Its contracts can involve trade, finding or acquiring goods, collections, and deliveries.
- **Tradesfolk Guild:** Represents people working in skilled trades and everyday professions, including blacksmiths, carpenters, farmers, bakers, innkeepers, and other craftspeople. Its contracts reflect their needs, including materials, supplies, resources, and suitable professional tasks.
- **Other guilds:** Smaller and specialized guilds also exist throughout the world, even when players rarely interact with them. They can be mentioned through lore, NPC conversations, and background or environmental details to make the world feel larger and more believable.
- **Guild Contracts:** A repeatable form of Side Quest, offered through the existing guild system in the Main Zone. They include both quick jobs and substantial missions and can encourage visits to previously explored Zones.
- Guilds communicate **in-world difficulty ratings** and relevant contract information. The ratings provide credible advice about danger or suitability, especially for inexperienced adventurers, rather than existing only as an artificial UI label.

## Character Creation and stats

- There are **no fixed character classes**. Players create their own playstyle through their choices of weapon, abilities, attributes, and gear.
- At Character Creation, the player chooses:
  - A **playable animal species**, from **6–8 initially available species**.
  - **1 starting weapon**.
  - **1 starting Active Ability** from a pool of **10 Active Abilities**.
  - **1 starting Passive Ability** from a pool of **10 Passive Abilities**.
  - How to allocate **10 starting Stat Points**.
- During Character Creation, players can move back and forth between starting weapon and ability selection. They can change their choices until pressing **Ready**, which locks in their selections.
- When a starting weapon is selected, abilities incompatible with that weapon are **greyed out and cannot be selected**.
- Species choice is **cosmetic only** and does not affect gameplay. Additional playable species can be discovered, earned, or unlocked over time.
- **Attributes** have base values. Players allocate Stat Points to the attributes they choose.
- **Every Character Level grants +1 Stat Point.**
- **Damage Attribute scaling:** Each Stat Point allocated to Strength, Fire, Water, Ice, Earth, Wind, or Lightning increases the corresponding base damage value by 1.
- **Attribute balancing:** Individually balance the effects of Stat Point allocation across all Attributes, accounting for their different numerical scales, gameplay impact, interactions, and potential for extreme specialization.
- **Numerical scale:** Keep gameplay values small, readable, and meaningful. Avoid unnecessary numerical inflation across character progression, equipment, abilities, enemies, and future Story Arcs.
- **Character Level cap:** The game has a fixed Character Level cap for the current release. Future Story Arcs increase the level cap, allowing existing characters to continue leveling.
- Reaching the Character Level cap prevents further leveling and obtaining rewards associated with Character Level increases, including Stat Points and level-based Ability Rolls.
- All other progression systems remain available after reaching the level cap, including acquiring and upgrading abilities through other sources of Ability Rolls, acquiring and upgrading equipment, and unlocking content.
- In the **Main Zone**, players can freely redistribute their allocated Stat Points among **Attributes**. Redistribution is not available outside the Main Zone. The chosen allocation remains in effect until the player changes it again.
- A character's allocated attributes and gear influence how effective their chosen fighting style and abilities are, including abilities outside their primary fighting style. Players can specialize or create hybrid builds.
- Recognizable fantasy archetypes, such as mages and warriors, emerge from player choices rather than class selection.

### Allocatable Attributes

Players can allocate Stat Points directly to these **15 Attributes**:

| Attribute | Effect |
|---|---|
| **Strength** | Increases Physical damage. |
| **Defense** | Reduces incoming Physical and elemental damage. |
| **Attack Speed** | Increases basic attack speed with Melee, Ranged, and Magic weapons. |
| **Evasion** | Gives incoming Physical and elemental attacks a chance to miss. |
| **Critical Chance** | Increases the chance of a critical hit from basic attacks and damaging abilities, whether Physical or elemental. |
| **Critical Damage** | Increases the critical-hit damage multiplier above the base **2×**. |
| **Stamina** | Increases maximum Stamina, used for dodging and heavy or special non-magical attacks. |
| **Mana** | Increases maximum Mana. |
| **Health** | Increases maximum Health (HP). |
| **Fire** | Increases Fire damage. |
| **Water** | Increases Water damage. |
| **Ice** | Increases Ice damage. |
| **Earth** | Increases Earth damage. |
| **Wind** | Increases Wind damage. |
| **Lightning** | Increases Lightning damage. |

### Health regeneration and healing

- **Health Regeneration** restores Health over time. It can be improved through gear, abilities, and other effects.
- **Healing** is available as an ability.
- **Healing potions** are the primary way to restore Health. Players start with **3 charges**, can increase their capacity through upgrades, and each charge restores a percentage of maximum Health.
- Potion charges are refilled through merchants for Gold. Refills are cheaper in the Main Zone and at Fast Travel Points because these are safe locations. Players may also encounter merchants offering potion refills in unsafe areas, where refills can be more expensive.

## Character appearance and customization

- For appearance, Character Creation offers only a choice of animal species, with predefined designs; there is no gender selection or detailed appearance editor.
- Species can have subtly different body proportions, such as broader or slimmer builds and distinct ears or tails. All retain the same cute, compact proportions.
- Every species starts in simple adventurer clothing.
- Equipped clothing, armor, hats, and weapons visibly change the character's appearance.
- All species can wear the same equipment, with its visuals adapted to their body shapes. Animal features such as ears and tails are usually preserved, although some equipment may conceal them.
- Players can collect and wear purely cosmetic accessories, such as scarves, hats, and backpacks, without affecting stats.
- Equipment retains its original colors; clothing and armor cannot be recolored or dyed.

### Stitching Shop

- The **Stitching Shop** is located in the **Main Zone**. It allows players to change equipment appearances without changing their stats.
- To permanently unlock an equipment appearance in their catalog, players must bring that physical item to the shop and pay Gold. The item is destroyed when its appearance is added to the catalog.
- Applying an unlocked appearance to equipment costs Gold each time.
- A weapon can use an unlocked appearance only from the same **Weapon Category**.
- Newly equipped gear displays its own original appearance. An appearance applied to the previous item does not carry over; players must visit the shop and pay to apply one again.

### Species-changing shop

- A dedicated shop in the **Main Zone** lets players change to any species they have unlocked, free of charge.
- Changing species preserves the character's progression, equipment, attributes, and abilities.

## Gameplay and combat

- The overall experience balances combat, exploration, and quests, with a **slight emphasis on combat**.
- Combat has a **balanced action** difficulty baseline. Regular encounters are manageable but can punish careless play; stronger encounters and bosses require greater attention.
- **Combat feel:** Fast and fluid leaning within balanced action: responsive movement, quick satisfying attacks, and meaningful dodging and positioning without becoming excessively technical or slow.
- **Defensive mechanics:** Combat includes dodging, blocking, and parrying.
- **Sprint:** By default, tapping the Dodge button dodges; holding it while moving sprints. Sprinting consumes no Stamina, while dodging and applicable combat actions still use Stamina. Sprint controls support a Hold or Toggle setting, with dodging accessible in either mode.
- **Some bosses and optional content are harder** than the main path.
- Players must **feel their character become stronger**. An enemy such as a skeleton from an early Zone should feel easier when revisited after progressing through several more Zones.

### Enemy respawning and encounter spawning

- Regular enemies **respawn when players leave a Zone and return later**. Defeated enemies do not automatically respawn during the same visit.
- Encounters may **spawn additional enemies**, including reinforcement waves triggered by combat events or other circumstances. This is spawning, **not respawning**.
- Not all bosses are one-time encounters. Story-specific bosses may remain permanently defeated in a character's own story progression when appropriate to the narrative. Other bosses can respawn and be fought repeatedly, supporting replayability and giving players reasons to revisit previously explored Zones.
- Characters can fight previously defeated Main Story bosses again when helping other characters progress through their story, without receiving previously earned one-time quest rewards.
- Previously visited Zones may remain dangerous, but growing character strength should make older enemies noticeably easier.

### Combat encounter variety

- Combat includes **regular encounters** against small groups, **elite enemies** that demand more attention, **reinforcement waves**, **environmental encounters** involving terrain, obstacles, or hazards, occasional **large encounters** against many enemies, and distinctive **boss encounters** with special attacks, behaviors, and mechanics.
- Simple encounters remain common; larger and more complex battles add variety and memorable challenges without making every fight elaborate.

## Combat Categories and Damage Types

- **Combat Categories:** **Melee**, **Ranged**, and **Magic** describe broad ways of fighting. Characters can combine these in hybrid builds.
- **Damage Types:** **Physical** and six **elemental Damage Types**: **Fire**, **Water**, **Ice**, **Earth**, **Wind**, and **Lightning**.
- Damage Types are separate from Combat Categories. Elemental damage is not exclusive to Magic: Melee, Ranged, and Magic attacks can use it. Weapons may deal Physical damage, elemental damage, or both.
- Each element has its own identity and can support a specialized build. Attributes and gear can influence elemental damage effectiveness.
- **Healing** is part of Magic, not a Damage Type.

### Elemental interactions

- Elemental combinations are **meaningful but optional**. They should produce noticeable, interesting effects that reward experimentation with weapons, abilities, and cooperative synergies.
- Interactions can influence combat and the environment, but players who prefer straightforward combat should remain effective without needing to memorize or master elemental combinations.

### Status Effects

- **Poison is a Status Effect**, not a seventh element or separate Damage Type.
- The game includes both negative and positive **Status Effects**. Established examples include **Poison** (damage over time), **Slow** (slower movement or other applicable actions), **Confusion** (temporary disruption to behavior or control), and **Healing over Time (HoT)** (gradual Health restoration). These are examples, not an exhaustive list.
- Weapons, abilities, enemies, environmental hazards, and other gameplay interactions can apply Status Effects.

## Weapons and ability compatibility

- A player has **one weapon equipped at a time**, but can carry other weapons and **change the equipped weapon whenever they want**, including while exploring a Zone.
- Weapons belong to **categories**. Each category can contain different individual weapons; not all weapons of the same category are identical. The game offers a varied selection of medieval fantasy weapons supporting Melee, Ranged, Magic, and hybrid builds.
- Abilities are widely available across different builds, but **not every ability works with every weapon**.
- Weapon-dependent melee abilities need a suitable melee weapon; staff-cast spells need a staff or suitable casting weapon; hand-cast spells can be used without a staff requirement.

## Player abilities

### Ability Library and Equipped Abilities

- Newly discovered abilities are added to the **permanent Ability Library** immediately and retained between Zones.
- Players can equip up to **2 Active Abilities and 3 Passive Abilities** at a time.
- Players can freely change their Equipped Abilities **in the Main Zone**.
- Equipped Abilities are generally **locked while in a Zone**; the one-time New-Ability Swap described below is an exception.
- When a player discovers a new ability in a Zone, they get a **one-time choice** to equip it immediately, using an available slot or replacing an equipped ability of the same type, or to keep their currently Equipped Abilities.
- Equipped Abilities can receive upgrades while exploring a Zone.

### Ability Rolls and upgrades

- Ability acquisition and upgrades use a **randomized roll system**.
- Each roll presents **3 random options**; the player chooses **1**.
- **Reroll Tokens** allow players to reroll the options presented by an Ability Roll. They are moderately available through gameplay, quests, and exploration, and can occasionally be purchased from merchants. They should help players recover from unlucky rolls without making random choices meaningless.
- Ability Rolls are awarded through:
  - Character leveling periodically grants Ability Rolls. They should feel like meaningful, recurring progression rewards—not so frequent that abilities become trivial to acquire, but not so rare that character development feels slow. The exact level interval should be balanced against leveling speed and Ability Rolls earned through quests, Zone completion, and exploration.
  - **Zone completion**: completing the Zone's Main Objective immediately awards an Ability Roll. The roll remains available until the player chooses to use it; it must not automatically open or interrupt gameplay. Zone endings may include special animations, cutscenes, or other events, which the roll must not disrupt.
  - **Special quests**.
  - **Hidden events and locations**.
- Each ability has **3–5 levels**.
- An owned ability levels up **when that same ability appears in a roll and is selected**. Ability Levels do not increase through stat allocation or ordinary character leveling alone.
- Ability improvements follow a **linear progression**.
- The **final Ability Level** is the ability's **Final Form**, providing a special enhancement or effect.
- Fundamentally different abilities exist as **separate abilities** in the Ability Library.

### Ability Synergies

- Specific combinations of abilities can produce **synergy effects**.
- A player has two controller inputs for their **two equipped Active Abilities**.
- **Pressing both Active Ability inputs together** activates a synergy when that combination has a defined synergy.
- The outcome depends on the combination: it may create a new combined attack or activate/enhance the original abilities with an additional effect.
- Synergies can also occur **between abilities used by two or more players**.
- Cooperative synergies can activate through **coordinated timing** or **interactions between ability effects**, depending on the synergy.
- Weapon attacks and abilities can also interact, including through their elemental effects. Selected combinations may produce additional effects involving a weapon attack, an ability, or both equipped Active Abilities; not every combination has a synergy, stacks, or provides a benefit.
- Such interactions can affect combat and the environment. Advanced effects can arise from abilities and their interactions without requiring a separate basic Damage Type for every effect.

## Gear, loot, and crafting

- Weapons and other gear provide stats and can have **one optional Equipment Passive Effect per item**. Equipment Passive Effects are provided by equipped gear and are separate from player abilities; they do **not** occupy any of the player's **3 Passive Ability slots**.
- Gear can be upgraded through **1–6 upgrade levels**. Gear Rarity determines the baseline maximum number of upgrade levels, with individual items supporting up to one level more or less than their rarity's baseline, within the overall limit of 1–6. **Godlike equipment always supports exactly 6 upgrade levels.**

| Gear Rarity | Baseline | Possible maximum upgrade levels |
|---|---:|---:|
| Common | 1 | 1–2 |
| Uncommon | 2 | 1–3 |
| Rare | 3 | 2–4 |
| Epic | 4 | 3–5 |
| Legendary | 5 | 4–6 |
| Godlike | 6 | 6 |

- **Equipment upgrades do not fail.** An upgrade succeeds when its requirements are met; equipment is not lost or downgraded by an upgrade attempt.
- Higher-rarity weapons generally have **stronger base stats** and **greater potential strength after upgrades** than lower-rarity equivalents, while preserving differences between weapon types and builds.
- Players can **sell, drop, or scrap** gear. Scrapping provides ingredients.
- **Equipment complexity:** Moderate, with multiple armor and accessory equipment slots and meaningful choices for different builds, while keeping comparisons and management straightforward.

### Loot frequency and special rarities

- Equipment should drop **occasionally** from enemies, not frequently enough to produce constant ground clutter or repeated interruptions to evaluate upgrades.
- **Chests, secrets, exploration, and other rewards** are more important sources of equipment than ordinary enemy drops.
- Equipment discoveries should feel meaningful and rewarding rather than routine.
- **Legendary and Godlike** gear should have distinctive visual appearances, interesting effects, exceptional power, and genuine rarity.
- Legendary equipment is rare, powerful, and exciting to discover. **Godlike** gear is **vastly rarer and significantly more powerful**; it is the ultimate rarity and should outclass Legendary equipment, not merely provide a small numerical increase. Obtaining Godlike gear should feel like a major achievement.
- Godlike equipment is intended to supersede Legendary equipment in power.

### Crafting

- Crafting is **recipe-based**. Players discover recipes through exploration, quests, NPCs, and other activities, rather than experimenting with ingredient combinations.
- Once learned, a recipe remains permanently available for repeated use **by that character**, provided they have the necessary ingredients. Each character has their own learned recipes, which cannot be transferred to another character, including through the Bank.
- There are no crafting skill levels or crafting profession progression. A learned recipe and its required ingredients are sufficient to craft an item.
- Crafting is **optional but rewarding**, with substantial depth for players who enjoy gathering ingredients, discovering recipes, and making equipment. Powerful equipment can also be obtained through loot, quests, and exploration without crafting.
- Crafting takes place at specialized workshops in the **Main Zone**, such as blacksmiths and tailors, not at Fast Travel Points.
- Crafting ingredients can be obtained through gathering in the environment, defeating enemies, hidden locations and chests, merchants, and scrapping unwanted weapons or gear. Merchants at Fast Travel Points, including camps and villages, may sell ingredients.
- Craftable items include weapons, armor, accessories, cosmetic items, utility items, and other useful creations.
- Equipment can be crafted at **Common, Uncommon, Rare, Epic, and Legendary** rarity. **Godlike equipment cannot be crafted.** The rarest craftable equipment requires difficult-to-obtain recipes and ingredients.

## Economy and Gold

- **Balanced economy:** Everyday purchases and essential services should be comfortably affordable through normal gameplay.
- Valuable equipment, major upgrades, and special purchases should encourage some saving.
- Gold should remain useful throughout progression, while players gradually feel wealthier.
- Excessive grinding should not be necessary to afford ordinary expenses.

## Inventory, storage, and saving

- Players have separate inventories for regular items and crafting ingredients.
- **Regular inventory:** Used for weapons, armor, accessories, quest items, and other regular collected objects, with limited but expandable carrying capacity. Excess gear can be kept in Personal Storage.
- **Materials inventory:** Crafting ingredients are stored separately and have unlimited carrying capacity.
- The machine owner (the **Player**) can create up to **5 separate characters**. Couch guests use separate Guest characters; see [Profiles, characters and joining](multiplayer.md#profiles-characters-and-joining). Creating a new character means starting a new game. Each character keeps their own levels, attributes, abilities, equipment, inventory, storage, story and quest progression, map exploration, and discoveries. The only exceptions to character separation are the shared Bank, unlocked animal species, and Stitching Shop appearance catalogs described below.
- A **Bank** in the Main Zone provides **10 shared item slots** for transferring items among those characters. Personal Storage remains separate. Guest characters have no Bank access.
- **Inventory screen** contains only the character's own items: Equipment, Regular inventory (Bag), and Materials. Merchants open their own trade screen when the player talks to them, and the Bank opens only at the Bank in the Main Zone.
- Unlocked animal species and Stitching Shop appearance catalogs are **shared across all characters**. Unlocking a cosmetic appearance once makes it available to every character; applying one still costs Gold.
- Progress saves **automatically during gameplay**. Players can also save manually at designated locations, such as camps, villages, and the Main Zone; manual saving is optional.

## Training Grounds

- The **Training Grounds** are in the **Main Zone**, where players can experiment with Character Builds, weapons, gear, and ability combinations using only equipment and abilities they have already acquired. Undiscovered equipment and abilities are not available for testing.
- Training includes **stationary training dummies** for testing attacks, damage, abilities, and synergies, and **practice enemies** that move and attack for combat testing.
- Training is **risk-free**: players may take damage, but cannot die during training. Their health is fully restored after training.
- Training provides **detailed combat feedback**, including damage numbers, damage per second (DPS), critical hits, and other useful combat statistics.
- Training provides **no rewards**: no XP, loot, crafting ingredients, or other resources.

## Related specifications

### Housing

See [housing.md](housing.md) for the full Housing System specification.

### Settings

See [settings.md](settings.md) for the full settings, camera, and pause behavior specification.

### Multiplayer

See [multiplayer.md](multiplayer.md) for the full Multiplayer specification.
