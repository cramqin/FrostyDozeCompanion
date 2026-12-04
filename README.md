# DozeScope — Frosty Doze Companion

A **zero-daemon** KernelSU / APatch / Magisk WebUI companion module for **[Frosty](https://github.com/Drsexo/Frosty)** and Android Doze.

Inspect every installed app's **Standby Bucket**, **Android Doze exemption**, **Frosty Deep Doze whitelist**, and **Frosty RAM Cleaner status** in one clean screen — and toggle protections with a single tap.

## Why a Standalone Companion?

- **Zero background overhead:** No `service.sh`, no `post-fs-data.sh`, no daemon. Uses **0% CPU and 0 MB RAM** when the WebUI is closed.
- **No Frosty fork required:** Update Frosty normally without losing anything.
- **Auto-detects Frosty:** Reads `/data/adb/modules/Frosty/` when installed, and gracefully falls back to **Standalone Android Doze Mode** on devices without Frosty.

## Features

- **Frosty & RAM Cleaner Status Header:**
  - Live Android Deep Doze state (`dumpsys deviceidle get deep`)
  - Frosty version, Deep Doze level (`moderate`, `DEEP_DOZE_ALWAYS`), and currently restricted app count
  - RAM Cleaner mode, delay, and last run stats (`tmp/ram_clean_status.json`)
- **Clear "Will It Doze?" Verdict per App:**
  - **Protected:** Android Doze exempted + Frosty Doze whitelisted (safe for overnight jobs/downloads)
  - **Partial:** Exempted in Android or Frosty, but not both
  - **Normal:** Bucket `10–30` (`ACTIVE`, `WORKING_SET`, `FREQUENT`) — runs normally screen-on, may batch screen-off
  - **Will Doze:** Bucket `40–45` (`RARE`, `RESTRICTED`), forced in `doze_patches.txt`, or currently restricted by Frosty
- **Search, Filter & Sort:**
  - Instant search by app label or package name
  - Exclusive **User / System** app switcher (never mixed together)
  - Filter chips: `All`, `Protected`, `Partial`, `Normal`, `Will Doze`, `RAM Safe`, `RAM Cleanable`, `Bucket 40+`
- **Built-in Standby Buckets Guide:**
  - Plain-English explanations for Buckets `5` (Exempted) through `45` (Restricted) accessible from the header and inside each app's detail sheet.
- **Backup & Restore (Import / Export):**
  - Export or import your Android Doze whitelist, HyperOS battery modes, background restrictions, and Frosty lists (`doze_whitelist.txt`, `ram_clean_whitelist.txt`, `doze_patches.txt`) to `/storage/emulated/0/Download/DozeScope-backup.json`, pick a `.json` file, or paste JSON directly.
- **Zero-Battery Doze History Timeline:
  - Reads Android's built-in `dumpsys deviceidle` `Idling history` on-demand (0% background battery) to show Deep/Light Doze transitions, maintenance windows, relative times, and wake reasons.
- **One-Tap Presets:**
  - **Quick Presets (mapped to HyperOS Battery details):** *Protect Overnight* (No restrictions + Android/Frosty Doze & RAM whitelists), *Battery Saver* (HyperOS default `miuiAuto`), *Max Battery Saver* (Close apps after 10 min inactivity `restrictBg`), *Force Restrict* (Restrict background apps `noBg` + `RUN_ANY_IN_BACKGROUND ignore`), *Custom* (reveals manual whitelist toggles). The active preset is highlighted.
  - **Live Doze History:** auto-refreshes every 5s only while the history sheet is open — zero cost when closed.
  - **Protect Overnight preset:** Adds app to Android Doze whitelist, Frosty `doze_whitelist.txt`, Frosty `ram_clean_whitelist.txt`, removes from `doze_patches.txt`, and sets bucket to `active`.
  - Under **Custom**, you can pick the **Android / HyperOS Battery Mode** (*No Restrictions*, *Battery Saver*, *Close After 10m*, *Restrict BG*) independently alongside the Frosty Doze and Frosty RAM Cleaner toggles. **Frosty Force Doze Patch** (`doze_patches.txt`) stays directly togglable on Doze-exempted apps.
  - **Standby Bucket is read-only** (Android re-evaluates buckets itself, so manual changes are unreliable). It is shown with plain-English explanations.

## Installation

1. Download the latest `DozeScope-Frosty-Companion-v*.zip` from [Releases](../../releases).
2. Flash in **KernelSU Manager**, **KernelSU Next**, **APatch**, or **Magisk** (with WebUI-X / KsuWebUIStandalone).
3. Reboot, then tap **Open WebUI** on **DozeScope — Frosty Doze Companion**.

## Building Locally

```sh
sh build.sh
```

This generates `DozeScope-Frosty-Companion-<version>.zip` ready to flash.

## Module Structure

```text
├── module.prop             # KernelSU/Magisk metadata (webui=true)
├── customize.sh            # Installer script (sets script permissions)
├── scripts/
│   ├── inspect.sh          # On-demand ~0.2s inspector returning JSON
│   └── action.sh           # On-demand toggle helper (strict pkg validation)
├── webroot/
│   └── index.html          # Single-file Material Design WebUI (zero external deps)
├── build.sh                # Local ZIP packager
└── .github/workflows/
    └── release.yml         # Automated ZIP build & GitHub Release on v* tags
```

## License

[MIT](LICENSE)
