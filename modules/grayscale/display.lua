-- 擁有「螢幕是不是灰階」這一個系統設定，以及寫它的那個 hs.task。
--
-- 為什麼不是 hs.screen.setForceToGray()：在 macOS 27 上它只寫舊的
-- CoreGraphics 旗標（getForceToGray() 讀回來是 true），螢幕卻一點都沒變 --
-- 系統真正看的是 MediaAccessibility 的色彩濾鏡開關，也就是「系統設定 > 輔助
-- 使用 > 顯示器 > 色彩濾鏡」那一個。讀回值會騙人，只有看螢幕才知道。
-- Hammerspoon 的 Lua 沒有 FFI，所以由系統的 python3 用 ctypes 去呼叫（約 30ms）。
--
-- 這是系統層級的狀態，不是 Lua 的：hs.reload() 會清掉這裡的 local，卻不會把螢幕
-- 變回彩色。所以 applied 一開始是 nil（未知），第一次 set() 一定會真的寫下去，
-- 而不是相信一個剛被清空的快取。
-- 代價：模組在跑的時候，系統設定裡手動開的色彩濾鏡會被它關掉，濾鏡類型也會被
-- 設成灰階。
local M = {}

local PYTHON = "/usr/bin/python3"
-- 1 = 色彩濾鏡這個類別；類型 1 = 灰階。argv[1] 只會是我們自己給的 "0" 或 "1"。
local SCRIPT = [[
import ctypes, sys
ma = ctypes.CDLL("/System/Library/Frameworks/MediaAccessibility.framework/MediaAccessibility")
ma.MADisplayFilterPrefSetCategoryEnabled.argtypes = [ctypes.c_int, ctypes.c_bool]
on = sys.argv[1] == "1"
if on:
    ma.MADisplayFilterPrefSetType(1, 1)
ma.MADisplayFilterPrefSetCategoryEnabled(1, on)
]]

local desired = nil   -- 最後一次被要求的值
local applied = nil   -- nil = 未知；true/false = 已經成功寫進系統的值
local task = nil      -- 進行中的寫入；同時最多一個，結果才不會亂序落地

local function flush()
    if task or desired == nil or desired == applied then return end
    local writing = desired
    task = hs.task.new(PYTHON, function(exitCode, _, stderr)
        task = nil
        if exitCode ~= 0 then
            -- 不重試：壞掉的 helper 每次都會壞，重試只是一個空轉的迴圈。
            -- 下一次狀態改變自然會再試一次。
            print(string.format("[grayscale] helper exit=%s: %s", tostring(exitCode), tostring(stderr)))
            desired = applied
            return
        end
        applied = writing
        flush()   -- 等待期間要求又變了的話，補寫最後那個值
    end, { "-c", SCRIPT, writing and "1" or "0" })
    if not task:start() then
        task = nil
        print("[grayscale] could not start " .. PYTHON)
    end
end

function M.set(on)
    desired = on
    flush()
end

function M.restore()
    applied = nil   -- 強制真的寫一次，即使我們以為已經是彩色
    M.set(false)
end

return M
