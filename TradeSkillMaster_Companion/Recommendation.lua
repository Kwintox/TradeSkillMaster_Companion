local _,C=...
local R={};C.recommend=R
function R.decide(x,s)
    if type(x.quality)~="number" or x.bound==nil then return "Hold","Item data incomplete" end
    if x.questOnly then return "Hold","Quest-only item" end
    local vendor=C.validPrice(x.vendor) and x.vendor or 0
    local de=C.validPrice(x.de) and x.de or 0
    local alternative,value,reason=nil,0,nil
    if vendor>0 then alternative,value,reason="Vendor",vendor,"Immediate merchant return" end
    if de>0 and (vendor==0 or de>=vendor+math.max(s.minExtraCopper,vendor*s.minDEMargin/100)) then
        alternative,value,reason="Disenchant",de,x.deLocal and "Estimated net materials" or "Estimated materials; use an enchanter"
    end
    if x.bound then
        if alternative=="Vendor" and x.deUnknown then return "Hold","Bound item; DE value uncertain" end
        return alternative or "Hold",reason or "Bound; no reliable sale option"
    end
    if not C.validPrice(x.ah) then
        if x.quality==0 and alternative=="Vendor" then return "Vendor","Poor quality; merchant return" end
        return "Hold","No current AH estimate"
    end
    local rounds=x.rounds or 0
    local rateFactor=1
    if type(x.rate)=="number" and x.rate<0.05 then rateFactor=.55
    elseif type(x.rate)=="number" and x.rate<0.20 then rateFactor=.8 end
    local factor=s.useAdaptiveSales and x.adaptive and x.adaptive.factor or 1
    local score=math.min(x.ah,x.ah*rateFactor*factor*s.expiryWeights[math.min(rounds+1,6)]/100)
    local margin=value>0 and math.max(s.minExtraCopper,value*s.minAHMargin/100) or 0
    local threshold=value+margin
    -- The lowest listing and TSM's filtered recent value describe the same
    -- snapshot. Agreement helps compare proceeds, but does not prove a trend.
    local quotesSupportAlternative=alternative and C.validPrice(x.listingNet) and C.validPrice(x.recentNet)
        and x.listingNet<=threshold and x.recentNet<=threshold
    if score>threshold then
        if x.blocked then return "Hold",x.blocked end
        if not alternative and (rounds>=3 or (type(x.rate)=="number" and x.rate<.05)) then
            return "Hold","Low demand; no reliable fallback"
        end
        return "AH",factor>1 and "Personal sales support AH" or (rounds>0 and "AH still best after expires" or "Best risk-adjusted return")
    end
    local trend=x.trend
    if alternative and x.trendVerified and trend and trend.rebounding and rounds<3 then
        local ownSale=C.validPrice(x.ownSaleGross) and x.ownSaleGross or 0
        local reference=math.max(ownSale,trend.reference or 0)
        local hasDemand=ownSale>0 or (type(x.rate)=="number" and x.rate>=.1)
        if hasDemand and reference*(1-s.ahCut/100)>threshold
            and trend.recentStart<=(1-s.holdDip/100)*reference then
            return "Hold","Recent rebound may overtake the alternative"
        end
    end
    if not x.verified and not s.allowUnverifiedLiquidation and not quotesSupportAlternative then
        return "Hold","Current AH value needs confirmation"
    end
    if alternative=="Vendor" and x.deUnknown then return "Hold","Disenchant value uncertain" end
    if C.validPrice(x.providerNet) and x.providerNet*rateFactor*s.expiryWeights[math.min(rounds+1,6)]/100>threshold then
        return "Hold","Current buyout exceeds conservative estimate"
    end
    if not alternative then return "Hold","No reliable alternative" end
    if quotesSupportAlternative then
        if math.max(x.listingNet,x.recentNet)>value then return alternative,"AH premium below your minimum" end
        return alternative,alternative=="Vendor" and "Vendor pays more after AH fees" or "Materials beat gear after AH fees"
    end
    if rounds>0 then return alternative,"AH discounted after "..rounds.." expiry round(s)" end
    if factor<1 then return alternative,"Personal sale history discounts AH" end
    return alternative,reason
end
function R.forItem(link,bound)
    local item=C.bridge.item(link)
    if not item then return {action="Hold",reason="Item unavailable"} end
    local info=C.bridge.itemInfo(link,bound)
    local price=(info.bound==true or info.questOnly) and {} or C.market.get(item)
    local rounds=C.ledger.rounds(item,C.db.settings.expiryDays)
    local adaptive=C.ledger.adaptive(item,C.db.settings.personalSaleDays)
    local estimate=C.disenchant.estimate(item,info)
    local de=estimate and estimate.net
    local deUnknown=info.deGear and (info.bound==false or info.deLocal) and not de
    local blocked
    local floor=C.bridge.price("auctioningopmin",item)
    if C.validPrice(floor) and C.validPrice(price.minbuyout) and price.minbuyout<floor then
        blocked="Below TSM minimum (check posting scan)"
    end
    local ownSale
    local trendVerified=price.verified or price.trendSource=="search"
    if C.db.settings.usePersonalSales and trendVerified and price.trend and price.trend.rebounding then
        ownSale=C.ledger.saleStats(item,1)
    end
    local action,reason=R.decide({quality=info.quality,bound=info.bound,questOnly=info.questOnly,vendor=info.vendor,de=de,deLocal=info.deLocal,
        adaptive=adaptive,deUnknown=deUnknown,ah=price.net,rate=price.rate,rounds=rounds,trend=price.trend,trendVerified=trendVerified,
        verified=price.verified,providerNet=price.providerNet,blocked=blocked,
        listingNet=price.listingNet,recentNet=price.recentNet,ownSaleGross=ownSale and ownSale.usable and ownSale.median},C.db.settings)
    return {item=item,name=info.name or link,action=action,reason=reason,price=price,vendor=info.vendor,de=de,
        adaptive=adaptive,deUnknown=deUnknown,deEstimate=estimate,rounds=rounds,estimated=action=="AH" and price.net or action=="Disenchant" and de
            or action=="Vendor" and info.vendor or nil}
end
