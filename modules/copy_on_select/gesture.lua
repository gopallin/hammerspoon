-- 一次 mouseDown -> mouseUp 算不算「選取文字」的手勢。純函式，不碰 hs，
-- 所以 test.lua 可以在 Hammerspoon 之外跑。
local M = {}

-- down, up   { x, y }，按下與放開時的游標位置
-- clickCount 放開那一下的連擊數（1 單擊、2 雙擊、3 三擊）
-- flags      放開時的修飾鍵，{ cmd = true, shift = true, ... }
-- cfg        config.lua（DRAG_THRESHOLD、BLOCKING_MODIFIERS）
function M.isSelection(down, up, clickCount, flags, cfg)
    for mod in pairs(cfg.BLOCKING_MODIFIERS) do
        if flags[mod] then return false end
    end

    if (clickCount or 1) >= 2 then return true end   -- 雙擊選詞、三擊選行
    if flags.shift then return true end              -- Shift+點擊延伸選取

    local dx, dy = up.x - down.x, up.y - down.y
    return dx * dx + dy * dy >= cfg.DRAG_THRESHOLD * cfg.DRAG_THRESHOLD
end

return M
