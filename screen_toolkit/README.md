# Screen Toolkit

Personal Noctalia v5 plugin for Hyprland and Niri screenshots and staged MP4 recordings.

IPC:

```sh
noctalia msg plugin ball/screen_toolkit:service all screenshot full
noctalia msg plugin ball/screen_toolkit:service all screenshot window
noctalia msg plugin ball/screen_toolkit:service all screenshot region
noctalia msg plugin ball/screen_toolkit:service all record full
noctalia msg plugin ball/screen_toolkit:service all record window
noctalia msg plugin ball/screen_toolkit:service all record region
noctalia msg plugin ball/screen_toolkit:service all record-stop
noctalia msg plugin ball/screen_toolkit:service all review save|copy|save-copy|discard|play
```

Recordings use H.264, 60 FPS, and `very_high` quality. Copy publishes a
`text/uri-list`; copy-only recordings remain under `$XDG_RUNTIME_DIR` until logout.
Staged recordings are recovered into review mode after a plugin or shell reload.
Screenshot and recording save folders are configurable in Noctalia's plugin
settings. Their defaults are `~/Pictures/Screenshots` and `~/Videos/Recordings`.
Recording audio is selected from the plugin panel.
