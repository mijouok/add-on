local _, ns = ...
local aliases = {
    [2770]="铜",[2840]="铜",[2771]="锡",[3576]="锡",[2772]="铁",[3575]="铁",
    [2775]="银",[2842]="银",[2776]="金",[3577]="金",[3858]="秘银",[3860]="秘银",
    [10620]="瑟银",[12359]="瑟银",[2835]="铜",[2836]="锡",[2838]="铁",
    [7912]="秘银",[12365]="瑟银",
}
local function material(id,name)
    if aliases[id] then return aliases[id] end
    if not name then return end
    local raw = name:gsub("矿石$",""):gsub("矿$","")
    if ns.oreSites[raw] then return raw end
end

-- Use distances in world yards, never compare percentages from different zones.
local function nearest(key)
    local current=C_Map.GetBestMapForUnit("player")
    local pos=current and C_Map.GetPlayerMapPosition(current,"player")
    if not pos then return end
    local continent,player=C_Map.GetWorldPosFromMapPos(current,pos)
    if not player then return end
    local winner,score
    for _,group in ipairs(ns.oreSites[key] or {}) do
        local map=group[1]
        if C_Map.CanSetUserWaypointOnMap(map) then
            for i=2,#group-1,2 do
                local x,y=group[i]/100,group[i+1]/100
                local c,p=C_Map.GetWorldPosFromMapPos(map,CreateVector2D(x,y))
                if p and c==continent then
                    local d=(p.x-player.x)^2+(p.y-player.y)^2
                    if not winner or (map==current and winner.map~=current) or
                        ((map==current)==(winner.map==current) and d<score) then
                        winner,score={map=map,x=x,y=y},d
                    end
                end
            end
        end
    end
    return winner
end

local frame=CreateFrame("Frame","AzerothNavMaterials",UIParent,"BasicFrameTemplateWithInset")
frame:SetSize(420,370)
frame:SetPoint("RIGHT",UIParent,"RIGHT",-18,0)
frame:SetFrameStrata("DIALOG")
frame.TitleText:SetText("工程学 · 配方材料导航")
local note=frame:CreateFontString(nil,"OVERLAY","GameFontHighlight")
note:SetPoint("TOPLEFT",16,-36)
note:SetWidth(388)
note:SetJustifyH("LEFT")
local buttons={}
local function go(key)
    local point=nearest(key)
    if not point then
        print("[导航] 当前位置与收录采集区无法在同一大陆定位。"); return
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(point.map,point.x,point.y))
    local pin=C_Map.GetUserWaypoint()
    if not pin or pin.uiMapID~=point.map or math.abs(pin.position.x-point.x)>0.001
        or math.abs(pin.position.y-point.y)>0.001 then
        print("[导航] 设置材料采集点失败。"); return
    end
    frame:Hide()
    print(("[导航] %s矿点 · %s %.1f, %.1f"):format(key,C_Map.GetMapInfo(point.map).name,point.x*100,point.y*100))
    SlashCmdList.AZEROTHNAV("fly")
end
local function line(index,label,key)
    local b=buttons[index]
    if not b then
        b=CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
        b:SetPoint("TOPLEFT",16,-80-(index-1)*26)
        b:SetSize(388,24)
        buttons[index]=b
    end
    b:SetText(label)
    b:SetEnabled(key~=nil)
    b:SetScript("OnClick",key and function() go(key) end or nil)
    b:Show()
end
local function refresh()
    for _,b in ipairs(buttons) do b:Hide() end
    local page=ProfessionsFrame and ProfessionsFrame.CraftingPage
    local form=page and page.SchematicForm
    local info=form and form:IsVisible() and (form.GetRecipeInfo and form:GetRecipeInfo() or form.recipeInfo)
    local recipe=info and info.recipeID and C_TradeSkillUI.GetRecipeSchematic(info.recipeID,false)
    if not recipe then note:SetText("打开工程学制作界面，选中想用来升级的配方。"); return end
    note:SetText((recipe.name or "当前配方").." · 单次制作用量\n点击材料前往历史矿点。跨区沿用鸟点自动购票。")
    local n=0
    for _,slot in ipairs(recipe.reagentSlotSchematics or {}) do
        local r=slot.reagents and slot.reagents[1]
        if slot.required and r and r.itemID then
            local name=C_Item.GetItemNameByID(r.itemID)
            if not name then C_Item.RequestLoadItemDataByID(r.itemID) end
            local key=material(r.itemID,name)
            n=n+1
            line(n,("%s × %d  ·  %s"):format(name or ("物品 "..r.itemID),slot.quantityRequired or 1,
                key and ("前往"..key.."矿点") or "暂无采集点"),key)
        end
    end
    frame:SetHeight(math.max(180,96+n*26))
end
frame:Hide()
frame:SetScript("OnShow",refresh)
local elapsed=0
frame:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed>=1 then elapsed=0; refresh() end
end)
local old=SlashCmdList.AZEROTHNAV
SlashCmdList.AZEROTHNAV=function(input)
    if input:lower():match("^%s*eng%s*$") then
        frame:SetShown(not frame:IsShown())
    else old(input) end
end
