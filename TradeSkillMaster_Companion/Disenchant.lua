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
                -- Forever green weapons in this range yield Greater Magic Essence.
                local essenceID=info.classId==2 and level>=21 and level<=30 and 10939 or row[4]
                local rates={[item(row[2])]=row[3]*dust,[item(essenceID)]=row[5]*essence}
                if shard then rates[shard]=level>=51 and .03 or level>=21 and level<=25 and .1 or .05 end
                return rates
            elseif info.quality==3 and level>=21 and shard then
                return {[shard]=level>=56 and .99 or 1}
            elseif info.quality==4 and level>=40 then
                if level>=56 then return {[crystal]=1} end
                return {[level==40 and item(11177) or shard]=2}
            end
            return
        end
    end
end

local function baseID(itemString)
    if type(itemString)~="string" then return end
    return tonumber(itemString:match("^i:(%d+)$") or itemString:match("^i:(%d+):"))
end

local attemptedLoad=false
local function database()
    local db=_G.ForeverDB
    if not db and not attemptedLoad and C_AddOns and C_AddOns.LoadAddOn
        and not (InCombatLockdown and InCombatLockdown()) then
        attemptedLoad=true
        pcall(C_AddOns.LoadAddOn,"ForeverDB")
        db=_G.ForeverDB
    end
    if type(db)=="table" and type(db.meta)=="table" and db.meta.schema==1
        and type(db.idis)=="table" and type(db.dloot)=="table" and type(db.item)=="table" then
        return db
    end
end

local minimumSamples=12
local function integer(value,min,max)
    return type(value)=="number" and value>=min and value<=max and value==math.floor(value)
end
local function observedReference(db,id)
    local data=type(db.dis)=="table" and db.dis[id]
    if type(data)~="table" or not integer(data.n,minimumSamples,10000000)
        or type(data.r)~="table" or #data.r==0 or #data.r>10 then return end
    local yields,total={},0
    for _,row in ipairs(data.r) do
        if type(row)~="table" or not integer(row[1],1,1000000000) or not integer(row[2],1,10000)
            or not integer(row[3],100,2000) then return end
        local material=item(row[1])
        if not materials[material] or yields[material] then return end
        yields[material]=row[2]*row[3]/1000000
        total=total+row[2]
    end
    -- The covered outcomes should account for at least one drop per cast.
    if total>=9995 and total<=10005 then return yields,data.n end
end

local function matches(metadata,info)
    return type(metadata)=="table" and metadata[2]==info.quality and metadata[4]==info.itemLevel
        and metadata[5]==info.classId and (info.subClassId==nil or metadata[6]==info.subClassId)
end
local function lootReference(db,id,info,fallback)
    if not fallback or not matches(db.item[id],info) then return end
    local lootID=db.idis[id]
    local rows=db.dloot[lootID]
    if type(rows)~="table" or #rows==0 or #rows>10 then return end
    local yields,total={},0
    for _,row in ipairs(rows) do
        if type(row)~="table" or not integer(row[1],1,1000000000) or not integer(row[2],1,10000)
            or not integer(row[3],1,20) or not integer(row[4],row[3],20) then return end
        local material=item(row[1])
        if not materials[material] or yields[material] then return end
        if fallback[material] then
            yields[material]=row[2]*(row[3]+row[4])/20000
        elseif row[2]>100 then
            return -- Some templates come from Classic and disagree with Forever.
        end
        total=total+row[2]
    end
    if total~=10000 then return end
    for material in pairs(fallback) do if not yields[material] then return end end
    return yields,lootID
end

local observed={}
local function groupForLoot(db,lootID,yields,currentID)
    local result={samples=0,materials={},items=0}
    local seen={}
    for observedItem,group in pairs(observed) do
        local id=baseID(observedItem)
        if id and db.idis[id]==lootID then
            local metadata=db.item[id]
            local valid=type(metadata)=="table" and metadata[6]~=19
            if valid then
                local info={quality=metadata[2],itemLevel=metadata[4],classId=metadata[5]}
                valid=lootReference(db,id,info,baseline(info))~=nil
            end
            for material in pairs(group.materials) do
                if not yields[material] then valid=false;break end
            end
            if valid then
                if id~=currentID and not seen[id] then result.items=result.items+1 end
                seen[id]=true
                result.samples=result.samples+group.samples
                for mat,quantity in pairs(group.materials) do
                    result.materials[mat]=(result.materials[mat] or 0)+quantity
                end
            end
        end
    end
    return result
end
local recordCount=0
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
    local id=baseID(itemString)
    local history=observed[itemString]
    local exactSamples=history and history.samples or 0
    local db=id and database()
    local yields,lootID,providerSamples,source
    if info.subClassId~=19 or info.classId~=2 then
        yields=baseline(info)
        if yields then source="Forever item bracket" end
    end
    if db and matches(db.item[id],info) then
        local community,count=observedReference(db,id)
        if community then
            yields,providerSamples,source=community,count,"ForeverDB.net observed drops"
        else
            local reference,referenceID=lootReference(db,id,info,yields)
            if reference then yields,lootID,source=reference,referenceID,"ForeverDB.net loot table" end
        end
    end
    local cohort=lootID and recordCount>=minimumSamples and groupForLoot(db,lootID,yields,id)
    local pooled=cohort and cohort.items>0 and cohort.samples>=minimumSamples and cohort.samples>exactSamples
    if pooled then history=cohort end
    local samples=history and history.samples or 0
    local applied=samples>=minimumSamples
    if applied then
        local prior=yields and 20 or 0
        local combined={}
        for mat,amount in pairs(yields or {}) do combined[mat]=amount*prior end
        for mat,amount in pairs(history.materials) do combined[mat]=(combined[mat] or 0)+amount end
        for mat,amount in pairs(combined) do combined[mat]=amount/(prior+samples) end
        yields=combined
        source=source or "Your recorded drops"
    end
    if not yields then return end
    local gross=0
    for mat,amount in pairs(yields) do
        local price=materialPrice(mat)
        if not C.validPrice(price) then return end
        gross=gross+price*amount
    end
    local net=math.floor(gross*(1-C.db.settings.ahCut/100))
    if net>0 then return {gross=gross,net=net,samples=applied and samples or 0,pooled=pooled,source=source,providerSamples=providerSamples} end
end
