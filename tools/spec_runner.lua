-- tools/spec_runner.lua
-- Minimal busted-style test runner, based on the X-Ray plugin's own
-- tools/spec_runner.lua. Run from the repository root:
--   luajit tools/spec_runner.lua [spec/file_spec.lua]
-- XRAY_PLUGIN_DIR: folder of the X-Ray plugin under test
--   (default .upstream/xray.koplugin, see tools/fetch_upstream.sh)
-- SQUASHFS_ROOT: extracted KOReader AppImage, for its bundled Lua libraries
local squashfs_root = os.getenv("SQUASHFS_ROOT")
local plugin_dir = os.getenv("XRAY_PLUGIN_DIR") or ".upstream/xray.koplugin"
package.path = package.path .. ";" .. plugin_dir .. "/?.lua;?.lua"
if squashfs_root then
    package.path = package.path .. ";" .. squashfs_root .. "/usr/lib/koreader/common/?.lua;" .. squashfs_root .. "/usr/lib/koreader/?.lua"
end

local stats = { passed = 0, failed = 0, errors = {} }
-- SPEC_VERBOSE=1 prints each test name before it runs, so a test that
-- hangs can be found from the CI log.
local VERBOSE = os.getenv("SPEC_VERBOSE") == "1"
local before_each_stack = {}
local after_each_stack = {}
local current_describe = {}

local function push_context()
    table.insert(before_each_stack, {})
    table.insert(after_each_stack, {})
end

local function pop_context()
    table.remove(before_each_stack)
    table.remove(after_each_stack)
end

_G.before_each = function(fn)
    local current = before_each_stack[#before_each_stack]
    if current then table.insert(current, fn) end
end

_G.after_each = function(fn)
    local current = after_each_stack[#after_each_stack]
    if current then table.insert(current, fn) end
end

_G.describe = function(name, fn)
    table.insert(current_describe, name)
    push_context()
    local ok, err = pcall(fn)
    if not ok then
        local full_desc = table.concat(current_describe, " -> ")
        print("Error in describe " .. full_desc .. ": " .. tostring(err))
        stats.failed = stats.failed + 1
        table.insert(stats.errors, { name = full_desc, err = err })
    end
    pop_context()
    table.remove(current_describe)
end

_G.it = function(name, fn)
    local full_name = table.concat(current_describe, " -> ") .. " -> " .. name
    local test_err = nil
    if VERBOSE then
        io.write("  RUN  " .. full_name .. "\n")
        io.flush()
    end

    -- Run all before_each
    for _, level in ipairs(before_each_stack) do
        for _, before_fn in ipairs(level) do
            local b_ok, b_err = pcall(before_fn)
            if not b_ok and not test_err then
                test_err = "before_each failed: " .. tostring(b_err)
            end
        end
    end

    -- Run test if before_each succeeded
    if not test_err then
        local ok, err = pcall(fn)
        if not ok then
            test_err = err
        end
    end

    -- Run all after_each
    for _, level in ipairs(after_each_stack) do
        for _, after_fn in ipairs(level) do
            local a_ok, a_err = pcall(after_fn)
            if not a_ok and not test_err then
                test_err = "after_each failed: " .. tostring(a_err)
            end
        end
    end

    if not test_err then
        stats.passed = stats.passed + 1
    else
        stats.failed = stats.failed + 1
        table.insert(stats.errors, { name = full_name, err = test_err })
        print("[FAIL] " .. full_name)
        print("       " .. tostring(test_err))
    end
end

_G.setup = function(fn)
    local ok, err = pcall(fn)
    if not ok then
        local full_desc = table.concat(current_describe, " -> ") .. " [setup]"
        stats.failed = stats.failed + 1
        table.insert(stats.errors, { name = full_desc, err = err })
        print("Error in setup: " .. tostring(err))
    end
end
_G.teardown = function(fn)
    local ok, err = pcall(fn)
    if not ok then
        local full_desc = table.concat(current_describe, " -> ") .. " [teardown]"
        stats.failed = stats.failed + 1
        table.insert(stats.errors, { name = full_desc, err = err })
        print("Error in teardown: " .. tostring(err))
    end
end

local function deep_compare(t1, t2)
    if type(t1) ~= type(t2) then return false end
    if type(t1) ~= "table" then return t1 == t2 end
    for k, v in pairs(t1) do
        if not deep_compare(v, t2[k]) then return false end
    end
    for k, v in pairs(t2) do
        if not deep_compare(v, t1[k]) then return false end
    end
    return true
end

_G.__builtin_assert = _G.__builtin_assert or assert
_G.assert = {
    is_true = function(val, msg)
        if not val then error((msg and (msg .. ": ") or "") .. "Expected true, got " .. tostring(val), 2) end
    end,
    is_false = function(val, msg)
        if val then error((msg and (msg .. ": ") or "") .. "Expected false, got " .. tostring(val), 2) end
    end,
    is_nil = function(val, msg)
        if val ~= nil then error((msg and (msg .. ": ") or "") .. "Expected nil, got " .. tostring(val), 2) end
    end,
    is_not_nil = function(val, msg)
        if val == nil then error((msg and (msg .. ": ") or "") .. "Expected not nil", 2) end
    end,
    is_table = function(val, msg)
        if type(val) ~= "table" then error((msg and (msg .. ": ") or "") .. "Expected table, got " .. type(val), 2) end
    end,
    is_string = function(val, msg)
        if type(val) ~= "string" then error((msg and (msg .. ": ") or "") .. "Expected string, got " .. type(val), 2) end
    end,
    is_number = function(val, msg)
        if type(val) ~= "number" then error((msg and (msg .. ": ") or "") .. "Expected number, got " .. type(val), 2) end
    end,
    is_boolean = function(val, msg)
        if type(val) ~= "boolean" then error((msg and (msg .. ": ") or "") .. "Expected boolean, got " .. type(val), 2) end
    end,
    truthy = function(val, msg)
        if not val then error((msg and (msg .. ": ") or "") .. "Expected truthy, got " .. tostring(val), 2) end
    end,
    falsy = function(val, msg)
        if val then error((msg and (msg .. ": ") or "") .. "Expected falsy, got " .. tostring(val), 2) end
    end,
    are = {
        equal = function(expected, actual, msg)
            if expected ~= actual then
                error((msg and (msg .. ": ") or "") .. "Expected " .. tostring(expected) .. ", got " .. tostring(actual), 3)
            end
        end,
        same = function(expected, actual)
            if not deep_compare(expected, actual) then
                error("Expected identical values/tables", 3)
            end
        end
    },
    are_not = {
        equal = function(expected, actual)
            if expected == actual then
                error("Expected not equal to " .. tostring(expected), 3)
            end
        end
    }
}
-- Plain assert(cond, msg) keeps working
setmetatable(_G.assert, { __call = function(_, ...) return _G.__builtin_assert(...) end })
_G.assert.equals = _G.assert.are.equal
_G.assert.same = _G.assert.are.same
_G.assert.is_falsy = _G.assert.falsy
_G.assert.is_truthy = _G.assert.truthy

-- List of spec files to execute
local specs = {
    "spec/patch_spec.lua",
    "spec/plot_recap_spec.lua",
}

if arg and arg[1] then
    specs = { arg[1] }
end

print("=== X-Ray Story So Far patch tests (plugin: " .. plugin_dir .. ") ===")
for _, spec_path in ipairs(specs) do
    print("Loading " .. spec_path .. "...")
    local fn, err = loadfile(spec_path)
    if fn then
        local run_ok, run_err = pcall(fn)
        if not run_ok then
            stats.failed = stats.failed + 1
            table.insert(stats.errors, { name = spec_path .. " [run]", err = run_err })
            print("Error executing spec file " .. spec_path .. ": " .. tostring(run_err))
        end
    else
        stats.failed = stats.failed + 1
        table.insert(stats.errors, { name = spec_path .. " [load]", err = err })
        print("Error loading spec file: " .. tostring(err))
    end
end

print("\n=== Test Results ===")
print("Passed: " .. stats.passed)
print("Failed: " .. stats.failed)

if stats.failed > 0 then
    print("\nFailures:")
    for _, item in ipairs(stats.errors) do
        print("  - " .. item.name .. "\n    " .. tostring(item.err))
    end
    os.exit(1)
else
    print("\nAll tests passed successfully!")
    os.exit(0)
end
