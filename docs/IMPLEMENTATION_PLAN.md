# Blast Grid Arena Implementation Plan

## Project Goal

Build a Roblox multiplayer arena prototype inspired by Dyna/Bomberman:

- Up to 4 players.
- 13x11 grid arena.
- Corner spawns.
- Server-authoritative bombs.
- Cross-shaped explosions.
- Destructible walls.
- Powerups.
- Curses.
- Rounds with a 3-minute timer.
- Cup-based match victory later in development.

The portfolio focus is:

- Roblox Studio.
- Lua / Luau.
- Object-oriented ModuleScript architecture.
- RemoteEvent / RemoteFunction usage.
- Server-side gameplay validation.
- Modular services.

## Development Strategy

Build the project in layers. Each stage should leave the game in a coherent state and should be committed when the change is worth preserving.

The main interview target is Minimum B:

- Arena.
- Multiplayer round flow.
- Bomb placement.
- Explosions.
- Destructible blocks.
- Powerups.
- Chain detonation.
- Temporary bomb pass-through rules.

Minimum C with curses is the stretch target.

## Stage 0: Repository And Rojo Structure

Goal: make the project reviewable and maintainable outside the binary `.rbxl` file.

Create:

```text
default.project.json
src/
  ReplicatedStorage/
    Shared/
    Remotes/
  ServerScriptService/
    Services/
  StarterPlayer/
    StarterPlayerScripts/
  StarterGui/
README.md
```

Create base shared modules:

```text
GameConfig
GridUtils
CellTypes
PowerupTypes
CurseTypes
MonsterTypes
```

Result: the repository has a clean Roblox/Luau project structure.

## Stage 1: ArenaService And 13x11 Map

Goal: produce the first visible arena.

Implement:

- 13x11 logical grid.
- External `SolidWall` border.
- Internal `SolidWall` blocks every other cell.
- Corner spawn cells.
- At least 3 free cells around each spawn:
  - player cell;
  - horizontal neighbor;
  - vertical neighbor.
- Visual arena generation in `Workspace`.

Core API:

```lua
ArenaService:GenerateArena()
ArenaService:GetCell(x, y)
ArenaService:IsInsideGrid(x, y)
ArenaService:IsWalkable(x, y, player)
ArenaService:GetSpawnCells()
```

Result: the arena generates consistently and players have valid spawn zones.

## Stage 2: PlayerStateService

Goal: keep player gameplay data separate from round and bomb logic.

Player state:

```text
isAlive = true
spawnIndex
maxBombs = 1
activeBombs = 0
firePower = 2
currentCurse = nil
curseExpiresAt = nil
cups = 0
```

Core API:

```lua
PlayerStateService:InitPlayer(player)
PlayerStateService:ResetForRound(player, spawnIndex)
PlayerStateService:GetState(player)
PlayerStateService:SetAlive(player, isAlive)
PlayerStateService:IncrementActiveBombs(player)
PlayerStateService:DecrementActiveBombs(player)
```

Result: all player gameplay state is centralized.

## Stage 3: RoundService

Goal: implement the basic game loop.

Round states:

```text
Waiting
Countdown
Playing
Finished
```

Rules:

- Wait for players.
- Start countdown.
- Start a 3-minute round.
- If one bomber remains alive, that player wins the round.
- If time expires with 2 or more bombers alive, the round is a draw.
- Restart after the result screen delay.

Core API:

```lua
RoundService:SetState(state)
RoundService:StartCountdown()
RoundService:StartRound()
RoundService:FinishRound(result)
RoundService:CheckWinCondition()
```

Result: the game has a start, finish, and repeatable round cycle.

## Stage 4: Remotes And Server Bomb Requests

Goal: make the client request actions while the server owns the rules.

Remotes:

```text
RequestPlaceBomb
RoundStateChanged
PlayerStateChanged
ArenaChanged
```

Server checks for bomb placement:

- Round state is `Playing`.
- Player is alive.
- Player does not have the `Constipation` curse.
- `activeBombs < maxBombs`.
- Current cell does not already contain a bomb.

Result: bomb placement is server-authoritative.

## Stage 5: BombService

Goal: implement bomb placement, limits, and timers.

Bomb data:

```text
owner
cell
firePower
state = ticking
timer = 3
passAllowedPlayers
```

Core API:

```lua
BombService:RequestPlaceBomb(player)
BombService:PlaceBomb(player, cell)
BombService:DetonateBomb(bomb, delay)
BombService:RemoveBomb(bomb)
```

Temporary pass-through rule:

- When a bomb is placed, the server records all players standing in that cell.
- Those players can still walk through that bomb until they fully leave the cell.
- After leaving, the player is removed from `passAllowedPlayers`.
- The bomb blocks that player afterward.

Result: bombs can be placed, bomb limits work, and `activeBombs` is restored correctly after explosions.

## Stage 6: ExplosionService

Goal: implement the core Bomberman gameplay.

Rules:

- Bombs explode after 3 seconds.
- Fire lives for 0.5 seconds.
- Explosion shape is a cross:
  - center;
  - up;
  - down;
  - left;
  - right.
- Starting `firePower` is 2.
- Fire kills bombers and monsters.

Explosion blockers:

- `SolidWall` blocks.
- `SoftBlock` is destroyed and blocks.
- `Powerup` burns and blocks.
- `Curse` burns and blocks.
- `Bomb` starts chain detonation and blocks.

Core API:

```lua
ExplosionService:ExplodeBomb(bomb)
ExplosionService:CalculateBlastCells(origin, firePower)
ExplosionService:ApplyExplosion(cells)
ExplosionService:ClearFire(cells)
```

Result: bombs explode, fire kills players, and obstacles stop blast propagation.

## Stage 7: SoftBlocks And Destructible Walls

Goal: make the arena feel like a classic Bomberman map.

Implement:

- Fill eligible empty cells with `SoftBlock`.
- Always keep spawn zones free.
- `SoftBlock` blocks players.
- `SoftBlock` blocks yellow monsters later.
- `SoftBlock` blocks explosions.
- `SoftBlock` is destroyed by explosions.
- `SoftBlock` can hide a powerup or curse.

Result: the map becomes destructible.

## Stage 8: Chain Detonation And Bomb Edge Cases

Goal: make bomb chains controlled and predictable.

Bomb states:

```text
ticking
detonating
exploding
exploded
```

Rule:

- If an explosion reaches another bomb, that bomb moves to `detonating`.
- It explodes after 0.15 seconds.
- A bomb already in `detonating`, `exploding`, or `exploded` cannot be triggered again.

Result: chain detonations work cleanly.

## Stage 9: PowerupService

Goal: add round progression.

Powerups:

- Bomb powerup: `maxBombs += 1`.
- Fire powerup: `firePower += 1`.

Generation:

- 10 bomb powerups.
- 10 fire powerups.
- Hidden inside destructible `SoftBlock` cells.
- Revealed when the containing block is destroyed.

Rules:

- Powerups are picked up by players.
- Powerups burn in explosions.
- Powerups block explosion propagation.

Result: Minimum B is complete.

## Stage 10: Minimal UI

Goal: make the game understandable during a demo.

HUD:

- Round timer.
- Current bomb count.
- Max bomb count.
- Fire power.
- Round state.
- Winner or draw result.

Screens:

- Waiting.
- Countdown.
- Round result.

Result: the prototype can be shown without explaining everything through console output.

## Stage 11: CurseService

Goal: move from Minimum B toward Minimum C.

Curses:

- `TurboSpeed`: speed multiplier 2.
- `SlowSpeed`: speed multiplier 0.5.
- `Diarrhea`: automatically places bombs while free slots exist.
- `Constipation`: cannot place bombs.

Rules:

- Curse duration is 15 seconds.
- Picking up a skull always removes the old curse and applies the new one.
- The timer resets to 15 seconds on skull pickup.
- When the timer expires, the curse is removed.

Result: curses become a distinct gameplay system.

## Stage 12: ContactService

Goal: keep contact rules out of unrelated services.

Contacts handled:

- Player + fire.
- Monster + fire.
- Player + monster.
- Player + powerup.
- Player + skull.
- Cursed player + healthy player.

Curse infection rules:

- If a cursed bomber touches a healthy bomber, the healthy bomber gets the same curse for 15 seconds.
- If the target already has a curse, nothing happens.
- Contact infection does not replace curses.
- Contact infection does not refresh timers.
- Infection cooldown is 0.5 seconds.

Result: Minimum C is complete.

## Stage 13: MonsterService

Goal: add PvE pressure after the core PvP loop is stable.

Yellow-orange ball:

- Slow monster.
- Moves straight.
- Changes direction on collision.
- Sometimes changes direction randomly.
- Cannot pass through:
  - `SolidWall`;
  - `SoftBlock`;
  - bombs.

Blue cloud:

- Always 2 instances.
- Can pass through:
  - `SoftBlock`;
  - powerups;
  - skulls.
- Cannot pass through:
  - `SolidWall`;
  - bombs.

Missing player rule:

```text
4 players: 0 yellow monsters
3 players: 2 yellow monsters
2 players: 4 yellow monsters
1 player: 6 yellow monsters
```

Plus always:

```text
2 blue clouds
```

Result: the game remains interesting with fewer than 4 players.

## Stage 14: MatchService

Goal: add full match progression after rounds are stable.

Settings:

- Player count.
- Curse count.
- Cups needed to win: 15.

Rules:

- Round winner receives 1 cup.
- Draws award no cups.
- If a player reaches the target cup count, that player wins the match.

Result: the game becomes a full match instead of disconnected rounds.

## Stage 15: Portfolio Polish

Goal: make the project presentable for job applications.

Add:

- README.
- Architecture notes.
- Screenshots.
- Short 1-2 minute video.
- Comments in complex systems only.

README should highlight:

```text
Implemented:
- server-authoritative bomb placement
- 13x11 grid arena generation
- destructible blocks
- chain detonation with 0.15s delay
- temporary bomb pass-through for players standing on the bomb cell
- powerups
- curses
- curse infection rules
- monsters
- 3-minute round system
- cup-based match victory
```

## Minimum A: First Interview Demo

Includes:

- 13x11 map.
- External walls.
- Internal indestructible blocks.
- Corner spawns.
- Up to 4 players.
- `RoundService`.
- `PlayerStateService`.
- Server bomb placement through `RemoteEvent`.
- Active bomb limit.
- Explosion after 3 seconds.
- Cross-shaped fire.
- Death by fire.
- Last alive player wins.
- Draw by timer.

Pitch:

```text
I implemented a basic multiplayer prototype with server-side bomb and round logic.
```

## Minimum B: Main Interview Target

Adds to Minimum A:

- Destructible brick walls.
- Wall destruction.
- Bomb powerup.
- Fire powerup.
- 10 bomb powerups.
- 10 fire powerups.
- Chain detonation with 0.15 second delay.
- `passAllowedPlayers` bomb movement rule.

This version demonstrates attention to gameplay edge cases and server-side systems.

## Minimum C: Stretch Target

Adds to Minimum B:

- Skulls.
- 4 curses.
- Curse replacement on skull pickup.
- Infection only from cursed players to healthy players.
- 15 second curse timer.
- UI for active curse.

This version looks more like a standalone gameplay prototype than a training example.

## Deferred Until After Interview Build

These are useful, but should not block Minimum B:

- Monsters.
- Battle settings.
- Cup-based match victory.
- DataStore.
- Shop.
- Cosmetics.
- Multiple maps.
- Carrying bombs between drawn rounds.

## Recommended Build Order

```text
1. GameConfig / GridUtils / project structure
2. ArenaService: 13x11 map
3. PlayerStateService
4. RoundService
5. RequestPlaceBomb RemoteEvent
6. BombService
7. ExplosionService
8. Destructible walls
9. Chain detonation with 0.15 second delay
10. passAllowedPlayers rule
11. PowerupService
12. Minimal UI
13. CurseService
14. ContactService
15. MonsterService
16. MatchService
17. README and portfolio polish
```

## Fast Demo Schedule

Day 1:

- Project structure.
- `GameConfig`.
- `GridUtils`.
- Arena generation.

Day 2:

- Player spawns.
- `RoundService`.
- Round timer.

Day 3:

- `BombService`.
- Bomb placement.
- `activeBombs` limit.

Day 4:

- `ExplosionService`.
- Cross-shaped explosions.
- Death from fire.

Day 5:

- Destructible walls.
- Wall destruction.
- Win/draw rules.

Day 6:

- Chain detonation.
- `passAllowedPlayers`.

Day 7:

- Bomb and fire powerups.
- Basic UI.

Days 8-9:

- Curses.

Day 10:

- Curse infection.
- Polish.

Days 11-12:

- README.
- Video.
- Code cleanup.
