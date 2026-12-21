# The game's web engine

Godot's official source compiled for this game alone: smaller to download and quick to start the first time.

| File | What it does |
|---|---|
| `build.sh` | The recipe: which Godot version, which modules stay, and why |
| `patches/` | The changes to Godot's source; each patch says what it fixes |
| `get.sh` | Brings the built engine to this machine (`tools/dev/export-web.sh` calls it) |

Changing the recipe starts `.github/workflows/engine.yml`, which builds it and publishes it as a pre-release named
after the recipe.
