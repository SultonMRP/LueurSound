# Lueur Sound

Sidecar for **Lueur**. It does not edit Lueur’s files.

Lueur 2.1+ already has **Detection sound** on the appearance page. This addon **replaces that kit** with your file when you turn it on.

`/lueursound on` — replace Lueur’s detection kit with `detection.ogg`  
`/lueursound off` — leave Lueur’s kit  
`/lueursound` — status (alias `/lueurs`)

A stand-in `detection.ogg` ships in this folder (not listed in the TOC). Replace it with your own ping anytime — see `sound_format.txt`. Missing or invalid file = no swap. Lueur’s Detection sound is restored when you `/lueursound off` or log out.

`## OptionalDeps: Lueur` — not a hard require. If Lueur is missing or disabled, this addon stays loaded and does nothing (no errors).

Forever / Camelot (`Interface 16001`). Unzip `LueurSound` into `Interface\AddOns`. Full client restart the first time (new TOC).
