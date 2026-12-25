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
                if type(item)=="string" and item~="" and ts and ts>0 and ts<math.huge then consume(item,ts,columns.source and row[columns.source],row,columns) else valid=false end
            else valid=false end
        end
    end
    return not first and valid,columns
end
function L.refresh()
    C.disenchant.refresh()
    local realm=C.realm();local db=_G.TradeSkillMasterDB;L.sales={};L.expires={};L.saleRecords={};L.statsCache={};L.adaptiveCache={};L.profit=nil;L.updated=nil;L.salesReady=false;L.expiryReady=false;L.priceReady=false;L.previousGross=nil
    if not realm or type(db)~="table" then L.status="TSM ledger unavailable";return false end
    local prefix="r@"..realm.."@internalData@"
    local now=C.now();local cutoff=now-180*86400;local recent=now-30*86400
    local previous=now-60*86400
    local previousGross,previousOK=0,true
    local priceOK=true
    local saleOK,saleColumns=parse(db[prefix.."csvSales"],{"itemString","time","source"},function(item,ts,source,row,columns)
        if source=="Auction" and ts>=cutoff and ts<=now then
            L.sales[item]=math.max(L.sales[item] or 0,ts)
            if ts>=previous then
                local qty=columns.quantity and tonumber(row[columns.quantity])
                local unit=columns.price and tonumber(row[columns.price])
                -- The TSM CSV stores copper per unit, not the value of the stack.
                if type(qty)=="number" and qty>=1 and qty<=1000000 and qty==math.floor(qty)
                    and C.validPrice(unit) and unit<=1000000000000 then
                    if ts>=recent then
                        local records=L.saleRecords[item] or {}
                        records[#records+1]={time=ts,qty=qty,price=unit}
                        L.saleRecords[item]=records
                    else
                        previousGross=previousGross+qty*unit
                    end
                elseif ts>=recent then priceOK=false
                else previousOK=false end
            end
        end
    end)
    local expireOK=parse(db[prefix.."csvExpired"],{"itemString","time"},function(item,ts)
        if ts>=cutoff and ts<=now then
            local list=L.expires[item] or {};list[#list+1]=ts;L.expires[item]=list
        end
    end)
    local transactions={}
    local function collect(kind)
        local valid=true
        local ok=parse(db[prefix..(kind=="buy" and "csvBuys" or "csvSales")],{"itemString","time","source","quantity","price"},function(item,ts,source,row,columns)
            if source=="Auction" and ts>=cutoff and ts<=now then
                local qty,price=tonumber(row[columns.quantity]),tonumber(row[columns.price])
                if qty and qty>=1 and qty<=1000000 and qty==math.floor(qty) and C.validPrice(price) and price<=10^12 then
                    transactions[#transactions+1]={item=item,time=ts,kind=kind,qty=qty,price=price}
                else valid=false end
            end
        end)
        return ok and valid
    end
    if C.db and collect("buy") and collect("sell") then L.profit=L.matchProfit(transactions,recent,C.db.settings.ahCut) end
    L.salesReady=saleOK
    L.expiryReady=expireOK
    L.priceReady=saleOK and priceOK and saleColumns and saleColumns.quantity~=nil and saleColumns.price~=nil or false
    if L.priceReady and previousOK and previousGross>0 then L.previousGross=previousGross end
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
-- Sales totals are available even if no purchase history can be read.
function L.salesSummary()
    local total,ranked=nil,{}
    if L.priceReady then
        total={gross=0,net=0,quantity=0}
        local afterCut=1-C.db.settings.ahCut/100
        for item,records in pairs(L.saleRecords) do
            local gross=0
            for _,r in ipairs(records) do
                total.quantity=total.quantity+r.qty
                gross=gross+r.qty*r.price
            end
            total.gross=total.gross+gross
            ranked[#ranked+1]={item=item,net=gross*afterCut}
        end
        total.net=total.gross*afterCut
        if L.previousGross then
            total.previousNet=L.previousGross*afterCut
            total.change=(total.gross/L.previousGross-1)*100
        end
        table.sort(ranked,function(a,b)
            if a.net==b.net then return a.item<b.item end
            return a.net>b.net
        end)
    end
    return total,ranked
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

-- FIFO accounting estimate, not proof of physical item provenance.
function L.matchProfit(transactions,cutoff,cut)
    local list={}
    for i,r in ipairs(transactions) do list[i]=r end
    table.sort(list,function(a,b)
        if a.time~=b.time then return a.time<b.time end
        if a.kind~=b.kind then return a.kind=="sell" end
        if a.item~=b.item then return a.item<b.item end
        if a.price~=b.price then return a.price<b.price end
        return a.qty<b.qty
    end)
    local queues={}
    local result={gross=0,net=0,matchedNet=0,cost=0,profit=0,matched=0,unmatched=0,items={}}
    for _,r in ipairs(list) do
        local q=queues[r.item]
        if not q then q={head=1,lots={}};queues[r.item]=q end
        if r.kind=="buy" then q.lots[#q.lots+1]={qty=r.qty,price=r.price,time=r.time}
        else
            local left=r.qty
            local recent=r.time>=cutoff
            local item=result.items[r.item]
            if recent then
                if not item then item={matched=0,unmatched=0,profit=0};result.items[r.item]=item end
                result.gross=result.gross+r.price*r.qty
                result.net=result.net+r.price*r.qty*(1-cut/100)
            end
            while left>0 and q.head<=#q.lots do
                local lot=q.lots[q.head]
                if lot.time>=r.time then break end
                local qty=math.min(left,lot.qty)
                left=left-qty;lot.qty=lot.qty-qty
                if recent then
                    local cost=qty*lot.price
                    local proceeds=qty*r.price*(1-cut/100)
                    result.matched=result.matched+qty;result.cost=result.cost+cost
                    result.matchedNet=result.matchedNet+proceeds
                    item.matched=item.matched+qty;item.profit=item.profit+proceeds-cost
                end
                if lot.qty==0 then q.head=q.head+1 end
            end
            if recent then result.unmatched=result.unmatched+left;item.unmatched=item.unmatched+left end
        end
    end
    result.profit=result.matchedNet-result.cost
    return result
end
