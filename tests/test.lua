local C={}
local root="TradeSkillMaster_Companion/"
local function load(name) return assert(loadfile(root..name..".lua"))("TradeSkillMaster_Companion",C) end
for _,name in ipairs({"Core","MarketFeed","TSMBridge","Ledger","Market","Recommendation","Inventory"}) do load(name) end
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
eq(decide({day=2000,buyout=600,verifiedDay=true}),"Hold","recent dip")
eq(decide({bound=true,de=700}),"Disenchant","bound with DE")
eq(decide({bound=true}),"Vendor","bound merchant")
eq(decide({bound=true,deUnknown=true}),"Hold","unknown DE")
eq(decide({blocked="TSM minimum"}),"Hold","operation floor")
eq(decide({rate=0,ah=800}),"Vendor","zero sale rate discounted")
eq(decide({quality=0,ah=0}),"Vendor","grey merchant")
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
eq(C.ledger.rounds("i:1",30),2,"sale reset and stack count not rounds")
eq(C.ledger.rounds("i:2",30),1,"distinct item")
eq(C.ledger.rounds("i:3",30),0,"known no history")
TradeSkillMasterDB[prefix.."csvExpired"]=nil
eq(C.ledger.refresh(),false,"missing ledger")
eq(C.ledger.rounds("i:1",30),nil,"unknown is not zero")
local prices={dbminbuyout=1000,dbrecent=1500,dbmarket=18000,dbregionsaleavg=4000,dbnumauctions=12}
TSM_API={GetCustomPriceValue=function(source) return prices[source] end,
    ToItemString=function(link)return link end,IsCustomPriceValid=function()return true end}
local m=C.market.get("i:1")
eq(m.resale,1000,"inflated market cannot inflate resale")
eq(m.net,950,"commission")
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
TradeSkillMasterDB["g@ @coreOptions@destroyValueSource"]="dbmarket"
eq(C.bridge.destroyTrusted(),false,"inflated DE source rejected")
TradeSkillMasterDB["g@ @coreOptions@destroyValueSource"]="ffresale"
TradeSkillMasterDB["g@ @userData@customPriceSources"]={ffresale="check(dbminbuyout, min(dbminbuyout, dbrecent, dbmarket, dbregionsaleavg))"}
eq(C.bridge.destroyTrusted(),true,"known conservative source")
prices["dbregionsalerate * 1000"]=0
eq(C.bridge.regionRate("i:1"),0,"zero rate valid")
_G.TSMCompanionLocalMarketFeed={schema=1,realms={["Normal-Horde"]={{time=now,prices={["i:1"]=123}}}}}
load("MarketFeed")
eq(C.feed.realms["Normal-Horde"][1].prices["i:1"],123,"optional data addon feed")
_G.TSMCompanionLocalMarketFeed={schema=2,realms={}}
load("MarketFeed")
eq(next(C.feed.realms),nil,"incompatible local feed ignored")
print("Passed "..tests.." Lua assertions; all addon modules parse.")
