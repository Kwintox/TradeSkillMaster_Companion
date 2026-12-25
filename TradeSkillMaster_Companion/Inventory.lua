local _,C=...
local I={rows={},totals={}};C.inventory=I
-- Missing prices are not proof that an item is worthless.
function I.isWorthless(info, itemInfo)
    if not info or not itemInfo then return false end
    local noVendor=info.hasNoValue==true or itemInfo.vendor==0
    local noAH=itemInfo.bound==true or info.isBound==true or itemInfo.questOnly==true
    return noVendor and noAH and itemInfo.dataComplete==true and itemInfo.deGear==false
end
function I.refresh()
    local rows,totals={},{}
    for _,action in ipairs(C.actions) do totals[action]={quantity=0,value=0,unknown=0} end
    if not C_Container then I.rows=rows;I.totals=totals;return rows end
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
                else grouped[key]={link=link,bound=info.isBound,quantity=info.stackCount or 1} end
                end
            end
        end
    end
    for _,entry in pairs(grouped) do
        local ok,r=pcall(C.recommend.forItem,entry.link,entry.bound)
        if not ok then r={name=entry.link,action="Hold",reason="Data unavailable"} end
        r.quantity=entry.quantity;r.link=entry.link
        rows[#rows+1]=r
        local t=totals[r.action] or totals.Hold
        t.quantity=t.quantity+r.quantity
        if C.validPrice(r.estimated) then t.value=t.value+r.estimated*r.quantity else t.unknown=t.unknown+r.quantity end
    end
    table.sort(rows,function(a,b)
        if a.action~=b.action then return a.action<b.action end
        local av=(a.estimated or 0)*a.quantity;local bv=(b.estimated or 0)*b.quantity
        if av~=bv then return av>bv end
        return tostring(a.name)<tostring(b.name)
    end)
    I.rows=rows;I.totals=totals;I.updated=C.now()
    C.market.prune()
    return rows
end
