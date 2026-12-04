-- 讀取選取的文字、寫進剪貼簿，以及退回 cmd+c 的那一段。
-- 擁有一個資源：送出 cmd+c 之後去比對 changeCount 的那個 timer。
local config = require("modules.copy_on_select.config")

local M = {}

local checkTimer = nil

function M.applyMessagingTimeout()
    pcall(function()
        hs.axuielement.systemWideElement():setTimeout(config.AX_MESSAGING_TIMEOUT)
    end)
end

-- 回傳焦點元件的 AXSelectedText：字串（可能是空字串）表示讀得到，nil 表示
-- 讀不到（沒有焦點元件、沒有這個屬性、逾時或丟錯）。
-- 是 systemWideElement()，不是 systemElement() -- 見 AGENTS.md keycap 那段。
function M.readAX()
    local ok, text = pcall(function()
        local focused = hs.axuielement.systemWideElement():attributeValue("AXFocusedUIElement")
        if not focused then return nil end
        return focused:attributeValue("AXSelectedText")
    end)
    if not ok or type(text) ~= "string" then return nil end
    return text
end

function M.write(text)
    hs.pasteboard.setContents(text)
end

-- 送 cmd+c 給最前景的 app，過一會兒剪貼簿真的變了才呼叫 onCopied(text)。
-- 沒變（沒選到東西、app 不支援複製）就什麼都不做。
function M.copyViaKeystroke(onCopied)
    M.cancel()
    local before = hs.pasteboard.changeCount()
    hs.eventtap.keyStroke({ "cmd" }, "c", 0)
    checkTimer = hs.timer.doAfter(config.PASTEBOARD_CHECK_DELAY, function()
        checkTimer = nil
        if hs.pasteboard.changeCount() == before then return end
        local text = hs.pasteboard.getContents()
        -- 複製到的是圖片或檔案時沒有文字，不顯示「Copied N chars」。
        if type(text) == "string" and text ~= "" then onCopied(text) end
    end)
end

-- UTF-8 字元數。遇到不合法的 UTF-8 時 utf8.len 回傳 nil，退回位元組數。
function M.charCount(text)
    return utf8.len(text) or #text
end

function M.cancel()
    if checkTimer then checkTimer:stop(); checkTimer = nil end
end

return M
