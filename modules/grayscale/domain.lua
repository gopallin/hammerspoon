-- 「這個 URL 屬不屬於清單裡的網域」的純判斷。沒有狀態，不碰 hs。
local M = {}

-- 只認帶 scheme 的 URL；favorites://、空白分頁、about:blank 都沒有 host，回 nil。
function M.hostOf(url)
    if type(url) ~= "string" then return nil end
    local authority = url:match("^%a[%w+.-]*://([^/?#]*)")
    if not authority or authority == "" then return nil end
    -- 去掉 userinfo：https://youtube.com@evil.example/ 的 host 是 evil.example。
    local host = authority:match("@([^@]*)$") or authority
    host = host:gsub(":%d*$", ""):gsub("%.$", ""):lower()
    return host ~= "" and host or nil
end

-- 以「標籤邊界」比對後綴：youtube.com 命中 m.youtube.com，不命中 notyoutube.com。
function M.matches(url, domains)
    local host = M.hostOf(url)
    if not host then return false end
    for _, domain in ipairs(domains) do
        domain = domain:lower()
        if host == domain or host:sub(-(#domain + 1)) == "." .. domain then
            return true
        end
    end
    return false
end

return M
