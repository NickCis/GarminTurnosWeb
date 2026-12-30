# Agent Notes

- Target Connect IQ app for Garmin watches. Current primary target is `fenix7s`.
- `manifest.xml` is generated from `manifest.template.xml` (do not commit it). App IDs live in the `Makefile`: `APP_ID_BETA` / `APP_ID_PROD`.
- Build with `make build` (beta by default) or `make build VARIANT=prod`. Release with `make release` / `make release VARIANT=prod`. The default SDK path lives in `Makefile` and can be overridden with `SDK=...`.
- Launcher icons: base `resources/` is 40×40; non-default sizes live in `resources-<device>` (and buckets `resources-icon-*`). Source logo: `scripts/assets/turnosweb-icon.png`. Regenerate with `make icons`. After installing new device packs in SDK Manager, check `compiler.json` → `launcherIcon` and extend `scripts/gen_launcher_icons.py` if needed.
- Keep generated Monkey Motion files in `resources-anim/animations/`. Do not hand-edit `.mm` binaries. Regenerate the loading animation from the GIF with:

```bash
make animations
```

- `resources-anim/animations/animations.xml` exposes `LoadingSpinner`; `LoadingAnimation.mc` uses it via `Rez.Drawables.LoadingSpinner`. Devices in `NO_ANIM_DEVICES` (fr55, fr645, fr645m, fr935, vivoactive3/3m, enduro/enduro3, and the 128 KB fr245, fenix6, fenix6s, venusq) draw centered text only — animations omitted via `monkey.jungle`.
- Avoid tight `Timer.Timer` intervals that trigger Garmin simulator warnings; prefer `AnimationLayer` for loading animations.
