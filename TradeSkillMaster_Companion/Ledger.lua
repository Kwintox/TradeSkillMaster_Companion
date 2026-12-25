local _,C=...
local L={status="Not loaded",sales={},expires={}}; C.ledger=L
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
                if item and ts and ts>0 then consume(item,ts,columns.source and row[columns.source]) else valid=false end
            else valid=false end
        end
    end
    return not first and valid
end
function L.refresh()
    local realm=C.realm();local db=_G.TradeSkillMasterDB;L.sales={};L.expires={};L.updated=nil
    if not realm or type(db)~="table" then L.status="TSM ledger unavailable";return false end
    local prefix="r@"..realm.."@internalData@"
    local now=C.now();local cutoff=now-180*86400
    local saleOK=parse(db[prefix.."csvSales"],{"itemString","time","source"},function(item,ts,source)
        if source=="Auction" and ts>=cutoff and ts<=now then L.sales[item]=math.max(L.sales[item] or 0,ts) end
    end)
    local expireOK=parse(db[prefix.."csvExpired"],{"itemString","time"},function(item,ts)
        if ts>=cutoff and ts<=now then
            local list=L.expires[item] or {};list[#list+1]=ts;L.expires[item]=list
        end
    end)
    if not saleOK or not expireOK then
        L.sales={};L.expires={};L.status="Ledger schema unavailable";return false
    end
    for _,list in pairs(L.expires) do table.sort(list) end
    L.status="Last saved TSM ledger";L.updated=now;return true
end
function L.rounds(item,days)
    if not L.updated then return nil end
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
