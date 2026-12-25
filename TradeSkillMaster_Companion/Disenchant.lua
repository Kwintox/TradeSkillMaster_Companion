local _,C=...
local D={}
C.disenchant=D

-- Independent conservative model based on publicly documented Forever drop
-- ranges. We use minimum quantities within each outcome, weighted by its
-- chance; rare crystal rolls and ambiguous low-level rare gear are omitted.
-- Sources and model limitations are documented in the README.
-- Upper item level, dust ID, minimum dust, essence ID, minimum essence, shard ID.
local brackets={
    {15,10940,1,10938,1},
    {20,10940,2,10939,1,10978},
    {25,10940,4,10998,1,10978},
    {30,11083,1,11082,1,11084},
    {35,11083,2,11134,1,11138},
    {40,11137,1,11135,1,11139},
    {45,11137,2,11174,1,11177},
    {50,11176,1,11175,1,11178},
    {55,11176,2,16202,1,14343},
    {60,16204,1,16203,1,14344},
    {99,16204,2,16203,2,14344},
}
local function item(id) return "i:"..id end
local crystal=item(20725)
local materials={[crystal]=true}
for _,row in ipairs(brackets) do
    materials[item(row[2])]=true
    materials[item(row[4])]=true
    if row[6] then materials[item(row[6])]=true end
end
local function baseline(info)
    local level=info.itemLevel
    if type(level)~="number" or level<5 or level>99 then return end
    for _,row in ipairs(brackets) do
        if level<=row[1] then
            local shard=row[6] and item(row[6])
            if info.quality==2 then
                local likely=level<=15 and .8 or .75
                local secondary=level>=21 and level<=25 and .15 or .2
                local dust,essence=likely,secondary
                if info.classId==2 then dust,essence=secondary,likely end
                local rates={[item(row[2])]=row[3]*dust,[item(row[4])]=row[5]*essence}
                if shard then rates[shard]=level>=51 and .03 or level>=21 and level<=25 and .1 or .05 end
                return rates
            elseif info.quality==3 and level>=20 and shard then
                return {[shard]=level>=56 and .99 or 1}
            elseif info.quality==4 and level>=40 then
                if level>=56 then return {[crystal]=1} end
                return {[level==40 and item(11177) or shard]=2}
            end
            return
        end
    end
end

local observed={}
local recordCount=0
local minimumSamples=12
function D.refresh()
    observed={};recordCount=0
    local db=_G.TradeSkillMasterDB
    local history=type(db)=="table" and db["g@ @internalData@destroyingHistory"]
    local entries=type(history)=="table" and history[13262]
    if type(entries)~="table" then return end
    local now=C.now()
    for i=math.max(1,#entries-99),#entries do
        local entry=entries[i]
        if type(entry)=="table" and type(entry.item)=="string" and entry.item:match("^i:%d+")
            and type(entry.time)=="number" and entry.time>=now-60*86400 and entry.time<=now
            and type(entry.result)=="table" and next(entry.result) then
            local valid=true
            for mat,quantity in pairs(entry.result) do
                if not materials[mat] or type(quantity)~="number" or quantity<1 or quantity>20
                    or quantity~=math.floor(quantity) then valid=false;break end
            end
            if valid then
                local group=observed[entry.item] or {samples=0,materials={}}
                group.samples=group.samples+1
                for mat,quantity in pairs(entry.result) do
                    group.materials[mat]=(group.materials[mat] or 0)+quantity
                end
                observed[entry.item]=group
                recordCount=recordCount+1
            end
        end
    end
end
function D.historyCount() return recordCount end

local function materialPrice(material)
    local price=C.market.get(material,true)
    if C.validPrice(price.resale) then return price.resale end
    local personal=price.personal
    if C.db.settings.usePersonalSales and personal and personal.usable
        and personal.last and C.now()-personal.last<=2*86400 then return personal.median end
end

function D.estimate(itemString,info)
    if not info.deGear or info.questOnly or (info.bound~=false and not info.deLocal) then return end
    local yields=baseline(info)
    local history=observed[itemString]
    local samples=history and history.samples or 0
    local applied=samples>=minimumSamples
    if applied then
        local prior=yields and 20 or 0
        local combined={}
        for mat,amount in pairs(yields or {}) do combined[mat]=amount*prior end
        for mat,amount in pairs(history.materials) do combined[mat]=(combined[mat] or 0)+amount end
        for mat,amount in pairs(combined) do combined[mat]=amount/(prior+samples) end
        yields=combined
    end
    if not yields then return end
    local gross=0
    for mat,amount in pairs(yields) do
        local price=materialPrice(mat)
        if not C.validPrice(price) then return end
        gross=gross+price*amount
    end
    local net=math.floor(gross*(1-C.db.settings.ahCut/100))
    if net>0 then return {gross=gross,net=net,samples=applied and samples or 0} end
end
