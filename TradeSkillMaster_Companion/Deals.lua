local _,C=...
-- Observe existing Auction House search results; never issue queries or buy.
local D={active=false,open=false,snapshots={},rows={},generation=0,events=0}
C.deals=D
local MAX_KEYS,MAX_RESULTS,TTL=64,80,120
D.ttl=TTL
local function number(v,limit)
    return type(v)=="number" and v>0 and v<=limit and v==math.floor(v)
end
local function api(method,...)
    local f=C_AuctionHouse and C_AuctionHouse[method]
    if type(f)~="function" then return nil end
    local ok,result=pcall(f,...)
    if ok then return result end
end
function D.ready()
    return type(C_AuctionHouse)=="table"
        and type(C_AuctionHouse.GetItemSearchResultInfo)=="function"
        and type(C_AuctionHouse.GetCommoditySearchResultInfo)=="function"
end
function D.clear()
    D.snapshots={};D.rows={};D.events=0;D.truncated=0;D.analyzedItems=0;D.generation=D.generation+1
end
function D.onOpen()
    D.open=true;D.active=false;D.clear()
end
function D.onClose()
    D.open=false;D.active=false;D.clear()
end
function D.setActive(value)
    D.active=value==true and D.open and D.ready() and C.db and C.db.settings.enabled or false
    return D.active
end
function D.prune(now)
    local keys={}
    for k,v in pairs(D.snapshots) do
        if v.time>now or now-v.time>TTL then D.snapshots[k]=nil
        else keys[#keys+1]=k end
    end
    if #keys>MAX_KEYS then
        table.sort(keys,function(a,b)return D.snapshots[a].serial>D.snapshots[b].serial end)
        for i=MAX_KEYS+1,#keys do D.snapshots[keys[i]]=nil end
    end
end
local function identity(kind,key)
    if kind=="Commodity" then
        if number(key,1000000000) then return "c:"..key end
    elseif type(key)=="table" and number(key.itemID,1000000000) then
        local level,suffix,species=key.itemLevel or 0,key.itemSuffix or 0,key.battlePetSpeciesID or 0
        if type(level)=="number" and type(suffix)=="number" and type(species)=="number" then
            return table.concat({"i",key.itemID,level,suffix,species},":")
        end
    end
end
local function readOffer(kind,key,index)
    if kind=="Commodity" then
        local r=api("GetCommoditySearchResultInfo",key,index)
        if type(r)~="table" or not number(r.unitPrice,10^12) or not number(r.quantity,1000000) then return nil end
        local own=type(r.numOwnerItems)=="number" and r.numOwnerItems or nil
        local link="item:"..key
        -- A quoted tier may include own units; never present it as a purchasable deal.
        return {link=link,unit=r.unitPrice,available=r.quantity,owned=own and own>0 or false,
            ownerKnown=own~=nil and own>=0 and own<=r.quantity,commodity=true}
    end
    local r=api("GetItemSearchResultInfo",key,index)
    if type(r)~="table" or type(r.itemLink)~="string" or not number(r.buyoutAmount,10^12)
        or not number(r.quantity,1000000) then return nil end
    local own=r.containsAccountItem==true
    if type(r.owners)=="table" then
        for _,v in ipairs(r.owners) do if v=="player" then own=true end end
    end
    -- On Forever non-commodity quantity is the number of matching auctions,
    -- not the number of items paid for by a single buyout.
    return {link=r.itemLink,unit=r.buyoutAmount,available=r.quantity,owned=own,
        ownerKnown=type(r.containsAccountItem)=="boolean",commodity=false}
end
-- Only record complete, already-issued searches. An own or unknown
-- cheapest listing cannot be substituted with a more expensive result.
local function saveSearchPrices(rows)
    local cheapest={}
    for _,row in ipairs(rows) do
        local item=C.bridge.item(row.link)
        if item then
            local previous=cheapest[item]
            local valid=row.ownerKnown and not row.owned
            if not previous or row.unit<previous.unit or (row.unit==previous.unit and not valid) then
                cheapest[item]={unit=row.unit,valid=valid}
            end
        end
    end
    local prices={}
    for item,row in pairs(cheapest) do if row.valid then prices[item]=row.unit end end
    C.market.recordSearch(prices)
end
function D.capture(kind,key)
    if not D.open or not C.db or not C.db.settings.enabled then return false end
    if kind~="Commodity" and kind~="Item" then return false end
    local id=identity(kind,key);if not id then return false end
    local count=api(kind=="Commodity" and "GetNumCommoditySearchResults" or "GetNumItemSearchResults",key)
    if type(count)~="number" or count<0 or count~=math.floor(count) then return false end
    local full=api(kind=="Commodity" and "HasFullCommoditySearchResults" or "HasFullItemSearchResults",key)==true
    local rows={};local truncated=count>MAX_RESULTS
    if not D.active and (C.readOnly or not full or truncated) then return false end
    for i=1,math.min(count,MAX_RESULTS) do
        local row=readOffer(kind,key,i)
        if row then rows[#rows+1]=row
        else full=false end -- missing/bid-only data cannot prove complete competition
    end
    if full and not truncated then saveSearchPrices(rows) end
    if not D.active then return false end
    local now=C.now()
    D.snapshots[id]={rows=rows,time=now,serial=D.generation+1,full=full and not truncated,truncated=truncated,count=count}
    D.events=D.events+1;D.generation=D.generation+1
    D.prune(now)
    return true
end
local function net(amount,s)
    return math.floor(amount*(100-s.ahCut)*(100-s.dealReserve)/10000)
end
local function candidate(out,route,offer,value,review,reason,s)
    if not C.validPrice(value) or not C.validPrice(offer.cost) then return end
    local profit=math.floor(value-offer.cost)
    local roi=profit/offer.cost*100
    if profit<=0 or profit<s.dealMinProfit or roi<s.dealMinROI then return end
    out[#out+1]={route=route,cost=offer.cost,qty=offer.qty,value=value,profit=profit,roi=roi,
        review=review,reason=reason,item=offer.item,link=offer.link,name=offer.name,stamp=offer.stamp}
end
-- Pure evaluation: cost is total paid for the suggested purchase, never a
-- floating price per stack. Review rows are never classified as ready.
function D.evaluate(offer,info,price,competition,full,s,deGross)
    local out={}
    if not C.validPrice(offer.cost) or not number(offer.qty,1000000) or offer.owned or not offer.ownerKnown then return out end
    if s.dealMaxBuyout>0 and offer.cost>s.dealMaxBuyout then return out end
    if C.validPrice(info.vendor) then
        candidate(out,"Vendor",offer,math.floor(info.vendor*offer.qty),false,"Merchant value minus purchase cost",s)
    end
    if not info.questOnly and type(info.quality)=="number" and info.bound==false and C.validPrice(price.resale) and C.validPrice(competition) then
        local rate=price.rate
        if type(rate)~="number" or rate*100>=s.dealMinSaleRate then
            local unit=offer.cost/offer.qty
            local removedFloor=full and price.listingFloor==unit and price.resale==unit
                and C.validPrice(price.saleReference) and competition>unit
            local base=math.min(removedFloor and price.saleReference or price.resale,competition)
            local reason="Capped by buyout, competition and available sale data"
            local review=not price.verified or not full or type(rate)~="number"
            if removedFloor then
                review=true
                reason="Estimate after the cheapest listing is gone"
            elseif not full then reason="Search incomplete; competition not fully known"
            elseif not price.verified then reason="Provider price age unverified"
            elseif type(rate)~="number" then reason="Sale rate unavailable" end
            candidate(out,"AH",offer,net(base*offer.qty,s),review,reason,s)
        end
    end
    if info.deGear and info.bound==false and C.validPrice(deGross) then
        local value=net(deGross*offer.qty*(1-s.dealDEHaircut/100),s)
        candidate(out,"Disenchant",offer,value,true,"Estimated materials; verify prices and enchanting skill",s)
    end
    return out
end
function D.analyze()
    D.rows={}
    if not D.open or not C.db or not C.db.settings.enabled then return D.rows end
    local now,s=C.now(),C.db.settings
    D.prune(now)
    local byItem,linkCache={},{}
    D.truncated=0;D.analyzedItems=0
    for _,snap in pairs(D.snapshots) do
        if snap.truncated then D.truncated=D.truncated+1 end
        local group={}
        for _,r in ipairs(snap.rows) do
            local item=linkCache[r.link]
            if item==nil then item=C.bridge.item(r.link) or false;linkCache[r.link]=item end
            if item then
                local g=group[item] or {};g[#g+1]=r;group[item]=g
            end
        end
        for item,offers in pairs(group) do
            -- Do not merge old and new queries of the same item (can double-count).
            if not byItem[item] or snap.serial>byItem[item].serial then
                byItem[item]={offers=offers,time=snap.time,serial=snap.serial,full=snap.full}
            end
        end
    end
    for item,g in pairs(byItem) do
        D.analyzedItems=D.analyzedItems+1
        local offers=g.offers
        table.sort(offers,function(a,b)return a.unit<b.unit end)
        local best,index
        for i,r in ipairs(offers) do
            if r.ownerKnown and not r.owned then best=r;index=i;break end
            -- Commodity quote must consume the lowest tier first; an own or
            -- unknown lower tier cannot be skipped by requesting a higher tier.
            if r.commodity then break end
        end
        if best then
            local qty=1
            if best.commodity then
                qty=math.min(best.available,s.dealMaxCommodityQty)
                if s.dealMaxBuyout>0 then qty=math.min(qty,math.floor(s.dealMaxBuyout/best.unit)) end
            end
            if qty>0 then
                local competition
                for i,r in ipairs(offers) do
                    if i~=index or r.available>qty then
                        competition=math.min(competition or r.unit,r.unit)
                    end
                end
                local info=C.bridge.itemInfo(best.link,false)
                local price=C.market.get(item,true)
                local de=C.disenchant.estimate(item,info)
                local offer={item=item,link=best.link,name=info.name or best.link,cost=best.unit*qty,qty=qty,
                    owned=best.owned,ownerKnown=best.ownerKnown,stamp=g.time}
                for _,result in ipairs(D.evaluate(offer,info,price,competition,g.full,s,de and de.gross)) do
                    result.evidence=result.route=="Vendor" and "High" or result.review and "Low" or "Medium"
                    result.competition=competition
                    result.offerCount=#offers
                    result.trend=price.trend
                    result.rate=price.rate
                    result.personal=C.ledger.saleStats(item,s.personalSaleDays)
                    D.rows[#D.rows+1]=result
                end
            end
        end
    end
    table.sort(D.rows,function(a,b)
        if a.review~=b.review then return not a.review end
        if a.profit~=b.profit then return a.profit>b.profit end
        if a.roi~=b.roi then return a.roi>b.roi end
        return tostring(a.name)<tostring(b.name)
    end)
    D.analyzed=now;D.analyzedGeneration=D.generation
    return D.rows
end
