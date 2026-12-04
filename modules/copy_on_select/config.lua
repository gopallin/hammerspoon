-- 選取即複製的可調參數。純資料，不呼叫 hs。
return {
    -- px。按下到放開移動超過這個距離才算「拖拉選取」，低於它是手抖的單擊。
    DRAG_THRESHOLD = 5,

    -- 放開滑鼠時按著其中任何一個就不觸發：cmd-拖拉、option-拖拉（矩形選取）、
    -- ctrl-點擊（右鍵）在各 app 裡多半是別的功能。shift 不在這裡 -- Shift+點擊
    -- 就是延伸選取，是要觸發的。key 是 hs.eventtap.event:getFlags() 的名稱。
    BLOCKING_MODIFIERS = { cmd = true, alt = true, ctrl = true },

    -- bundle ID -> true。完全不處理：連 AX 都不問，更不送 cmd+c。
    -- Finder 的拖拉是在搬檔案，雙擊是開檔；退回 cmd+c 會把檔案放進剪貼簿。
    EXCLUDED_APPS = {
        ["com.apple.finder"] = true,
    },

    -- bundle ID -> true。跳過 AX，直接送 cmd+c。給那些 AX 讀得到焦點元件、
    -- 卻對已選取的文字回傳空字串的 app -- 空字串平常讀作「沒選到東西」而略過，
    -- 所以這些 app 不放進來就永遠複製不到。實測後再加。
    FORCE_KEYSTROKE_APPS = {
    },

    -- 秒。放開滑鼠後等 app 先處理完 mouseUp、把選取定下來，再讀 AX 或送 cmd+c。
    -- 太短會讀到上一次的選取，或在 app 還沒選好時送出 cmd+c。
    SETTLE_DELAY = 0.05,

    -- 秒。送出 cmd+c 後多久去比對剪貼簿的 changeCount。沒變就當作沒複製到，
    -- 不顯示訊息。
    PASTEBOARD_CHECK_DELAY = 0.15,

    -- 秒。AX 查詢是同步 IPC，跑在 Hammerspoon 唯一的主執行緒上。keycap 也設了
    -- 同一個全域值，但 keycap 沒啟動時這裡不能靠它。
    AX_MESSAGING_TIMEOUT = 0.2,

    -- %d 是 UTF-8 字元數，不是位元組數。
    MESSAGE = "Copied %d chars to clipboard",
}
