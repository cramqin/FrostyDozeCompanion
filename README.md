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
- **Zero-Battery Doze History Timeline:**
  - Reads Android's built-in `dumpsys deviceidle` `Idling history` on-demand (0% background battery) to show Deep/Light Doze transitions, maintenance windows, relative times, and wake reasons.
- **One-Tap & Multi-Select Batch Actions:**
  - **Multi-Select Mode:** Tap **Select** (or long-press any app card) to select multiple apps and batch-apply any **Preset**, **Bucket 45 (Restricted)**, **Bucket 40 (Rare)**, **Bucket 10 (Active)**, **Frosty Doze WL**, or **RAM Safe** in one shot.
  - **Quick Presets (single & multi-select):** *Protect Overnight*, *Notifications Only* (pushes arrive, RAM may be freed), *Keep Alive* (stays in RAM, no Android exemption), *Max Battery Saver* (doze-patched + Restricted bucket), *Reset to Default*. The active preset is highlighted.
  - **Live Doze History:** auto-refreshes every 5s only while the history sheet is open — zero cost when closed.
  - **Protect Overnight preset:** Adds app to Android Doze whitelist, Frosty `doze_whitelist.txt`, Frosty `ram_clean_whitelist.txt`, removes from `doze_patches.txt`, and sets bucket to `active`.
  - Individual toggles for Android Doze, Frosty Doze, Frosty RAM Cleaner, Frosty Force Doze, and Android Standby Bucket (`10`–`45`). Setting Frequent/Rare/Restricted also removes the Android doze exemption (it would pin the app to bucket 5). Buckets are temporary hints: Android re-evaluates them when you use the app..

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
