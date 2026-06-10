# Blast Grid Arena

Roblox multiplayer arena prototype inspired by Dyna/Bomberman.

## Current Status

Implemented foundation:

- Rojo-style source tree.
- Shared configuration modules.
- Basic 13x11 arena generation.
- Corner spawn cells.
- External indestructible walls.
- Internal indestructible pillar pattern.
- Server bootstrap that builds the arena on startup.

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

## Development Target

Minimum B is the main interview target:

- Server-authoritative bomb placement.
- Round lifecycle.
- Cross-shaped explosions.
- Destructible blocks.
- Chain detonation.
- Temporary bomb pass-through.
- Powerups.
- Minimal HUD.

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
