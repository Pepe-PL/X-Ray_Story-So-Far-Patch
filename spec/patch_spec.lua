-- spec/patch_spec.lua
-- Integration of the patch with the real X-Ray plugin (XRAY_PLUGIN_DIR):
-- registration, applying once, staying inactive when it should, the menu,
-- the prompt, the translations and the event handlers.
require("spec/spec_helper")

local RECAP_METHODS = {
    "getPlotRecapLength", "getPlotRecapAutoDays", "collectPlotRecapEvents",
    "buildPlotRecapContext", "showPlotRecap", "fetchPlotRecap", "storePlotRecap",
    "displayPlotRecap", "capturePlotRecapReadTime", "recordPlotRecapReadTime",
    "shouldOfferPlotRecap", "offerPlotRecap", "checkPlotRecapOnOpen",
    "notePlotRecapSuspend", "checkPlotRecapOnResume",
    "showPlotRecapLengthSettings", "showPlotRecapAutoSettings",
    "shouldShowPlotRecapNotice", "showPlotRecapNotice", "getPlotRecapSettingsPath",
}

local FLAG = "__xray_story_so_far_patch"

local function isCallable(v)
    if type(v) == "function" then return true end
    local mt = type(v) == "table" and getmetatable(v)
    return mt and type(mt.__call) == "function" or false
end

-- Plugin instance that can build the real X-Ray menu
local function makeInstance(Plugin, lang)
    local inst = setmetatable({}, { __index = Plugin })
    inst.loc = loadLocalization(lang or "en")
    inst.ai_helper = require("xray_aihelper")
    inst.ai_helper.settings = inst.ai_helper.settings or {}
    inst.characters, inst.locations, inst.timeline = {}, {}, {}
    inst.historical_figures, inst.terms, inst.images = {}, {}, {}
    inst.log = function() end
    return inst
end

local function findText(items, text, depth)
    depth = depth or 0
    for i, item in ipairs(items or {}) do
        if item.text == text then return items, i end
        if type(item.sub_item_table) == "table" and depth < 8 then
            local list, idx = findText(item.sub_item_table, text, depth + 1)
            if list then return list, idx end
        end
    end
end

local function countText(items, text, depth)
    depth = depth or 0
    local n = 0
    for _, item in ipairs(items or {}) do
        if item.text == text then n = n + 1 end
        if type(item.sub_item_table) == "table" and depth < 8 then
            n = n + countText(item.sub_item_table, text, depth + 1)
        end
    end
    return n
end

describe("Story So Far patch", function()
    describe("registration", function()
        it("registers one patch function for the xray plugin", function()
            loadFreshXRayClass()
            local Patch, registered = loadPatch()
            assert.are.equal(1, #registered)
            assert.are.equal("xray", registered[1].name)
            assert.is_string(Patch.VERSION)
        end)

        it("checks only functions that exist in this X-Ray version", function()
            local Plugin = loadFreshXRayClass()
            local Patch = loadPatch()
            local modules, missing = Patch.checkRequirements(Plugin)
            assert.is_truthy(modules, "missing: " .. table.concat(missing or {}, ", "))
        end)
    end)

    describe("applying", function()
        it("adds the recap methods and an onSaveSettings handler", function()
            local Plugin = loadPatchedXRay()
            assert.are.equal("applied", rawget(Plugin, FLAG))
            for _, m in ipairs(RECAP_METHODS) do
                assert.are.equal("function", type(Plugin[m]), "method " .. m)
            end
            assert.is_true(isCallable(Plugin.onSaveSettings))
        end)

        it("applies only once per plugin class", function()
            local wrapped_menu
            local Plugin, Patch = loadPatchedXRay()
            wrapped_menu = Plugin.getSubMenuItems
            assert.are.equal("already", Patch.patchXRay(Plugin))
            assert.are.equal(wrapped_menu, Plugin.getSubMenuItems)
            local items = makeInstance(Plugin):getSubMenuItems()
            assert.are.equal(1, countText(items, "Story So Far (AI Recap)") - 1,
                "one recap entry plus one settings entry with the same English label")
        end)

        it("patches the AI helper and localization modules only once", function()
            local Plugin, Patch = loadPatchedXRay()
            local AIHelper = require("xray_aihelper")
            local Localization = require("localization_xray")
            local createPrompt, t = AIHelper.createPrompt, Localization.t
            -- A second plugin class (KOReader may dofile main.lua again) reuses the modules
            local Plugin2 = dofile(XRAY_PLUGIN_DIR .. "/main.lua")
            assert.are.equal("applied", Patch.patchXRay(Plugin2))
            assert.are.equal(createPrompt, AIHelper.createPrompt)
            assert.are.equal(t, Localization.t)
            assert.is_truthy(Plugin)
        end)

        it("stays inactive when the plugin already has showPlotRecap", function()
            local own = function() end
            local orig_menu, orig_ready
            local Plugin = loadPatchedXRay({ before_patch = function(P)
                P.showPlotRecap = own
                orig_menu, orig_ready = P.getSubMenuItems, P.onReaderReady
            end })
            assert.are.equal("native", rawget(Plugin, FLAG))
            assert.are.equal(own, Plugin.showPlotRecap)
            assert.are.equal(orig_menu, Plugin.getSubMenuItems)
            assert.are.equal(orig_ready, Plugin.onReaderReady)
            assert.is_nil(Plugin.fetchPlotRecap)
            assert.is_nil(rawget(require("xray_aihelper"), FLAG))
            assert.is_nil(rawget(require("localization_xray"), FLAG))
        end)

        it("stays inactive, changing nothing, when a plugin function is missing", function()
            local orig_ready
            local Plugin = loadPatchedXRay({ before_patch = function(P)
                P.getCurrentDocPage = nil
                orig_ready = P.onReaderReady
            end })
            assert.are.equal("incompatible", rawget(Plugin, FLAG))
            assert.is_nil(Plugin.showPlotRecap)
            assert.are.equal(orig_ready, Plugin.onReaderReady)
            assert.is_nil(rawget(require("xray_aihelper"), FLAG))
        end)

        it("stays inactive when a plugin module function is missing", function()
            local Plugin = loadFreshXRayClass()
            local AIHelper = require("xray_aihelper")
            AIHelper.getTargetLanguageMandate = nil
            local Patch = loadPatch()
            local status, missing = Patch.patchXRay(Plugin)
            assert.are.equal("incompatible", status)
            assert.are.equal("xray_aihelper.getTargetLanguageMandate", missing[1])
            assert.is_nil(Plugin.showPlotRecap)
        end)

        it("never lets an error escape into KOReader's plugin loader", function()
            loadFreshXRayClass()
            local _, registered = loadPatch()
            local hostile = setmetatable({}, { __index = function() error("boom") end })
            local ok = pcall(registered[1].fn, hostile)
            assert.is_true(ok)
        end)
    end)

    describe("menu", function()
        it("puts Story So Far right after Images & Maps", function()
            local Plugin = loadPatchedXRay()
            local inst = makeInstance(Plugin)
            local items = inst:getSubMenuItems()
            local list, idx = findText(items, inst.loc:t("menu_images"))
            assert.is_truthy(list, "Images & Maps entry")
            assert.are.equal(items, list, "Images & Maps is a top-level entry")
            assert.are.equal("Story So Far (AI Recap)", items[idx + 1].text)
            assert.is_true(isCallable(items[idx + 1].callback))
        end)

        it("puts the recap settings right after Series Context", function()
            local Plugin = loadPatchedXRay()
            local inst = makeInstance(Plugin)
            local items = inst:getSubMenuItems()
            local list, idx = findText(items, inst.loc:t("menu_series_context"))
            assert.is_truthy(list, "Series Context entry")
            local entry = list[idx + 1]
            assert.are.equal("Story So Far (AI Recap)", entry.text)
            assert.are.equal(2, #entry.sub_item_table)
            assert.are.equal("Recap Length", entry.sub_item_table[1].text)
            assert.are.equal("Offer Recap After a Break", entry.sub_item_table[2].text)
        end)

        it("does not duplicate entries when the menu is built again", function()
            local Plugin, Patch = loadPatchedXRay()
            local inst = makeInstance(Plugin)
            inst:getSubMenuItems()
            local items = inst:getSubMenuItems()
            assert.are.equal(2, countText(items, "Story So Far (AI Recap)"))
            Patch.injectMenuItems(inst, items)
            assert.are.equal(2, countText(items, "Story So Far (AI Recap)"))
        end)

        it("uses the reader's language for the entries", function()
            local Plugin = loadPatchedXRay()
            local items = makeInstance(Plugin, "pl"):getSubMenuItems()
            assert.are.equal(2, countText(items, "Fabuła do tej pory (skrót AI)"))
        end)

        it("falls back to placing both entries before About", function()
            local Plugin, Patch = loadPatchedXRay()
            local inst = makeInstance(Plugin)
            local about = inst.loc:t("menu_about")
            local items = {
                { text = "Characters" },
                { text = "Settings", sub_item_table = { { text = "Other" } } },
                { text = about },
            }
            Patch.injectMenuItems(inst, items)
            assert.are.equal(5, #items)
            assert.are.equal("Story So Far (AI Recap)", items[3].text)
            assert.are.equal("Story So Far (AI Recap)", items[4].text)
            assert.is_truthy(items[4].sub_item_table)
            assert.are.equal(about, items[5].text)
        end)

        it("appends at the end when there is no About entry either", function()
            local Plugin, Patch = loadPatchedXRay()
            local items = { { text = "Characters" } }
            Patch.injectMenuItems(makeInstance(Plugin), items)
            assert.are.equal(3, #items)
            assert.are.equal("Characters", items[1].text)
        end)
    end)

    describe("prompt", function()
        local AIHelper, orig_createPrompt

        local function patched()
            local Plugin = loadFreshXRayClass()
            AIHelper = require("xray_aihelper")
            orig_createPrompt = AIHelper.createPrompt
            local Patch = loadPatch()
            assert.are.equal("applied", Patch.patchXRay(Plugin))
            AIHelper.settings = AIHelper.settings or {}
            AIHelper.prompts = dofile(XRAY_PLUGIN_DIR .. "/prompts/en.lua")
            return AIHelper
        end

        it("builds the plot_recap prompt with the language mandate", function()
            patched()
            local prompt = AIHelper:createPrompt("Book", "Author", {
                recap_events = "- Chapter 1: Anna arrives in town.",
                recap_text = "Tom opened the door.",
                recap_length = "3-4 paragraphs (about 250-350 words).",
            }, "plot_recap")
            assert.is_truthy(prompt:find("Book: Book\nAuthor: Author", 1, true))
            assert.is_truthy(prompt:find("Anna arrives in town", 1, true))
            assert.is_truthy(prompt:find("Tom opened the door.", 1, true))
            assert.is_truthy(prompt:find("Length: 3-4 paragraphs", 1, true))
            assert.is_truthy(prompt:find("STRICT ANTI-SPOILER RULES", 1, true))
            local mandate = AIHelper:getTargetLanguageMandate()
            assert.is_truthy(#mandate > 0)
            assert.are.equal(mandate, prompt:sub(-#mandate), "the mandate ends the prompt")
            assert.is_nil(prompt:find("Extract plot_recap data", 1, true))
            assert.is_nil(prompt:find("PROTAGONIST", 1, true))
        end)

        it("limits an anthology recap to the current story", function()
            patched()
            local prompt = AIHelper:createPrompt("Book", "Author", {
                recap_events = "x", recap_text = "y", recap_length = "z", story_title = "The Cask",
            }, "plot_recap")
            assert.is_truthy(prompt:find('Recap ONLY the story titled "The Cask"', 1, true))
        end)

        it("strips invalid UTF-8 from the story text", function()
            patched()
            local prompt = AIHelper:createPrompt("Book", "Author", {
                recap_events = "x", recap_text = "Zażółć gęślą jaźń\255", recap_length = "z",
            }, "plot_recap")
            assert.is_nil(prompt:find("\255", 1, true))
            assert.is_truthy(prompt:find("Zażółć gęślą jaźń", 1, true))
        end)

        it("leaves every other section untouched", function()
            patched()
            local ctx = { book_text = "Some text." }
            for _, section in ipairs({ "author_only", "comprehensive_xray", "series_book_summary" }) do
                assert.are.equal(orig_createPrompt(AIHelper, "Book", "Author", ctx, section),
                    AIHelper:createPrompt("Book", "Author", ctx, section), section)
            end
        end)

        it("is the prompt startAIRequest sends", function()
            patched()
            local sent
            local orig_build = AIHelper.buildComprehensiveRequest
            AIHelper.buildComprehensiveRequest = function(_, _, _, _, prompt) sent = prompt; return nil, "stop" end
            AIHelper:startAIRequest("Book", "Author", { recap_events = "E", recap_text = "T", recap_length = "L" }, "plot_recap")
            AIHelper.buildComprehensiveRequest = orig_build
            assert.is_truthy(sent and sent:find("STRICT ANTI-SPOILER RULES", 1, true))
        end)
    end)

    describe("translations", function()
        local Localization, plain_t

        local function patchedLoc(lang)
            local Plugin = loadFreshXRayClass()
            Localization = loadLocalization(lang)
            plain_t = Localization.t
            local Patch = loadPatch()
            assert.are.equal("applied", Patch.patchXRay(Plugin))
            return Localization
        end

        it("has every key in every language", function()
            local Patch = loadPatch()
            local en = Patch.TRANSLATIONS.en
            local n = 0
            for _ in pairs(en) do n = n + 1 end
            assert.are.equal(27, n)
            local langs = 0
            for lang, texts in pairs(Patch.TRANSLATIONS) do
                langs = langs + 1
                for k in pairs(en) do
                    assert.is_string(texts[k], lang .. "." .. k)
                end
            end
            assert.are.equal(20, langs)
        end)

        it("returns English texts", function()
            patchedLoc("en")
            assert.are.equal("Story So Far (AI Recap)", Localization:t("menu_plot_recap"))
            assert.are.equal("Up to page 5 of 40", Localization:t("plot_recap_position", 5, 40))
        end)

        it("returns Polish texts", function()
            patchedLoc("pl")
            assert.are.equal("Fabuła do tej pory (skrót AI)", Localization:t("menu_plot_recap"))
            assert.are.equal("Proponuj skrót po przerwie", Localization:t("plot_recap_auto_title"))
        end)

        it("returns German texts", function()
            patchedLoc("de")
            assert.are.equal("Bisherige Handlung (KI-Rückblick)", Localization:t("menu_plot_recap"))
        end)

        it("falls back to English for a language the patch does not know", function()
            patchedLoc("en")
            Localization.current_language = "xx"
            assert.are.equal("Regenerate", Localization:t("plot_recap_regenerate"))
            Localization.current_language = "en"
        end)

        it("lets the plugin's own translation win", function()
            patchedLoc("en")
            Localization.translations.plot_recap_title = "Official title"
            assert.are.equal("Official title", Localization:t("plot_recap_title"))
            Localization.translations.plot_recap_title = nil
        end)

        it("leaves the plugin's other keys untouched", function()
            patchedLoc("pl")
            assert.are.equal(plain_t(Localization, "menu_images"), Localization:t("menu_images"))
            assert.are.equal(plain_t(Localization, "menu_settings"), Localization:t("menu_settings"))
            assert.are.equal("no_such_key_xyz", Localization:t("no_such_key_xyz"))
        end)
    end)

    describe("event handlers", function()
        -- The original handlers are replaced by spies before patching, so the
        -- tests see whether they still run (inside KOReader-like sandboxes).
        local calls
        local function spyPlugin()
            calls = {}
            return loadPatchedXRay({ before_patch = function(P)
                for _, name in ipairs({ "onReaderReady", "onSuspend", "onResume" }) do
                    P[name] = setmetatable({}, { __call = function(_, inst)
                        table.insert(calls, name)
                        if inst._throw_in_original then error("original failed") end
                    end })
                end
            end })
        end

        local function instance(Plugin)
            local store = {}
            local inst = setmetatable({}, { __index = Plugin })
            inst.ui = {
                document = { file = "book.epub" },
                doc_settings = {
                    readSetting = function(_, k) return store[k] end,
                    saveSetting = function(_, k, v) store[k] = v end,
                },
            }
            inst.ai_helper = { settings = { plot_recap_notice_shown = true }, hasApiKey = function() return false end }
            return inst, store
        end

        it("records the read time on SaveSettings", function()
            local Plugin = spyPlugin()
            local inst, store = instance(Plugin)
            local ret = Plugin.onSaveSettings(inst)
            assert.is_true(store.xray_last_read_time >= os.time() - 5)
            assert.is_falsy(ret, "SaveSettings must keep propagating")
        end)

        it("notes the suspend time and still runs the original onSuspend", function()
            local Plugin = spyPlugin()
            local inst = instance(Plugin)
            Plugin.onSuspend(inst)
            assert.is_number(inst._plot_recap_suspend_time)
            assert.are.equal("onSuspend", calls[1])
        end)

        it("checks for a break on resume and still runs the original onResume", function()
            local Plugin = spyPlugin()
            local inst = instance(Plugin)
            inst._plot_recap_suspend_time = os.time() - 10 * 24 * 3600
            Plugin.onResume(inst)
            assert.is_nil(inst._plot_recap_suspend_time)
            assert.are.equal("onResume", calls[1])
        end)

        it("runs the original onReaderReady first, then the recap check", function()
            local Plugin = spyPlugin()
            local inst, store = instance(Plugin)
            store.xray_last_read_time = 1234
            Plugin.onReaderReady(inst)
            assert.are.equal("onReaderReady", calls[1])
            assert.are.equal(1234, inst._plot_recap_prev_read_time)
        end)

        it("keeps the original handler running when the recap hook fails", function()
            local Plugin = spyPlugin()
            local inst = instance(Plugin)
            inst.checkPlotRecapOnOpen = function() error("hook failed") end
            local ok = pcall(Plugin.onReaderReady, inst)
            assert.is_true(ok)
            assert.are.equal("onReaderReady", calls[1])
        end)

        it("works when the plugin later gets its own onSaveSettings", function()
            local own_calls = 0
            local Plugin = loadPatchedXRay({ before_patch = function(P)
                P.onSaveSettings = function() own_calls = own_calls + 1 end
            end })
            local inst, store = instance(Plugin)
            Plugin.onSaveSettings(inst)
            assert.are.equal(1, own_calls)
            assert.is_number(store.xray_last_read_time)
        end)
    end)
end)
