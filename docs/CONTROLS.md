# Hearthbound Tales — Controls Layout

All actions are mapped controller-first (DualSense primary), with full support for PlayStation, Xbox/Microsoft, Steam Deck, and desktop Keyboard/Mouse. Each Local Couch Play player is routed strictly by their own controller device ID with automatic per-player button glyph detection (overridable per player in **Settings -> Controls -> Button Glyphs**).

---

## Gameplay Context

While a player is in **Gameplay** context, controller events are consumed by `InputRouter` so gameplay inputs never trigger UI focus navigation, accept/cancel, or tab switching in another player's open menu.

| Action | DualSense (PlayStation) | Xbox | Steam Deck | Keyboard (P1) | Notes |
| --- | --- | --- | --- | --- | --- |
| Move | Left Stick | Left Stick | Left Stick | `W` `A` `S` `D` | Camera-relative isometric movement |
| Aim | Right Stick | Right Stick | Right Stick | Movement direction | Orients attacks and abilities |
| Basic Attack (3-hit combo) | `□` (Square) | `X` | `X` | `J` | Hold to charge Heavy Attack |
| Heavy Attack | `R2` | `RT` | `R2` | `Z` | Consumes Stamina; inflicts heavy stagger & knockback |
| Dodge (tap) / Sprint (hold or toggle) | `✕` (Cross) | `A` | `A` | `Space` | Dodge consumes Stamina & grants i-frames; Sprint consumes 0 Stamina |
| Block (hold) / Parry (tap) | `L1` | `LB` | `L1` | `L` | First 0.20s is the Parry window |
| Active Ability 1 | `R1` | `RB` | `R1` | `Q` | Equipped Active slot 1 |
| Active Ability 2 | `L2` | `LT` | `L2` | `E` | Equipped Active slot 2 |
| Ability Synergy | `R1 + L2` | `RB + LT` | `R1 + L2` | `Q + E` | Press within 120ms window |
| Interact / Talk / Revive (hold) | `△` (Triangle) | `Y` | `Y` | `F` | Hold near downed teammate to revive |
| Switch Weapon | `○` (Circle) | `B` | `B` | `Tab` | Cycles carried weapons |
| Use Healing Potion | `D-Pad Up` | `D-Pad Up` | `D-Pad Up` | `R` | Restores 45% max HP |
| Open Inventory | `D-Pad Down` | `D-Pad Down` | `D-Pad Down` | `I` (or `B`) | Equipment, Bag, Materials (personal screen region) |
| Open Character | `D-Pad Left` | `D-Pad Left` | `D-Pad Left` | `C` | Stats, Attributes, Main Zone Stat Redistribution, Leave Party |
| Open Abilities | `D-Pad Right` | `D-Pad Right` | `D-Pad Right` | `K` (or `V`) | Ability Roll, Library & Equipped Loadout |
| Quick Drop Item | `L1 + D-Pad Down` | `LB + D-Pad Down` | `L1 + D-Pad Down` | `G` | Drops an item for another player to pick up |
| Open Map (Zone / World) | `Create` or `Touchpad` | `View` | `⧉` (View) | `M` | Pauses in solo & couch-only co-op; live in online/hybrid |
| Pause Menu | `Options` | `Menu` | `☰` (Menu) | `Esc` | Pauses in solo & couch-only co-op |
| Solo Zoom Out / In | `L3` / `R3` | `LS` / `RS` | `L3` / `R3` | `-` / `=` | Single-player only; automatic in couch co-op |
| Fast-Forward Day/Night | `L3 + R3` | `LS + RS` | `L3 + R3` | `T` | Toggles accelerated day/night time |
| Debug Menu | `Create + Options` | `View + Menu` | `⧉ + ☰` | `F12` | Available in gameplay and menus |

---

## UI Context (Global Menus & Per-Player Personal Menus)

When a player opens a personal menu (Inventory, Character, Abilities) or an unassigned controller opens Couch Join, **only that device** enters `PERSONAL_UI` context; all other players remain in `GAMEPLAY` context without pausing. When a global overlay (Title Screen, Pause, Map, Settings, Dialogue, Merchant, Bank, Life Systems, Character Creation) opens, all devices enter `GLOBAL_UI` context.

When transitioning between UI and Gameplay contexts, currently held buttons are latched until release so closing a menu with `○` never triggers Switch Weapon, accepting with `✕` never triggers Dodge, and closing Map/Pause never immediately re-opens them.

| UI Action | DualSense (PlayStation) | Xbox | Steam Deck | Keyboard |
| --- | --- | --- | --- | --- |
| Navigate | `D-Pad` or `Left Stick` | `D-Pad` or `Left Stick` | `D-Pad` or `Left Stick` | `Arrow Keys` |
| Accept / Select | `✕` (Cross) | `A` | `A` | `Enter` |
| Back / Cancel / Close | `○` (Circle) | `B` | `B` | `Esc` |
| Previous Tab | `L1` | `LB` | `L1` | `[` |
| Next Tab | `R1` | `RB` | `R1` | `]` |
| Secondary Action (Drop / Scrap in Inventory) | `□` (Square) | `X` | `X` | `G` |
| Tertiary Action (Skip Dialogue / Reroll Ability) | `△` (Triangle) | `Y` | `Y` | `X` |
| Close Map (when Map open) | `○` / `Create` / `Touchpad` | `B` / `View` | `B` / `⧉` | `Esc` / `M` |
| Resume from Pause | `○` / `Options` | `B` / `Menu` | `B` / `☰` | `Esc` |

---

## Local Couch Play Device Routing & Joining

- **Strict per-device routing:** Every active local player is bound to their own controller device ID in `InputRouter`. Pressing buttons on Controller 2 never affects Player 1, and vice versa.
- **Couch Join (Main Zone only):** Press `Options` (`Menu` / `☰`) on any unassigned controller while in the Main Zone to open a Couch Join panel on that player's region of the screen (choose an existing Guest character or create a new Guest). Gameplay continues uninterrupted for everyone else.
- **Couch Leave (anytime):** A Guest player can leave the party at any time (including in a Zone) from their **Character** personal menu or the **Pause** menu. Their Guest character is saved automatically and their controller returns to unassigned.
- **Per-player button glyphs:** Each player's HUD, contextual prompts, and personal menus display button glyphs matching their own detected controller (`PlayStation`, `Xbox`, `Steam`, or `Keyboard`). Individual players can override their glyph set in **Settings -> Controls -> Button Glyphs (Per Player)**.
