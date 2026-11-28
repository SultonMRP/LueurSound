# Lueur Sound

Sidecar for **Lueur**. Adds a **Play sound** checkbox on Lueur’s appearance page. It does not edit Lueur’s files.

When Play sound is on, a chime plays as Lueur lights a nearby object (default WoW kit, same idea as NodeSight sparkle sound).

If `detection.ogg` is in this addon folder, that file plays instead. Leave it out of the zip — drop your own ogg in after install. See `sound_format.txt` for Forever’s format (Ogg Vorbis).

`## OptionalDeps: Lueur` — not a hard require. If Lueur is missing or disabled, this addon stays loaded and does nothing (no errors). Sound, the checkbox, and the login glow retry run only while Lueur is loaded.

Forever / Camelot (`Interface 16001`). Unzip `LueurSound` into `Interface\AddOns`. Full client restart the first time (new TOC).

Repository: https://github.com/SultonMRP/LueurSound
