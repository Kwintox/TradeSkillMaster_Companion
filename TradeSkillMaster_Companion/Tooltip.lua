local _,C=...
local installed=false
local marked=setmetatable({}, {__mode="k"})
local hooked=setmetatable({}, {__mode="k"})
local function expanded() return IsShiftKeyDown and IsShiftKeyDown() or false end
local function refresh()
    if InCombatLockdown and InCombatLockdown() then return end
    for _,tip in pairs({GameTooltip,ItemRefTooltip}) do
        if marked[tip] and marked[tip].expanded~=expanded() and tip:IsShown() and tip.GetPrimaryTooltipInfo and tip:GetPrimaryTooltipInfo() then
            local rebuild=tip.RefreshData or tip.RebuildFromTooltipInfo
            if rebuild then pcall(rebuild,tip) end
        end
    end
end
function C.installTooltip()
    if installed or not TooltipDataProcessor or not Enum or not Enum.TooltipDataType then return false end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,function(tip,data)
        if not C.db or not C.db.settings.enabled or not C.db.settings.tooltip then return end
        if tip~=GameTooltip and tip~=ItemRefTooltip then return end
        if type(InCombatLockdown)=="function" and InCombatLockdown() then return end
        local _,link=tip:GetItem()
        if not link and data and data.id then link="item:"..data.id end
        if not link then return end
        if not hooked[tip] then
            tip:HookScript("OnTooltipCleared",function(self) marked[self]=nil end)
            hooked[tip]=true
        end
        if marked[tip] and marked[tip].link==link then return end
        local bound=C.bridge.binding(data)
        local info=C.bridge.itemInfo(link,bound)
        local showAH=info.bound~=true and not info.questOnly
        local ok,r=pcall(C.recommend.forItem,link,bound)
        if not ok or not r then return end
        marked[tip]={link=link,expanded=expanded()}
        local s=C.db.settings;local p=r.price or {}
        tip:AddLine(" ")
        tip:AddLine("TSM Forever Companion",0.32,0.87,0.64)
        local function money(label,v) if v then tip:AddDoubleLine(label,C.money(v),0.72,0.77,0.83,1,1,1) end end
        if s.showMarket and showAH then tip:AddDoubleLine("Realistic sell price",p.resale and C.money(p.resale) or "Unavailable",.72,.77,.83,1,1,1) end
        if s.showRecommendation then
            local color=C.colors[r.action] or C.colors.Hold
            tip:AddDoubleLine("Recommendation",r.action or "Hold",.9,.92,.95,color[1],color[2],color[3])
        end
        if not expanded() then return end
        if s.showMarket and showAH then
            money("Net after AH cut",p.net)
            money(p.verifiedDay and "24h observed median" or "24h local observations",p.day)
            if p.samples and p.samples>0 then tip:AddDoubleLine("24h samples",tostring(p.samples),.72,.77,.83,1,1,1) end
            if p.personal then
                money("Own AH sales median ("..p.personal.days.."d)",p.personal.median)
                tip:AddDoubleLine("Own sales / units",p.personal.transactions.." / "..p.personal.quantity,.72,.77,.83,1,1,1)
                if p.personalApplied then tip:AddLine("Resale capped by actual sales",.32,.87,.64)
                elseif not p.personal.usable then tip:AddLine("Too few sales to cap resale",.65,.68,.73) end
            end
            if r.adaptive then
                local a=r.adaptive
                tip:AddDoubleLine("Own sale / expiry events",a.sold.." / "..a.expired,.72,.77,.83,1,1,1)
                tip:AddDoubleLine("Personal evidence",a.confidence,.72,.77,.83,1,1,1)
                if s.useAdaptiveSales then tip:AddDoubleLine("Personal AH score factor",math.floor(a.factor*100+.5).."%",.72,.77,.83,1,1,1) end
            end
            if p.trend then
                tip:AddDoubleLine("24h observed change",string.format("%+.1f%%",p.trend.change),.72,.77,.83,1,1,1)
                tip:AddDoubleLine("24h range / median",string.format("%.1f%%",p.trend.spread),.72,.77,.83,1,1,1)
                tip:AddDoubleLine("24h low / high",C.money(p.trend.low).." / "..C.money(p.trend.high),.72,.77,.83,1,1,1)
                if p.trend.dip>=s.holdDip then tip:AddLine("Recent price below observed median",.98,.72,.31) end
            end
            if p.auctionCount then tip:AddDoubleLine("TSM auction count",tostring(p.auctionCount),.72,.77,.83,1,1,1) end
            if not p.verified then tip:AddLine("Provider price age unverified",.98,.72,.31) end
        end
        if s.showVendor then money("Merchant value",r.vendor) end
        if s.showDE then
            money("Estimated DE net",r.de)
            if r.deUnknown then tip:AddLine("DE estimate unverified",.98,.72,.31) end
        end
        if s.showRecommendation then
            if r.rounds~=nil then tip:AddDoubleLine("Expired rounds (saved ledger)",tostring(r.rounds),.72,.77,.83,1,1,1)
            else tip:AddLine("Separate expiry rounds unavailable",.65,.68,.73) end
            tip:AddLine(r.reason or "Insufficient data",.72,.77,.83,true)
        end
    end)
    local frame=CreateFrame("Frame")
    frame:RegisterEvent("MODIFIER_STATE_CHANGED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:SetScript("OnEvent",function(_,event,key) if event=="PLAYER_REGEN_ENABLED" or key=="LSHIFT" or key=="RSHIFT" then refresh() end end)
    installed=true;return true
end
