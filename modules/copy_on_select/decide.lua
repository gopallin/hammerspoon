-- 一次選取手勢之後該怎麼複製。純函式，不碰 hs。
-- 分兩步，因為第二步需要的 AX 答案是一次同步 IPC：被排除或強制走按鍵的 app
-- 根本不該去問。
--   "excluded"  不處理
--   "keystroke" 送 cmd+c
--   "ax"        把 AX 讀到的文字寫進剪貼簿
--   "skip"      AX 讀得到、而且確定沒選到東西
local M = {}

-- 只看 app。回傳 nil 表示「要去問 AX 才知道」。
function M.byApp(bundleID, cfg)
    if bundleID and cfg.EXCLUDED_APPS[bundleID] then return "excluded" end
    if bundleID and cfg.FORCE_KEYSTROKE_APPS[bundleID] then return "keystroke" end
    return nil
end

-- axText: 字串 = AX 讀得到（可能是空字串）；nil = 讀不到。
-- 空字串不退回 cmd+c：這個 app 會回答 AX，它說沒選到文字就是沒選到，而在
-- 畫布上拖拉時送 cmd+c 會把圖形物件複製進剪貼簿。
function M.byText(axText)
    if axText == nil then return "keystroke" end
    if axText == "" then return "skip" end
    return "ax"
end

return M
