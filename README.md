<div align="center">

# 📖 X-Ray: Story So Far

### A spoiler-free AI recap of the story up to your current page, for KOReader's X-Ray plugin

[![Tests](https://img.shields.io/github/actions/workflow/status/Pepe-PL/X-Ray_Story-So-Far-Patch/tests.yml?branch=main&style=flat-square&label=tests&logo=githubactions&logoColor=white)](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/actions/workflows/tests.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)
[![KOReader user patch](https://img.shields.io/badge/KOReader-user%20patch-8a5a44?style=flat-square)](https://github.com/koreader/koreader/wiki/User-patches)
[![X-Ray plugin](https://img.shields.io/badge/X--Ray-26.12.5--beta-orange?style=flat-square)](https://github.com/ultimatejimmy/xray.koplugin)
[![Lua](https://img.shields.io/badge/Lua-LuaJIT-2C2D72?style=flat-square&logo=lua&logoColor=white)](2-xray-story-so-far.lua)
[![Languages](https://img.shields.io/badge/languages-20-brightgreen?style=flat-square)](translations)
[![Latest release](https://img.shields.io/github/v/release/Pepe-PL/X-Ray_Story-So-Far-Patch?style=flat-square&label=release)](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/releases/latest)

[![Download the patch](https://img.shields.io/badge/⬇_Download-2--xray--story--so--far.lua-2ea44f?style=for-the-badge)](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/releases/latest/download/2-xray-story-so-far.lua)

**English** · [Polskie README](README.pl.md)

[Features](#-features) · [Installation](#-installation) · [Settings](#️-settings) · [FAQ](#-faq) · [Compatibility](#-compatibility-and-limitations) · [Development](#-development)

</div>

---

A single-file [KOReader user patch](https://github.com/koreader/koreader/wiki/User-patches) that adds **Story So Far (AI Recap)** to the [X-Ray plugin](https://github.com/ultimatejimmy/xray.koplugin). Coming back to a book after a week? One tap gives you a recap of everything up to the page you are on, and nothing after it.

You install it once. It doesn't change any of the plugin's files, and it keeps working after plugin updates.

> [!NOTE]
> This patch is **not an official part of the X-Ray plugin** and isn't supported by its author. It extends Jimmy Pautz's excellent [X-Ray plugin](https://github.com/ultimatejimmy/xray.koplugin) with its own code and texts and, like the plugin, is released under the [MIT License](LICENSE).

## ✨ Features

| | |
|---|---|
| 🛡️ **Spoiler-free** | The AI gets only what you have already read and is told not to go past your last word, or to use anything it might know about the book from elsewhere. |
| 🧭 **Built from X-Ray data** | The X-Ray timeline for the chapters you have finished, plus the text you read most recently. Without X-Ray data the recap uses the book's text alone. |
| 👋 **Offer after a break** | Open a book (or wake your device) after 3+ days away and X-Ray offers a recap. Nothing is sent to the AI unless you accept. |
| 💾 **Cached** | A recap is reused while you are at most 3 pages past it. *Regenerate* writes a fresh one. |
| 📏 **Three lengths** | Short (1 paragraph), medium (3–4 paragraphs) or detailed (6–8 paragraphs). |
| 🌍 **20 languages** | The menus and dialogs are translated into all languages of the X-Ray plugin, and the recap is written in your X-Ray output language. |
| 🔒 **Safe** | If the plugin changes in a way the patch doesn't expect, the patch steps aside instead of breaking anything. |

Each recap is **one AI API call**, made with the AI provider and key you already configured in X-Ray.

### How a recap is made

```mermaid
flowchart LR
    T["🧭 X-Ray timeline<br/>chapters you finished"] --> AI{{"🤖 AI<br/>anti-spoiler rules"}}
    R["📄 Recent text<br/>ending at your page"] --> AI
    AI --> S["📖 Story So Far<br/>nothing past your page"]
```

## 📦 Installation

**Requirements:**
- KOReader with user patch support for plugins (`userpatch.registerPatchPluginFunc`, which current versions have);
- the [X-Ray plugin](https://github.com/ultimatejimmy/xray.koplugin) with an AI API key configured.

1. **Download** [`2-xray-story-so-far.lua`](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/releases/latest/download/2-xray-story-so-far.lua) from the [latest release](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/releases/latest). The release also has a ZIP with the README files and the license.
2. **Copy** it to the `patches` folder inside your KOReader folder. Create the folder if it doesn't exist.

   | Device | Folder |
   |---|---|
   | Kindle | `koreader/patches/` |
   | Kobo | `.adds/koreader/patches/` |
   | PocketBook | `applications/koreader/patches/` |
   | Android | `koreader/patches/` on the internal storage |

3. **Restart** KOReader. The recap is now in the X-Ray menu, right after *Images & Maps*.

> [!TIP]
> Keep the file name. The leading `2-` makes KOReader run the patch once its interface is ready.

## ⚙️ Settings

You'll find them in **X-Ray → Settings → Content & Fetch Settings → Story So Far (AI Recap)**, right after *Series Context*.

| Setting | Options | Default |
|---|---|---|
| Recap Length | Short · Medium · Detailed | Medium |
| Offer Recap After a Break | Never (menu only) · 1 · 3 · 7 · 14 days | 3 days |

The offer after a break is **on by default**. The first time it can be used, a one-time message says so and links to the setting. The welcome-back dialog also has a *Don't ask again* button.

### Turning it off

- **Only the offer after a break:** set *Offer Recap After a Break* to *Never (menu only)*.
- **The whole patch:** use *Tools → More tools → Patch management* in KOReader, or rename the file so that it no longer ends in `.lua`. To uninstall, delete `2-xray-story-so-far.lua`. Then restart KOReader.

## ❓ FAQ

<details>
<summary><b>Is my whole book sent to the AI?</b></summary>

No. A recap request contains the X-Ray timeline entries for the chapters you have finished and at most the last 40,000 characters you read (60,000 when the book has no X-Ray data). Nothing after your current page is ever included, and nothing is sent until you ask for a recap or accept the offer.
</details>

<details>
<summary><b>How much does it cost?</b></summary>

One API call per recap, billed by your AI provider like any other X-Ray request. Opening a recap you already have again is free, as long as you have moved at most 3 pages since it was written.
</details>

<details>
<summary><b>Can it break X-Ray?</b></summary>

The patch checks that everything it needs exists before it changes anything, and its own code runs behind error guards. If a plugin update renames something it relies on, the patch turns itself off and X-Ray keeps working as usual. See [Compatibility](#-compatibility-and-limitations).
</details>

<details>
<summary><b>How do I know the patch is active?</b></summary>

*Story So Far (AI Recap)* shows up in the X-Ray menu. KOReader's log (`crash.log`) also has a line starting with `X-Ray Story So Far patch:`, which says either that the patch was applied or why it stayed inactive.
</details>

<details>
<summary><b>What if X-Ray gets its own recap one day?</b></summary>

If the plugin gets a plot recap of its own (`showPlotRecap`), the patch stays inactive and leaves the plugin's version alone. The same happens with forks that already include the feature.
</details>

<details>
<summary><b>What data does it store?</b></summary>

These are the same keys as the original implementation:

- `plot_recap` in the book's X-Ray cache. A book without an X-Ray cache keeps the recap in memory until it is closed, and the patch never creates a cache file only for a recap.
- `plot_recap_length`, `plot_recap_auto_days` and `plot_recap_notice_shown` in the X-Ray settings (`koreader/settings/xray/settings.json`).
- `xray_last_read_time` in each book's KOReader settings (the `.sdr` sidecar), used to detect a break.
</details>

## 🧩 Compatibility and limitations

> [!IMPORTANT]
> **The patch depends on internal names in the X-Ray plugin's code** (the menu builder, the AI helper, localization and a few helpers). If a plugin update renames or removes one, the patch **turns itself off safely**: no errors, X-Ray works as usual, and `crash.log` names what is missing. The [weekly test run](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/actions/workflows/tests.yml) catches such updates too, and the patch then needs an update.

- Tested with **X-Ray 26.12.5-beta**, and tested every Monday against the plugin's latest code.
- The plugin's author plans their own optional timeline reminder after a break. If you turn that on, you may see two dialogs when you come back to a book. In that case, set *Offer Recap After a Break* to *Never (menu only)*.
- If the plugin can't find *Images & Maps* or *Series Context*, the patch adds its entries at the end of the X-Ray menu, just before *About X-Ray*.
- If the plugin ever ships its own translation for one of the patch's texts, the plugin's translation is used.

## 🛠 Development

<details>
<summary><b>Running the tests and the linter</b></summary>

```sh
tools/fetch_upstream.sh                    # latest X-Ray plugin into .upstream/
luajit tools/spec_runner.lua               # all tests (or pass one spec file)
luacheck 2-xray-story-so-far.lua           # lint
python3 tools/embed_translations.py        # after editing translations/*.po
```

| Path | What it is |
|---|---|
| `2-xray-story-so-far.lua` | The patch: one file, nothing else is needed on the device |
| `translations/*.po` | Patch texts, one file per language; embedded into the patch by `tools/embed_translations.py` |
| `spec/patch_spec.lua` | Loads the real X-Ray plugin together with the patch through a mocked `userpatch.registerPatchPluginFunc`: methods, apply-once, staying inactive, menu, prompt, translations, event handlers |
| `spec/plot_recap_spec.lua` | Recap behaviour: spoiler-safe context, cache, offer after a break, one-time message |
| `.github/workflows/tests.yml` | Lint and tests on KOReader's LuaJIT on every push and pull request, and every Monday against the latest X-Ray plugin |

</details>

<details>
<summary><b>How the patch hooks into X-Ray</b></summary>

```mermaid
flowchart TD
    K["KOReader starts<br/>patches/2-xray-story-so-far.lua"] --> R["userpatch.registerPatchPluginFunc('xray')"]
    R --> O["Book opened, X-Ray instance created"]
    O --> C{"All required plugin<br/>functions present?<br/>No showPlotRecap yet?"}
    C -- no --> X["Log a warning, change nothing"]
    C -- yes --> P["Add recap methods<br/>Wrap menu, ReaderReady, Suspend,<br/>Resume, SaveSettings<br/>Teach createPrompt and Localization.t"]
```

</details>

## 📜 License

[MIT](LICENSE). Copyright © 2026 Jimmy Pautz (the X-Ray plugin, on which this patch's code and texts are based) and © 2026 Pepe-PL.

<div align="center">
<sub>Made for readers who come back to a book and wonder <i>“wait, who was that again?”</i> 📚</sub>
</div>
