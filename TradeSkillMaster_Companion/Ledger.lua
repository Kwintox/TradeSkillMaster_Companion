local _,C=...
local L={status="Not loaded",sales={},expires={},saleRecords={},statsCache={}}; C.ledger=L
-- Parse the specific read-only TSM accounting export fields. Never count stack
-- quantities or cancelled actions as distinct listing rounds.
local function csv(line)
    local out,field,quoted={}, {}, false
    local i=1
    while i<=#line do
        local ch=line:sub(i,i)
        if ch=='"' then
            if quoted and line:sub(i+1,i+1)=='"' then field[#field+1]='"'; i=i+1
            else quoted=not quoted end
        elseif ch=="," and not quoted then out[#out+1]=table.concat(field);field={}
        else field[#field+1]=ch end
        i=i+1
    end
    if quoted then return nil end
    out[#out+1]=table.concat(field)
    return out
end
local function parse(text,needed,consume)
    if type(text)~="string" or #text>16000000 then return false end
    local first=true;local columns={};local valid=true
    for line in (text.."\n"):gmatch("([^\n]*)\n") do
        line=line:gsub("\r$","")
        if first then
            local fields=csv(line); if not fields then return false end
            for i,v in ipairs(fields) do columns[v]=i end
            for _,key in ipairs(needed) do if not columns[key] then return false end end
            first=false
        elseif line~="" then
            local row=csv(line)
            if row then
                local item=row[columns.itemString];local ts=tonumber(row[columns.time])
                if item and ts and ts>0 then consume(item,ts,columns.source and row[columns.source],row,columns) else valid=false end
            else valid=false end
        end
    end
    return not first and valid,columns
end
function L.refresh()
    local realm=C.realm();local db=_G.TradeSkillMasterDB;L.sales={};L.expires={};L.saleRecords={};L.statsCache={};L.adaptiveCache={};L.updated=nil;L.salesReady=false;L.expiryReady=false;L.priceReady=false
    if not realm or type(db)~="table" then L.status="TSM ledger unavailable";return false end
    local prefix="r@"..realm.."@internalData@"
    local now=C.now();local cutoff=now-180*86400;local recent=now-30*86400
    local priceOK=true
    local saleOK,saleColumns=parse(db[prefix.."csvSales"],{"itemString","time","source"},function(item,ts,source,row,columns)
        if source=="Auction" and ts>=cutoff and ts<=now then
            L.sales[item]=math.max(L.sales[item] or 0,ts)
            if ts>=recent then
                local qty=columns.quantity and tonumber(row[columns.quantity])
                local unit=columns.price and tonumber(row[columns.price])
                -- The TSM CSV stores copper per unit, not the value of the stack.
                if type(qty)=="number" and qty>=1 and qty<=1000000 and qty==math.floor(qty)
                    and C.validPrice(unit) and unit<=1000000000000 then
                    local records=L.saleRecords[item] or {}
                    records[#records+1]={time=ts,qty=qty,price=unit}
                    L.saleRecords[item]=records
                else priceOK=false end
            end
        end
    end)
    local expireOK=parse(db[prefix.."csvExpired"],{"itemString","time"},function(item,ts)
        if ts>=cutoff and ts<=now then
            local list=L.expires[item] or {};list[#list+1]=ts;L.expires[item]=list
        end
    end)
    L.salesReady=saleOK
    L.expiryReady=expireOK
    L.priceReady=saleOK and priceOK and saleColumns and saleColumns.quantity~=nil and saleColumns.price~=nil or false
    if not saleOK then L.sales={};L.saleRecords={} end
    if not L.priceReady then L.saleRecords={} end
    if not expireOK then L.expires={} end
    for _,list in pairs(L.expires) do table.sort(list) end
    if saleOK and expireOK then
        L.status="Last saved TSM ledger";L.updated=now;return true
    end
    L.status=saleOK and "Sales available; expiry ledger unavailable" or "Ledger schema unavailable"
    return false
end
function L.rounds(item,days)
    if not L.salesReady or not L.expiryReady then return nil end
    local cutoff=math.max(C.now()-days*86400,L.sales[item] or 0)
    local rounds,previous=0,nil
    for _,ts in ipairs(L.expires[item] or {}) do
        if ts>cutoff then
            if not previous or ts-previous>=3600 then rounds=rounds+1 end
            previous=ts
        end
    end
    return rounds
end

-- Quantity-weighted median of actual sales on the active realm; only prices and
-- counts are kept in memory. Buyer and character names are never retained.
function L.saleStats(item,days)
    if not L.priceReady or not L.saleRecords[item] then return nil end
    days=math.max(1,math.min(30,math.floor(tonumber(days) or 7)))
    local cacheKey=item..":"..days
    local cached=L.statsCache[cacheKey]
    local now=C.now()
    if cached and cached.hour==math.floor(now/3600) then return cached.value end
    local list,total,amount,last={},0,0,nil
    local cutoff=now-days*86400
    for _,r in ipairs(L.saleRecords[item] or {}) do
        if r.time>cutoff and r.time<=now then
            list[#list+1]=r;total=total+r.qty;amount=amount+r.qty*r.price
            last=math.max(last or r.time,r.time)
        end
    end
    local value
    if total>0 then
        table.sort(list,function(a,b)return a.price<b.price end)
        local lower,upper=math.floor((total+1)/2),math.floor((total+2)/2)
        local running,a,b=0,nil,nil
        for _,r in ipairs(list) do
            running=running+r.qty
            if not a and running>=lower then a=r.price end
            if running>=upper then b=r.price;break end
        end
        value={median=math.floor((a+b)/2),average=math.floor(amount/total),quantity=total,
            transactions=#list,last=last,days=days,usable=#list>=3}
    end
    L.statsCache[cacheKey]={hour=math.floor(now/3600),value=value}
    return value
end

-- Compare grouped sale and expiry events, not units or individual stacks.
-- This is an outcome proxy, not a measured probability per auction.
function L.adaptive(item,days)
    if not L.priceReady or not L.expiryReady then return nil end
    days=math.max(1,math.min(30,math.floor(tonumber(days) or 7)))
    local now=C.now()
    local key=item..":"..days
    L.adaptiveCache=L.adaptiveCache or {}
    local cached=L.adaptiveCache[key]
    if cached and cached.hour==math.floor(now/3600) then return cached.value end
    local cutoff=now-days*86400
    local function count(times)
        table.sort(times)
        local n,previous=0,nil
        for _,t in ipairs(times) do
            if t>cutoff and t<=now then
                if not previous or t-previous>=3600 then n=n+1 end
                previous=t
            end
        end
        return n
    end
    local sales,expires={},{}
    for _,r in ipairs(L.saleRecords[item] or {}) do sales[#sales+1]=r.time end
    for _,t in ipairs(L.expires[item] or {}) do expires[#expires+1]=t end
    local sold,expired=count(sales),count(expires)
    local n=sold+expired
    local confidence=n>=20 and "High" or n>=8 and "Medium" or "Low"
    local ratio=(sold+3)/(n+6)
    -- Shrink toward neutral and cap influence; never inflate the market price.
    local factor=n>=5 and math.max(.65,math.min(1.15,1+(ratio-.5)*.8)) or 1
    local result={sold=sold,expired=expired,confidence=confidence,factor=factor,days=days,events=n}
    L.adaptiveCache[key]={hour=math.floor(now/3600),value=result}
    return result
end
