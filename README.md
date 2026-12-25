# VODeck VO for Godot 4

Drop-in MIT addon for playing voiced game lines by ID. It ducks your `Music` and `Ambience` buses while someone talks, shuffles bark pools without immediate repeats, and fires mouth-flap, viseme, word-timing, and interrupt signals.

Use it completely standalone with any folder of `.ogg` or `.wav` recordings. You do not need the VODeck desktop app to ship a game with this addon.

## Install

1. Copy `addons/vodeck_vo/` into your Godot 4 project at `res://addons/vodeck_vo/` (or install **VODeck VO** from the Godot Asset Library).
2. Enable **VODeck VO** under **Project -> Project Settings -> Plugins** only if you want the optional bottom-panel bridge dock. `VODeckPlayer` and `VODeckDialogueBridge` register through `class_name` either way.

## Standalone Setup

### 1. Add Audio Buses (Optional)

In Godot's **Audio** panel (`default_bus_layout.tres`), add three buses routed to `Master`:

- `Dialogue` (voice playback bus)
- `Music` (ducked to `0.68x` linear gain during speech)
- `Ambience` (ducked to `0.84x` linear gain during speech)

If any bus is missing, `VODeckPlayer` falls back to `Master` without throwing errors.

### 2. Drop in Your Audio Files

Put `.ogg` or `.wav` clips in `res://audio/vo/mastered/` (or change `vo_root_dir` in the Inspector). Filenames become line IDs (`tav_01.ogg` maps to `"tav_01"`).

- **Exported `.pck` builds:** `VODeckPlayer.rebuild_index()` strips `.import` and `.remap` suffixes automatically, so directory indexing works both in the editor and in exported builds.
- **If you ship a manifest JSON:** Godot skips `.json` files on export by default. Add `*.json` under **Project -> Export -> Resources -> Filters to export non-resource files/folders**.

### 3. Trigger Lines from GDScript

```gdscript
extends Node

@onready var vo_player: VODeckPlayer = $VODeckPlayer

func _ready() -> void:
	vo_player.line_started.connect(_on_line_started)
	vo_player.line_finished.connect(_on_line_finished)
	vo_player.viseme_changed.connect(_on_viseme_changed)

func show_line(line_id: String, text: String) -> void:
	$SubtitleLabel.text = text
	vo_player.play_line(line_id)

func hit_bark() -> void:
	vo_player.play_bark_pool("guard_hit")

func skip_line() -> void:
	vo_player.stop_line()

func _on_line_started(line_id: String) -> void:
	print("Started: ", line_id)

func _on_line_finished(line_id: String) -> void:
	print("Finished: ", line_id)

func _on_viseme_changed(shape: String) -> void:
	# Rhubarb shapes A-H, plus X for silence
	print("Mouth shape: ", shape)
```

### 4. Wire Dialogue Manager or Dialogic 2

Add a **`VODeckDialogueBridge`** node as a child or sibling of `VODeckPlayer`.

- **Godot Dialogue Manager (`.dialogue`):** Connects to `/root/DialogueManager` (`got_dialogue` and `dialogue_ended`). Looks up `static_id`, `translation_key`, `id`, and `[#id:tav_01]` / `[#tav_01]` tags. Stops active speech on unvoiced lines when `stop_on_unvoiced_line` is `true`.
- **Dialogic 2 (`.dtl`):** Connects to `/root/Dialogic` (`signal_event` and `timeline_ended`). Fire `[signal arg="vo:tav_01"]` for a single clip or `[signal arg="bark:guard_hit"]` for a shuffled bark pool.

## Optional `vodeck_manifest.json` Format

Build this file with your own scripts or export it from VODeck. Place it in `vo_root_dir` (`vodeck_manifest_fr.json` works with `set_language("fr")`).

```json
{
  "fps": 30,
  "entries": [
    {
      "line_id": "tav_01",
      "rel_path": "tav_01.ogg",
      "text": "Pull up a stool, traveler.",
      "bark_group": "",
      "interrupt_cue_ms": 1400,
      "mouth_flap_30hz": [0.0, 0.22, 0.61, 0.34, 0.0],
      "visemes": [
        { "start_s": 0.0, "end_s": 0.12, "shape": "B" },
        { "start_s": 0.12, "end_s": 0.28, "shape": "D" }
      ],
      "words": [
        { "word": "Pull", "start_s": 0.0, "end_s": 0.18 },
        { "word": "up", "start_s": 0.19, "end_s": 0.31 }
      ]
    }
  ]
}
```

Every field except `line_id` and `rel_path` is optional.

## `VODeckPlayer` API

| Member | What it does |
| :--- | :--- |
| `play_line(line_id: String) -> bool` | Plays the clip for `line_id`. Emits `line_finished` for any interrupted line first. |
| `stop_line()` | Stops playback, resets lip-sync signals to `0.0` / `"X"`, and releases bus ducking. |
| `play_bark_pool(bark_group: String) -> bool` | Plays through a `bark_group` in random order with no back-to-back repeats on refill. |
| `set_language(lang_code: String) -> bool` | Loads `vodeck_manifest_<lang_code>.json`. Pass `""` to reset to the default manifest. |
| `get_subtitle_text(line_id: String) -> String` | Returns the manifest text for `line_id`, or `""`. |
| `register_line(line_id: String, resource_path: String)` | Adds or overrides a single clip path at runtime. |
| `refresh_baselines()` | Re-reads `Music` and `Ambience` bus volumes after player volume slider changes (only while idle). |
| `line_started(line_id)` / `line_finished(line_id)` | Playback lifecycle signals. |
| `mouth_open_changed(amount: float)` | Fires from `mouth_flap_30hz` when the value changes by more than `0.001`. |
| `viseme_changed(shape: String)` | Fires on shape changes (`A`–`H`, `X`). |
| `word_spoken(word_index: int, word: String)` | Fires as playback crosses each entry in `words`. |
| `interrupt_cue_reached(line_id: String)` | Fires once when playback passes `interrupt_cue_ms`. |

## Pairing with VODeck Desktop (Commercial Disclosure)

This addon is free and MIT-licensed forever. It also pairs with **VODeck**, our paid Windows desktop workstation for game voice-over production (offline human-recording slicing, in-place `.dialogue`/`.dtl` ID stamping, misread and clipping checks, loudness leveling, and `vodeck_manifest.json` export).

- **Free Trial:** Up to 15 lines at 48 kHz plus the Tavern Demo.
- **Paid Licenses:** $69 Indie, $199 1-Seat Studio, or $499 5-Seat Studio (one-time purchase).
- **Godot workflow page:** [https://vodeck.dev/for-godot/](https://vodeck.dev/for-godot/?utm_source=godot_assetlib&utm_medium=readme&utm_campaign=exp_sidecars)

The optional bottom panel (`addons/vodeck_vo/vodeck_dock.gd`) only talks to `http://127.0.0.1:17835` when you click **Check QA** or **Open in VODeck**. It sends no external network traffic.

## License

MIT. See [LICENSE](LICENSE).
