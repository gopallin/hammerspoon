-- 灰階：最前景是 config.APPS 裡的 app，或是瀏覽器而且目前分頁屬於
-- config.DOMAINS 時，整個螢幕變灰階。
-- macOS 沒有「單一視窗灰階」，所以灰的是整個螢幕，不只那個瀏覽器視窗。
-- 這個檔案只有 watcher 與 debounce，其餘見：
--   config.lua    網域清單、瀏覽器表、逾時
--   domain.lua    URL -> 是否命中（純函式）
--   browser.lua   向瀏覽器問目前分頁的 URL（AppleScript，需要自動化權限）
--   display.lua   灰階這個系統設定本身
local browser = require("modules.grayscale.browser")
local config  = require("modules.grayscale.config")
local display = require("modules.grayscale.display")
local domain  = require("modules.grayscale.domain")

local M = {}

-- State
local appWatcher = nil
local windowFilter = nil
local debounceTimer = nil

local function evaluate()
    local app = hs.application.frontmostApplication()
    local bundleID = app and app:bundleID()
    if not bundleID then display.set(false); return end
    if config.APPS[bundleID] then display.set(true); return end
    if not browser.isBrowser(bundleID) then display.set(false); return end
    -- 問不到 URL 就當作沒命中（彩色）：這是防沉迷，不是隱私遮罩，失敗時把整個
    -- 螢幕卡在灰階比漏掉一次更糟。
    display.set(domain.matches(browser.frontURL(bundleID), config.DOMAINS))
end

local function scheduleEvaluate()
    if debounceTimer then debounceTimer:stop() end
    debounceTimer = hs.timer.doAfter(config.DEBOUNCE, function()
        debounceTimer = nil
        evaluate()
    end)
end

local function stopWatchers()
    if appWatcher then appWatcher:stop(); appWatcher = nil end
    if windowFilter then windowFilter:unsubscribeAll(); windowFilter = nil end
    if debounceTimer then debounceTimer:stop(); debounceTimer = nil end
end

function M.start()
    stopWatchers()   -- 跨重載冪等

    -- 切換 app：離開瀏覽器要還原彩色，回到瀏覽器要重新判斷。
    appWatcher = hs.application.watcher.new(function(_, eventType)
        if eventType == hs.application.watcher.activated then scheduleEvaluate() end
    end)
    appWatcher:start()

    -- 瀏覽器「裡面」的變化：換分頁與換頁都會改視窗標題，換視窗會改聚焦。
    -- 這是事件不是輪詢 -- 沒有任何 timer 在背景定期問瀏覽器。
    windowFilter = hs.window.filter.new(browser.appNames())
    windowFilter:subscribe({
        hs.window.filter.windowFocused,
        hs.window.filter.windowTitleChanged,
    }, scheduleEvaluate)

    scheduleEvaluate()
end

function M.stop()
    stopWatchers()
    display.restore()
end

return M
