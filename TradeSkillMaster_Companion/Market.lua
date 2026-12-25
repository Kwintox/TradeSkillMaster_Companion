local _, C=...
local M={};C.market=M
local WINDOW=86400
local function minValid(...)
    local best
    for i=1,select("#",...) do local v=select(i,...);if C.validPrice(v) then best=math.min(best or v,v) end end
    return best
end
local function median(samples,now)
    local values,first,last={},nil,nil
    for _,s in pairs(samples or {}) do
        if type(s)=="table" and type(s.time)=="number" and s.time<=now and s.time>now-WINDOW and C.validPrice(s.price) then
            values[#values+1]=s.price;first=math.min(first or s.time,s.time);last=math.max(last or s.time,s.time)
        end
    end
    local n=#values
    if n<3 or last-first<7200 or now-last>21600 then return nil,n end
    table.sort(values);local a=math.floor(n/2)
    return math.floor(n%2==1 and values[a+1] or (values[a]+values[a+1])/2),n
end
M.median=median
local liveLimit=500
local liveCounts={}
local lastPrunedHour
local function pruneHistory(history,now,limit,keep)
    for realm,items in pairs(history) do
        if type(items)~="table" then history[realm]=nil
        else
            local candidates={}
            for item,record in pairs(items) do
                if type(record)~="table" or type(record.samples)~="table" or type(record.lastSeen)~="number" or record.lastSeen<=now-keep then
                    items[item]=nil
                else
                    for bucket,s in pairs(record.samples) do
                        if type(s)~="table" or type(s.time)~="number" or s.time<=now-WINDOW or s.time>now then record.samples[bucket]=nil end
                    end
                    candidates[#candidates+1]={item=item,time=record.lastSeen}
                end
            end
            if #candidates>limit then
                table.sort(candidates,function(a,b)return a.time>b.time end)
                for i=limit+1,#candidates do items[candidates[i].item]=nil end
            end
            if not next(items) then history[realm]=nil end
        end
    end
end
function M.prune()
    local now=C.now()
    pruneHistory(C.db.observations,now,2000,7*WINDOW)
    if type(C.db.liveHistory)=="table" then pruneHistory(C.db.liveHistory,now,liveLimit,WINDOW) end
    liveCounts={}
    lastPrunedHour=math.floor(now/3600)
end

function M.recordSearch(prices)
    if C.readOnly or not C.db or not next(prices) then return end
    local _,key=C.realm()
    if not key then return end
    local now=C.now()
    local hour=math.floor(now/3600)
    if lastPrunedHour~=hour then M.prune() end
    if type(C.db.liveHistory)~="table" then C.db.liveHistory={} end
    local items=C.db.liveHistory[key]
    if type(items)~="table" then items={};C.db.liveHistory[key]=items end
    local count=liveCounts[key]
    if count==nil then
        count=0
        for _ in pairs(items) do count=count+1 end
    end
    for item,price in pairs(prices) do
        if C.validPrice(price) then
            local record=items[item]
            if not record and count<liveLimit then
                record={samples={}}
                items[item]=record
                count=count+1
            end
            if record then
                record.samples[hour]={time=now,price=price}
                record.lastSeen=now
            end
        end
    end
    liveCounts[key]=count
end

local function searchSamples(item)
    local _,key=C.realm()
    local history=C.db.liveHistory
    local items=key and type(history)=="table" and history[key]
    local record=type(items)=="table" and items[item]
    return type(record)=="table" and record.samples or nil
end

function M.searchStatus()
    local _,key=C.realm()
    local history=C.db.liveHistory
    local items=key and type(history)=="table" and history[key]
    local count,now=0,C.now()
    if type(items)=="table" then
        for _,record in pairs(items) do
            if type(record)=="table" and type(record.lastSeen)=="number"
                and record.lastSeen>now-WINDOW and record.lastSeen<=now then count=count+1 end
        end
    end
    if count==0 then return "Waiting for completed AH searches" end
    return count..(count==1 and " item" or " items").." logged from AH searches"
end

function M.observe(item,buyout,recent,count,includeTrend)
    if C.readOnly or not C.validPrice(buyout) then return nil,0 end
    local _,key=C.realm();if not key then return nil,0 end
    local now=C.now()
    local all=C.db.observations
    if type(all[key])~="table" then all[key]={} end
    local r=all[key][item]
    if type(r)~="table" or type(r.samples)~="table" then r={samples={}};all[key][item]=r end
    local fingerprint=tostring(buyout)..":"..tostring(recent)..":"..tostring(count)
    -- Same price fingerprint is NOT proof of a new provider snapshot.
    -- Do not count it repeatedly after reloads or when hovering.
    if r.fingerprint~=fingerprint then
        r.fingerprint=fingerprint
        r.samples[math.floor(now/3600)]={time=now,price=buyout}
    end
    r.lastSeen=now
    local middle,n=median(r.samples,now)
    return middle,n,includeTrend and M.trend(r.samples,now) or nil
end
function M.trend(samples,now)
    local byTime={}
    for _,s in pairs(samples or {}) do
        if type(s)=="table" and type(s.time)=="number" and s.time<=now and s.time>now-WINDOW and C.validPrice(s.price) then
            local prior=byTime[s.time]
            if prior==nil then byTime[s.time]=s
            elseif prior and prior.price~=s.price then byTime[s.time]=false end
        end
    end
    local list={}
    for _,s in pairs(byTime) do if s then list[#list+1]=s end end
    table.sort(list,function(a,b)return a.time<b.time end)
    local n=#list
    if n<3 or list[n].time-list[1].time<7200 or now-list[n].time>21600 then return nil end

    local last,middle,start=list[n],list[n-1],list[n-2]
    local low,high=list[1].price,list[1].price
    local earlierHigh,earlierHighAt,reference,topRecent
    for _,s in ipairs(list) do
        low=math.min(low,s.price);high=math.max(high,s.price)
        if s.time<start.time and s.price>last.price then
            if not earlierHigh or s.price>=earlierHigh then earlierHigh,earlierHighAt=s.price,s.time end
            if now-s.time<=43200 then
                if not topRecent or s.price>=topRecent then
                    reference,topRecent=topRecent,s.price
                elseif not reference or s.price>reference then
                    reference=s.price
                end
            end
        end
    end
    local mid=median(list,now)
    local span=last.time-start.time
    local change=(last.price/start.price-1)*100
    return {change=(last.price/list[1].price-1)*100,spread=(high-low)/mid*100,
        low=low,high=high,samples=n,dip=(1-last.price/mid)*100,
        recentChange=change,recentSpan=span,recentStart=start.price,lastAt=last.time,
        earlierHigh=earlierHigh,earlierHighAt=earlierHighAt,reference=reference,
        rebounding=last.price*100>=start.price*105 and span>=3600 and span<=21600 and now-last.time<=10800
            and start.price<middle.price and middle.price<last.price}
end
local function realmFeed()
    local _,key=C.realm()
    local realms=C.feed and C.feed.schema==1 and C.feed.realms
    return type(realms)=="table" and realms[key] or nil
end
local function feedSummary(now)
    local count,latest=0,nil
    local snapshots=realmFeed()
    local seen={}
    for _,snap in pairs(type(snapshots)=="table" and snapshots or {}) do
        if type(snap)=="table" and type(snap.time)=="number" and snap.time>now-WINDOW
            and snap.time<=now and type(snap.prices)=="table" and not seen[snap.time] then
            seen[snap.time]=true
            count=count+1
            latest=math.max(latest or snap.time,snap.time)
        end
    end
    return count,latest
end
function M.feedStatus()
    local now=C.now()
    local count,latest=feedSummary(now)
    if not latest then
        return C.marketFeedLoaded and "Waiting for snapshots for this auction house" or "Collector feed not loaded"
    end
    return string.format("%d verified · latest %.1fh ago",count,(now-latest)/3600)
end
function M.tsmStatus()
    if not C.bridge.ready() then return "TSM unavailable" end
    local now=C.now()
    local _,snapshot=feedSummary(now)
    local label,stamp="TSM market snapshot",snapshot
    if not stamp then label,stamp="TSM prices read",M.lastTSMRead end
    if not stamp then label,stamp="TSM ledger read",C.ledger.updated end
    if not stamp or stamp>now then return "Waiting for TSM data" end
    local elapsed=now-stamp
    local suffix
    if elapsed<60 then suffix="just now"
    elseif elapsed<3600 then suffix=math.floor(elapsed/60).."m ago"
    elseif elapsed<86400 then suffix=math.floor(elapsed/3600).."h "..math.floor(elapsed%3600/60).."m ago"
    else suffix=math.floor(elapsed/86400).."d ago" end
    return label.." · "..suffix
end
function M.provider(item)
    local now=C.now()
    local snapshots=realmFeed()
    if type(snapshots)~="table" then return nil,nil,nil,0 end
    local latest,price,samples,itemStamp=nil,nil,{},nil
    for _,snapshot in pairs(snapshots) do
        if type(snapshot)=="table" and type(snapshot.time)=="number" and snapshot.time<=now
            and snapshot.time>now-WINDOW and type(snapshot.prices)=="table" then
            local v=snapshot.prices[item]
            if C.validPrice(v) then
                samples[#samples+1]={time=snapshot.time,price=v}
                itemStamp=math.max(itemStamp or snapshot.time,snapshot.time)
            end
            if not latest or snapshot.time>latest then latest=snapshot.time;price=C.validPrice(v) and v or nil end
        end
    end
    local day,n=median(samples,now)
    return price,latest,day,n,M.trend(samples,now),itemStamp
end
function M.get(item,skipObservation)
    local b=C.bridge
    local buy=b.price("dbminbuyout",item)
    local recent=b.price("dbrecent",item)
    local market=b.price("dbmarket",item)
    local region=b.price("dbregionsaleavg",item)
    local count=b.price("dbnumauctions",item)
    if C.validPrice(buy) or C.validPrice(recent) then M.lastTSMRead=C.now() end
    local provider,stamp,day,n,trend,itemStamp=M.provider(item)
    local searchTrend,searchCount
    if not skipObservation then
        local samples=searchSamples(item)
        if samples then
            searchTrend=M.trend(samples,C.now())
            local _,count=median(samples,C.now())
            searchCount=count
        end
    end
    local trendSource=trend and "provider"
    if searchTrend and (not trend or searchTrend.lastAt>=trend.lastAt) then
        trend,trendSource=searchTrend,"search"
    end
    local observed,obsCount,localTrend=nil,0,nil
    if not skipObservation then observed,obsCount,localTrend=M.observe(item,buy,recent,count,not trend) end
    local fresh=stamp and C.now()-stamp<=C.db.settings.maxPriceAgeHours*3600 and C.validPrice(provider) or false
    local resale
    if fresh then
        resale=minValid(provider,buy,recent,market,region)
    elseif C.validPrice(buy) then
        resale=minValid(buy,recent,market,region)
    end
    local personal=C.ledger and C.ledger.saleStats(item,C.db.settings.personalSaleDays)
    local personalApplied=false
    if resale and C.db.settings.usePersonalSales and personal and personal.usable and personal.median<resale then
        resale=personal.median;personalApplied=true
    end
    -- A deal may remove a cheap listing. Keep historical references separate
    -- from the listing floor so the caller can evaluate the remaining market.
    local saleReference=skipObservation and minValid(recent,market,region)
    if saleReference and C.db.settings.usePersonalSales and personal and personal.usable then
        saleReference=math.min(saleReference,personal.median)
    end
    local afterCut=1-C.db.settings.ahCut/100
    local net=resale and math.floor(resale*afterCut) or nil
    return { saleReference=saleReference, listingFloor=minValid(buy,fresh and provider), minbuyout=fresh and provider or buy or provider,recent=recent,resale=resale,net=net,
        listingNet=C.validPrice(buy) and math.floor(buy*afterCut) or nil,
        recentNet=C.validPrice(recent) and math.floor(recent*afterCut) or nil,
        day=day or observed,samples=day and n or (observed and obsCount or math.max(n or 0,obsCount or 0)),
        verifiedDay=day~=nil, verified=fresh==true, stamp=stamp,
        providerNet=fresh and math.floor(provider*afterCut) or nil,
        source=fresh and "Provider snapshot" or "TSM observation (age unknown)", rate=b.regionRate(item),
        trend=trend,trendSource=trendSource,searchSamples=searchCount or 0,
        localTrend=localTrend,verifiedSamples=n or 0,localSamples=obsCount or 0,
        verifiedItemStamp=itemStamp,
        auctionCount=count,personal=personal,personalApplied=personalApplied }
end
