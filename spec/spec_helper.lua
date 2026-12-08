-- spec/spec_helper.lua
-- KOReader mocks for loading the X-Ray plugin outside KOReader, based on the
-- plugin's own spec/spec_helper.lua (Pepe-PL/xray.koplugin fork), plus a mock
-- of KOReader's userpatch module and helpers to load the plugin with the patch.
if _G.__xray_story_so_far_spec_helper then return end
_G.__xray_story_so_far_spec_helper = true

-- Unit scanner must not fork during tests
_G.XRAY_DISABLE_UNIT_SUBPROCESS = true
-- The mock scheduleIn runs callbacks at once, so a real forked child would be polled recursively
_G.XRAY_DISABLE_GATE_SUBPROCESS = true

-- Folder of the X-Ray plugin under test (tools/fetch_upstream.sh puts it here)
_G.XRAY_PLUGIN_DIR = os.getenv("XRAY_PLUGIN_DIR") or ".upstream/xray.koplugin"
_G.PATCH_FILE = os.getenv("PATCH_FILE") or "2-xray-story-so-far.lua"
package.path = XRAY_PLUGIN_DIR .. "/?.lua;" .. package.path

-- Mocking KOReader environment
package.loaded["device"] = {
    getModel = function() return "K5" end,
    isAndroid = function() return false end,
    isKindle = function() return true end,
    isPocketBook = function() return false end,
    isKobo = function() return false end,
    isKoboV2 = function() return false end,
    isTouchDevice = function() return true end,
    screen = {
        getWidth = function() return 600 end,
        getHeight = function() return 800 end,
        scaleBySize = function(a, b) return b or a end,
    }
}

package.loaded["docsettings"] = {
    getSidecarDir = function(_, book_path) return book_path .. ".sdr" end
}

package.loaded["lfs"] = {
    attributes = function(path, req)
        if not path then return nil end
        if path:match("%.sdr$") or path:match("%.sdr/$") then
            return { mode = "directory", modification = 123456789 }
        end
        local quoted = "'" .. tostring(path):gsub("'", "'\\''") .. "'"
        local function test(flag)
            local rc = os.execute("test " .. flag .. " " .. quoted .. " 2>/dev/null")
            return rc == 0 or rc == true
        end
        if test("-d") then
            return { mode = "directory", modification = 123456789 }
        end
        -- Only open regular files: opening a named pipe for reading blocks
        -- until a writer appears. Tests scan real folders such as /tmp, and
        -- GitHub's runners keep FIFOs there (e.g. .NET clr-debug-pipe-*).
        if not test("-f") then
            if test("-e") then
                return { mode = "other", modification = 123456789 }
            end
            return nil
        end
        local f = io.open(path, "r")
        if f then
            local sz = f:seek("end") or 0
            f:close()
            return { mode = "file", size = sz, modification = 123456789 }
        end
        return nil
    end,
    dir = function(path)
        local pipe = io.popen("ls -a1 '" .. tostring(path):gsub("'", "'\\''") .. "' 2>/dev/null")
        if not pipe then
            return function() return nil end
        end
        return function()
            local line = pipe:read("*line")
            if not line then
                pipe:close()
                return nil
            end
            return line
        end
    end,
    mkdir = function() return true end
}
package.loaded["libs/libkoreader-lfs"] = package.loaded["lfs"]

package.loaded["logger"] = {
    info = function(...) end,
    warn = function(...) end,
    err = function(...) end,
    error = function(...) end,
    debug = function(...) end
}

package.loaded["xray_logger"] = {
    init = function(...) end,
    log = function(...) end,
    info = function(...) end,
    warn = function(...) end,
    err = function(...) end,
    error = function(...) end,
}

package.loaded["datastorage"] = {
    getSettingsDir = function() return "/tmp/koreader/settings" end,
    getDataDir = function() return "/tmp/koreader/data" end
}

-- UI tracking for testing
_G.ui_tracker = {
    shown = {},
    last_shown = nil,
    last_refreshtype = nil,
    closed = {}
}

package.loaded["ui/uimanager"] = {
    show = function(self, widget, refreshtype, region, x, y)
        local w = type(self) == "table" and widget or self
        local rtype = type(self) == "table" and refreshtype or nil
        local posX = type(self) == "table" and x or refreshtype
        local posY = type(self) == "table" and y or region
        if w and type(w.onShow) == "function" then
            pcall(function() w:onShow() end)
        end
        table.insert(_G.ui_tracker.shown, w)
        _G.ui_tracker.last_shown = w
        _G.ui_tracker.last_refreshtype = rtype
        _G.ui_tracker.last_show_x = posX
        _G.ui_tracker.last_show_y = posY
    end,
    close = function(a, b)
        local w = b or a
        table.insert(_G.ui_tracker.closed, w)
    end,
    scheduleIn = function(a, b, c)
        if type(a) == "function" then a()
        elseif type(b) == "function" then b()
        elseif type(c) == "function" then c() end
    end,
    nextTick = function(a, b)
        local f = b or a
        if type(f) == "function" then f() end
    end,
    unschedule = function(self, action) end,
    setDirty = function() end,
    forceRePaint = function() end,
    getTime = function() return 0 end,
}
package.loaded["ui/widget/infomessage"] = {
    new = function(a, b) return { type = "InfoMessage", args = b or a } end
}
package.loaded["ui/widget/notification"] = {
    new = function(a, b) return { type = "Notification", args = b or a } end
}
package.loaded["ui/widget/progressbardialog"] = {
    new = function(a, b)
        local dialog = { type = "ProgressBarDialog", args = b or a }
        dialog.show = function() end
        dialog.close = function() end
        dialog.reportProgress = function() end
        return dialog
    end
}
package.loaded["ui/widget/buttondialog"] = {
    new = function(a, b)
        local args = b or a or {}
        local dialog = { type = "ButtonDialog", args = args }
        for k, v in pairs(args) do dialog[k] = v end
        dialog.getSize = function() return { w = 800, h = 100 } end
        return dialog
    end
}
package.loaded["ui/widget/confirmbox"] = {
    new = function(a, b) return { type = "ConfirmBox", args = b or a } end
}
package.loaded["ui/widget/textviewer"] = {
    new = function(a, b) return { type = "TextViewer", args = b or a } end
}
package.loaded["ui/widget/menu"] = {
    new = function(a, b) return { type = "Menu", args = b or a } end
}
package.loaded["ui/widget/menuitem"] = {
    onFocus = function(self) return true end,
    onUnfocus = function(self) return true end,
}
package.loaded["ui/widget/imagewidget"] = {
    new = function(a, b)
        local iw = { type = "ImageWidget", args = b or a }
        iw.getSize = function() return { w = (b or a or {}).width or 200, h = (b or a or {}).height or 200 } end
        iw.paintTo = function() end
        return iw
    end
}
package.loaded["ui/renderimage"] = {
    renderImageFile = function() return nil end,
    scaleBlitBuffer = function() return nil end,
}
package.loaded["ui/widget/verticalgroup"] = {
    new = function(a, b) return { type = "VerticalGroup", args = b or a, getSize = function() return { w = 400, h = 40 } end } end
}
package.loaded["ui/widget/verticalspan"] = {
    new = function(a, b) return { type = "VerticalSpan", args = b or a, getSize = function() return { w = 0, h = (b or a or {}).width or 0 } end } end
}
package.loaded["ui/widget/widget"] = (function()
    local klass = {}
    klass.extend = function(self, prototype)
        prototype = prototype or {}
        prototype.new = function(cls, args)
            local instance = {}
            for k, v in pairs(prototype) do instance[k] = v end
            for k, v in pairs(args or {}) do instance[k] = v end
            return instance
        end
        return prototype
    end
    klass.new = function(self, args)
        return klass:extend(args):new()
    end
    return klass
end)()
package.loaded["ui/widget/widgetcontainer"] = {
    new = function(a, b) return { type = "WidgetContainer", args = b or a } end
}
package.loaded["ui/widget/container/framecontainer"] = {
    new = function(a, b)
        local fc = { type = "FrameContainer", args = b or a }
        local args = b or a or {}
        for k, v in pairs(args) do fc[k] = v end
        fc.getSize = function(self)
            local content = self[1] or (self.args and self.args[1])
            if not content then
                error("FrameContainer:getSize called on FrameContainer with no children!")
            end
            return { w = 800, h = 300 }
        end
        fc.paintTo = function(self, bb, x, y)
            local content = self[1] or (self.args and self.args[1])
            if content and content.paintTo then
                content:paintTo(bb, x, y)
            end
        end
        return fc
    end
}
package.loaded["ui/widget/container/alphacontainer"] = {
    new = function(a, b)
        local ac = { type = "AlphaContainer", args = b or a }
        ac.getSize = function() return { w = 800, h = 800 } end
        ac.paintTo = function() end
        ac.onCloseWidget = function() end
        return ac
    end
}
package.loaded["ui/widget/container/centercontainer"] = {
    new = function(a, b)
        local cc = { type = "CenterContainer", args = b or a }
        cc.getSize = function() return { w = 800, h = 600 } end
        return cc
    end
}
package.loaded["ui/widget/container/leftcontainer"] = {
    new = function(a, b)
        local lc = { type = "LeftContainer", args = b or a }
        lc.getSize = function() return { w = 400, h = 600 } end
        return lc
    end
}
package.loaded["ui/widget/container/rightcontainer"] = {
    new = function(a, b)
        local rc = { type = "RightContainer", args = b or a }
        rc.getSize = function() return { w = 400, h = 600 } end
        return rc
    end
}
package.loaded["ui/widget/container/bottomcontainer"] = {
    new = function(a, b)
        local args = b or a or {}
        local bc = { type = "BottomContainer", args = args }
        for k, v in pairs(args) do bc[k] = v end
        bc.getSize = function() return { w = 800, h = 100 } end
        bc.handleEvent = function(s, ev)
            if s.propagateEvent then return s:propagateEvent(ev) end
            for i = 1, #s do
                if s[i] and s[i].handleEvent and s[i]:handleEvent(ev) then return true end
            end
            return false
        end
        return bc
    end
}
package.loaded["ui/widget/overlapgroup"] = {
    new = function(a, b)
        local args = b or a or {}
        local og = { type = "OverlapGroup", args = args }
        for k, v in pairs(args) do og[k] = v end
        og.getSize = function() return { w = 800, h = 600 } end
        og.handleEvent = function(s, ev)
            if s.propagateEvent then return s:propagateEvent(ev) end
            for i = 1, #s do
                if s[i] and s[i].handleEvent and s[i]:handleEvent(ev) then return true end
            end
            return false
        end
        return og
    end
}
package.loaded["ui/widget/container/movablecontainer"] = {
    new = function(a, b) return { type = "MovableContainer", args = b or a } end
}
package.loaded["ui/widget/container/widgetcontainer"] = {
    new = function(a, b) return { type = "WidgetContainer", args = b or a } end
}
package.loaded["ui/widget/container/inputcontainer"] = (function()
    local klass = {}
    klass.extend = function(self, prototype)
        prototype = prototype or {}
        prototype.new = function(cls, args)
            args = args or {}
            local instance = {}
            for k, v in pairs(prototype) do instance[k] = v end
            for k, v in pairs(args) do instance[k] = v end
            instance.type = "InputContainer"
            if instance.init then instance:init() end
            return instance
        end
        return prototype
    end
    klass.handleEvent = function(s, ev)
        if s.propagateEvent and s:propagateEvent(ev) then return true end
        for i = 1, #s do
            if s[i] and s[i].handleEvent and s[i]:handleEvent(ev) then return true end
        end
        return false
    end
    klass.new = function(self, args)
        return klass:extend(args):new()
    end
    return klass
end)()
package.loaded["ui/widget/container/leftcontainer"] = {
    new = function(a, b) return { type = "LeftContainer", args = b or a } end
}
package.loaded["ui/widget/container/rightcontainer"] = {
    new = function(a, b) return { type = "RightContainer", args = b or a } end
}
package.loaded["ui/widget/textboxwidget"] = {
    new = function(a, b) return { type = "TextBoxWidget", args = b or a } end
}
package.loaded["ui/widget/linewidget"] = {
    new = function(a, b) return { type = "LineWidget", args = b or a } end
}
package.loaded["ui/widget/verticalspan"] = {
    new = function(a, b) return { type = "VerticalSpan", args = b or a } end
}
package.loaded["ui/widget/horizontalgroup"] = {
    new = function(a, b)
        local hg = { type = "HorizontalGroup", args = b or a }
        hg.getSize = function() return { w = 200, h = 30 } end
        return hg
    end
}
package.loaded["ui/widget/horizontalspan"] = {
    new = function(a, b) return { type = "HorizontalSpan", args = b or a, getSize = function() return { w = (b or a or {}).width or 0, h = 0 } end } end
}
package.loaded["ui/size"] = {
    line = { thick = 2 },
    padding = { small = 4 }
}
package.loaded["ui/geometry"] = {
    new = function(a, b) return b or a end
}
package.loaded["ui/widget/table"] = {
    new = function(a, b) return { type = "Table", args = b or a } end
}
package.loaded["ui/widget/textwidget"] = {
    new = function(a, b)
        local tw = { type = "TextWidget", args = b or a }
        tw.getSize = function() return nil end
        return tw
    end
}
package.loaded["ui/widget/button"] = {
    new = function(a, b)
        local btn = { type = "Button", args = b or a }
        btn.getSize = function() return { w = 100, h = 50 } end
        return btn
    end
}
package.loaded["ui/widget/inputdialog"] = {
    new = function(a, b)
        local dialog = { type = "InputDialog", args = b or a }
        dialog.getInputText = function() return "test_key" end
        dialog.onShowKeyboard = function() end
        return dialog
    end
}
package.loaded["ffi/blitbuffer"] = {
    COLOR_BLACK = 0,
    COLOR_WHITE = 1,
    COLOR_GRAY = 2,
    COLOR_LIGHT_GRAY = 3,
    COLOR_DARK_GRAY = 4,
    COLOR_GRAY_B = 5,
    Color8 = function(g) return g end
}
package.loaded["ui/font"] = {
    getFace = function() return {} end
}
package.loaded["ui/rendertext"] = {
    sizeUtf8Text = function(self, ...) return { x = 50, y = 20 } end
}
package.loaded["ui/event"] = {
    new = function(a, b, c)
        local event_name = type(a) == "string" and a or b
        local event_args = type(a) == "string" and b or c
        return { name = event_name, type = event_name, args = event_args }
    end
}
package.loaded["ui/gesturerange"] = {
    new = function(a, b) return { type = "GestureRange", args = b or a } end
}
package.loaded["gettext"] = {
    _ = function(s) return s end,
    getLanguage = function() return "en" end
}
package.loaded["ui/trapper"] = {
    wrap = function(_, fn) if fn then fn() end; return true end,
    dismissableRunInSubprocess = function(_, task, widget)
        if type(task) == "function" then
            return true, task()
        elseif type(widget) == "function" then
            return true, widget()
        end
        return true
    end
}
package.loaded["ui/network/manager"] = {
    isConnected = function() return true end,
    hasDefaultRoute = function() return true end,
    isOnline = function() return true end,
    runWhenOnline = function(self, fn)
        local callback = type(self) == "function" and self or fn
        if callback then callback() end
    end
}
package.loaded["socket.http"] = {}
package.loaded["ssl.https"] = {}
package.loaded["ltn12"] = {}
package.loaded["socket"] = {}
package.loaded["socketutil"] = {}
package.loaded["util"] = {
    splitToChars = function(text)
        local chars = {}
        for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            table.insert(chars, c)
        end
        return chars
    end
}
local json_lib = nil
pcall(function() json_lib = require("dkjson") end)
if not json_lib then
    json_lib = {
        encode = function(t) return "{}" end,
        decode = function(s) return {} end
    }
end
package.loaded["json"] = json_lib


-- ── KOReader userpatch mock ─────────────────────────────────────────────────
-- registerPatchPluginFunc only records the functions; tests call them the way
-- PluginLoader.createPluginInstance does. getUpValue is KOReader's code.
_G.userpatch_registered = {}
package.loaded["userpatch"] = {
    registerPatchPluginFunc = function(plugin_name, patch_func)
        table.insert(_G.userpatch_registered, { name = plugin_name, fn = patch_func })
    end,
    getUpValue = function(func_obj, up_value_name)
        local upvalue
        local up_value_idx = 1
        while true do
            local name, value = debug.getupvalue(func_obj, up_value_idx)
            if not name then break end
            if name == up_value_name then
                upvalue = value
                break
            end
            up_value_idx = up_value_idx + 1
        end
        return upvalue, up_value_idx
    end,
}

-- ── Helpers ─────────────────────────────────────────────────────────────────

local function pluginModuleNames()
    local names = {}
    local pipe = io.popen("ls -1 '" .. XRAY_PLUGIN_DIR:gsub("'", "'\\''") .. "' 2>/dev/null")
    if pipe then
        for line in pipe:lines() do
            local name = line:match("^(.+)%.lua$")
            if name then table.insert(names, name) end
        end
        pipe:close()
    end
    return names
end

-- Loads the X-Ray plugin class from scratch, as KOReader's PluginLoader does
-- (dofile of main.lua with the plugin folder on package.path). All plugin
-- modules are dropped from package.loaded first, so modules patched by an
-- earlier test start clean.
function _G.loadFreshXRayClass()
    for _, name in ipairs(pluginModuleNames()) do
        package.loaded[name] = nil
    end
    local Plugin = dofile(XRAY_PLUGIN_DIR .. "/main.lua")
    assert(type(Plugin) == "table", "main.lua did not return the plugin class")
    Plugin.path = XRAY_PLUGIN_DIR
    Plugin.name = "xray"
    return Plugin
end

-- KOReader's PluginLoader wraps the plugin's on* handlers in callable tables
-- (HandlerSandbox); this does the same so the patch is tested against them.
function _G.sandboxHandlers(Plugin)
    local mt = {
        __call = function(sandbox, module, ...)
            local ok, re = pcall(sandbox.f, module, ...)
            if ok then return re end
            sandbox.errors = (sandbox.errors or 0) + 1
            return false
        end,
    }
    for key, value in pairs(Plugin) do
        if type(key) == "string" and key:sub(1, 2) == "on" and type(value) == "function" then
            Plugin[key] = setmetatable({ f = value, fname = key }, mt)
        end
    end
    return Plugin
end

-- Loads the patch file. Returns its module table and the functions it
-- registered with userpatch.
function _G.loadPatch()
    _G.userpatch_registered = {}
    local Patch = dofile(PATCH_FILE)
    return Patch, _G.userpatch_registered
end

-- Plugin class with the patch applied through the registered function, like
-- KOReader does after creating the plugin instance.
function _G.loadPatchedXRay(opts)
    opts = opts or {}
    local Plugin = loadFreshXRayClass()
    if opts.sandbox ~= false then sandboxHandlers(Plugin) end
    if opts.before_patch then opts.before_patch(Plugin) end
    local Patch, registered = loadPatch()
    for _, r in ipairs(registered) do
        if r.name == "xray" then r.fn(Plugin) end
    end
    return Plugin, Patch
end

-- Localization singleton of the plugin, loaded with one of its languages
function _G.loadLocalization(lang)
    local Localization = require("localization_xray")
    Localization.path = XRAY_PLUGIN_DIR
    Localization.current_language = lang or "en"
    Localization.translations = Localization:parsePO(XRAY_PLUGIN_DIR .. "/languages/" .. (lang or "en") .. ".po") or {}
    return Localization
end
