-- 灰階的對象主要是「網域」不是 app：瀏覽器本身不上癮，上癮的是裡面那幾個站。
-- 整個 app 都算的才放 APPS。
return {
    -- bundle ID -> true。這些 app 只要在最前景就灰階，不問內容。
    APPS = {
        ["com.apple.ScreenContinuity"] = true,   -- iPhone 鏡像輸出
    },

    -- 命中這些網域（含所有子網域）時螢幕變灰階。寫 "youtube.com" 就同時涵蓋
    -- www.youtube.com 與 m.youtube.com，但不會誤中 notyoutube.com。
    DOMAINS = {
        "youtube.com",
    },

    -- bundle ID -> 怎麼找到它、怎麼問它目前分頁的 URL。
    --   name    hs.window.filter 是用 app 名稱過濾的，不是 bundle ID。
    --   urlExpr 放進 `tell application id "<bundle ID>"` 裡的 AppleScript 運算式。
    -- 這裡的字串是常數，永遠不要把外部輸入內插進去。
    -- 其他 Chromium 系瀏覽器（Arc、Brave、Edge）用跟 Chrome 一樣的 urlExpr。
    BROWSERS = {
        ["com.apple.Safari"] = {
            name = "Safari",
            urlExpr = "URL of front document",
        },
        ["com.google.Chrome"] = {
            name = "Google Chrome",
            urlExpr = "URL of active tab of front window",
        },
    },

    -- 秒。AppleEvent 是在 Hammerspoon 主執行緒上同步等的，瀏覽器卡住時這就是
    -- 整份設定最多陪它卡多久。
    QUERY_TIMEOUT = 1,

    -- 秒。換分頁時「視窗聚焦」與「標題改變」會連發，載入中標題還會再變幾次；
    -- 收攏成一次查詢，也讓 URL 有時間跟上標題。
    DEBOUNCE = 0.2,
}
