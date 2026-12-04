-- 右下角那個按鍵顯示框。只負責畫，遮不遮蔽由呼叫端決定後傳進來。
local config = require("modules.keycap.config")
local keymap = require("modules.keycap.keymap")

local M = {}

local canvas = nil

-- create() 和 showMessage() 共用，所以必須在 create() 之前宣告。
local FONT = ".AppleSystemUIFont"
local KEY_TEXT_FRAME = { x = "5%", y = "10%", w = "82%", h = "80%" }

local function create()
    local f = hs.screen.mainScreen():fullFrame()
    -- 用 f.x/f.y 而不是 0/0：多螢幕時副螢幕的 frame 原點不是零，忽略它會把
    -- canvas 畫到錯的那面螢幕上。
    canvas = hs.canvas.new({
        x = f.x + f.w - config.CANVAS_WIDTH - 40,
        y = f.y + f.h - config.CANVAS_HEIGHT - 60,
        w = config.CANVAS_WIDTH,
        h = config.CANVAS_HEIGHT,
    })
    canvas:level(hs.drawing.windowLevels.overlay)

    canvas[1] = {
        type = "rectangle",
        action = "fill",
        fillColor = { white = 0, alpha = config.BACKGROUND_ALPHA },
        roundedRectRadii = { xRadius = 12, yRadius = 12 },
    }

    canvas[2] = {
        type = "text",
        text = "",
        textFont = FONT,
        textSize = config.FONT_SIZE,
        textColor = { white = 1, alpha = 0.7 },
        textAlignment = "right",
        frame = KEY_TEXT_FRAME,
    }

    -- 右上角的鎖頭；平常 alpha = 0，遮蔽時才亮起來。
    canvas[3] = {
        type = "text",
        text = "🔒",
        textSize = 12,
        frame = { x = "88%", y = "30%", w = "10%", h = "40%" },
        textColor = { white = 1, alpha = 0 },
    }
end

-- 把緩衝區組成要顯示的字串。遮蔽時內容字元換成 "*"，排版符號照原樣留著。
local function displayString(items, protected)
    local pieces = {}
    for i = 1, #items do
        local item = items[i]
        local content = item.rawChar or ""
        if protected and not keymap.structuralSymbols[content] then content = "*" end
        pieces[#pieces + 1] = (item.prefix or "") .. content
    end
    return table.concat(pieces, "  ")
end

-- 目前畫的是 M.showMessage() 的訊息，而不是按鍵。下一次 update() 要先把
-- 字級、寬度、對齊還原，否則按鍵會用小字畫在一個加寬的框裡。
local messageMode = false

-- 改寬度但釘住右緣：框貼在螢幕右下角，向左長才不會跑出螢幕。
local function setWidth(w)
    local f = canvas:frame()
    canvas:frame({ x = f.x + f.w - w, y = f.y, w = w, h = f.h })
end

local function leaveMessageMode()
    if not messageMode then return end
    messageMode = false
    setWidth(config.CANVAS_WIDTH)
    canvas[2].textSize = config.FONT_SIZE
    canvas[2].textAlignment = "right"
    canvas[2].frame = KEY_TEXT_FRAME
end

-- 訊息不經過遮蔽：它不是使用者打的字，所以鎖頭也一律不亮。
function M.showMessage(text)
    if not canvas then create() end
    local size = hs.drawing.getTextDrawingSize(text, { font = FONT, size = config.MESSAGE_FONT_SIZE })
    local pad = config.MESSAGE_PADDING
    local w = math.max(config.CANVAS_WIDTH, math.ceil(size.w) + 2 * pad)

    messageMode = true
    setWidth(w)
    canvas[3].textColor.alpha = 0
    canvas[2].textSize = config.MESSAGE_FONT_SIZE
    canvas[2].textAlignment = "center"
    -- text 元素不會垂直置中，所以用量出來的行高自己算 y。
    canvas[2].frame = {
        x = pad,
        y = math.floor((config.CANVAS_HEIGHT - size.h) / 2),
        w = w - 2 * pad,
        h = math.ceil(size.h) + 2,
    }
    canvas[2].text = text
    if not canvas:isShowing() then canvas:show() end
end

function M.update(items, protected)
    if not canvas then create() end
    leaveMessageMode()

    if #items == 0 then
        if canvas:isShowing() then canvas:hide() end
        return
    end

    canvas[3].textColor.alpha = protected and 1 or 0
    canvas[2].text = displayString(items, protected)
    if not canvas:isShowing() then canvas:show() end
end

function M.destroy()
    -- 連同變數一起設回 nil：update() 看到 nil 才會重建 canvas，把已刪除的
    -- canvas 物件留在這裡會讓後續呼叫去戳一個死掉的東西。
    if canvas then canvas:delete(); canvas = nil end
    messageMode = false
end

return M
