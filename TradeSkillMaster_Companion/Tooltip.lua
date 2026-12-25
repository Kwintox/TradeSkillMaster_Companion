local _,C=...
local installed=false
local marked=setmetatable({}, {__mode="k"})
local hooked=setmetatable({}, {__mode="k"})

local function expanded()
    local shift=IsShiftKeyDown and IsShiftKeyDown()
    return shift==true or shift==1
end

local function refresh(tip,shift)
    if not tip or not marked[tip] or marked[tip].expanded==shift or not tip:IsShown() then return end
    if tip.GetPrimaryTooltipInfo and not tip:GetPrimaryTooltipInfo() then return end
    local rebuild=tip.RebuildFromTooltipInfo or tip.RefreshData
    if rebuild then pcall(rebuild,tip) end
end

function C.installTooltip()
    if installed or not TooltipDataProcessor or not Enum or not Enum.TooltipDataType then return false end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,function(tip,data)
        local s=C.db and C.db.settings
        if not s or not s.enabled or not s.tooltip then return end
        if tip~=GameTooltip and tip~=ItemRefTooltip then return end
        if InCombatLockdown and InCombatLockdown() then return end
        local _,link=tip:GetItem()
        if not link and data and data.id then link="item:"..data.id end
        if not link or (marked[tip] and marked[tip].link==link) then return end

        -- The Inventory table has the actual bag binding and recommendation.
        local owner=tip.GetOwner and tip:GetOwner()
        local r=owner and owner.companionInventoryItem
        local info=r
        if not r then
            local bound=C.bridge.binding(data)
            info=C.bridge.itemInfo(link,bound)
            local ok,result=pcall(C.recommend.forItem,link,bound)
            if not ok or not result then return end
            r=result
        end

        local p=r.price or {}
        local shift=expanded()
        local showAH=s.showMarket and info.bound~=true and not info.questOnly
        local showPrice=showAH and C.validPrice(p.resale)
        local hasHeading=false
        local function heading()
            if hasHeading then return end
            tip:AddLine(" ")
            tip:AddLine("TSM Companion",.32,.87,.64)
            hasHeading=true
        end
        local function line(label,value,rgb)
            heading()
            rgb=rgb or {1,1,1}
            tip:AddDoubleLine(label,value,.77,.82,.87,unpack(rgb))
        end
        local function money(label,value)
            if C.validPrice(value) then line(label,C.money(value)) end
        end
        if not hooked[tip] then
            tip:HookScript("OnTooltipCleared",function(self) marked[self]=nil end)
            hooked[tip]=true
        end
        marked[tip]={expanded=shift,link=link}
        if showPrice then money("Realistic sell price",p.resale) end
        if s.showRecommendation then
            line("Recommendation",C.actionLabels[r.action] or "Hold",C.colors[r.action] or C.colors.Hold)
        end
        if not shift then return end

        if s.showRecommendation and r.reason then
            heading()
            tip:AddLine(r.reason,.74,.79,.84,true)
        end
        if showPrice then
            line("Price source",p.personalApplied and "Your recorded sales" or "TSM auction data")
        end
        if showPrice and r.action~="AH" then money("Recent AH after fees",p.recentNet) end
        if showPrice then
            local trend=p.trend or p.localTrend
            if trend then
                local change=trend.recentChange
                local rgb=change>=5 and { .32,.87,.64 } or change<=-5 and { 1,.42,.42 } or nil
                local label=p.trend and "Synced AH trend" or "Observed AH trend (unverified)"
                if p.trendSource=="search" then label="AH search trend" end
                line(label,string.format("%+.1f%% over %.1fh",change,trend.recentSpan/3600),rgb)
                if p.trend and trend.earlierHigh then
                    local elapsed=(trend.lastAt-trend.earlierHighAt)/3600
                    line("Earlier AH high",string.format("%s · %.1fh earlier",C.money(trend.earlierHigh),elapsed))
                end
            elseif (p.searchSamples or 0)>0 then
                line("AH trend","AH search history: "..p.searchSamples.." snapshots")
            elseif p.verifiedItemStamp and C.now()-p.verifiedItemStamp>21600 then
                line("AH trend","Latest item snapshot is over 6h old")
            elseif (p.verifiedSamples or 0)>0 then
                line("AH trend","Need 3 recent item snapshots over 2h")
            elseif C.marketFeedLoaded then
                line("AH trend","No verified snapshots for this item")
            else
                line("AH trend","Waiting for timestamped AH searches")
            end
        end
        if showAH and p.personal then money("Your usual sale price",p.personal.median) end
        if showAH and s.useAdaptiveSales and r.adaptive and r.adaptive.events>=5 then
            local adjustment=math.floor((r.adaptive.factor-1)*100+.5)
            if adjustment~=0 then
                line("History adjusts AH advice",string.format("%+d%%",adjustment),adjustment>0 and {.32,.87,.64} or {1,.42,.42})
            end
        end
        if s.showRecommendation and r.rounds and r.rounds>0 then line("Expired rounds",tostring(r.rounds)) end
        if s.showVendor then money("Vendor price",r.vendor) end
        if s.showDE then
            if r.de then
                money("Disenchant value",r.de)
                local estimate=r.deEstimate
                if estimate and estimate.source then
                    line("Yield source",estimate.source)
                    if estimate.providerSamples then line("Community samples",tostring(estimate.providerSamples)) end
                    if estimate.samples>0 then
                        line(estimate.pooled and "Same loot table" or "Your recorded drops",estimate.samples.." disenchants")
                    end
                end
            elseif r.deUnknown then
                line("Disenchant value","Unavailable")
            end
        end
    end)
    local frame=CreateFrame("Frame")
    frame:RegisterEvent("MODIFIER_STATE_CHANGED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:SetScript("OnEvent",function(_,event,key)
        if event~="PLAYER_REGEN_ENABLED" and key~="LSHIFT" and key~="RSHIFT" then return end
        if InCombatLockdown and InCombatLockdown() then return end
        local shift=expanded()
        refresh(GameTooltip,shift)
        refresh(ItemRefTooltip,shift)
    end)
    installed=true
    return true
end
