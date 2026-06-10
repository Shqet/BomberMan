# Blast Grid Arena Project State

Last updated: 2026-06-10

## Working Rules

- Commit each meaningful change.
- Do not commit generated/editor/temp noise.
- Ask the user when input or judgment is needed instead of guessing.
- Do not overwrite or revert user changes without explicit request.
- Use `rojo build default.project.json --output $env:TEMP\blast-grid-arena.rbxlx` as the baseline syntax/project check.

## Current Architecture

Rojo project rooted at `default.project.json`.

GitHub remote:

- `origin`: `https://github.com/Shqet/BomberMan.git`
- Local `master` tracks `origin/master`.

Key shared modules:

- `GameConfig`: gameplay tuning and grid constants.
- `GridUtils`: grid/world conversion and directions.
- `GridGeometry`: shared bounds, fire bounds, dominant cell, and overlap helpers.
- `CellTypes`, `BombStates`, `RoundStates`, `PowerupTypes`, `CurseTypes`, `MonsterTypes`.

Server services:

- `ArenaService`: 13x11 grid, safe corner spawns, walls, soft blocks, visual cell parts.
- `PlayerStateService`: alive state, bombs, fire power, curses, cups.
- `SpawnService`: character loading, jump disabling, teleporting players to spawn cells, pre-round freeze/unfreeze.
- `RoundService`: lobby-triggered preparation, frozen countdown, playing/finished flow, 3-minute timer, win/draw.
- `LobbyService`: ready-state lobby, minimum-player checks, explicit countdown start.
- `BombService`: server-authoritative placement, limits, pass-through, chain state.
- `ExplosionService`: blast calculation, narrow fire hitboxes, destruction/reveal logic.
- `PowerupService`: hidden bomb/fire pickups, server-authoritative pickup.
- `CurseService`: hidden skulls, timed curses, diarrhea bomb placement.
- `ContactService`: fire contact and curse infection.
- `MonsterService`: yellow and blue monsters, smooth visual movement, contact kill.
- `MatchService`: cup awards and match winner.
- `WorldVisualService`: lighting/shadow setup.
- `RemoteService`: RemoteEvent creation/access.
- `GameSnapshotService`: targeted `GameSnapshot` bootstrap containing round, lobby, and player states.

Client scripts:

- `BombInput.client.lua`: sends desired bomb cell from client at key press time; server validates.
- `PickupPrediction.client.lua`: visual-only local pickup prediction for powerups/skulls with rollback.
- `PlayerControls.client.lua`: top-down camera, no jumping, countdown/out-of-round control lock.
- `Hud.client.lua`: HUD state/remotes orchestration.
- `HudModules`: HUD UI factory plus lobby, round/status, stats, and cups view modules.
- `CountdownOverlay.client.lua`: countdown overlay shown after server preparation/teleport and before `Playing`.

## Important Design Decisions

- The server remains authoritative for bombs, pickups, curses, monster damage, fire damage, and round outcomes.
- `Waiting` is now a lobby state. Rounds start when at least `GameConfig.Lobby.MinimumPlayers` players are present and all current players are ready.
- Round preparation now happens before `Countdown`; players are teleported and server-frozen, clients see 3-2-1, then `Playing` starts and movement is restored.
- `Countdown`/`Playing` round state changes are rebroadcast shortly after transition to keep HUDs in sync through character loads.
- Clients can request a targeted `GameSnapshot` and also receive one after joining; late round joiners are marked out for the current round.
- `GameSnapshot` is the client bootstrap path. Live `RoundStateChanged`, `LobbyStateChanged`, and `PlayerStateChanged` events still carry incremental updates.
- Spawn corners are assigned as player indexes `1 3 / 4 2` across the arena corners.
- Client bomb placement sends intended grid cell to reduce latency feel; server accepts it only if near server-side player position and otherwise uses server validation.
- Pickups are not client-authoritative. If responsiveness is needed, add client-side visual prediction only, then reconcile with server state.
- Pickup prediction hides local pickup parts when the local alive player overlaps pickup bounds during `Playing`; if the server does not remove the pickup shortly after, the client restores it.
- HUD dynamic text updates are throttled instead of fully redrawing every frame.
- Pickup prediction caches pickup folders and runs overlap checks on a throttled heartbeat instead of scanning workspace every frame.
- Server powerup/curse pickup loops avoid cloning their full pickup tables during each player check.
- Temporary fire state no longer rebuilds base arena cell visuals; fire uses its own transient parts.
- Monster visual interpolation is throttled to 30 Hz instead of writing server part positions every heartbeat.
- `Loading` is not a `RoundState`; `Countdown` is the visible pre-round freeze after preparation.
- Fire no longer fills an entire cell. `GameConfig.Bomb.FireWidthScale = 0.45`, and both instant explosion damage and ongoing contact use narrow fire bounds.
- Explosion stops before blockers visually: soft blocks, powerups, curses, and bombs are affected, but their cell does not become fire.
- Pickups revealed from soft blocks are immune to pickup-burning only for the same bomb chain that revealed them, so a chain cannot reveal and immediately burn the same bonus/skull.
- Pickups use small central bounds: `Powerups.PickupBoundsScale = 0.42`, `Curses.PickupBoundsScale = 0.42`.
- Monsters do not spawn within `GameConfig.Monsters.MinimumSpawnDistanceFromPlayers` grid distance of current round player spawn cells.
- Monster damage uses visible monster position and `HumanoidRootPart` inside monster hitbox, not same-cell checks.

## Recent Relevant Commits

- `539bc8e` Reduce fire and monster update churn.
- `a08a364` Reduce client pickup and HUD update work.
- `e6346ec` Split HUD into view modules.
- `d8ae43d` Add game snapshot bootstrap sync.
- `5a2e11b` Update project state.
- `c675f13` Keep lobby HUD synced with round start.
- `f27f48b` Refactor countdown overlay and freeze handling.
- `5b02560` Prepare rounds before countdown.
- `cda770c` Keep monsters away from player spawns.

## Current User Feedback / Likely Next Work

- Project has been pushed to `origin/master` on GitHub.
- Recent multiplayer/lobby issues were addressed with ready lobby, snapshot bootstrap sync, prepared countdown, and lobby HUD resync.
- User reported performance improved after HUD/pickup optimizations, then freezes appeared to be gone after fire visual churn and monster visual update reductions.
- Best next refactor: continue reducing duplicated client snapshot application code if more client scripts start consuming bootstrap state.
- Next UI candidate: improve responsive HUD sizing and layout for small/mobile viewports after Studio testing.
- Next optimization candidates: profile `PowerupService`/`CurseService` 0.05s loops and fire/monster contact loops under multiplayer load.
- Continue tuning collision/hitbox feel based on Studio playtests.

## Known Risk Areas

- Countdown overlay depends on `RoundStateChanged` after preparation; if arena generation becomes slow, a separate preparing state/event may be useful.
- Pickup prediction needs careful rollback to avoid visual desync.
- Monster contact and fire contact now use tighter geometry; tune scales rather than returning to whole-cell checks.
- Several services still use polling loops. This is acceptable for prototype scale, but future optimization can consolidate/contact-event these loops.
