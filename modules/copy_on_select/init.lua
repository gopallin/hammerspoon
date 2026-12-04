-- 選取即複製：拖拉、雙擊、三擊或 Shift+點擊選取文字後，自動放進剪貼簿，
-- 並在 keycap 的框裡顯示「Copied N chars to clipboard」。
-- 這個檔案只有 tap / timer / 生命週期，其餘見：
--   config.lua     門檻、排除清單、強制按鍵清單、延遲
--   gesture.lua    這次滑鼠動作算不算選取（純函式）
--   decide.lua     該走 AX、cmd+c、還是略過（純函式）
--   selection.lua  AX 讀取、cmd+c 退回、剪貼簿
--   test.lua       上面兩個純函式的測試
local config    = require("modules.copy_on_select.config")
local decide    = require("modules.copy_on_select.decide")
local gesture   = require("modules.copy_on_select.gesture")
local keycap    = require("modules.keycap")
local selection = require("modules.copy_on_select.selection")

local M = {}

-- State
local mouseTap = nil
local settleTimer = nil
local downPos = nil

local function report(text)
    keycap.flash(string.format(config.MESSAGE, selection.charCount(text)))
end

local function copySelection()
    local app = hs.application.frontmostApplication()
    local bundleID = app and app:bundleID()

    local verdict = decide.byApp(bundleID, config)
    local text = nil
    if not verdict then
        text = selection.readAX()
        verdict = decide.byText(text)
    end

    if verdict == "ax" then
        selection.write(text)
        report(text)
    elseif verdict == "keystroke" then
        selection.copyViaKeystroke(report)
    end
end

-- tap 裡只記座標、判斷手勢、排一個 timer。AX 查詢和送按鍵都不能在這裡做：
-- callback 跑完之前事件不會送到 app，任何等待都是輸入延遲，等太久 macOS 還會
-- 停用整個 tap（keycap 的 ~1s 卡頓就是這樣來的）。
local function onMouse(event)
    local t = event:getType()
    if t == hs.eventtap.event.types.leftMouseDown then
        downPos = event:location()
        return false
    end

    if not downPos then return false end
    local down = downPos
    downPos = nil

    local clickCount = event:getProperty(hs.eventtap.event.properties.mouseEventClickState)
    if gesture.isSelection(down, event:location(), clickCount, event:getFlags(), config) then
        if settleTimer then settleTimer:stop() end
        settleTimer = hs.timer.doAfter(config.SETTLE_DELAY, function()
            settleTimer = nil
            copySelection()
        end)
    end
    return false
end

function M.start()
    M.stop()   -- 跨重載冪等
    selection.applyMessagingTimeout()

    mouseTap = hs.eventtap.new(
        { hs.eventtap.event.types.leftMouseDown, hs.eventtap.event.types.leftMouseUp },
        onMouse)
    mouseTap:start()
end

function M.stop()
    if mouseTap then mouseTap:stop(); mouseTap = nil end
    if settleTimer then settleTimer:stop(); settleTimer = nil end
    selection.cancel()
    downPos = nil
end

return M
