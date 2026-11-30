-- 問瀏覽器「最前面那個分頁的 URL 是什麼」。沒有狀態。
-- URL 是瀏覽紀錄，這個檔案不 log 它，呼叫端也不應該。
local config = require("modules.grayscale.config")

local M = {}

function M.isBrowser(bundleID)
    return config.BROWSERS[bundleID] ~= nil
end

function M.appNames()
    local names = {}
    for _, browser in pairs(config.BROWSERS) do names[#names + 1] = browser.name end
    table.sort(names)
    return names
end

-- 回傳 URL 字串；問不到（沒有視窗、沒給自動化權限、逾時）一律回 nil。
-- 只對「已經在最前景」的 app 呼叫：`tell application id` 會把沒在跑的 app 叫起來。
function M.frontURL(bundleID)
    local browser = config.BROWSERS[bundleID]
    if not browser then return nil end
    local script = string.format([[
with timeout of %d seconds
    try
        tell application id "%s" to return %s
    on error
        return ""
    end try
end timeout]], config.QUERY_TIMEOUT, bundleID, browser.urlExpr)
    local ok, result = hs.osascript.applescript(script)
    if ok and type(result) == "string" and result ~= "" then return result end
    return nil
end

return M
