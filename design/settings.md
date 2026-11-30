# Fantasy Game — Settings

## Settings, camera, and pause behavior

### General settings

- Settings are **per game installation**, not per character or individual couch player. All characters and couch players on an installation share the same saved settings, while online players use their own local settings. Settings persist between sessions.
- Settings are accessible during gameplay, including combat and exploration, via the pause/settings menu. In online or hybrid multiplayer, opening Settings does not itself pause the shared world.
- Settings can be reset by individual category (**Graphics**, **Audio**, **Controls**, **Gameplay**, or **Accessibility**) or all at once. Resets require confirmation and do not affect character saves or progression.

### Controls and sprint options

- Keyboard, mouse, and controller inputs are fully remappable, with default bindings and the ability to restore them. PlayStation, Xbox/Microsoft, and Steam controllers are supported.
- Connected controllers in couch play can have their button mappings configured independently without separate saved player profiles.
- Sprint activation offers **Hold** or **Toggle** in Settings. Sprinting does not consume Stamina; dodging remains available in either activation mode.
- **Controller vibration:** Off / Low / Medium / High, with adjustable intensity.
- **Controller customization:** Adjustable analog-stick deadzones, movement and aiming sensitivity, and horizontal/vertical axis inversion where applicable.
- **Advanced controller features:** Haptic feedback, PlayStation adaptive triggers, and Steam Deck-specific features where supported by the device and platform.

### Audio

- Separate volume sliders: **Master**, **Music**, **Sound Effects**, **Ambience**, and **Dialogue**. Music remains the primary audio layer by default.
- **Dynamic range:** Night / Normal / Wide.
- **Mono audio:** On / Off.
- **Mute when unfocused:** On / Off, controlling whether audio continues when the game is not the active application.

### Subtitles and dialogue

- **Subtitles:** On / Off, with optional **speaker names** (Show / Hide).
- **Subtitle size:** Small / Medium / Large / Extra Large.
- **Subtitle background:** None / Transparent / Solid.
- **Dialogue text appearance speed:** Adjustable, including Instant.
- **Dialogue auto-advance:** On / Off.
- **Dialogue skipping** is an in-game action, **not a Settings option**.

### Language and localization

- The initial game language is **English**. Prepare the game's architecture for localization from the beginning.
- Additional languages may be added later. When translations are available, players can select their text language in Settings. Translations of unfinished content are not an initial requirement.

### Gameplay assistance

- **Aim assist:** Off / Low / Medium / High, primarily for controller users.
- **Interaction assistance:** Option to highlight nearby interactable objects and NPCs.
- **Tutorial hints:** On / Off.
- **Hold / Toggle alternatives:** Configurable for applicable actions beyond sprinting.

### Damage numbers and combat effects

- Damage-number display options: **All damage**, **Critical hits only**, or **Off**.
- Damage-number sizes: **Small**, **Medium**, or **Large**.
- Damage-number colors: **Default** colors that distinguish Damage Types and healing, or **Custom** colors configurable individually.
- Damage-number animations: **Animated** or **Static**. The settings include a **live preview** of changes.
- Critical hits must be distinguishable through more than color alone, such as size or emphasis.
- Combat visual settings are independently adjustable: **Screen shake** (Off / Low / Medium / High), **Flashing effects** (On / Reduced / Off), and **Particle intensity** (Low / Medium / High).

### Camera

- The isometric camera angle remains fixed.
- **Single-player and online multiplayer:** Players can adjust camera zoom within sensible limits and camera movement smoothness.
- **Couch co-op:** Framing and zoom are automatic to keep players visible. The camera shares a view when players are close, splits when they separate, and merges on regrouping. Individual zoom adjustment is not available during couch play. The same automatic local camera rules apply to couch participants in hybrid multiplayer.

### Interface and navigation

- Players can show or hide individual HUD elements, adjust HUD size, and choose **Minimal** or **Full** HUD layouts. The HUD should remain readable on desktop, Steam Deck, and split-screen.
- **Quest markers:** Show / Hide.
- **Interaction prompts:** Show / Hide.
- **Item labels:** Always / Nearby / On Demand.
- Menu and UI navigation support controller, keyboard, and mouse, with automatic switching between active input methods.
- **Button glyphs per player:** each couch player sees button prompts for their own controller (PlayStation, Xbox, Steam or keyboard), detected automatically, with a per-player override in Settings.
- **Contextual prompts, not a controls bar:** no permanent shared controls bar. Each player sees short context prompts (e.g. Talk, Open, Revive) near their own character or HUD, using their own glyphs.
- **Menu wraparound:** On / Off; when enabled, navigating past the end of a menu wraps to the beginning.

### Accessibility

- **Color vision options:** Normal, Protanopia, Deuteranopia, and Tritanopia. Provide colorblind-friendly visual alternatives; essential information must not rely solely on color.
- **High contrast mode:** On / Off, supporting text, menus, and important gameplay elements.
- **UI opacity:** Adjustable HUD and menu background transparency.
- **Text accessibility:** Adjustable interface/dialogue text size, alongside the separate subtitle size controls.
- **Motion and visual effects:** Reduced-motion options, plus the independent screen shake, flashing, and particle settings.
- **Input accessibility:** Options to reduce repeated button presses and use Hold / Toggle alternatives for applicable actions.
- **Screen-edge warnings:** Optional visual indicators of important off-screen threats.
- **Additional audio cues:** Optional cues for low Health, important interactions, and other critical events.

### Graphics

- **Graphics ambition:** Prioritize the highest visual quality on capable gaming PCs while maintaining scalable performance across the target platforms. The high-end presentation is the primary ambition, not a cap imposed by Steam Deck hardware.
- **Graphics presets:** **Low**, **Medium**, **High**, **Extreme**, and **Steam Deck**. The Steam Deck preset is dedicated to that device and should be optimized for its hardware and display. **Custom** represents manual changes to individual graphics settings rather than another fixed quality tier.
- **Core requirement:** The game must run smoothly and respond well using **native rendering**. Prioritize native rendering performance, visual quality, and responsiveness without relying on upscaling or Frame Generation.
- **Native-rendering development targets (subject to real-game testing):**
  - **RTX 5080-class high-end Windows PC:** 4K at **144 FPS** on **Extreme** using native rendering.
  - **Apple Silicon M-series Macs:** **120 FPS** target, with graphics quality adjusted to suit the hardware; **Intel/x86 Macs are not supported**.
  - **Steam Deck:** **800p at 60 FPS**, using the dedicated Steam Deck preset.
  - **Couch co-op and dynamic split-screen:** Optimize and test performance separately, including situations when the camera splits. These goals are targets, not claims of achieved performance.
- **Development and testing platforms:**
  - **Apple Silicon macOS:** Primary development and testing platform (the user's MacBook).
  - **Steam Deck:** Secondary testing platform, reachable over SSH from the MacBook. Testing comes later.
  - **Windows:** Shared business machine, tested occasionally. Testing comes later.
  - **Desktop Linux:** Remains a target platform, but separate desktop Linux testing hardware is currently unavailable.
- **FPS limit options:** **30 / 45 / 60 / 90 / 120 / 144 / 165 / 240 / Unlimited**. Support high-refresh-rate displays and **Variable Refresh Rate (VRR)** where available, with an optional FPS counter. The game must not impose an unnecessary low framerate cap.
- **Display modes:** Fullscreen, Borderless Fullscreen, and Windowed. Provide selectable display resolution and, on multiple-monitor setups, a choice of display.
- **Render resolution scale:** Adjustable from **50% to 200%**.
- **Aspect ratios:** Support common ratios, including **16:9**, **16:10**, and **21:9**.
- **VSync:** On / Off.
- **Advanced quality settings:** Individual options for shadows, lighting, visual-effects quality, and other relevant graphics settings; presets provide defaults while players can customize individual options.
- **HDR (required early feature):** **Auto / On / Off** on compatible displays and platforms. Offer peak-brightness and overall-brightness calibration, plus separate HUD and menu brightness controls. Automatically fall back to **SDR** when HDR is unavailable. Support native HDR on compatible Apple Silicon Macs.
- **Rendering priorities:** Prioritize high-quality lighting, shadows, reflections, atmospheric effects, and environmental detail while maintaining the game's artistic identity and gameplay readability.
- Maintain the game's readable visual identity across graphics settings; advanced effects should enhance rather than compromise gameplay clarity.

### Difficulty

- **Initial implementation:** Only **Normal** difficulty, using the established balanced-action baseline. Normal should be playtested before the additional difficulty modes are designed and implemented.
- **Required later feature:** **Easy**, **Hard**, and **Extreme** difficulty modes.
- Easy, Normal, and Hard keep the same enemy counts, with difficulty scaling rather than extra enemy spawns. Easy is more forgiving; Hard is more challenging.
- Extreme features substantially more challenging enemies, **additional enemies**, and tougher enemy variants.
- Difficulty does not change the story, quests, or world. Difficulty can be changed **only in the Main Zone**, even though other settings are accessible anywhere.
- In multiplayer, the **host's difficulty choice applies to the entire party**, including local, online, and hybrid sessions.

### Map screens and pausing

- **Single-player:** Opening a map or the pause menu pauses gameplay.
- **Couch-only co-op:** When a player opens a map, that player's personal World Map or Zone Map is shown on the shared screen, and gameplay pauses for everyone locally. Opening the pause menu also pauses gameplay.
- **Couch personal menus:** Inventory, Character, Abilities and other personal menus open on that player's own part of the screen (half or quarter) and do **not** pause gameplay for others. The map and pause menu follow the rules above.
- **Online co-op:** Players access their own personal maps independently; opening maps or Settings does not automatically pause gameplay for others.
- **Hybrid co-op:** Couch participants share a map screen when one opens a personal map; remote players can continue playing. Opening maps or Settings does not automatically pause the shared world.
- **Online and hybrid group pause:** An optional pause can stop gameplay for everyone when all participants agree.
