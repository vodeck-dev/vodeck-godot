# VODeck VO for Godot 4 (`addons/vodeck_vo`)

MIT-licensed Godot 4 addon for playing voice-over clips by `line_id`, ducking `Music` and `Ambience` buses automatically during dialogue, and emitting lip-sync, viseme, word-timing, and interrupt signals.

Works standalone with any folder of `.ogg`/`.wav` voice lines, or paired with [VODeck](https://vodeck.dev) (`vodeck_manifest.json` + optional localhost editor bridge dock).

## Installation

**From GitHub / Godot Asset Library:**
1. Install **VODeck VO** from the Godot Asset Library, or copy `addons/vodeck_vo/` into your project's `res://addons/vodeck_vo/`.
2. Open **Project -> Project Settings -> Plugins** and enable **VODeck VO** *(only required if you want the optional editor bridge dock; `VODeckPlayer` and `VODeckDialogueBridge` register via `class_name`)*.

**From VODeck Desktop:**
- Export via **Export & Settings -> MIT Engine Runtimes** and copy `addons/vodeck_vo/` into `res://addons/vodeck_vo/`.

## Audio Bus Layout

In Godot's **Audio** bottom panel (`default_bus_layout.tres`), add three buses routed to `Master`:

- `Dialogue` (voice-over playback bus)
- `Music` (ducked to `0.68x` linear gain during dialogue)
- `Ambience` (ducked to `0.84x` linear gain during dialogue)

If a bus does not exist yet, `VODeckPlayer` checks `AudioServer.get_bus_index(...) >= 0` and falls back to `Master` without errors.

## Audio Files & Exported Builds (`.pck`)

Place your `.ogg` or `.wav` files (and optional `vodeck_manifest.json`) in `res://audio/vo/mastered/` (configurable via `vo_root_dir`).

- **PCK filename resolution:** `VODeckPlayer.rebuild_index()` strips Godot's `.import` and `.remap` suffixes when scanning directories so `play_line("tav_01")` works in both the editor and exported builds.
- **Important for `vodeck_manifest.json` in exported builds:** Godot 4 does not pack `.json` files by default. If you use `vodeck_manifest.json` (for lip-sync curves, visemes, word cues, subtitles, bark pools, or `set_language()`), add `*.json` under **Project -> Export -> Resources -> Filters to export non-resource files/folders**.

## GDScript Usage

```gdscript
extends Node

@onready var vo_player: VODeckPlayer = $VODeckPlayer

func _ready() -> void:
	vo_player.line_started.connect(_on_line_started)
	vo_player.line_finished.connect(_on_line_finished)

func show_dialogue_line(line_id: String, text: String) -> void:
	$DialogueLabel.text = text
	vo_player.play_line(line_id)

func skip_dialogue() -> void:
	vo_player.stop_line()

func _on_line_started(line_id: String) -> void:
	print("Playing VO: ", line_id)

func _on_line_finished(line_id: String) -> void:
	print("Finished VO: ", line_id)
```

## Bridge for Godot Dialogue Manager & Dialogic 2

Add a **`VODeckDialogueBridge`** node as a sibling or child of `VODeckPlayer`:

- **Godot Dialogue Manager (`.dialogue`):** Connects to `/root/DialogueManager` (`got_dialogue` / `dialogue_ended`). Resolves lines via native static IDs (`[ID:tav_01]` -> `static_id` / `translation_key`) as well as `[#id:tav_01]` or `[#tav_01]` tags. Stops active voice playback on unvoiced lines by default (`stop_on_unvoiced_line = true`).
- **Dialogic 2 (`.dtl`):** Connects to `/root/Dialogic` (`signal_event` / `timeline_ended`). Emit `[signal arg="vo:tav_01"]` or `[signal arg="bark:guard_hit"]` in your timeline.

## API Reference (`VODeckPlayer`)

| Member | Description |
| :--- | :--- |
| `play_line(line_id: String) -> bool` | Loads and plays the indexed clip; emits `line_finished` for any interrupted line first. |
| `stop_line()` | Stops playback, resets lip-sync signals, and releases bus ducking. |
| `play_bark_pool(bark_group: String) -> bool` | Plays a shuffled bark line without repeating until the pool cycles (and avoids back-to-back repeats on refill). |
| `set_language(lang_code: String) -> bool` | Switches to `vodeck_manifest_<lang>.json` at runtime; returns `false` if missing. |
| `get_subtitle_text(line_id: String) -> String` | Returns the manifest text for `line_id` (or `""`). |
| `signal line_started(line_id)` / `line_finished(line_id)` | Emitted on playback start, natural completion, stop, or interruption. |
| `signal mouth_open_changed(amount: float)` | Emitted from 30 Hz RMS mouth-flap curves when the value changes. |
| `signal viseme_changed(shape: String)` | Emitted on Rhubarb viseme transitions (`A`–`H`, `X`). |
| `signal word_spoken(word_index: int, word: String)` | Emitted as playback reaches each word timestamp in the manifest. |
| `signal interrupt_cue_reached(line_id: String)` | Emitted once when playback crosses `interrupt_cue_ms` for interruptible dialogue. |
