-- Luacheck configuration. CI checks the patch with all warnings and the test
-- files for undefined globals only (luacheck spec tools --only 113).
std = "luajit"
max_line_length = false

local test_globals = {
    "describe", "it", "setup", "teardown", "before_each", "after_each", "assert", "unpack",
    "ui_tracker", "userpatch_registered", "XRAY_PLUGIN_DIR", "PATCH_FILE",
    "XRAY_DISABLE_UNIT_SUBPROCESS", "XRAY_DISABLE_GATE_SUBPROCESS", "__xray_story_so_far_spec_helper",
    "__builtin_assert", "loadFreshXRayClass", "sandboxHandlers", "loadPatch", "loadPatchedXRay",
    "loadLocalization",
}
files["spec/"] = { globals = test_globals }
files["tools/"] = { globals = test_globals }
