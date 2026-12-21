# VODeck Godot 4 Runtime (`addons/vodeck_vo`)

MIT-licensed Godot 4 addon providing O(1) `line_id` voice-over playback and **60 Hz `smoothstep` S-curve `AudioServer` bus ducking** (`Music` -> `0.68x`, `Ambience` -> `0.84x`).

## Installation

1. Export the runtime from VODeck **Export & Settings -> Export & Live Push -> MIT Engine Runtimes** and copy `vodeck_godot_runtime/addons/vodeck_vo/` into your Godot project's `res://addons/vodeck_vo/` directory.
2. Open **Project -> Project Settings -> Plugins** and enable **VODeck VO**.

## Audio Bus Layout

In Godot's **Audio** bottom panel (`default_bus_layout.tres`), create three buses routed to `Master`:

- `Dialogue` (voice-over playback bus)
- `Music` (ducked to `0.68x` linear during dialogue)
- `Ambience` (ducked to `0.84x` linear during dialogue)

If a bus is not present yet, `VODeckPlayer` safely guards `AudioServer.get_bus_index(...) >= 0` and falls back to `Master` for dialogue playback without errors.

## Audio Files & Exported PCK Support

Drop your VODeck `mastered/` (or `scratch_vo/`) `.ogg` or `.wav` files into `res://audio/vo/mastered/` (configurable via `vo_root_dir`).

When exporting a Godot 4 `.pck`, Godot rewrites raw asset filenames with `.import` / `.remap` suffixes. `VODeckPlayer.rebuild_index()` strips `.import` and `.remap` suffixes before matching `.ogg` and `.wav` extensions, so `play_line("tavern_001")` resolves seamlessly in both the Editor and exported builds.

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
	print("Playing VO:", line_id)

func _on_line_finished(line_id: String) -> void:
	print("Finished VO:", line_id)
```

## Zero-Code Bridge for Godot Dialogue Manager & Dialogic 2

Add **`VODeckDialogueBridge`** (`vodeck_dialogue_bridge.gd`) as a sibling or child of `VODeckPlayer`:
- **Godot Dialogue Manager (`.dialogue`):** Auto-connects to `DialogueManager.got_dialogue` and plays any line tagged `[#id:tav_01]` (or matching `line.id`), stopping cleanly on `dialogue_ended`.
- **Dialogic 2 (`.dtl`):** Auto-connects to `Dialogic.signal_event` â€” emit `[signal arg="vo:tav_01"]` or `[signal arg="bark:guard_hit"]` in your timeline.

---

Companion Windows dialogue workstation (auto-slicing, Whisper QA, -24 LUFS mastering): [vodeck.dev](https://vodeck.dev) · [itch.io](https://vodeck.itch.io/vodeck)

