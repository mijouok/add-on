-- The two MapNotes entrance markers below use different Orgrimmar map layers.
local demo = {
    {85, 51.68, 58.50, "前往暗影裂口通道"},
    {86, 66.71, 51.54, "沿暗影裂口通道前往怒焰裂谷入口"},
}
local hud = CreateFrame("Frame", nil, UIParent)
hud:SetSize(380, 90)
hud:SetPoint("TOP", 0, -135)
local arrow = hud:CreateTexture(nil, "ARTWORK")
arrow:SetSize(48, 48)
arrow:SetPoint("TOP")
arrow:SetTexture("Interface\\AddOns\\AzerothNav\\NavArrow.tga")
local text = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
text:SetPoint("TOP", arrow, "BOTTOM", 0, -4)
hud:Hide()

local route, step, elapsed, recording
local sizes = {}
local function size(map)
    if sizes[map] then return unpack(sizes[map]) end
    local _, a = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(0, 0))
    local _, b = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(1, 0))
    local _, c = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(0, 1))
    if not (a and b and c) then return end
    local function length(p)
        return ((a.x-p.x)^2 + (a.y-p.y)^2)^0.5
    end
    local w, h = length(b), length(c)
    if w > 0 and h > 0 then sizes[map] = {w,h}; return w,h end
end

local function stop()
    route = nil
    hud:Hide()
end
local function start(points)
    recording = false
    route, step, elapsed = points, 1, 0
    arrow:Hide()
    text:SetText("正在定位…")
    hud:Show()
end
hud:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.12 or not route then return end
    elapsed = 0
    local p = route[step]
    local map = C_Map.GetBestMapForUnit("player")
    -- Entering the tunnel can change layers before the outdoor radius is reached.
    if route == demo and step == 1 and map == 86 then step = 2; p = route[step] end
    local pos = map == p[1] and C_Map.GetPlayerMapPosition(map, "player")
    local facing = GetPlayerFacing()
    local w,h = size(p[1])
    if not (pos and facing and w) then
        ---@diagnostic disable-next-line: undefined-global
        local info = C_Map.GetMapInfo(p[1])
        arrow:Hide()
        text:SetText("等待定位 · " .. (info and info.name or tostring(p[1])) .. "\n" .. p[4])
        return
    end
    local east = (p[2]/100-pos.x)*w
    local north = (pos.y-p[3]/100)*h
    local distance = (east^2+north^2)^0.5
    if distance <= 10 then
        if step == #route then
            print("|cff68dac6[导航]|r 已到达：" .. p[4])
            stop()
        else
            step = step+1
        end
        return
    end
    arrow:Show()
    arrow:SetRotation(math.atan2(-east,north)-facing)
    text:SetText(("%d/%d  %s\n距本路点 %.0f 码"):format(step,#route,p[4],distance))
end)

local old = SlashCmdList.AZEROTHNAV
SlashCmdList.AZEROTHNAV = function(input)
    local cmd = input:lower():match("^%s*(.-)%s*$")
    if cmd == "rfc" then start(demo)
    elseif cmd == "stop" then recording = false; stop()
    elseif cmd == "record" then
        stop()
        recording = {} -- previous saved route survives until save
        print("录制开始。在起点、每个转弯和终点分别输入 /anav mark。")
    elseif cmd == "mark" and recording then
        local map = C_Map.GetBestMapForUnit("player")
        local pos = map and C_Map.GetPlayerMapPosition(map,"player")
        if not pos then print("此处无法读取坐标。"); return end
        local n = #recording+1
        recording[n] = {map,pos.x*100,pos.y*100,"路点 "..n}
        print("已记录路点 "..n)
    elseif cmd == "save" and recording then
        if #recording < 2 then print("至少需要起点和终点。"); return end
        AzerothNavTrail, recording = recording, false
        print("路线已保存。回到起点附近，输入 /anav play。")
    elseif cmd == "play" then
        if AzerothNavTrail then start(AzerothNavTrail) else print("请先录制并保存一条路线。") end
    elseif cmd == "" then print("/anav rfc 怒焰裂谷 | record mark、save、play 录制回放 | stop 停止 | /anav 50 60 坐标标记")
    else stop(); old(input) end
end
