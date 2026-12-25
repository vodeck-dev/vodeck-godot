# Changelog

## 2.0.0 (2026-12-25)

- Aligned standalone MIT addon release with VODeck `v2.0.0` (`vodeck_manifest.json` format and localhost bridge endpoints).
- `VODeckPlayer`: line-ID playback, `.import`/`.remap` suffix stripping for exported `.pck` builds, smooth `Music`/`Ambience` bus ducking, no-repeat bark pools, runtime `set_language()`, `mouth_open_changed`, `viseme_changed`, `word_spoken`, and `interrupt_cue_reached` signals.
- `VODeckDialogueBridge`: auto-connects to Godot Dialogue Manager (`/root/DialogueManager`) and Dialogic 2 (`/root/Dialogic`).
- Optional editor dock (`vodeck_dock.gd`) for checking line QA and focusing a line inside VODeck on `http://127.0.0.1:17835`.
- Added standalone `vodeck_manifest.json` schema example and updated MIT license docs.
