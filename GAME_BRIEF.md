# Game Brief — the game I want to play

This is the game I'd love to play. My full definitions are in `design/`. Start with `design/GAME_VISION.md`. `design/terms.md` is the official glossary, so use its terms. Everything not defined here or in `design/` is yours to decide: design details, story, tools, process and documentation. Surprise me.

## The feeling

A cozy medieval fantasy adventure RPG: adventure, dungeon crawling and satisfying hack-and-slash combat in a world that feels alive. Think of an approachable, Nintendo-style Skyrim. The combat feel and charm of *Sephiria* were the original inspiration.

- It's cozy in **atmosphere**, not easy in gameplay. Warmth, wonder and belonging sit next to danger, mystery and the occasional dark moment.
- It starts as "let's go on an adventure" and slowly becomes "this is who I am in this world".
- The world doesn't revolve around the player. People have their own lives, and places have history. You explore because you're curious, not just for rewards.

## Playing with friends (top priority)

Co-op should feel like **friends sharing a fantasy life and going on adventures together**. See `design/multiplayer.md`.

- 1–4 players. **Local Couch Play comes first.** Network Play and hybrid play come later, so build in a way that doesn't block them.
- The couch camera is shared when players are close, splits when they separate, and merges when they regroup.
- Friends can split up to explore a Zone and regroup for major objectives and bosses.
- No friendly fire. Downed players can be revived by friends, and defeat has no penalty.
- Loot, map revelation and discoveries are personal to each character.

## The world

- **Characters:** cute, rounded animal folk (players, NPCs, merchants, nobles, enemies). Big heads, about two heads tall, simple expressive faces, clear silhouettes.
- **The Main Zone:** the kingdom's capital and the players' home base. Warm, safe and bustling, with layered, navigable levels (streets, stairs, bridges, canals, terraces) and distinct districts.
- **Zones:** substantial, Guided-Open areas with a clear Main Objective and freedom to explore off the path, including Subzones.

## Look and sound

- **Stylized low-poly 3D** with a fixed-angle **isometric camera**, cozy and warm.
- **A day/night cycle**, plus locations with their own lighting, and real cast shadows.
- `reference/mood_cozy_plaza.jpg` shows **the feeling** I want (warm stone, flowers, lanterns, market stalls, canal). It does **not** show the art style; don't copy the pixel art.
- The palette, lighting techniques, modeling style and art details are your call.
- Combat effects should feel punchy but restrained and stay readable with four players.
- Music is the main audio layer, with ambient sounds quieter. Simple synthesized retro-fantasy music is fine to start with.

## Platform

- **Godot 4**, typed GDScript, built for **controllers first** (PlayStation, Xbox, Steam).
- The main development and test machine is an **Apple Silicon Mac**. Windows and Steam Deck testing comes later.

## First playable goal

A small part of the **Main Zone**, a path out into **one Zone with enemies**, and **two players in Local Couch Play** exploring and fighting together on controllers.

Start small and build up toward everything in `design/`.

## Bigger systems for later (defined in `design/`)

Network Play and hybrid play · Character Creation and Character Builds · Abilities, Ability Rolls and Ability Synergies (including Cooperative Ability Synergies) · Gear, loot, Crafting and the Stitching Shop · Homes (`design/housing.md`) · Adventurers' Guild, Merchants' Guild, Tradesfolk Guild and Guild Contracts · Fast Travel · Story Arcs · group voting on story decisions · Training Grounds · PvP Arena.
