-- Flight itinerary. Keep the user's destination pin; draw a separate approach arrow.
local panel = CreateFrame("Frame", nil, UIParent)
panel:SetSize(420, 90)
panel:SetPoint("TOP", 0, -135)
panel:SetFrameStrata("DIALOG")
local arrow = panel:CreateTexture(nil, "ARTWORK")
arrow:SetSize(48, 48)
arrow:SetPoint("TOP")
arrow:SetTexture("Interface\\AddOns\\AzerothNav\\NavArrow.tga")
local caption = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
caption:SetPoint("TOP", arrow, "BOTTOM", 0, -4)
panel:Hide()
local trip, elapsed = nil, 0
local sizes = {}
local function message(s)
    arrow:Hide()
    caption:SetText(s)
end
local function dimensions(map)
    if not sizes[map] then
        local function world(x,y)
            local _,v = C_Map.GetWorldPosFromMapPos(map,CreateVector2D(x,y))
            return v
        end
        local a,b,c = world(0,0),world(1,0),world(0,1)
        if not (a and b and c) then return end
        local function length(v) return ((a.x-v.x)^2+(a.y-v.y)^2)^0.5 end
        local w,h = length(b),length(c)
        if w <= 0 or h <= 0 then return end
        sizes[map] = {w,h}
    end
    return unpack(sizes[map])
end
local function delta(map,a,b)
    local w,h = dimensions(map)
    if not w then return end
    local e,n = (b.x-a.x)*w,(a.y-b.y)*h
    return (e*e+n*n)^0.5,e,n
end
local function nearest(map,position,live)
    local best,score
    local faction = UnitFactionGroup("player")
    for _,node in ipairs(C_TaxiMap.GetTaxiNodesForMap(map) or {}) do
        local own = node.faction == Enum.FlightPathFaction.Neutral or
            node.faction == Enum.FlightPathFaction[faction]
        if own and not node.isUndiscovered and node.position and (not live or live[node.nodeID]) then
            local d = delta(map,position,node.position)
            if d and (not score or d < score) then best,score=node,d end
        end
    end
    return best
end
local function plan()
    local map = C_Map.GetBestMapForUnit("player")
    if map == trip.map then trip.stage="walk"; return end
    local pos = map and C_Map.GetPlayerMapPosition(map,"player")
    trip.from = pos and nearest(map,pos)
    trip.startMap = map
    trip.stage = "approach"
end
local function guide(map,goal,title)
    local pos = C_Map.GetPlayerMapPosition(map,"player")
    local facing = GetPlayerFacing()
    if not pos or not facing then message(title.." · 等待地图定位"); return end
    local d,e,n = delta(map,pos,goal)
    if not d then message(title.." · 等待地图比例"); return end
    arrow:SetRotation(math.atan2(-e,n)-facing)
    arrow:Show()
    caption:SetText(("%s · %.0f 码"):format(title,d))
    return d
end
local function endTrip()
    trip=nil
    panel:Hide()
end
panel:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed < 0.15 or not trip then return end
    elapsed=0
    if UnitOnTaxi("player") then
        trip.stage="flying"
        message("飞行中 · "..(trip.to or "落地后继续导航"))
        return
    end
    local map=C_Map.GetBestMapForUnit("player")
    if not map then message("等待地图加载"); return end
    if trip.stage=="flying" then plan() end
    if trip.stage=="booking" then
        if GetTime()-trip.requestTime < 8 then message("等待起飞 · "..trip.to); return end
        trip.stage="manual"
    end
    if trip.stage=="manual" then message("请在航线图选择可用站点，或重新与管理员对话"); return end
    if map==trip.map then
        trip.stage="walk"
        local d=guide(map,trip.goal,"前往终点")
        if d and d<=10 then print("[导航] 已到达目的地"); endTrip() end
    else
        if map~=trip.startMap or trip.stage=="walk" then plan() end
        if trip.from then
            local d=guide(map,trip.from.position,"前往 "..trip.from.name)
            if d and d<=15 then message("与飞行管理员对话") end
        else message("此地图无可定位的已知鸟点，请前往附近飞行管理员") end
    end
end)
panel:RegisterEvent("TAXIMAP_OPENED")
panel:SetScript("OnEvent",function()
    if not trip or trip.stage=="booking" or trip.stage=="flying" or
        C_Map.GetBestMapForUnit("player")==trip.map then return end
    local taxiMap=GetTaxiMapID()
    local reachable={}
    for _,node in ipairs(taxiMap and C_TaxiMap.GetAllTaxiNodes(taxiMap) or {}) do
        if node.state==Enum.FlightPathState.Reachable and not node.isMapLayerTransition then
            reachable[node.nodeID]=node
        end
    end
    local dest=nearest(trip.map,trip.goal,reachable)
    local choice=dest and reachable[dest.nodeID]
    if not choice or choice.useSpecialIcon or not choice.slotIndex then
        trip.stage="manual"
        print("[导航] 当前航线没有可自动搭乘的目标区域站点，请手动选站。")
        return
    end
    trip.stage,trip.to,trip.requestTime="booking",dest.name,GetTime()
    print("[导航] 搭乘常规航班："..dest.name)
    TakeTaxiNode(choice.slotIndex)
end)
local old=SlashCmdList.AZEROTHNAV
SlashCmdList.AZEROTHNAV=function(input)
    local cmd=input:lower():match("^%s*(.-)%s*$")
    if cmd=="fly" then
        local pin=C_Map.GetUserWaypoint()
        if not pin then print("[导航] 先在目标区域地图 Ctrl+左键标终点，再输入 /anav fly。"); return end
        old("stop")
        trip={map=pin.uiMapID,goal=CreateVector2D(pin.position.x,pin.position.y)}
        plan()
        panel:Show()
        print("[导航] 跨区导航开启。打开飞行管理员的航线图将自动搭乘匹配航班并支付游戏内票价。/anav stop 取消导航。")
    else
        if cmd~="" then endTrip() else print("/anav fly：按地图标记规划跨区航班") end
        old(input)
    end
end
