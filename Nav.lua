local function say(message)
    print("|cff68dac6[艾泽拉斯导航]|r " .. message)
end

local function navigate(input)
    input = input:gsub("，", ","):match("^%s*(.-)%s*$")
    if input:lower() == "clear" then
        C_Map.ClearUserWaypoint()
        say("已清除个人地图标记。")
        return
    end

    local a, b = input:match("^(%d+%.?%d*)%s*,%s*(%d+%.?%d*)$")
    if not a then
        a, b = input:match("^(%d+%.?%d*)%s+(%d+%.?%d*)$")
    end
    local x, y = tonumber(a), tonumber(b)
    if not x or not y or x > 100 or y > 100 then
        say("输入 /anav 50 60 设置坐标（0–100），或 /anav clear 清除个人标记。")
        return
    end

    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID or not C_Map.CanSetUserWaypointOnMap(mapID) then
        say("当前区域无法设置导航点，请到支持地图标记的区域再试。")
        return
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100))
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    local info = C_Map.GetMapInfo(mapID)
    say(("%s（%.2f，%.2f）已设为导航目标。"):format(info and info.name or "当前区域", x, y))
end

SLASH_AZEROTHNAV1 = "/anav"
SlashCmdList.AZEROTHNAV = navigate
