-- gesture.lua 與 decide.lua 的測試。兩者都是純函式，所以在 Hammerspoon 外也能跑：
--   cd ~/.hammerspoon && luajit modules/copy_on_select/test.lua
-- 或在 Hammerspoon console：dofile(hs.configdir .. "/modules/copy_on_select/test.lua")
-- 用測試專用的 cfg，而不是 config.lua：config.lua 的清單會隨實測調整，
-- 這裡要釘住的是規則本身。
local gesture = require("modules.copy_on_select.gesture")
local decide  = require("modules.copy_on_select.decide")

local cfg = {
    DRAG_THRESHOLD = 5,
    BLOCKING_MODIFIERS = { cmd = true, alt = true, ctrl = true },
    EXCLUDED_APPS = { ["com.apple.finder"] = true },
    FORCE_KEYSTROKE_APPS = { ["com.google.Chrome"] = true },
}

local failures, total = 0, 0
local function check(name, got, want)
    total = total + 1
    if got ~= want then
        failures = failures + 1
        print(string.format("FAIL %s: got %s, want %s", name, tostring(got), tostring(want)))
    end
end

local o = { x = 100, y = 100 }
local none = {}

-- 手勢
check("單擊不是選取", gesture.isSelection(o, o, 1, none, cfg), false)
check("4px 拖拉是手抖", gesture.isSelection(o, { x = 104, y = 100 }, 1, none, cfg), false)
check("5px 拖拉是選取", gesture.isSelection(o, { x = 105, y = 100 }, 1, none, cfg), true)
check("斜向 3,4 = 5px 是選取", gesture.isSelection(o, { x = 103, y = 104 }, 1, none, cfg), true)
check("雙擊選詞", gesture.isSelection(o, o, 2, none, cfg), true)
check("三擊選行", gesture.isSelection(o, o, 3, none, cfg), true)
check("Shift+單擊延伸選取", gesture.isSelection(o, o, 1, { shift = true }, cfg), true)
check("option 拖拉是矩形選取，不觸發",
    gesture.isSelection(o, { x = 200, y = 100 }, 1, { alt = true }, cfg), false)
check("cmd 雙擊不觸發", gesture.isSelection(o, o, 2, { cmd = true }, cfg), false)
check("ctrl 點擊是右鍵，不觸發", gesture.isSelection(o, o, 1, { ctrl = true, shift = true }, cfg), false)
check("clickCount 讀不到時當單擊", gesture.isSelection(o, o, nil, none, cfg), false)

-- 依 app
check("Finder 一律排除", decide.byApp("com.apple.finder", cfg), "excluded")
check("強制清單直接送 cmd+c", decide.byApp("com.google.Chrome", cfg), "keystroke")
check("其他 app 要問 AX", decide.byApp("com.apple.Notes", cfg), nil)
check("沒有 bundle ID 要問 AX", decide.byApp(nil, cfg), nil)

-- 依 AX 答案
check("AX 讀到文字", decide.byText("hello"), "ax")
check("AX 讀得到但空字串：略過，不退回 cmd+c", decide.byText(""), "skip")
check("AX 讀不到：退回 cmd+c", decide.byText(nil), "keystroke")

print(string.format("%d/%d passed", total - failures, total))
if failures > 0 then error(failures .. " test(s) failed") end
