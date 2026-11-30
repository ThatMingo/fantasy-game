# Fantasy Game — Multiplayer

Related multiplayer requirements are also in [settings.md](settings.md) (camera, maps, pausing, and shared difficulty), [housing.md](housing.md) (multiplayer housing), and [gameplay-spec.md](gameplay-spec.md) (other core gameplay rules).

## Multiplayer participation

- **Hybrid multiplayer:** Local couch players and network players can play together in the same party.
- **Multiplayer communication:** No built-in voice chat or text chat is required or planned, including as a mandatory later feature. Players may use external communication applications.
- **Joining and leaving:** Players may join a party only in the Main Zone. Players may leave at any time, including while exploring a Zone.

## Profiles, characters and joining

- **One game mode.** There is no separate singleplayer and multiplayer mode. Solo, couch, online and hybrid play use the same characters and saves; friends drop in and out.
- **Player:** the machine owner. Up to **5 characters**, plus the shared Bank, unlocked species and Stitching Shop catalog across those 5 characters. No profile setup or naming is needed.
- **Guests:** couch players who are not the machine owner use **Guest characters**. Up to **10 Guest characters** are stored on the machine, each identified by its character name so a friend can continue it next time. Guest characters share nothing: no Bank access, and unlocks belong to that Guest character only. When the Guest list is full, creating a new Guest character asks which existing Guest character to delete.
- **Online friends** play their own Player characters from their own machine and save there.
- **Game start:** the game opens on the **Title screen**: Continue (last played character), Characters (choose one of the 5 or create a new one), Join Online, Settings, Quit. No first-launch setup screens; everything adjustable is in Settings.
- **New character:** Character Creation, then a short introduction, then the Main Zone. Character Creation has a **Skip introduction** option, switched on by default for every character after the Player's first.
- **Couch join:** in the Main Zone, a player presses Options/Start on another controller. A join panel opens on that player's part of the screen: choose an existing Guest character or create a new one. The game keeps running for everyone else.
- **Online party:** the host opens the party from the pause menu ("Open party"); friends use Join Online on their Title screen.

## Cooperative exploration

- **Hybrid exploration:** Party members can separate within a Zone to explore, gather resources, and discover secrets independently. Major objectives and boss encounters encourage or require regrouping.
- **Dynamic local co-op camera:** Local players share one camera when close together. The view splits when they move sufficiently far apart and merges again when they regroup.
- **Personal discoveries:** Locations and secrets discovered by one character are not automatically counted as discovered for other characters. Each character reveals their own map through exploration, and revealed areas and discoveries persist across solo and multiplayer sessions.

See [Camera](settings.md#camera) for the related camera settings.

## Loot and item exchange

- **Personal loot:** Loot obtained by one player belongs to that player and is not automatically duplicated for teammates.
- Players exchange equipment and resources through the existing **Drop Item** mechanic.
- Other players can pick up dropped items.

## Quest and story progression

- **Shared quest progression:** Progress toward a shared quest counts for all participating party members, even when they are exploring separately. They do not need to repeat the same shared objectives individually. Completed quests carry over into each participating player's own game, including when playing with different parties.
- Meaningful story decisions are resolved through **group voting**.
- Every participating player gets one vote.
- The majority determines the decision.
- If a story decision vote ends in a tie, the same choices are presented for another vote.
- **Helping friends:** Characters may participate in quests they have already completed when helping others, including fighting previously defeated Main Story bosses, but do not receive the quest's one-time rewards again.

## Combat and defeat

- **Revival and party defeat:** Defeated players remain down and can be revived by other party members. The party can continue while at least one member remains standing. Only when every party member is defeated does the entire party respawn at the unlocked Fast Travel Point closest to their current objective, without placing them ahead of their current gameplay progress or allowing them to bypass unfinished objectives or encounters. Defeat has no additional penalty: no loss of Gold, XP, equipment, resources, or previously completed progress.
- **Friendly fire:** Players cannot damage their teammates during normal cooperative gameplay. The PvP Arena is the exception.

See [World transportation and Fast Travel](gameplay-spec.md#world-transportation-and-fast-travel) for the general respawn rules.

## PvP Arena

- **PvP Arena:** The Main Zone contains an arena where players can fight one another. Players decide among themselves who fights whom and in what combinations, such as 1v1, 2v2, 3v1, or free-for-all. The game does not enforce teams or match formats. Defeated players stay down until revived by a party member; there is no separate Arena respawn mechanic, and the normal full-party defeat rule still applies.
- PvP provides no Gold, XP, loot, equipment, or other rewards.
- PvP provides no character progression.
