# X-Ray: Story So Far (AI Recap), a KOReader user patch

[Polskie README](README.pl.md)

A [KOReader user patch](https://github.com/koreader/koreader/wiki/User-patches) that adds a **spoiler-free AI recap of the story up to your current page** to the [X-Ray plugin](https://github.com/ultimatejimmy/xray.koplugin). You install it once, it doesn't change any of the plugin's files, and it keeps working after plugin updates.

> This patch is **not an official part of the X-Ray plugin** and isn't supported by its author. It extends the plugin with its own code and texts and, like the plugin, is released under the [MIT License](LICENSE).

This patch extends Jimmy Pautz's excellent [X-Ray plugin](https://github.com/ultimatejimmy/xray.koplugin) for KOReader.

## What it does

- **Story So Far (AI Recap)** in the X-Ray menu, right after *Images & Maps*. The recap retells the plot up to the page you are on, with nothing from later pages.
  - It is built from the X-Ray timeline for the chapters you have already finished, plus the text you read most recently. The AI is told not to go past the last word you read, and not to use anything it might know about the book from elsewhere.
  - Without X-Ray data for the book, the recap uses only the book's text, and the viewer suggests fetching X-Ray data for a fuller recap.
  - A recap is cached and reused while you are at most 3 pages past it. *Regenerate* writes a new one.
  - Recaps are written in your X-Ray output language.
- **Offer after a break.** When you open a book, or wake the device with a book open, after not reading for 3 days or more, X-Ray offers a recap. Nothing is sent to the AI unless you accept. The offer is **on by default**. The first time it can be used, a one-time message says so and shows where to change it. The welcome-back dialog also has a *Don't ask again* button.
- **Settings** in *X-Ray → Settings → Content & Fetch Settings → Story So Far (AI Recap)*, right after *Series Context*:
  - *Recap Length*: short (1 paragraph), medium (3–4 paragraphs) or detailed (6–8 paragraphs).
  - *Offer Recap After a Break*: never, or after 1, 3, 7 or 14 days away.
- Texts in all 20 languages of the X-Ray plugin.

Each recap is **one AI API call**, made with the AI provider and key you configured in X-Ray.

## Requirements

- KOReader with user patch support for plugins (`userpatch.registerPatchPluginFunc`). Current versions have it. In older ones the patch logs a warning and does nothing.
- The [X-Ray plugin](https://github.com/ultimatejimmy/xray.koplugin) with an AI API key configured. Tested with X-Ray 26.12.5-beta, and checked weekly against its latest code (see [Compatibility](#compatibility-and-limitations)).

## Installation

1. Download [`2-xray-story-so-far.lua`](2-xray-story-so-far.lua) (on GitHub: *Raw* → save the file).
2. Copy it to the `patches` folder inside your KOReader folder, creating the folder if needed, for example:
   - Kindle: `koreader/patches/`
   - Kobo: `.adds/koreader/patches/`
   - PocketBook: `applications/koreader/patches/`
   - Android: `koreader/patches/` on the internal storage
3. Restart KOReader.

Keep the file name. The leading `2-` makes KOReader run the patch once the interface is ready.

## Turning it off

- To stop the offer after a break, set *Offer Recap After a Break* to *Never (menu only)*.
- To disable the whole patch, use *Tools → More tools → Patch management* in KOReader, or rename the file so that it no longer ends in `.lua`. To remove it, delete `2-xray-story-so-far.lua` from `koreader/patches/`. Then restart KOReader.

## Data it stores

These are the same keys as the original implementation:

- The last recap of a book is saved in that book's X-Ray cache (`plot_recap`). A book without an X-Ray cache keeps the recap in memory until it is closed. The patch never creates a cache file only for a recap.
- `plot_recap_length`, `plot_recap_auto_days` and `plot_recap_notice_shown` in the X-Ray settings (`koreader/settings/xray/settings.json`).
- `xray_last_read_time` in each book's KOReader settings (the `.sdr` sidecar), used to detect a break.

## Compatibility and limitations

- **The patch depends on internal names in the X-Ray plugin's code** (the menu builder, the AI helper, localization and a few helpers). Before changing anything it checks that all of them exist. If a plugin update renames or removes one, the patch **turns itself off safely**: the plugin works as usual, with no errors, and KOReader's log (`crash.log`) gets a line starting with `X-Ray Story So Far patch:` naming what is missing. The weekly test run in this repository catches such updates too, and the patch then needs an update.
- If the X-Ray plugin itself gets a plot recap (`showPlotRecap`), for example in a future official version, the patch stays inactive and leaves the plugin's version alone. The same happens with forks that already include the feature.
- The plugin's author plans their own optional timeline reminder after a break. If you turn that on, you may see two dialogs when you come back to a book. In that case, set *Offer Recap After a Break* to *Never (menu only)*.
- If the plugin can't find the *Images & Maps* or *Series Context* menu entries, the patch adds its entries at the end of the X-Ray menu, just before *About X-Ray*.
- If the plugin ever ships its own translation for one of the patch's texts, the plugin's translation is used.

## Development

```sh
tools/fetch_upstream.sh                    # latest X-Ray plugin into .upstream/
luajit tools/spec_runner.lua               # all tests (or pass one spec file)
luacheck 2-xray-story-so-far.lua           # lint
python3 tools/embed_translations.py        # after editing translations/*.po
```

- `spec/patch_spec.lua` loads the real X-Ray plugin together with the patch through a mocked `userpatch.registerPatchPluginFunc`. It checks the added methods, that the patch applies only once, that it stays inactive when it should, the menu entries, the `plot_recap` prompt and that other prompts are untouched, the translations, and the event handlers.
- `spec/plot_recap_spec.lua` tests the recap behaviour (spoiler-safe context, cache, offer after a break, one-time message).
- The texts are kept in `translations/*.po`, one file per language. `tools/embed_translations.py` copies them into the patch file, which must stay a single file. CI fails if the two get out of sync.
- GitHub Actions runs the lint and the tests on KOReader's own LuaJIT on every push and pull request, and every Monday against the latest X-Ray plugin.

## License

[MIT](LICENSE). Copyright (c) 2026 Jimmy Pautz (the X-Ray plugin, on which this patch's code and texts are based) and (c) 2026 Pepe-PL.
