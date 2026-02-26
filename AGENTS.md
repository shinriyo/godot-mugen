# Agent guide (godot-mugen)

Notes for AI agents and developers working on this repo.

## Running the project from the CLI

- **Script:** `./run.sh` (project root)
- **Behaviour:**
  - By default runs Godot in **headless** mode with `--headless --quit` (one frame then exit). Use this to check that the project starts without script errors and to see exit code.
  - Standard output and stderr are printed to the terminal. The script always prints `>>> Exit code: N` at the end.
- **Options:**
  - `./run.sh` — headless run (good for CI / quick startup check).
  - `HEADLESS=0 ./run.sh` — normal run with window (actual game).
  - `BUILD_LOG=build.log ./run.sh` — same as above, but also saves all output (including Godot errors and GDScript backtraces) to the given file. Use this when you need to capture script errors or stack traces (e.g. for debugging "Out of bounds" or parse errors). Works with both headless and normal run.
  - **Normal run (window) without BUILD_LOG:** Output is automatically written to `logs/godot_output.log`. When the user reports an error (e.g. "エラー出た"), read that file to get the full stack trace and fix the exact line.
- **Godot binary:** Prefer `GODOT` env var or `godot` / `godot4` in PATH. The script also looks for common macOS app paths (e.g. `/Applications/Godot.app/Contents/MacOS/Godot`).

## Seeing return value / exit code

When you run `./run.sh`, you get:

1. All `print()` / `printerr()` and engine messages on stdout/stderr.
2. A final line: `>>> Exit code: N`. `0` = success, non-zero = error.

So the “return value” of the run is visible as the process exit code and the printed output.

## Project / engine

- **Engine:** Godot 4.x (project targets 4.6).
- **Main scene:** `res://source/scenes/main.tscn`
- **Native modules:** GDNative (`.gdns`) is not supported in Godot 4; those paths are guarded to avoid `null.new()` crashes. Full behaviour (SFF/SND parsers, etc.) requires GDExtension or a GDScript replacement.

## Git remotes (fork setup)

This repo is a fork of `jefersondaniel/godot-mugen`. Push goes to **our fork**, not the upstream.

- **origin** — our fork (e.g. `shinriyo/godot-mugen`). Use for `git push`, default remote.
- **upstream** — original repo (`jefersondaniel/godot-mugen`). Use for `git fetch upstream` to pull upstream changes.

**If remotes are wrong** (e.g. origin still points at jefersondaniel and push gets 403):

```bash
git remote rename origin upstream
git remote add origin https://github.com/YOUR_USERNAME/godot-mugen.git
```

Then push with: `git push -u origin <branch>`.
