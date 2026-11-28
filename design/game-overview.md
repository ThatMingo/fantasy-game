# Fantasy Game — Game Overview

## Game concept

- **Theme:** Medieval fantasy.
- **Genre:** Hybrid of adventure, dungeon crawler, RPG, and hack-and-slash.
- **Experience:** Relaxed, approachable gameplay that does not require players to understand every small RPG detail.

## World and storytelling

- **World identity and variety:** Story Arc 1 follows a traditional medieval-fantasy direction overall. Subzones may introduce unusual or imaginative environments for added effect. Later Story Arcs may gradually explore more imaginative settings.
- **Storytelling:** Balanced storytelling with meaningful arcs, memorable NPCs, dialogue, and occasional cutscenes. Mystery, humor, and emotional moments suit the world, but story presentation should complement exploration and combat rather than interrupt them constantly.
- **Story structure:** Each Story Arc is a complete adventure with its own story, progression, climax, and satisfying conclusion. **Story Arc 1 is standalone.** Future Story Arcs may connect when narratively appropriate, but connections are not required.
- **Story Arc finales:** Completing a Story Arc is a major achievement that deserves a memorable, story-appropriate conclusion. Scripted animations, cutscenes, dialogue, and NPC reactions should celebrate or recognize the player's accomplishments as appropriate to the story.
- **Atmosphere:** Cozy and wholesome moments coexist with mystery, danger, and unsettling moments, as appropriate to each place. The Main Zone feels warm, welcoming, and safe; unknown areas can have a different mood. The world and its stories can occasionally become genuinely dark, frightening, tragic, or disturbing when appropriate, but these stronger moments are used sparingly and do not dominate the game's overall cozy, approachable identity.

## Visual direction

- **Presentation:** Stylized low-poly 3D with an isometric view. The mood reference is [mood_cozy_plaza.jpg](../reference/mood_cozy_plaza.jpg): it shows the feeling (warm stone, flowers, lanterns, market life), not the art style.
- **Color direction:** Vibrant with a softer touch: colorful, lively, and readable, with a gentler, cozier overall palette. Warm, welcoming colors suit the Main Zone, while unknown areas can use contrasting, more mysterious palettes appropriate to their mood.
- **Characters:** The world is inhabited by cute animal characters, including players, NPCs, merchants, nobles, and enemies.
- **Character appearance:** Rounded, anthropomorphic animals as chunky, readable low-poly models with clear silhouettes. They have oversized heads, roughly two-head-tall proportions, short compact bodies, tiny simplified limbs, and simple expressive faces. Species have subtly different builds while retaining the same cute proportions.
- **Clothing and armor style:** From basic medieval adventurer outfits to ornate fantasy equipment and restrained magical effects. Even heavily armored or dangerous characters stay cute and rounded. Avoid power armor, science-fiction designs, and over-the-top visuals.
- **Time and lighting:** A day/night cycle. Locations can also have their own lighting and atmosphere. Keep material colours distinct from the colour of the light. Use real cast shadows that affect the world and moving characters.

### Visual references

- Use *Sephiria* for character proportions and readability, and *Eastward* for lighting and shadow techniques that give the world depth.
- Avoid the relatively flat and uniform lighting of *Sephiria* while preserving its charm.
- The overall atmosphere should be warmer, more inviting, and cozier than *Eastward*.

### Animation and combat visual effects

- **Character animations:** Fluid, expressive, and responsive, maintaining the characters' charming appearance and personality.
- **Combat effects:** Attacks and abilities should have satisfying impact and distinctive visual effects without excessive visual intensity.
- Powerful abilities, Ability Synergies, and boss attacks may have more elaborate effects, but should remain restrained.
- Characters should feel like capable fantasy adventurers, not demigods. Avoid over-the-top attacks and exaggerated displays of power.
- Combat effects must maintain gameplay readability, including during four-player cooperative combat.
- **Sephiria** is the primary reference for combat visual intensity.

### Interface aesthetics

- Clean, modern interface design with subtle medieval fantasy styling.
- Menus and HUD should be intuitive, readable, and visually consistent with the game's artistic identity.
- Avoid excessive ornamentation, heavy decorative frames, and unnecessary visual clutter.

## Main Zone

- **Main Zone liveliness:** The Main Zone should feel rich, bustling, and alive, with animal NPCs and environmental activity, but never so crowded or cluttered that players struggle to see their own characters.
- **Main Zone appearance:** A grand medieval fantasy capital with a layered, multi-level appearance rather than a flat layout.
- **Main Zone scale and richness:** The Main Zone represents the kingdom's largest city and capital. It must feel like a genuinely large, thriving medieval fantasy city, with substantial districts, numerous interconnected streets, buildings, public spaces, and meaningful places to explore.
- Its scale should be communicated through both physical size and environmental richness. It must not feel like a small village or a handful of streets presented as a capital.
- Prioritize detailed, believable urban environments, lively activity, and varied spaces while maintaining clear navigation and gameplay readability.
- **Main Zone districts:** The capital is one spacious, connected Main Zone made of several substantial, distinct districts. Each district feels focused and cozy on its own, while together they create the sense of a grand city. Moving between districts is seamless, with no loading screens.
- **Navigable layers:** Streets, stairs, ramps, bridges, and terraces connect playable elevations naturally. The layered city is explorable, not merely a flat route with decorative levels.

## Camera and gameplay framing

- **Camera perspective:** A fixed-angle, moderately elevated isometric camera looks primarily down at the playable world while showing enough building height and environmental depth to communicate elevation. The camera follows the player at a fixed orientation. Solo zoom adjusts framing while preserving world scale.
- **Gameplay framing and scale:** The camera prioritizes a generous amount of visible, walkable ground, with characters relatively small in their surroundings but always easy to identify. Large scenic architecture must not reduce playable areas to tiny plazas or obscure players and their paths.
- **Sense of scale and readability:** Rooftops, towers, distant architecture, and landmarks suggest a larger capital beyond the immediate camera view. Maintain clear paths and character visibility without excessive foreground obstruction or visual clutter.

## Music and ambience

- **Music:** Music supports each area's mood: gentle and relaxing in safe places, becoming mysterious or intense when exploration or combat calls for it.
- **Music and ambience balance:** Music is very important and should remain the primary audio layer throughout the game. Ambient/environmental sounds are lighter and fainter, present only to enrich the mood and make each location feel alive—not to replace, compete with, or overpower the music. Use location-appropriate sounds such as church bells, conversations and other lively town sounds, wind, rustling vegetation, and waves when appropriate.

- Simple, pleasant synthesized music with a retro fantasy sound is sufficient during initial development.
- Initial music should complement the atmosphere and activities of each location.
- Elaborate orchestral soundtrack production is not required initially.
- The final musical style remains open and may evolve throughout development.

## World Design Quality

The game must feel like a cohesive, professionally designed fantasy world, not a collection of disconnected gameplay spaces or procedurally assembled-looking environments.

Every Zone and settlement should have a distinct identity, believable geography, intentional layout, and rich environmental detail. Places must feel as though they exist naturally within the world, with a history, purpose, and relationship to their surroundings.

Prioritize thoughtful level design, environmental storytelling, visual composition, and meaningful exploration over sheer map size or the quantity of placed objects.

The world should feel substantial, alive, and carefully crafted without becoming unnecessarily large, cluttered, or exhausting to navigate.

See [Environment and Level Design Standards](gameplay-spec.md#environment-and-level-design-standards).

## Platforms and project

- **Controls:** Controller support is essential, including PlayStation, Microsoft/Xbox, and Steam controllers. The game is designed primarily for controller play.
- **Target platforms:** Windows, **Apple Silicon (M-series) macOS** (no Intel/x86 Mac support), Linux, and Steam Deck. Steam Deck is the available Linux test hardware; general desktop Linux remains a target, but its performance cannot be treated as tested on separate Linux machines.
- **Project:** Initially a hobby project, with a possible Steam release.
- **Graphics ambition:** Prioritize a visually rich experience for powerful gaming PCs, while offering scalable graphics settings and a dedicated Steam Deck preset. The core game must remain smooth and responsive without depending on upscaling or generated frames.
- **Engine:** Godot 4 with typed GDScript.

## Setting and expansion

- Players are fantasy adventurers in a setting with distinct **Adventurers' Guild**, **Merchants' Guild**, and **Tradesfolk Guild** organizations, alongside merchants, nobles, craftspeople, and similar groups. Guild membership is voluntary; people can practice a profession independently of its guild.
- Smaller and more specialized guilds exist across the world. Many are encountered mostly through lore, NPC dialogue, or background details rather than extensive player interaction, helping the world feel larger and lived-in.
- Support for additional Zones, quests, and Story Arcs through future updates is required.
