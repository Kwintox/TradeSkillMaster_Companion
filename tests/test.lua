local C={}
local root="TradeSkillMaster_Companion/"
local function load(name) return assert(loadfile(root..name..".lua"))("TradeSkillMaster_Companion",C) end
for _,name in ipairs({"Core","MarketFeed","TSMBridge","Ledger","Market","Disenchant","Recommendation","Deals","Inventory"}) do load(name) end
for _,name in ipairs({"UI","Tooltip","Events"}) do assert(loadfile(root..name..".lua")) end
local now=1800000000
GetServerTime=function() return now end
GetRealmName=function() return "Normal" end
UnitFactionGroup=function() return "Horde" end
C.loadDB()
local tests=0
local function eq(actual,expected,label)
    tests=tests+1
    assert(actual==expected,(label or "assertion")..": expected "..tostring(expected)..", got "..tostring(actual))
end
local copperIcon=[[|TInterface\MoneyFrame\UI-CopperIcon:0|t]]
local silverIcon=[[|TInterface\MoneyFrame\UI-SilverIcon:0|t]]
local goldIcon=[[|TInterface\MoneyFrame\UI-GoldIcon:0|t]]
eq(C.money(0),"0"..copperIcon,"zero uses the copper icon")
eq(C.money(20304),"2"..goldIcon.." 03"..silverIcon.." 04"..copperIcon,"copper amount shows native denomination icons")
eq(C.money(nil),"—","missing price remains unknown")
eq(C.trendPercentage(-2.8),"|cffff6b6b-2.8%|r","small drop is red")
eq(C.trendPercentage(2.8),"|cff52dea3+2.8%|r","small rise is green")
eq(C.trendPercentage(-0.02),"0.0%","rounded zero has no color")
local s=C.db.settings
local function decide(overrides)
    local x={quality=1,bound=false,vendor=400,de=nil,ah=1000,rate=.8,rounds=0,verified=true}
    for k,v in pairs(overrides) do x[k]=v end
    return C.recommend.decide(x,s)
end
eq(decide({}),"AH","healthy market")
eq(decide({rounds=4}),"Vendor","expires switch AH to merchant")
eq(decide({rounds=3,de=700}),"Disenchant","expires switch AH to DE")
eq(decide({rounds=4,verified=false}),"Hold","do not liquidate stale value")
eq(decide({ah=50,providerNet=2000}),"Hold","no liquidation on inconsistent sources")
eq(decide({day=2000,buyout=600,verifiedDay=true}),"AH","past high cannot block a viable auction")
eq(decide({bound=true,de=700}),"Disenchant","bound with DE")
eq(decide({bound=true}),"Vendor","bound merchant")
eq(decide({bound=true,deUnknown=true}),"Hold","unknown DE")
eq(decide({blocked="TSM minimum"}),"Hold","operation floor")
eq(decide({rate=0,ah=800}),"Vendor","zero sale rate discounted")
eq(decide({quality=0,ah=0}),"Vendor","grey merchant")
eq(decide({vendor=6112,ah=5795,listingNet=5823,recentNet=5833,verified=false}),"Vendor",
    "cleaver's AH proceeds are below the vendor payout even without a verified timestamp")
eq(decide({vendor=400,de=700,ah=400,listingNet=650,recentNet=660,verified=false}),"Disenchant",
    "both listing signals support the higher DE payout")
eq(decide({vendor=400,ah=450,listingNet=450,recentNet=460,verified=false}),"Vendor",
    "AH premium smaller than the configured margin favors the vendor")
eq(decide({vendor=400,ah=365,listingNet=370,recentNet=1200,verified=false}),"Hold",
    "one cheap listing with a higher recent value is insufficient")
eq(decide({vendor=400,ah=365,listingNet=370,verified=false}),"Hold",
    "missing recent price cannot corroborate the cheap listing")
local function snapshots(prices,hours)
    local list={}
    for i,price in ipairs(prices) do
        list[i]={time=now-hours[i]*3600,price=price}
    end
    return C.market.trend(list,now)
end
local rebound=snapshots({750,700,330,350,380},{4,3,2,1,0})
local falling=snapshots({750,700,390,380,365},{4,3,2,1,0})
local flat=snapshots({750,700,370,370,370},{4,3,2,1,0})
local oldHigh=snapshots({750,700,330,350,380},{16,15,2,1,0})
eq(rebound.rebounding,true,"two recent increases confirm a rebound")
eq(rebound.reference,700,"use the lower of two earlier high quotes")
eq(rebound.lastAt-rebound.earlierHighAt,14400,"report elapsed time from high to latest scan")
eq(rebound.recentSpan,7200,"trend percentage covers the actual time between quotes")
eq(math.floor(rebound.recentChange+.5),15,"recovery percentage uses the latest three prices")
eq(oldHigh.reference,nil,"high quotes older than 12 hours cannot support Hold")
eq(snapshots({330,360,360},{2,1,0}).rebounding,false,"a single jump followed by flat pricing does not qualify")
eq(snapshots({330,332,334},{2,1,0}).rebounding,false,"a small rise is below the 5% threshold")
eq(snapshots({330,350,380},{6,5,4}).rebounding,false,"rebound older than three hours is stale")
eq(snapshots({330,380,380},{3,0,0}),nil,"duplicate timestamps do not create a trend")
local function currentDecision(trend,ownSale,rounds)
    return decide({vendor=400,ah=365,listingNet=370,recentNet=375,
        trend=trend,trendVerified=true,ownSaleGross=ownSale,rounds=rounds})
end
eq(currentDecision(rebound),"Hold","recent rebound toward a supported price favors waiting")
eq(currentDecision(falling,1000),"Vendor","higher personal sales cannot outweigh a falling trend")
eq(currentDecision(flat,1000),"Vendor","historical highs cannot outweigh a flat trend")
eq(currentDecision(oldHigh),"Vendor","a rebound alone is insufficient without recent higher reference")
eq(currentDecision(oldHigh,1000),"Hold","sufficient current personal sales can support an observed rebound")
eq(currentDecision(rebound,nil,3),"Vendor","three expiry rounds rule out another recovery wait")
eq(decide({ah=365,listingNet=370,recentNet=375,trend=rebound,verified=false}),"Vendor",
    "unverified observations cannot qualify as a rebound")
local function csv(header,rows) return header.."\n"..table.concat(rows,"\n") end
local prefix="r@Normal@internalData@"
TradeSkillMasterDB={
    [prefix.."csvSales"]=csv("itemString,stackSize,quantity,price,otherPlayer,player,time,source",{
        "i:1,1,1,500,Buyer,Player,"..(now-20000)..",Auction",
        "i:1,1,1,10,Merchant,Player,"..(now-100)..",Vendor"}),
    [prefix.."csvExpired"]=csv("itemString,stackSize,quantity,player,time",{
        "i:1,1,20,Player,"..(now-23000),
        "i:1,1,5,Player,"..(now-15000),
        "i:1,1,10,Player,"..(now-14900),
        "i:1,1,1,Player,"..(now-5000),
        "i:2,1,10,Player,"..(now-1000)}),
    [prefix.."csvCancelled"]="ignored"
}
eq(C.ledger.refresh(),true,"parse ledger")
local sales,topSales=C.ledger.salesSummary()
eq(sales.net,475,"money received even without buy records")
eq(sales.quantity,1,"ignore non-AH sales in totals")
eq(topSales[1].item,"i:1","rank top sales")
eq(C.ledger.profit,nil,"missing purchases cannot imply profit")
eq(C.ledger.rounds("i:1",30),2,"sale reset and stack count not rounds")
eq(C.ledger.rounds("i:2",30),1,"distinct item")
eq(C.ledger.rounds("i:3",30),0,"known no history")
eq(sales.change,nil,"no prior sales omits comparison")
local savedSales=TradeSkillMasterDB[prefix.."csvSales"]
local function priorSale(offset,price,source)
    return "\ni:old,1,1,"..price..",Buyer,Player,"..(now-offset)..","..source
end
TradeSkillMasterDB[prefix.."csvSales"]=savedSales
    ..priorSale(30*86400+1,250,"Auction")
    ..priorSale(60*86400+1,900,"Auction")
    ..priorSale(31*86400,5000,"Vendor")
C.ledger.refresh()
sales=C.ledger.salesSummary()
eq(sales.previousNet,237.5,"prior period only includes AH sales from 30 to 60 days ago")
eq(sales.change,100,"net AH earnings doubled")
eq(C.ledger.saleStats("i:old",30),nil,"prior period does not change item pricing")
TradeSkillMasterDB[prefix.."csvSales"]=savedSales..priorSale(31*86400,"invalid","Auction")
C.ledger.refresh()
sales=C.ledger.salesSummary()
eq(sales.net,475,"malformed prior price preserves current sales summary")
eq(sales.change,nil,"malformed prior price omits comparison")
TradeSkillMasterDB[prefix.."csvSales"]=savedSales
C.ledger.refresh()
TradeSkillMasterDB[prefix.."csvExpired"]=nil
eq(C.ledger.refresh(),false,"missing ledger")
eq(C.ledger.rounds("i:1",30),nil,"unknown is not zero")
local prices={dbminbuyout=1000,dbrecent=1500,dbmarket=18000,dbregionsaleavg=4000,dbnumauctions=12}
TSM_API={GetCustomPriceValue=function(source) return prices[source] end,
    ToItemString=function(link)return link end,IsCustomPriceValid=function()return true end}
local m=C.market.get("i:1")
eq(m.resale,1000,"inflated market cannot inflate resale")
eq(m.net,950,"commission")
eq(m.listingNet,950,"lowest AH listing is compared after fees")
eq(m.recentNet,1425,"filtered recent value is compared after fees")

eq(m.verified,false,"no timestamp means unverified")
eq(m.samples,1,"first observation")
now=now+3600
m=C.market.get("i:1")
eq(m.samples,1,"unchanged fingerprint not another sample")
prices.dbminbuyout=1200
m=C.market.get("i:1")
eq(m.samples,2,"changed fingerprint")
C.feed.realms["Normal-Horde"]={
    {time=now-10800,prices={["i:1"]=1000}},
    {time=now-7200,prices={["i:1"]=1900}},
    {time=now-3600,prices={["i:1"]=1200}}
}
m=C.market.get("i:1")
eq(m.day,1200,"timestamped median")
eq(m.verifiedDay,true,"verified median")
eq(m.verified,true,"recent provider")
eq(m.providerNet,1140,"provider net")
eq(m.samples,3,"provider count")
now=now+86400
m=C.market.get("i:1")
eq(m.verified,false,"stale provider")
eq(m.verifiedDay,false,"stale history")
eq(C.market.get("i:999").verified,false,"missing snapshot item")
local deInfo={quality=2,classId=4,itemLevel=12,deGear=true,bound=true,deLocal=true,vendor=300}
local beforePrice,beforeInfo=C.bridge.price,C.bridge.itemInfo
local matPrices={["i:10940"]=1000,["i:10938"]=500}
C.bridge.price=function(source,item)
    if source=="destroy" then error("legacy destroy valuation must never be called") end
    if source=="dbminbuyout" then return matPrices[item] end
end
C.bridge.itemInfo=function() return deInfo end
local estimator=C.disenchant
local result=estimator.estimate("i:1",deInfo)
eq(result.net,855,"cold start estimates green armor with standard material prices")
eq(result.samples,0,"fresh install has no historical yield requirements")
eq(C.recommend.forItem("i:1",true).action,"Disenchant","bound gear with sufficient margin recommends DE")
deInfo.classId=2
eq(estimator.estimate("i:1",deInfo).net,570,"weapon odds favor essence")
deInfo.classId=4
matPrices["i:10938"]=nil
eq(estimator.estimate("i:1",deInfo),nil,"missing material quote makes estimate unavailable")
local beforeStats=C.ledger.saleStats
C.ledger.saleStats=function(item)
    if item=="i:10938" then return {median=400,usable=true,last=now-60} end
end
eq(estimator.estimate("i:1",deInfo).net,836,"recent realized material prices can fill a missing quote")
C.ledger.saleStats=function() return {median=400,usable=true,last=now-3*86400} end
eq(estimator.estimate("i:1",deInfo),nil,"old sales cannot replace a missing quote")
C.ledger.saleStats=beforeStats
matPrices["i:10938"]=500
local destroying={}
TradeSkillMasterDB["g@ @internalData@destroyingHistory"]={[13262]=destroying,[7]={{item="i:1",time=now,result={["i:10940"]=20}}}}
for i=1,11 do destroying[i]={item="i:1",time=now-i,result={["i:10940"]=2}} end
destroying[12]={item="i:1",time=now-61*86400,result={["i:10940"]=20}}
destroying[13]={item="i:1",time=now,result={["i:10940"]=999}}
estimator.refresh()
eq(estimator.historyCount(),11,"ignore unrelated spell, expired data and invalid quantities")
eq(estimator.estimate("i:1",deInfo).samples,0,"fewer than twelve samples keep the baseline")
destroying[14]={item="i:1",time=now,result={["i:10940"]=2}}
estimator.refresh()
result=estimator.estimate("i:1",deInfo)
eq(result.samples,12,"sufficient observations refine the baseline")
eq(result.net,1246,"history is blended with the conservative baseline")
deInfo.quality=3
eq(estimator.estimate("i:2",deInfo),nil,"uncertain low-level rare bracket has no baseline")
eq(estimator.estimate("i:1",deInfo).net,1900,"verified observations cover a missing bracket")
deInfo.deLocal=false
eq(estimator.estimate("i:1",deInfo),nil,"soulbound gear requires local enchanting")
deInfo.bound=false
deInfo.questOnly=true
eq(estimator.estimate("i:1",deInfo),nil,"quest items are excluded")
deInfo={quality=2,classId=4,itemLevel=12,deGear=true,bound=false}
matPrices["i:10939"]=200
matPrices["i:10978"]=100
local foreverWeapon={quality=2,classId=2,itemLevel=23,deGear=true,bound=false}
eq(estimator.estimate("i:99",foreverWeapon).net,722,"Forever green weapon uses Greater Magic Essence instead of Astral")
local dbFixture={
    meta={schema=1},
    item={
        [1]={"Fixture",2,7,12,4,1},
        [2]={"Fixture",2,7,12,4,1},
        [3]={"Fixture",2,7,12,4,1},
        [4]={"Fixture",2,7,12,4,1},
    },
    idis={[1]=19,[2]=19,[3]=19,[4]=20},
    dloot={
        [19]={{10940,8000,1,2},{10938,2000,1,2}},
        [20]={{10940,8000,1,2},{10939,2000,1,2}},
    },
    dis={[1]={n=1,r={{10938,10000,300}}}},
}
local previousAddOns=C_AddOns
local providerLoads=0
C_AddOns={LoadAddOn=function(name)
    eq(name,"ForeverDB","load the separate provider by its documented addon name")
    _G.ForeverDB=dbFixture
    providerLoads=providerLoads+1
end}
TradeSkillMasterDB["g@ @internalData@destroyingHistory"]=nil
estimator.refresh()
local fresh=estimator.estimate("i:1",deInfo)
eq(fresh.net,1282,"new item uses the mapped table average without personal drops")
eq(fresh.source,"ForeverDB loot table","one community sample does not override the table")
eq(providerLoads,1,"load ForeverDB on demand once")
eq(estimator.estimate("i:4",deInfo).net,855,"conflicting loot row falls back to the Forever bracket")
local groupedHistory={}
for i=1,12 do
    groupedHistory[i]={item=i<=6 and "i:2" or "i:3",time=now-i,result={["i:10940"]=2}}
end
TradeSkillMasterDB["g@ @internalData@destroyingHistory"]={[13262]=groupedHistory}
estimator.refresh()
local pooled=estimator.estimate("i:1",deInfo)
eq(pooled.samples,12,"different items in the same table can refine a first drop")
eq(pooled.pooled,true,"shared sample origin is reported")
eq(pooled.net>fresh.net,true,"pooled results refine the expected value")
eq(estimator.estimate("i:4",deInfo).samples,0,"different loot table stays isolated")
dbFixture.dis[1].n=12
eq(estimator.estimate("i:1",deInfo).source,"ForeverDB observed drops","sufficient community data takes precedence")
dbFixture.meta.schema=2
eq(estimator.estimate("i:1",deInfo).source,"Forever item bracket","incompatible schema falls back")
_G.ForeverDB=nil
C_AddOns=previousAddOns
TradeSkillMasterDB["g@ @internalData@destroyingHistory"]=nil
estimator.refresh()
C.bridge.price,C.bridge.itemInfo=beforePrice,beforeInfo
prices["dbregionsalerate * 1000"]=0
eq(C.bridge.regionRate("i:1"),0,"zero rate valid")
_G.TSMCompanionLocalMarketFeed={schema=1,realms={["Normal-Horde"]={{time=now,prices={["i:1"]=123}}}}}
load("MarketFeed")
eq(C.feed.realms["Normal-Horde"][1].prices["i:1"],123,"optional data addon feed")
_G.TSMCompanionLocalMarketFeed={schema=2,realms={}}
load("MarketFeed")
eq(next(C.feed.realms),nil,"incompatible local feed ignored")
-- Personal transaction data: sold prices are per unit and never raise resale.
TradeSkillMasterDB[prefix.."csvSales"]=csv("itemString,stackSize,quantity,price,otherPlayer,player,time,source",{
    "i:1,20,20,600,Buyer,Player,"..(now-900)..",Auction",
    "i:1,1,1,800,Buyer,Player,"..(now-1800)..",Auction",
    "i:1,1,1,1000,Buyer,Player,"..(now-3600)..",Auction",
    "i:1,1,1,10,Merchant,Player,"..(now-100)..",Vendor",
    "i:1,1,1,1,Buyer,Player,"..(now-8*86400)..",Auction",
    "i:1:2,1,1,1,Buyer,Player,"..(now-100)..",Auction",
    "i:2,1,1,500,Buyer,Player,"..(now-100)..",Auction"})
TradeSkillMasterDB[prefix.."csvExpired"]=nil
eq(C.ledger.refresh(),false,"expiry can be missing while sale data is available")
local stats=C.ledger.saleStats("i:1",7)
eq(stats.median,600,"quantity weighted sold price, not stack total")
eq(stats.transactions,3,"exclude merchant, old and other variant sales")
eq(stats.quantity,22,"count sold units")
eq(stats.usable,true,"three transactions required")
eq(C.ledger.saleStats("i:2",7).usable,false,"single sale insufficient")
eq(C.ledger.saleStats("i:404",7),nil,"no invented sale prices")
prices.dbminbuyout=1200
m=C.market.get("i:1")
eq(m.resale,600,"actual sale prices cap resale")
eq(m.personalApplied,true,"cap labeled")
s.usePersonalSales=false
eq(C.market.get("i:1").resale,1200,"optional actual sales cap")
s.usePersonalSales=true
prices.dbminbuyout=500
eq(C.market.get("i:1").resale,500,"actual sales never inflate buyout")
-- Deal rules are isolated from existing inventory recommendation rules.
local D=C.deals
local offer={cost=1000,qty=1,item="i:1",link="i:1",name="Sample",owned=false,ownerKnown=true,stamp=now}
local info={quality=2,bound=false,vendor=1500,deGear=true}
local price={resale=5000,verified=true,rate=.5}
local function route(rows,id)
    for _,r in ipairs(rows) do if r.route==id then return r end end
end
local found=D.evaluate(offer,info,price,4000,true,s,5000)
eq(route(found,"Vendor").profit,500,"vendor immediate net")
eq(route(found,"Vendor").review,false,"vendor doesn't require provider timestamp")
eq(route(found,"AH").profit,2610,"AH commission and reserve with competitor cap")
eq(route(found,"AH").review,false,"complete verified market")
eq(route(found,"Disenchant").review,true,"DE estimate always review")
eq(route(D.evaluate(offer,info,price,1000,true,s), "AH"),nil,"same or cheaper competitor rejects manufactured profit")
local ownFloor={resale=1000,listingFloor=1000,saleReference=4500,verified=true,rate=.5}
local afterRemoval=route(D.evaluate(offer,info,ownFloor,4000,true,s),"AH")
eq(afterRemoval.profit,2610,"remaining competition caps sale estimate")
eq(afterRemoval.review,true,"removing cheap listing requires review")
eq(route(D.evaluate(offer,info,ownFloor,1000,true,s),"AH"),nil,"stock at floor prevents a deal")
eq(route(D.evaluate(offer,info,ownFloor,4000,false,s),"AH"),nil,"only complete searches may replace floor")
ownFloor.saleReference=nil
eq(route(D.evaluate(offer,info,ownFloor,4000,true,s),"AH"),nil,"no independent reference prevents deal")
price.verified=false
eq(route(D.evaluate(offer,info,price,4000,true,s),"AH").review,true,"unverified market review")
price.verified=true
eq(route(D.evaluate(offer,info,price,4000,false,s),"AH").review,true,"partial result review")
eq(route(D.evaluate(offer,info,price,nil,true,s),"AH"),nil,"no competing offer means no flip")
price.rate=.01
eq(route(D.evaluate(offer,info,price,4000,true,s),"AH"),nil,"sale rate floor")
price.rate=.5
offer.owned=true
eq(#D.evaluate(offer,info,price,4000,true,s,5000),0,"own auctions skipped")
offer.owned=false;offer.ownerKnown=false
eq(#D.evaluate(offer,info,price,4000,true,s,5000),0,"unknown ownership skipped")
offer.ownerKnown=true;s.dealMaxBuyout=500
eq(#D.evaluate(offer,info,price,4000,true,s,5000),0,"purchase limit")
s.dealMaxBuyout=C.defaults.dealMaxBuyout
-- Mock the actual Forever APIs. An ordinary item result has the number of
-- identical auctions, unlike a commodity result with available units.
local itemRows={
    {itemLink="i:1",buyoutAmount=1000,quantity=2,containsAccountItem=false},
    {itemLink="i:1",buyoutAmount=4000,quantity=1,containsAccountItem=false}
}
local commodityRows={
    {unitPrice=50,quantity=100,numOwnerItems=0},
    {unitPrice=400,quantity=100,numOwnerItems=0}
}
C_AuctionHouse={
    GetItemSearchResultInfo=function(_,i)return itemRows[i]end,
    GetNumItemSearchResults=function()return #itemRows end,
    HasFullItemSearchResults=function()return true end,
    GetCommoditySearchResultInfo=function(_,i)return commodityRows[i]end,
    GetNumCommoditySearchResults=function()return #commodityRows end,
    HasFullCommoditySearchResults=function()return true end
}
local beforeItemInfo,beforeGet=C.bridge.itemInfo,C.market.get
C.bridge.itemInfo=function()return {name="Test item",quality=2,bound=false,vendor=2000,deGear=false}end
C.market.get=function()return {resale=5000,verified=true,rate=.5}end
eq(D.setActive(true),false,"closed auction house")
D.onOpen()
eq(D.capture("Item",{itemID=1,itemLevel=0}),false,"explicit opt-in")
eq(C.market.searchStatus(),"1 item logged from AH searches","completed search is recorded with Deal Finder paused")
eq(next(D.snapshots),nil,"automatic history does not start Deal Finder")
local historyTest=C.db.liveHistory["Normal-Horde"]
eq(historyTest["i:1"].samples[math.floor(now/3600)].price,1000,"record lowest eligible quote")
local sameHistory=historyTest["i:1"].samples[math.floor(now/3600)]
C_AuctionHouse.HasFullItemSearchResults=function() return false end
D.capture("Item",{itemID=1,itemLevel=0})
eq(historyTest["i:1"].samples[math.floor(now/3600)],sameHistory,"partial result does not replace valid history")
C_AuctionHouse.HasFullItemSearchResults=function() return true end
itemRows[1].containsAccountItem=true
D.capture("Item",{itemID=1,itemLevel=0})
eq(historyTest["i:1"].samples[math.floor(now/3600)],sameHistory,"own cheapest listing is not replaced by a higher listing")
itemRows[1].containsAccountItem=false
eq(D.setActive(true),true,"capture enabled with AH open")
eq(D.capture("Item",{itemID=1,itemLevel=0}),true,"capture via item result API")
found=D.analyze()
eq(route(found,"Vendor").cost,1000,"item buyout pays for one auction not aggregated count")
eq(route(found,"Vendor").qty,1,"ordinary item quantity one")
eq(route(found,"AH"),nil,"additional matching auction prevents price inflation")
itemRows[1].quantity=1
D.capture("Item",{itemID=1,itemLevel=0})
eq(route(D.analyze(),"AH").profit,2610,"next competitor sets cap")
D.clear()
D.capture("Commodity",123)
found=D.analyze()
eq(route(found,"Vendor").qty,20,"commodity purchase quantity capped")
eq(route(found,"Vendor").cost,1000,"commodity unit price multiplied by qty")
eq(route(found,"AH"),nil,"unbought stock at same tier prevents flip")
commodityRows[1].numOwnerItems=1
D.capture("Commodity",123)
eq(#D.analyze(),0,"cannot bypass own price tier")
commodityRows[1].numOwnerItems=0
D.capture("Commodity",123)
now=now+D.ttl+1
eq(#D.analyze(),0,"stale capture expires")
D.onClose()
eq(D.active,false,"capture stops when AH closes")
eq(next(D.snapshots),nil,"data not kept after closure")
C.bridge.itemInfo,C.market.get=beforeItemInfo,beforeGet
-- Lightweight UI smoke with synthetic frames. This is not a real client test.
unpack=unpack or table.unpack
local widgets={}
local newWidget
local methods={}
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:SetText(v) self.label=v end
function methods:GetText() return self.label or "" end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:IsShown() return self.shown end
function methods:SetShown(v) self.shown=v end
function methods:GetFrameLevel() return 0 end
function methods:SetTexture(value) self.texture=value end
function methods:SetPoint(...) self.point={...} end
function methods:HookScript(event,fn) self.scripts[event]=fn end
function methods:CreateFontString() return newWidget() end
function methods:CreateTexture(_,layer)
    local texture=newWidget()
    texture.parent,texture.layer=self,layer
    return texture
end
function methods:Enable() self.disabled=false end
function methods:Disable() self.disabled=true end
newWidget=function()
    local frame=setmetatable({scripts={},shown=true},{__index=function(_,k)
        return methods[k] or function() end
    end})
    widgets[#widgets+1]=frame
    return frame
end
CreateFrame=function()return newWidget()end
UIParent=newWidget()
UISpecialFrames={}
load("UI")
for _,page in ipairs({"Inventory","Deals","Market","Settings","Deal Rules"}) do
    C.ui.open(page);eq(C.ui.page,page,"open GUI tab")
    eq(C.ui.pages[page]:IsShown(),true,"tab frame visible")
end
local foundVersion=false
for _,w in ipairs(widgets) do
    if rawget(w,"label")=="v"..C.version then foundVersion=true;break end
end
eq(foundVersion,true,"window header shows the installed addon's version")
C.ui.open("Deals")
D.onOpen()
D.snapshots["synthetic"]={time=now,serial=D.generation,rows={},full=true}
D.rows={{route="Vendor",link="i:1",name="Sample",qty=1,cost=100,value=200,
    profit=100,roi=100,review=false,reason="Synthetic",stamp=now}}
D.analyzedGeneration=D.generation
C.ui.refreshDeals()
local foundRow=false
for _,w in ipairs(widgets) do
    if type(rawget(w,"result"))=="table" and w.result.name=="Sample" then foundRow=true end
end
eq(foundRow,true,"render non-empty deal row")
C.ui.open("Deal Rules")
local save
for _,w in ipairs(widgets) do if rawget(w,"label")=="Save rules" then save=w end end
eq(type(save.scripts.OnClick),"function","deal rules save control")
local generation=D.generation
save.scripts.OnClick()
eq(D.generation,generation+1,"settings invalidate evaluated deals")
D.onClose()
C.ui.open("Deals");C.ui.refreshDeals()
eq(C.ui.pages.Deals:IsShown(),true,"empty results after closing auction house")
C.ui.open("Inventory")
eq(C.ui.tabs["Deal Rules"],nil,"deal rules moved out of main tabs")
local previousRecommend,previousItemInfo=C.recommend.forItem,C.bridge.itemInfo
local bag={
    {hyperlink="item:1",stackCount=1,action="AH",estimated=100,price={net=100},vendor=10},
    {hyperlink="item:1",stackCount=2,action="AH",estimated=100,price={net=100},vendor=10},
    {hyperlink="item:2",stackCount=1,action="Vendor",estimated=400,vendor=400},
    {hyperlink="item:3",stackCount=2,action="Hold",price={net=275},vendor=50},
    {hyperlink="item:4",stackCount=1,action="Hold"},
    {hyperlink="item:5",stackCount=2,action="Disenchant",estimated=50,de=50},
}
local recommendations={}
for _,item in ipairs(bag) do recommendations[item.hyperlink]=item end
C_Container={
    GetContainerNumSlots=function(index) return index==0 and #bag or 0 end,
    GetContainerItemInfo=function(_,slot) return bag[slot] end,
}
C.bridge.itemInfo=function(link,actualBound)
    return {bound=actualBound==true,questOnly=recommendations[link].questOnly}
end
C.recommend.forItem=function(link) return C.copy(recommendations[link]) end
C.ui.refreshInventory(true)
local copper,hide,silk,unknown,filter,summary,search
local bagTotals,routeCards={},{}
for _,w in ipairs(widgets) do
    if rawget(w,"link")=="item:1" then copper=w end
    if rawget(w,"link")=="item:2" then hide=w end
    if rawget(w,"link")=="item:3" then silk=w end
    if rawget(w,"link")=="item:4" then unknown=w end
    local label=rawget(w,"label")
    if type(label)=="string" and label:find("^Est%. bag value") then summary=w end
    local point=rawget(w,"point")
    if point and point[2]==C.ui.pages.Inventory and point[5]==-39 and w.scripts.OnClick then
        routeCards[point[4]]=w
        bagTotals[point[4]+115]=w.value
    end
    if w.scripts.OnTextChanged then search=w end
    if not filter and rawget(w,"label")=="Vendor" and w.scripts.OnClick then filter=w end
end
eq(silk.point[5],0,"sort Hold using displayed stack value")
eq(silk.value:GetText(),C.money(550),"show net AH estimate for Hold stack")
eq(silk.action:GetText(),"Hold","visible estimate does not change recommendation")
eq(hide.point[5],-29,"sort lower estimated proceeds second")
eq(copper.point[5],-58,"sort lower estimated proceeds third")
eq(unknown.value:GetText(),"—","missing estimate stays unknown")
local function checkBagTotals(label)
    eq(bagTotals[115]:GetText(),C.money(850),label.." AH total includes held and grouped stacks")
    eq(bagTotals[349]:GetText(),C.money(530),label.." vendor total includes priced items from other routes")
    eq(bagTotals[583]:GetText(),C.money(100),label.." disenchant total")
    eq(summary:GetText(),"Est. bag value  |cffffffff"..C.money(1350).."|r",label.." summary counts each displayed stack once")
end
eq(C.inventory.routeCounts.AH,2,"AH count includes Hold and counts merged stacks once")
eq(C.inventory.routeCounts.Vendor,3,"vendor count uses the vendor estimate")
eq(C.inventory.routeCounts.Disenchant,1,"DE count only includes usable DE values")
checkBagTotals("full inventory")
local vendorCard=routeCards[234]
vendorCard.scripts.OnClick()
local heldVendorRow
for _,w in ipairs(widgets) do
    if rawget(w,"link")=="item:3" then heldVendorRow=w end
end
eq(heldVendorRow.value:GetText(),C.money(100),"route view shows the vendor contribution of a Hold item")
eq(heldVendorRow.action:GetText(),"Hold","route view preserves the recommendation")
eq(vendorCard.selected:IsShown(),true,"active route is highlighted")
checkBagTotals("vendor view")
vendorCard.scripts.OnClick()
eq(silk.value:GetText(),C.money(550),"second click restores the normal estimate")
eq(vendorCard.selected:IsShown(),false,"second click clears the highlighted route")
filter.scripts.OnClick()
eq(copper:IsShown(),false,"action filter hides unrelated item")
checkBagTotals("filtered inventory")
search:SetText("does not match")
search.scripts.OnTextChanged(search)
eq(hide:IsShown(),false,"search can hide every row")
checkBagTotals("no search matches")
bag[3].estimated=500
bag[3].vendor=500
C.ui.refreshInventory(true)
eq(bagTotals[349]:GetText(),C.money(630),"bag estimate updates with no search matches")
eq(summary:GetText(),"Est. bag value  |cffffffff"..C.money(1450).."|r","combined estimate updates with bags")
for _,item in ipairs(bag) do
    item.action="Hold"
    item.estimated=nil
end
C.ui.refreshInventory(true)
eq(bagTotals[115]:GetText(),C.money(850),"all Hold still shows AH value")
eq(bagTotals[349]:GetText(),C.money(630),"all Hold still shows vendor value")
eq(bagTotals[583]:GetText(),C.money(100),"all Hold still shows trusted disenchant value")
eq(summary:GetText(),"Est. bag value  |cffffffff"..C.money(1350).."|r","all Hold still shows total using row estimates")
bag[4].isBound=true
recommendations["item:1"].questOnly=true
C.ui.refreshInventory(true)
eq(bagTotals[115]:GetText(),"—","bound and quest prices are excluded from AH")
eq(bagTotals[349]:GetText(),C.money(630),"actual vendor prices still count when unavailable on AH")
C_Container=nil
C.recommend.forItem,C.bridge.itemInfo=previousRecommend,previousItemInfo

Minimap=newWidget()
Minimap.GetSize=function() return 140,140 end
Minimap.GetEffectiveScale=function() return 1 end
Minimap.GetCenter=function() return 400,400 end
GetCursorPosition=function() return 470,400 end
C.ui.updateMinimap()
local mapButton=C.ui.minimap
local minimapArt={}
for _,w in ipairs(widgets) do
    if rawget(w,"parent")==mapButton then minimapArt[w.layer]=w.texture end
end
eq(minimapArt.OVERLAY,[[Interface\Minimap\MiniMap-TrackingBorder]],"native round minimap rim")
eq(minimapArt.BACKGROUND,[[Interface\Minimap\UI-Minimap-Background]],"native minimap backing")
eq(minimapArt.ARTWORK,[[Interface\Icons\INV_Misc_Coin_01]],"coin icon inside the rim")
eq(mapButton:IsShown(),true,"minimap button visible without hover")
mapButton.scripts.OnDragStart(mapButton)
mapButton.scripts.OnUpdate()
eq(C.db.settings.minimapAngle,0,"drag saves a minimap angle")
mapButton.scripts.OnDragStop(mapButton)
eq(mapButton.scripts.OnUpdate,nil,"drag updates stop")
C.ui.updateMinimap(true)
eq(C.db.settings.minimapAngle,C.defaults.minimapAngle,"minimap reset")
C.db.settings.minimap=false
C.ui.updateMinimap()
eq(mapButton:IsShown(),false,"minimap setting disables button")
C.db.settings.minimap=true

local shift,postTooltip,bound=0,nil,false
IsShiftKeyDown=function() return shift end
Enum={TooltipDataType={Item=0}}
TooltipDataProcessor={AddTooltipPostCall=function(_,callback) postTooltip=callback end}
GameTooltip=newWidget()
GameTooltip.GetItem=function() return nil,"item:123" end
GameTooltip.GetPrimaryTooltipInfo=function() return {} end
local lines={}
local headingColor
GameTooltip.AddLine=function(_,label,r,g,b)
    if label~=" " then lines[#lines+1]=label end
    if label=="TSM Companion" then headingColor={r,g,b} end
end
GameTooltip.AddDoubleLine=GameTooltip.AddLine
GameTooltip.RebuildFromTooltipInfo=function(self)
    lines={}
    self.scripts.OnTooltipCleared(self)
    postTooltip(self,{id=123})
end
local beforeBinding,beforeInfo,beforeRecommend=C.bridge.binding,C.bridge.itemInfo,C.recommend.forItem
C.bridge.binding=function() return bound end
C.bridge.itemInfo=function() return {bound=bound} end
C.recommend.forItem=function() return {
    action="Vendor",reason="Best vendor price",price={resale=100},vendor=50,rounds=2
} end
load("Tooltip")
eq(C.installTooltip(),true,"item tooltip installed")
local modifierFrame=widgets[#widgets]
postTooltip(GameTooltip,{id=123})
eq(table.concat(lines,"|"),"TSM Companion|Realistic sell price|Recommendation","normal tooltip has the heading and two fields")
eq(table.concat(headingColor,","),"0.32,0.87,0.64","heading uses the Companion color")
postTooltip(GameTooltip,{id=123})
eq(#lines,3,"repeated tooltip callbacks do not duplicate")
shift=1
modifierFrame.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LSHIFT")
eq(lines[4],"Best vendor price","Shift expands the open tooltip")
eq(lines[5],"Price source","Shift shows the source of the AH estimate")
eq(lines[6],"AH trend","Shift explains the missing trend")
shift=0
modifierFrame.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LSHIFT")
eq(#lines,3,"releasing Shift leaves the heading and two fields")
bound=true
GameTooltip:RebuildFromTooltipInfo()
eq(table.concat(lines,"|"),"TSM Companion|Recommendation","soulbound tooltip omits sale price")
C.db.settings.showRecommendation=false
GameTooltip:RebuildFromTooltipInfo()
eq(#lines,0,"no heading on an empty Companion tooltip")
shift=1
modifierFrame.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LSHIFT")
eq(table.concat(lines,"|"),"TSM Companion|Vendor price","Shift-only vendor price gets a heading")
C.db.settings.showRecommendation=true
local inventoryOwner={companionInventoryItem={action="Hold",bound=true,reason="Use the bag recommendation",vendor=50}}
GameTooltip.GetOwner=function() return inventoryOwner end
bound=false
GameTooltip:RebuildFromTooltipInfo()
eq(lines[2],"Recommendation","Inventory tooltip respects bag binding when tooltip data lacks it")
eq(lines[3],"Use the bag recommendation","Inventory tooltip uses the same advice as the list")
C.bridge.binding,C.bridge.itemInfo,C.recommend.forItem=beforeBinding,beforeInfo,beforeRecommend
GameTooltip=nil

local estimate=C.inventory.estimatedTotal
eq(estimate({action="Hold",bound=true,price={net=275},vendor=50,quantity=4}),200,"bound Hold uses vendor price")
eq(estimate({action="Hold",bound=false,price={},vendor=50,quantity=4}),200,"no AH pricing falls back to vendor")
eq(estimate({action="Hold",bound=false,price={},vendor=0,quantity=4}),nil,"zero vendor price is not an estimate")
local worthless=C.inventory.isWorthless
eq(worthless({hasNoValue=true,isBound=true},{dataComplete=true,deGear=false}),true,"bound worthless")
eq(worthless({hasNoValue=true,isBound=false},{dataComplete=true,deGear=false,questOnly=true}),true,"quest worthless")
eq(worthless({hasNoValue=true,isBound=false},{dataComplete=true,deGear=false}),false,"tradable zero vendor")
eq(worthless({isBound=true},{dataComplete=true,deGear=false,vendor=10}),false,"vendor value")
eq(worthless({hasNoValue=true,isBound=true},{dataComplete=true,deGear=true}),false,"possible DE")
eq(worthless({hasNoValue=true,isBound=true},{deGear=false}),false,"incomplete metadata")
local before=C.copy(C.db.settings)
eq(C.applySellingProfile("Quick Sell"),true,"quick sell profile")
eq(C.db.settings.expiryWeights[3],45,"quick sell expiry")
eq(C.db.settings.ahCut,before.ahCut,"preserve unrelated settings")
eq(C.applySellingProfile("Maximum Profit"),true,"patient profile")
eq(C.db.settings.expiryWeights[3],95,"patient expiry")
eq(C.applySellingProfile("Custom"),true,"custom profile")
eq(C.db.settings.expiryWeights[3],95,"custom preserves values")
eq(C.applySellingProfile("invalid"),false,"invalid profile")
C.db.settings=before
local sample={{name="Ore",link="i:1",quantity=3,estimated=10,action="AH",quality=1,classId=7,bound=false,rounds=2},{name="Sword",link="i:2",quantity=1,estimated=100,action="Vendor",quality=2,classId=2,bound=true}}
eq(C.inventory.select(sample,{sort="Value"})[1].name,"Sword","inventory value sort")
eq(#C.inventory.select(sample,{query="ORE"}),1,"inventory search")
eq(#C.inventory.select(sample,{bound=false}),1,"unbound filter")
eq(#C.inventory.select(sample,{quality=2,classId=2}),1,"quality and class filter")
eq(C.inventory.select(sample,{sort="Expiries"})[1].name,"Ore","unknown expiries last")
local L=C.ledger
L.priceReady=true;L.expiryReady=true;L.adaptiveCache={}
L.saleRecords["adaptive-test"]={}
L.expires["adaptive-test"]={}
for i=1,10 do L.expires["adaptive-test"][i]=now-i*7200 end
local a=L.adaptive("adaptive-test",7)
eq(a.expired,10,"adaptive expiry groups")
eq(a.sold,0,"adaptive sale groups")
eq(a.factor<1,true,"poor outcomes discount AH")
eq(L.adaptive("unknown-test",7).factor,1,"no evidence neutral")
L.expiryReady=false
eq(L.adaptive("adaptive-test",7),nil,"missing expiry history")
local liveHistoryBefore,liveNow=C.db.liveHistory,now
C.db.liveHistory={}
for i=0,2 do
    now=liveNow+i*3600
    C.market.recordSearch({["i:814"]=1000+i*50})
end
local live=C.market.get("i:814")
eq(live.trendSource,"search","in-game search history provides a timestamped trend without Python")
eq(live.searchSamples,3,"hourly searches build a three-point history")
eq(live.trend.rebounding,true,"in-game search history can show a rebound")
eq(live.verified,false,"live search does not mislabel TSM's quote as provider-verified")
eq(C.market.get("i:814",true).trendSource,nil,"Deal Finder remains independent of passive history")
now=now+25*3600
C.market.prune()
eq(C.market.searchStatus(),"Waiting for completed AH searches","expired search history is pruned")
C.db.liveHistory,now=liveHistoryBefore,liveNow
local syncFeed,lastRead,lastLedger=C.feed,C.market.lastTSMRead,C.ledger.updated
local syncAPI=TSM_API
C.feed={schema=1,realms={["Normal-Horde"]={{time=now-3660,prices={["i:1"]=1000}}}}}
C.market.lastTSMRead=now
eq(C.market.tsmStatus(),"TSM market snapshot · 1h 1m ago","use the actual TSM market snapshot when available")
C.feed.realms={}
eq(C.market.tsmStatus(),"TSM prices read · just now","label reads distinctly from market sync")
C.market.lastTSMRead=nil
C.ledger.updated=now-120
eq(C.market.tsmStatus(),"TSM ledger read · 2m ago","ledger read fallback")
C.ledger.updated=nil
eq(C.market.tsmStatus(),"Waiting for TSM data","missing timestamps stay unknown")
TSM_API=nil
eq(C.market.tsmStatus(),"TSM unavailable","preserve TSM availability status")
C.feed,C.market.lastTSMRead,C.ledger.updated,TSM_API=syncFeed,lastRead,lastLedger,syncAPI
local savedFeed,savedLoaded,savedNow,savedBuy=C.feed,C.marketFeedLoaded,now,prices.dbminbuyout
C.feed={schema=1,realms={}}
C.marketFeedLoaded=false
eq(C.market.feedStatus(),"Collector feed not loaded","Market distinguishes absent collector")
for i=0,2 do
    prices.dbminbuyout=1000+i*50
    now=savedNow+i*3600
    C.market.get("i:902")
end
local localPrice=C.market.get("i:902")
eq(localPrice.localSamples,3,"same observation is not counted twice")
eq(localPrice.trend,nil,"local observations never qualify as a verified trend")
eq(localPrice.localTrend.rebounding,true,"local history has enough observations to display")
C.marketFeedLoaded=true
eq(C.market.feedStatus(),"Waiting for snapshots for this auction house","Market distinguishes empty realm data")
C.feed.realms["Normal-Horde"]={{time=now-3600,prices={["i:902"]=1000}}}
eq(C.market.feedStatus(),"1 verified · latest 1.0h ago","Market reports snapshot count and age")
C.feed,C.marketFeedLoaded,now,prices.dbminbuyout=savedFeed,savedLoaded,savedNow,savedBuy
local trend=C.market.trend({{time=now-10800,price=100},{time=now-7200,price=200},{time=now,price=100}},now)
eq(trend.change,0,"trend change")
eq(trend.spread,100,"trend range relative to median")
eq(trend.high,200,"trend high")
eq(C.market.trend({{time=now,price=100}},now),nil,"insufficient trend data")
local profit=C.ledger.matchProfit({
{item="i:1",kind="buy",time=1,qty=3,price=100},
{item="i:1",kind="sell",time=2,qty=1,price=200},
{item="i:1",kind="sell",time=3,qty=3,price=200},
{item="i:1",kind="buy",time=4,qty=1,price=50}},3,5)
eq(profit.matched,2,"FIFO consumes older sales")
eq(profit.unmatched,1,"unknown cost excluded")
eq(profit.cost,200,"matched purchase cost")
eq(profit.profit,180,"matched estimated net profit")
eq(profit.gross,600,"recorded gross sales")
eq(C.recommend.decide({quality=1,bound=false,questOnly=true,ah=10000},C.db.settings),"Hold","quest-only cannot recommend AH")
eq(C.inventory.isWorthless({hasNoValue=true,isBound=true},{vendor=100,dataComplete=true,deGear=false}),false,"positive vendor value overrides contradictory flag")
local oldProfile=C.db.settings.sellingProfile
C.db.settings.sellingProfile="invalid"
C.sanitizeSettings()
eq(C.db.settings.sellingProfile,"Custom","invalid saved profile normalized")
C.db.settings.sellingProfile=oldProfile
print("Passed "..tests.." Lua assertions; all addon modules parse.")
