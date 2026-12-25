local _, C = ...
local B = {}; C.bridge = B
local function call(method,...)
    local api=_G.TSM_API
    if type(api)~="table" or type(api[method])~="function" then return nil,"TSM API unavailable" end
    local ok,value,err=pcall(api[method],...)
    if ok then return value,err end
    return nil,"TSM API call failed"
end
function B.ready()
    local api=_G.TSM_API
    return type(api)=="table" and type(api.GetCustomPriceValue)=="function" and type(api.ToItemString)=="function"
end
function B.item(link)
    if type(link)~="string" then return nil end
    local item=call("ToItemString",link)
    if type(item)=="string" then return item end
    if B.ready() then return nil end
    -- Without TSM use only an ordinary item ID (no AH valuations).
    local id=link:match("^i:(%d+)$") or link:match("^item:(%d+):") or link:match("^item:(%d+)$") or link:match("|Hitem:(%d+):")
    return id and "i:"..id or nil
end
function B.price(source,item)
    if type(item)~="string" then return nil end
    local value=call("GetCustomPriceValue",source,item)
    return C.validPrice(value) and value or nil
end
function B.regionRate(item)
    -- TSM evaluates custom strings in whole copper. Scale the rate first.
    local n=call("GetCustomPriceValue","dbregionsalerate * 1000",item)
    return type(n)=="number" and n>=0 and n<=1000 and n/1000 or nil
end
function B.priceSourceExists(source)
    local valid=call("IsCustomPriceValid",source); return valid==true
end
function B.destroySource()
    -- Isolated, read-only adapter for the current TSM SV schema.
    local db=_G.TradeSkillMasterDB
    return type(db)=="table" and type(db["g@ @coreOptions@destroyValueSource"])=="string"
        and db["g@ @coreOptions@destroyValueSource"]:lower() or nil
end
function B.destroyTrusted()
    -- Only a named conservative source known from the V5 profile is accepted.
    -- The public API cannot request the DISENCHANT method explicitly.
    local source=B.destroySource()
    local db=_G.TradeSkillMasterDB
    local sources=type(db)=="table" and db["g@ @userData@customPriceSources"]
    local formula=type(sources)=="table" and sources.ffresale
    return source=="ffresale" and type(formula)=="string"
        and formula:lower():gsub("%s+","")=="check(dbminbuyout,min(dbminbuyout,dbrecent,dbmarket,dbregionsaleavg))"
        and B.priceSourceExists("ffresale")
end
function B.itemInfo(link, actualBound)
    local api=C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(api)~="function" or type(link)~="string" then return {} end
    local ok,n,_,quality,_,_,_,_,stack,slot,_,vendor,classId,subClassId,bindType=pcall(api,link)
    if not ok then return {} end
    local bound
    if actualBound==true or bindType==1 then bound=true
    elseif actualBound==false or type(bindType)=="number" then bound=false end
    local deGear=(classId==2 or classId==4) and type(slot)=="string" and slot~="" and slot~="INVTYPE_BAG"
        and slot~="INVTYPE_TABARD" and slot~="INVTYPE_BODY" and quality and quality>=2 and quality<=4
    local known=false
    if C_SpellBook and C_SpellBook.IsSpellInSpellBook and Enum and Enum.SpellBookSpellBank then
        local ok2,v=pcall(C_SpellBook.IsSpellInSpellBook,13262,Enum.SpellBookSpellBank.Player,false)
        known=ok2 and v==true
    end
    return {name=n,classId=classId,quality=quality,bound=bound,vendor=vendor,stack=stack,deGear=deGear==true, dataComplete=type(classId)=="number" and type(quality)=="number",deLocal=known,questOnly=bindType==4 or classId==12}
end
function B.binding(data)
    if not data or not data.guid or not C_Item or type(C_Item.GetItemLocation)~="function" then return nil end
    local ok,loc=pcall(C_Item.GetItemLocation,data.guid)
    if not ok or not loc or not loc:IsValid() then return nil end
    if loc:IsBagAndSlot() and C_Container then
        local info=C_Container.GetContainerItemInfo(loc.bagID,loc.slotIndex)
        if info and type(info.isBound)=="boolean" then return info.isBound end
    end
    if type(C_Item.IsBound)=="function" then
        local good,bound=pcall(C_Item.IsBound,loc)
        if good and type(bound)=="boolean" then return bound end
    end
end
