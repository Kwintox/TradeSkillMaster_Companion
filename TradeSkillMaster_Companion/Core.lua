local name, C = ...
C.name = name
C.version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(name, "Version") or "0.15.3-beta"
C.defaults = {
    sellingProfile = "Custom", enabled = true, tooltip = true, showMarket = true, showRecommendation = true,
    showVendor = true, showDE = true, minimap = true, minimapAngle = 2.45, ahCut = 5,
    expiryDays = 30, holdDip = 30, minDEMargin = 10, minAHMargin = 10,
    minExtraCopper = 100, maxPriceAgeHours = 12, allowUnverifiedLiquidation = false,
    expiryWeights = {100, 90, 75, 55, 35, 20},
    useAdaptiveSales = true, usePersonalSales = true, personalSaleDays = 7,
    dealMinProfit = 100, dealMinROI = 20, dealMaxBuyout = 100000,
    dealMinSaleRate = 10, dealReserve = 5, dealDEHaircut = 25,
    dealMaxCommodityQty = 20, dealShowReview = false,
}
C.actions = {"AH", "Disenchant", "Vendor", "Hold"}
C.actionLabels = {AH="Auction House",Disenchant="Disenchant",Vendor="Vendor",Hold="Hold"}
C.colors = { AH = {0.32,0.87,0.64}, Disenchant = {0.73,0.55,0.95},
    Vendor = {0.37,0.72,1.00}, Hold = {0.98,0.72,0.31} }
function C.copy(value)
    if type(value) ~= "table" then return value end
    local out = {}; for k,v in pairs(value) do out[k] = C.copy(v) end; return out
end
function C.validPrice(v) return type(v)=="number" and v>0 and v<math.huge end
function C.clamp(v, low, high, default)
    v=tonumber(v); if not v or v~=v or v==math.huge or v==-math.huge then return default end
    return math.max(low,math.min(high,v))
end
function C.now() return type(GetServerTime)=="function" and GetServerTime() or time() end
local goldIcon="|TInterface\\MoneyFrame\\UI-GoldIcon:0|t"
local silverIcon="|TInterface\\MoneyFrame\\UI-SilverIcon:0|t"
local copperIcon="|TInterface\\MoneyFrame\\UI-CopperIcon:0|t"
function C.money(v)
    if not C.validPrice(v) then return v==0 and "0"..copperIcon or "—" end
    v=math.floor(v)
    local gold=math.floor(v/10000)
    local silver=math.floor(v/100)%100
    local copper=v%100
    if gold>0 then return string.format("%d%s %02d%s %02d%s",gold,goldIcon,silver,silverIcon,copper,copperIcon) end
    if silver>0 then return string.format("%d%s %02d%s",silver,silverIcon,copper,copperIcon) end
    return copper..copperIcon
end
function C.trendPercentage(change)
    if math.abs(change)<.05 then return "0.0%" end
    local color=change>0 and "|cff52dea3" or "|cffff6b6b"
    return color..string.format("%+.1f%%",change).."|r"
end
function C.realm()
    local realm=type(GetRealmName)=="function" and GetRealmName() or nil
    local active=C_GameRules and C_GameRules.IsGameRuleActive
    local rules=Enum and Enum.GameRule
    if type(active)=="function" and rules and rules.HardcoreRuleset and rules.RPRuleset and rules.PvPRuleset then
        local okH,h=pcall(active,rules.HardcoreRuleset)
        local okR,r=pcall(active,rules.RPRuleset)
        local okP,p=pcall(active,rules.PvPRuleset)
        if okH and okR and okP then
            realm=h and "Hardcore" or (r and p and "Roleplay PvP" or (r and "Roleplay" or (p and "PvP" or "Normal")))
        end
    end
    local faction=type(UnitFactionGroup)=="function" and UnitFactionGroup("player") or nil
    if not realm or not faction then return nil,nil end
    return realm, realm.."-"..faction
end
function C.loadDB()
    local db=_G.TSMCompanionDB
    if type(db)~="table" then db={}; _G.TSMCompanionDB=db end
    if db.schema and db.schema~=1 then
        -- Fail read-only with newer schema; do not overwrite unknown data.
        C.db={schema=1,settings=C.copy(C.defaults),observations={}}; C.readOnly=true; return
    end
    db.schema=1
    if type(db.settings)~="table" then db.settings={} end
    for k,v in pairs(C.defaults) do if type(db.settings[k])~=type(v) then db.settings[k]=C.copy(v) end end
    if type(db.observations)~="table" then db.observations={} end
    C.db=db
    C.sanitizeSettings()
end
function C.sanitizeSettings()
    local s=C.db.settings
    if s.sellingProfile~="Custom" and not C.sellingProfiles[s.sellingProfile] then s.sellingProfile="Custom" end
    for k,r in pairs({ahCut={0,25},expiryDays={1,180},holdDip={5,90},minDEMargin={0,100},minAHMargin={0,100},
        minExtraCopper={0,10000},maxPriceAgeHours={1,24},
        personalSaleDays={1,30},dealMinProfit={0,100000000},dealMinROI={0,10000},
        dealMaxBuyout={0,1000000000},dealMinSaleRate={0,100},dealReserve={0,50},
        dealDEHaircut={0,90},dealMaxCommodityQty={1,1000}}) do
        s[k]=C.clamp(s[k],r[1],r[2],C.defaults[k])
    end
    s.minimapAngle=C.clamp(s.minimapAngle,-math.pi,math.pi,C.defaults.minimapAngle)
    s.dealMaxCommodityQty=math.floor(s.dealMaxCommodityQty);s.personalSaleDays=math.floor(s.personalSaleDays)
    for i=1,6 do s.expiryWeights[i]=C.clamp(s.expiryWeights[i],0,100,C.defaults.expiryWeights[i]) end
end
C.sellingProfiles={
    ["Quick Sell"]={minAHMargin=35,minDEMargin=10,holdDip=45,expiryWeights={100,75,45,25,10,5}},
    Balanced={minAHMargin=10,minDEMargin=10,holdDip=25,expiryWeights={100,90,75,55,35,20}},
    ["Maximum Profit"]={minAHMargin=5,minDEMargin=20,holdDip=15,expiryWeights={100,100,95,85,70,55}},
}
function C.applySellingProfile(name)
    if C.readOnly or not C.db then return false end
    local profile=C.sellingProfiles[name]
    if not profile and name~="Custom" then return false end
    for k,v in pairs(profile or {}) do C.db.settings[k]=C.copy(v) end
    C.db.settings.sellingProfile=name
    C.sanitizeSettings()
    return true
end
function C.resetSettings()
    if C.readOnly then return end
    C.db.settings=C.copy(C.defaults)
end
function C.message(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff53d6adTSM Companion:|r "..tostring(text)) end
end
