local _,C=...
local I={rows={},totals={}};C.inventory=I
-- Missing prices are not proof that an item is worthless.
function I.isWorthless(info, itemInfo)
    if not info or not itemInfo then return false end
    local noVendor=not C.validPrice(itemInfo.vendor) and (info.hasNoValue==true or itemInfo.vendor==0)
    local noAH=itemInfo.bound==true or info.isBound==true or itemInfo.questOnly==true
    return noVendor and noAH and itemInfo.dataComplete==true and itemInfo.deGear==false
end
local function auctionValue(row)
    if row.bound==false and not row.questOnly and row.price then return row.price.net end
end
local function addPrice(totals,action,price,quantity)
    if C.validPrice(price) then totals[action]=(totals[action] or 0)+price*quantity end
end
-- Hold is advice about timing or risk. It does not erase the item's value.
function I.estimatedTotal(row)
    local unit=row.estimated
    if row.action=="Hold" then
        local ah=auctionValue(row)
        if C.validPrice(ah) then unit=ah else unit=row.vendor end
    end
    if C.validPrice(unit) then return unit*row.quantity end
end
function I.select(rows,options)
    local out={}
    local query=(options.query or ""):lower()
    for _,r in ipairs(rows) do
        if (not options.action or options.action=="All" or r.action==options.action)
            and (query=="" or tostring(r.name or r.link):lower():find(query,1,true))
            and (options.quality==nil or r.quality==options.quality)
            and (options.classId==nil or r.classId==options.classId)
            and (options.bound==nil or r.bound==options.bound) then out[#out+1]=r end
    end
    local function key(r)
        if options.sort=="Name" then return tostring(r.name or r.link):lower()
        elseif options.sort=="Qty" then return r.quantity
        elseif options.sort=="Expiries" then return r.rounds
        elseif options.sort=="Route" then return r.action
        else return I.estimatedTotal(r) end
    end
    table.sort(out,function(a,b)
        local x,y=key(a),key(b)
        if x==nil then return false elseif y==nil then return true end
        if x==y then return tostring(a.link)<tostring(b.link) end
        if options.ascending then return x<y else return x>y end
    end)
    return out
end
function I.refresh()
    local rows,totals,bagValue={},{},nil
    if not C_Container then I.rows=rows;I.totals=totals;I.bagValue=nil;return rows end
    local grouped={}
    local last=NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag=0,last do
        local slots=C_Container.GetContainerNumSlots(bag) or 0
        for slot=1,slots do
            local info=C_Container.GetContainerItemInfo(bag,slot)
            if info and info.hyperlink then
                local link=info.hyperlink
                local itemInfo=C.bridge.itemInfo(link,info.isBound)
                if not I.isWorthless(info,itemInfo) then
                    local item=C.bridge.item(link)
                    local key=(item or link)..":"..tostring(info.isBound)
                    local row=grouped[key]
                    if row then row.quantity=row.quantity+(info.stackCount or 1)
                    else grouped[key]={link=link,bound=info.isBound,meta=itemInfo,quantity=info.stackCount or 1} end
                end
            end
        end
    end
    for _,entry in pairs(grouped) do
        local ok,r=pcall(C.recommend.forItem,entry.link,entry.bound)
        if not ok or type(r)~="table" then r={name=entry.meta.name or entry.link,action="Hold",reason="Data unavailable",vendor=entry.meta.vendor} end
        r.quantity=entry.quantity;r.link=entry.link
        r.bound=entry.meta.bound;r.quality=entry.meta.quality;r.classId=entry.meta.classId
        r.questOnly=entry.meta.questOnly
        if r.vendor==nil then r.vendor=entry.meta.vendor end
        rows[#rows+1]=r
        addPrice(totals,"AH",auctionValue(r),r.quantity)
        addPrice(totals,"Vendor",r.vendor,r.quantity)
        if not r.questOnly then addPrice(totals,"Disenchant",r.de,r.quantity) end
        local value=I.estimatedTotal(r)
        if value then bagValue=(bagValue or 0)+value end
    end
    table.sort(rows,function(a,b)
        if a.action~=b.action then return a.action<b.action end
        local av=(a.estimated or 0)*a.quantity;local bv=(b.estimated or 0)*b.quantity
        if av~=bv then return av>bv end
        return tostring(a.name)<tostring(b.name)
    end)
    I.rows=rows;I.totals=totals;I.bagValue=bagValue;I.updated=C.now()
    C.market.prune()
    return rows
end
