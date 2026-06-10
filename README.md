# Blast Grid Arena

Roblox multiplayer arena prototype inspired by Dyna/Bomberman.

## Current Status

Implemented:

- Rojo-style source tree with modular Luau services.
- Server-authoritative 13x11 arena generation.
- Corner spawn cells with safe spawn zones.
- External indestructible walls and internal pillar pattern.
- Destructible soft blocks.
- Server-side round lifecycle with waiting, countdown, playing, and finished states.
- 3-minute rounds with last-alive victory and timer/no-survivor draws.
- Server-authoritative bomb placement through `RemoteEvent`.
- Active bomb limit and per-player bomb/fire stats.
- Cross-shaped explosions with 3 second fuse and 0.5 second fire lifetime.
- Chain detonation with 0.15 second delay.
- Temporary bomb pass-through for players standing on the bomb cell when it is placed.
- Hidden bomb and fire powerups.
- Hidden skull curses.
- Curse replacement on skull pickup.
- Curse infection from cursed players to healthy players.
- Monster spawning and movement for missing-player pressure.
- Cup-based match progression.
- Minimal gameplay HUD.

## Project Structure

```text
src/
  ReplicatedStorage/
    Shared/
    Remotes/
  ServerScriptService/
    Services/
  StarterPlayer/
    StarterPlayerScripts/
  StarterGui/
```

## Interview Highlights

- Server-authoritative bomb placement.
- Modular `ModuleScript` services.
- `RemoteEvent` based client/server boundary.
- 13x11 grid arena generation.
- Destructible blocks.
- Cross-shaped explosions.
- Chain detonation with controlled bomb states.
- Temporary bomb pass-through edge-case handling.
- Powerups.
- Curses and curse infection rules.
- Monsters.
- 3-minute round system.
- Cup-based match victory.
- Minimal HUD for demo readability.

See [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md) for the full staged plan.

## Running With Rojo And Rokit

Run commands from the project root:

```text
D:
cd D:\Roblox\Bomber
```

Install project tools:

```text
rokit install
```

Start Rojo and sync this project into Roblox Studio:

```text
rojo serve
```

Open the Rojo Studio plugin and connect to the local server.

## Current Controls

```text
F - place bomb
```

The camera is locked to a top-down view and jumping is disabled for the prototype arena.

## Notes

This is a prototype-oriented interview project. The current focus is server-side gameplay logic, clean service boundaries, and a demonstrable multiplayer loop rather than final art, economy, persistence, or production UI.
