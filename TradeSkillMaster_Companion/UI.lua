local _, C=...
local U={page="Inventory",filter="All"};C.ui=U
local function text(parent,size,value,x,y,width)
    local f=parent:CreateFontString(nil,"OVERLAY",size or "GameFontNormal")
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);if width then f:SetWidth(width) end
    f:SetJustifyH("LEFT");f:SetText(value or "");return f
end
local function button(parent,label,x,y,w,onClick)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,24);b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);b:SetText(label);b:SetScript("OnClick",onClick);return b
end
local function checkbox(parent,label,x,y,value,callback)
    local b=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
    b:SetSize(22,22);b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);b:SetChecked(value)
    local labelText=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    labelText:SetPoint("LEFT",b,"RIGHT",3,0);labelText:SetText(label)
    b:SetScript("OnClick",function(self) if not C.readOnly then callback(self:GetChecked()==true) end end)
    return b
end
local function edit(parent,label,x,y,value,w)
    text(parent,"GameFontHighlightSmall",label,x,y)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate");e:SetSize(w or 72,22)
    e:SetPoint("TOPLEFT",parent,"TOPLEFT",x+188,y+5);e:SetAutoFocus(false);e:SetNumeric(false)
    e:SetText(tostring(value));e:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    e:SetScript("OnEnterPressed",function(self)self:ClearFocus()end);return e
end
local function newPage()
    local frame=CreateFrame("Frame",nil,U.frame)
    frame:SetPoint("TOPLEFT",U.frame,"TOPLEFT",16,-91)
    frame:SetPoint("BOTTOMRIGHT",U.frame,"BOTTOMRIGHT",-16,15)
    return frame
end
-- Reuse page frames on reopening. Rebuild only inventory list rows after a refresh.
local function setHeader()
    local ready=C.bridge.ready()
    U.status:SetText(ready and "|cff53d6adTSM API available|r" or "|cffffb54fTSM API unavailable|r")
end
local function inventory(parent)
    local filterButtons={}
    local listHeader=text(parent,"GameFontNormal","Carried inventory",0,-4,350)
    local updated=text(parent,"GameFontHighlightSmall","",0,-27,650)
    local summary=text(parent,"GameFontHighlightSmall","",0,-48,650)
    local selected=U.filter
    local opts={action=selected,sort="Value",ascending=false}
    local search=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    search:SetSize(150,22);search:SetPoint("TOPLEFT",parent,"TOPLEFT",52,-104);search:SetAutoFocus(false)
    text(parent,"GameFontHighlightSmall","Search",0,-108,50)
    local refreshRows
    for i,action in ipairs({"All","AH","Disenchant","Vendor","Hold"}) do
        filterButtons[i]=button(parent,action,(i-1)*105,-74,100,function()
            U.filter=action;selected=action;opts.action=action;refreshRows(false)
        end)
    end
    button(parent,"Refresh",580,-74,106,function() refreshRows(true) end)
    local function cycle(label,x,w,values,field)
        local index=1
        local b
        b=button(parent,label,x,-103,w,function()
            index=index%#values+1
            opts[field]=values[index][2]
            b:SetText(values[index][1]);refreshRows(false)
        end)
    end
    cycle("Quality: All",210,112,{{"Quality: All"},{"Poor",0},{"Common",1},{"Uncommon",2},{"Rare",3},{"Epic",4},{"Legendary",5}},"quality")
    cycle("Type: All",325,112,{{"Type: All"},{"Weapons",2},{"Armor",4},{"Consumables",0},{"Trade goods",7},{"Recipes",9},{"Misc",15}},"classId")
    cycle("Binding: All",440,112,{{"Binding: All"},{"Bound",true},{"Unbound",false}},"bound")
    local function sortButton(label,x,w,key)
        button(parent,label,x,-132,w,function()
            if opts.sort==key then opts.ascending=not opts.ascending
            else opts.sort=key;opts.ascending=key=="Name" or key=="Route" end
            refreshRows(false)
        end)
    end
    sortButton("Item",4,235,"Name")
    sortButton("Qty",242,55,"Qty")
    sortButton("Route",300,130,"Route")
    sortButton("Exp.",433,75,"Expiries")
    sortButton("Est. total",511,125,"Value")
    local scroll=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",parent,"TOPLEFT",2,-159);scroll:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-28,5)
    local body=CreateFrame("Frame",nil,scroll);body:SetSize(640,1);scroll:SetScrollChild(body)
    local pool={}
    function refreshRows(reload)
        if reload then C.ledger.refresh();C.inventory.refresh() end
        local totals=C.inventory.totals;local parts={};local value,unknown=0,0
        for _,act in ipairs(C.actions) do local t=totals[act];if t then
            parts[#parts+1]=act..": "..C.money(t.value)
            value=value+t.value;unknown=unknown+t.unknown
        end end
        summary:SetText(table.concat(parts,"   |   "))
        updated:SetText("Estimated actionable total: "..C.money(value).." | "..unknown.." units without actionable estimate")
        local index=0
        for _,r in ipairs(C.inventory.select(C.inventory.rows,opts)) do
            if selected=="All" or selected==r.action then
                index=index+1
                local row=pool[index]
                if not row then
                    row=CreateFrame("Button",nil,body);row:SetSize(638,22)
                    row.name=text(row,"GameFontHighlightSmall","",4,-3,235)
                    row.qty=text(row,"GameFontHighlightSmall","",242,-3,55)
                    row.action=text(row,"GameFontHighlightSmall","",300,-3,130)
                    row.expiry=text(row,"GameFontHighlightSmall","",433,-3,75)
                    row.value=text(row,"GameFontHighlightSmall","",511,-3,125)
                    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
                    row:SetScript("OnEnter",function(self)
                        if GameTooltip and self.link then GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetHyperlink(self.link);GameTooltip:Show() end
                    end)
                    row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
                    pool[index]=row
                end
                row:ClearAllPoints();row:SetPoint("TOPLEFT",body,"TOPLEFT",0,-(index-1)*23)
                row.link=r.link
                local label=r.name or r.link or "Unknown"
                if #label>44 and not label:find("|H",1,true) then label=label:sub(1,41).."..." end
                row.name:SetText(label);row.qty:SetText(r.quantity)
                row.action:SetText(r.action);local color=C.colors[r.action] or C.colors.Hold;row.action:SetTextColor(unpack(color))
                row.expiry:SetText(r.rounds~=nil and tostring(r.rounds) or "?")
                row.value:SetText(r.estimated and C.money(r.estimated*r.quantity) or "—")
                row:Show()
            end
        end
        for i=index+1,#pool do pool[i]:Hide() end
        body:SetHeight(math.max(1,index*23));scroll:SetVerticalScroll(0)
        if index==0 then listHeader:SetText("Carried inventory — no matching items") else listHeader:SetText("Carried inventory — "..index.." item types") end
    end
    search:SetScript("OnTextChanged",function(self) opts.query=self:GetText();refreshRows(false) end)
    U.refreshInventory=refreshRows
    refreshRows(true)
end
local function market(parent)
    text(parent,"GameFontNormalLarge","Market intelligence",0,-4,600)
    local realmText=text(parent,"GameFontHighlight","",0,-40,640)
    local snapshotsText=text(parent,"GameFontHighlight","",0,-68,640)
    local timestampText=text(parent,"GameFontHighlight","",0,-96,640)
    text(parent,"GameFontHighlightSmall","Without the optional collector, local observations are recorded only when the price fingerprint changes. Their provider timestamp cannot be verified.",0,-131,650)
    local ledgerText=text(parent,"GameFontHighlight","",0,-188,650)
    local deText=text(parent,"GameFontHighlight","",0,-216,650)
    U.personalStatus=text(parent,"GameFontHighlight","",0,-244,650)
    text(parent,"GameFontNormal","Transaction analytics (30 days)",0,-278,650)
    local proceeds=text(parent,"GameFontHighlight","",0,-304,650)
    local profit=text(parent,"GameFontHighlight","",0,-328,650)
    local coverage=text(parent,"GameFontHighlightSmall","",0,-352,650)
    text(parent,"GameFontHighlightSmall","FIFO estimate from up to 180 days of saved AH purchases; farmed or older stock may be unmatched. Excludes deposits and other costs.",0,-376,650)
    button(parent,"Refresh ledger",0,-416,130,function() C.ledger.refresh();U.refreshMarket() end)
    U.refreshMarket=function()
        local _,key=C.realm()
        local feed=key and C.feed and type(C.feed.realms)=="table" and C.feed.realms[key]
        local n,latest=0,nil
        for _,snap in pairs(type(feed)=="table" and feed or {}) do
            if type(snap)=="table" and type(snap.time)=="number" and snap.time>C.now()-86400 and snap.time<=C.now() then
                n=n+1;latest=math.max(latest or snap.time,snap.time)
            end
        end
        realmText:SetText("Realm/faction: "..tostring(key or "Unknown"))
        snapshotsText:SetText("Provider snapshots in last 24h: "..n)
        timestampText:SetText(latest and ("Last provider update: "..math.floor((C.now()-latest)/60).." minutes ago") or "No timestamped provider feed loaded.")
        ledgerText:SetText("Accounting: "..C.ledger.status)
        deText:SetText("Disenchant pricing: "..(C.bridge.destroyTrusted() and "conservative TSM source detected" or "unverified; DE recommendations restricted"))
        U.personalStatus:SetText("Own AH sale prices: "..(C.ledger.priceReady and "saved ledger available" or "unavailable"))
        local p=C.ledger.profit
        local function signed(v) return (v<0 and "-" or "")..C.money(math.abs(v)) end
        proceeds:SetText(p and ("Recorded gross sales: "..C.money(p.gross).." | Est. net: "..C.money(p.net)) or "Purchase/sale ledger unavailable")
        profit:SetText(p and p.matched>0 and ("Matched estimated profit: "..signed(p.profit).." | Cost: "..C.money(p.cost)) or "Matched profit unavailable")
        coverage:SetText(p and (p.matched.." matched units | "..p.unmatched.." unmatched units (unknown cost)") or "")
    end
    U.refreshMarket()
end
local function settings(parent)
    local s=C.db.settings
    local profileLabel=text(parent,"GameFontNormal","Profile: "..s.sellingProfile,0,-1,155)
    for i,name in ipairs({"Quick Sell","Balanced","Maximum Profit","Custom"}) do
        button(parent,name,160+(i-1)*122,-1,118,function()
            if C.applySellingProfile(name) then
                C.deals.generation=C.deals.generation+1
                U.refreshSettings()
            end
        end)
    end
    local fields={}
    local keys={{"ahCut","AH commission (%)"},{"expiryDays","Expiry history (days)"},{"holdDip","Hold price dip (%)"},
        {"minDEMargin","Minimum DE margin (%)"},{"minAHMargin","Minimum AH margin (%)"},{"minExtraCopper","Minimum extra copper"},{"maxPriceAgeHours","Max provider age (hours)"},{"personalSaleDays","Own sale history (days)"}}
    for i,pair in ipairs(keys) do fields[pair[1]]=edit(parent,pair[2],0,-35-(i-1)*29,s[pair[1]]) end
    for i=1,6 do fields["weight"..i]=edit(parent, (i==6 and "5+ expiries" or (i-1).." expiries").." (%)",340,-35-(i-1)*29,s.expiryWeights[i],56) end
    local switches={}
    switches.enabled=checkbox(parent,"Enable Companion",0,-255,s.enabled,function(v)s.enabled=v;if not v then C.deals.setActive(false) end;C.deals.generation=C.deals.generation+1 end)
    switches.tooltip=checkbox(parent,"Enable tooltip",0,-282,s.tooltip,function(v)s.tooltip=v end)
    switches.showMarket=checkbox(parent,"Show market values",0,-309,s.showMarket,function(v)s.showMarket=v end)
    switches.showRecommendation=checkbox(parent,"Show recommendation",0,-336,s.showRecommendation,function(v)s.showRecommendation=v end)
    switches.showVendor=checkbox(parent,"Show vendor value",340,-226,s.showVendor,function(v)s.showVendor=v end)
    switches.showDE=checkbox(parent,"Show DE value",340,-253,s.showDE,function(v)s.showDE=v end)
    switches.allowUnverifiedLiquidation=checkbox(parent,"Allow unverified AH liquidation",340,-280,s.allowUnverifiedLiquidation,function(v)s.allowUnverifiedLiquidation=v end)
    switches.minimap=checkbox(parent,"Show minimap button",340,-307,s.minimap,function(v)s.minimap=v;U.updateMinimap() end)
    switches.usePersonalSales=checkbox(parent,"Cap resale by own actual sales",340,-334,s.usePersonalSales,function(v)s.usePersonalSales=v;C.deals.generation=C.deals.generation+1 end)
    switches.useAdaptiveSales=checkbox(parent,"Adapt to own sale outcomes",340,-202,s.useAdaptiveSales,function(v)s.useAdaptiveSales=v end)
    local feedback=text(parent,"GameFontHighlightSmall","Numeric settings take effect on Save.",0,-369,620)
    U.refreshSettings=function()
        s=C.db.settings
        profileLabel:SetText("Profile: "..s.sellingProfile)
        for _,pair in ipairs(keys) do fields[pair[1]]:SetText(tostring(s[pair[1]])) end
        for i=1,6 do fields["weight"..i]:SetText(tostring(s.expiryWeights[i])) end
        for k,b in pairs(switches) do b:SetChecked(s[k]) end
    end
    button(parent,"Save",340,-365,90,function()
        if C.readOnly then feedback:SetText("Newer settings schema — read-only.");return end
        for _,pair in ipairs(keys) do s[pair[1]]=tonumber(fields[pair[1]]:GetText()) or s[pair[1]] end
        for i=1,6 do s.expiryWeights[i]=tonumber(fields["weight"..i]:GetText()) or s.expiryWeights[i] end
        local profile=C.sellingProfiles[s.sellingProfile]
        if profile then
            for k,v in pairs(profile) do
                if type(v)=="table" then
                    for i,n in ipairs(v) do if s[k][i]~=n then s.sellingProfile="Custom" end end
                elseif s[k]~=v then s.sellingProfile="Custom" end
            end
        end
        C.sanitizeSettings();C.deals.generation=C.deals.generation+1;U.refreshSettings();feedback:SetText("Settings saved.")
    end)
    button(parent,"Reset defaults",440,-365,130,function()
        if C.readOnly then return end
        C.resetSettings();C.deals.generation=C.deals.generation+1;U.refreshSettings();U.updateMinimap();feedback:SetText("Defaults restored.")
    end)
end

local function deals(parent)
    local D=C.deals
    text(parent,"GameFontNormalLarge","Deal Finder",0,-4,350)
    local status=text(parent,"GameFontHighlightSmall","",0,-31,650)
    local hint=text(parent,"GameFontHighlightSmall","",0,-50,650)
    local filter="All";local pool={}
    local capture,refresh,render
    capture=button(parent,"Start capture",0,-75,120,function()
        if D.active then D.setActive(false) else D.setActive(true) end
        render()
    end)
    button(parent,"Analyze",130,-75,100,function()
        C.ledger.refresh();D.analyze();render()
    end)
    button(parent,"Clear",240,-75,80,function() D.clear();render() end)
    for i,route in ipairs({"All","AH","Vendor","Disenchant"}) do
        button(parent,route,(i-1)*100,-108,95,function()filter=route;render() end)
    end
    local review=checkbox(parent,"Show Review estimates",414,-108,C.db.settings.dealShowReview,function(v)
        C.db.settings.dealShowReview=v;render()
    end)
    for _,col in ipairs({{"Item",4,210},{"Qty",217,48},{"Route",272,108},{"Cost",380,90},{"Est. profit",476,93},{"ROI",579,68}}) do
        text(parent,"GameFontHighlightSmall",col[1],col[2],-146,col[3])
    end
    local scroll=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",parent,"TOPLEFT",2,-168);scroll:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-28,4)
    local body=CreateFrame("Frame",nil,scroll);body:SetSize(640,1);scroll:SetScrollChild(body)
    function render()
        capture:SetText(D.active and "Pause capture" or "Start capture")
        if D.open and D.ready() and C.db.settings.enabled then capture:Enable() else capture:Disable() end
        review:SetChecked(C.db.settings.dealShowReview)
        local now=C.now();local count=0
        for _,snap in pairs(D.snapshots) do if now-snap.time<=D.ttl then count=count+1 end end
        local current=D.analyzedGeneration==D.generation
        if not D.ready() then status:SetText("Auction House API unavailable.")
        elseif not D.open then status:SetText("Open the Auction House, then start capture.")
        else status:SetText((D.active and "Capturing existing searches" or "Capture paused").." | "..count.." recent result sets") end
        local index,hidden=0,0
        for _,r in ipairs(current and D.open and C.db.settings.enabled and D.rows or {}) do
            if now-r.stamp<=D.ttl and (filter=="All" or filter==r.route) then
                if r.review and not C.db.settings.dealShowReview then hidden=hidden+1
                else
                    index=index+1
                    local row=pool[index]
                    if not row then
                        row=CreateFrame("Button",nil,body);row:SetSize(638,22)
                        row.name=text(row,"GameFontHighlightSmall","",4,-3,210)
                        row.qty=text(row,"GameFontHighlightSmall","",217,-3,48)
                        row.route=text(row,"GameFontHighlightSmall","",272,-3,105)
                        row.cost=text(row,"GameFontHighlightSmall","",380,-3,93)
                        row.profit=text(row,"GameFontHighlightSmall","",476,-3,93)
                        row.roi=text(row,"GameFontHighlightSmall","",579,-3,60)
                        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
                        row:SetScript("OnEnter",function(self)
                            local r=self.result
                            if not GameTooltip or not r then return end
                            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                            GameTooltip:SetHyperlink(r.link)
                            GameTooltip:AddLine("Companion Deal Finder",.32,.87,.64)
                            GameTooltip:AddLine(r.review and "Review estimate" or "Conservative candidate",.98,.72,.31)
                            GameTooltip:AddLine(r.reason,.72,.77,.83,true)
                            GameTooltip:AddDoubleLine("Est. proceeds",C.money(r.value))
                            GameTooltip:AddDoubleLine("Evidence",r.evidence or "Unknown")
                            if r.competition then GameTooltip:AddDoubleLine("Remaining competing price",C.money(r.competition)) end
                            if r.offerCount then GameTooltip:AddDoubleLine("Observed offer rows",r.offerCount) end
                            if r.rate then GameTooltip:AddDoubleLine("Regional sale rate",string.format("%.1f%%",r.rate*100)) end
                            if r.trend then
                                GameTooltip:AddDoubleLine("24h observed change",string.format("%+.1f%%",r.trend.change))
                                GameTooltip:AddDoubleLine("24h price range / median",string.format("%.1f%%",r.trend.spread))
                            end
                            if r.personal then GameTooltip:AddDoubleLine("Own sale median",C.money(r.personal.median)) end
                            GameTooltip:AddDoubleLine("Snapshot age",math.max(0,C.now()-r.stamp).."s")
                            GameTooltip:AddLine("Recheck availability and final quote before buying.",.72,.77,.83,true)
                            GameTooltip:Show()
                        end)
                        row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
                        pool[index]=row
                    end
                    row:ClearAllPoints();row:SetPoint("TOPLEFT",body,"TOPLEFT",0,-(index-1)*23)
                    row.result=r
                    row.name:SetText(r.name);row.qty:SetText(r.qty)
                    row.route:SetText(r.review and (r.route.." *") or r.route)
                    local color=r.review and C.colors.Hold or C.colors[r.route] or C.colors.Hold
                    row.route:SetTextColor(unpack(color))
                    row.cost:SetText(C.money(r.cost));row.profit:SetText(C.money(r.profit))
                    row.roi:SetText(string.format("%.0f%%",r.roi));row:Show()
                end
            end
        end
        for i=index+1,#pool do pool[i]:Hide();pool[i].result=nil end
        body:SetHeight(math.max(1,index*23))
        if not D.open then hint:SetText("No requests or purchases are made by the Companion.")
        elseif not current and count>0 then hint:SetText("New results available. Analyze to calculate fresh candidates.")
        elseif count==0 then hint:SetText("Run an AH item search, TSM Shopping or Sniper scan; then Analyze.")
        else hint:SetText(index.." results | "..hidden.." review hidden | "..(D.analyzedItems or 0).." item types | * Review, "..D.ttl.."s expiry") end
    end
    local elapsed,previous=0,nil
    parent:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=1 then
            elapsed=0
            local now,n=C.now(),0
            for _,snap in pairs(D.snapshots) do if now-snap.time<=D.ttl then n=n+1 end end
            local fingerprint=table.concat({D.generation,tostring(D.active),tostring(D.open),n},":")
            if fingerprint~=previous then previous=fingerprint;render() end
        end
    end)
    U.refreshDeals=render
    render()
end
local function dealRules(parent)
    local s=C.db.settings
    text(parent,"GameFontNormalLarge","Deal Finder rules",0,-4,620)
    local keys={{"dealMinProfit","Min. net profit (copper)"},{"dealMinROI","Min. profit / cost (%)"},
        {"dealMaxBuyout","Max. purchase (copper; 0=off)"},{"dealMinSaleRate","Min. regional sale rate (%)"},
        {"dealReserve","AH listing reserve (%)"},{"dealDEHaircut","DE risk discount (%)"},
        {"dealMaxCommodityQty","Max. commodity units"}}
    local fields={}
    for i,pair in ipairs(keys) do fields[pair[1]]=edit(parent,pair[2],0,-42-(i-1)*33,s[pair[1]],95) end
    text(parent,"GameFontHighlightSmall","Vendor uses fixed merchant proceeds. AH estimates deduct commission and reserve, and never exceed known competing prices. DE estimates always require review.",330,-43,340)
    text(parent,"GameFontHighlightSmall","Only complete AH results with recent provider data and sufficient regional demand qualify as conservative AH candidates. Results expire after two minutes.",330,-135,340)
    local feedback=text(parent,"GameFontHighlightSmall","Changes apply after analyzing again.",0,-297,660)
    U.refreshRules=function()
        s=C.db.settings
        for _,pair in ipairs(keys) do fields[pair[1]]:SetText(tostring(s[pair[1]])) end
    end
    button(parent,"Save rules",0,-327,125,function()
        if C.readOnly then feedback:SetText("Settings are read-only.");return end
        for _,pair in ipairs(keys) do s[pair[1]]=tonumber(fields[pair[1]]:GetText()) or s[pair[1]] end
        C.sanitizeSettings();C.deals.generation=C.deals.generation+1;U.refreshRules()
        feedback:SetText("Rules saved. Return to Deals and Analyze.")
    end)
    button(parent,"Reset deal rules",137,-327,140,function()
        if C.readOnly then feedback:SetText("Settings are read-only.");return end
        for _,pair in ipairs(keys) do s[pair[1]]=C.defaults[pair[1]] end
        C.deals.generation=C.deals.generation+1;U.refreshRules();feedback:SetText("Deal rules restored.")
    end)
end

function U.showPage(page)
    U.page=page;setHeader()
    U.pages=U.pages or {}
    for _,frame in pairs(U.pages) do frame:Hide() end
    local parent=U.pages[page]
    if not parent then
        parent=newPage();U.pages[page]=parent
        if page=="Inventory" then inventory(parent) elseif page=="Market" then market(parent)
        elseif page=="Deals" then deals(parent) elseif page=="Deal Rules" then dealRules(parent) else settings(parent) end
    elseif page=="Inventory" then U.refreshInventory(true)
    elseif page=="Market" then U.refreshMarket()
    elseif page=="Deals" then U.refreshDeals()
    elseif page=="Deal Rules" then U.refreshRules()
    else U.refreshSettings() end
    parent:Show()
    for title,b in pairs(U.tabs) do if title==page then b:Disable() else b:Enable() end end
end
function U.open(page)
    if page then U.page=page end
    if not U.frame then
        local f=CreateFrame("Frame","TSMCompanionMainFrame",UIParent,"BackdropTemplate")
        U.frame=f;f:SetSize(726,522);f:SetPoint("CENTER");f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag("LeftButton");f:SetClampedToScreen(true)
        f:SetFrameStrata("DIALOG")
        f:SetScript("OnDragStart",f.StartMoving);f:SetScript("OnDragStop",f.StopMovingOrSizing)
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        f:SetBackdropColor(.045,.065,.09,.97);f:SetBackdropBorderColor(.19,.28,.32,1)
        local header=text(f,"GameFontNormalLarge","TSM Forever Companion",16,-13,420);header:SetTextColor(.32,.87,.64)
        U.status=text(f,"GameFontHighlightSmall","",16,-39,630)
        local close=CreateFrame("Button",nil,f,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-3,-3)
        U.tabs={};for i,label in ipairs({"Inventory","Deals","Market","Settings","Deal Rules"}) do
            U.tabs[label]=button(f,label,16+(i-1)*130,-59,120,function() U.showPage(label) end)
        end
        if UISpecialFrames then table.insert(UISpecialFrames,"TSMCompanionMainFrame") end
    end
    U.frame:Show();U.showPage(U.page)
end
function U.toggle() if U.frame and U.frame:IsShown() then U.frame:Hide() else U.open() end end
function U.updateMinimap()
    if not Minimap then return end
    if not U.minimap then
        local b=CreateFrame("Button","TSMCompanionMinimapButton",Minimap)
        b:SetSize(24,24);b:SetFrameStrata("MEDIUM");b:SetPoint("TOPRIGHT",Minimap,"TOPRIGHT",0,-16)
        local icon=b:CreateTexture(nil,"ARTWORK")
        icon:SetSize(18,18);icon:SetPoint("CENTER");icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
        local mask=b:CreateMaskTexture()
        mask:SetAllPoints(icon);mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        icon:AddMaskTexture(mask)
        local border=b:CreateTexture(nil,"OVERLAY")
        border:SetSize(42,42);border:SetPoint("TOPLEFT",b,"TOPLEFT",0,0)
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        b:SetScript("OnClick",function() U.toggle() end)
        b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_LEFT");GameTooltip:SetText("TSM Forever Companion");GameTooltip:Show() end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        U.minimap=b
        local watcher=CreateFrame("Frame",nil,Minimap)
        local elapsed,grace=0,0
        watcher:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed<.05 then return end
            if not C.db.settings.minimap then b:Hide();grace=0
            elseif Minimap:IsMouseOver() or (b:IsShown() and b:IsMouseOver()) then
                grace=.25;b:Show()
            else
                grace=math.max(0,grace-elapsed)
                if grace==0 then b:Hide() end
            end
            elapsed=0
        end)
        b:Hide()
    end
    if not C.db.settings.minimap then U.minimap:Hide()
    elseif Minimap:IsMouseOver() then U.minimap:Show() end
end
function U.registerNative()
    if not Settings or not Settings.RegisterCanvasLayoutCategory or not Settings.RegisterAddOnCategory then return end
    local panel=CreateFrame("Frame");panel.name="TSM Forever Companion"
    text(panel,"GameFontNormalLarge","TSM Forever Companion",15,-15,450)
    button(panel,"Open Companion",15,-50,180,function() U.open() end)
    local ok,category=pcall(Settings.RegisterCanvasLayoutCategory,panel,panel.name)
    if ok and category then pcall(Settings.RegisterAddOnCategory,category) end
end
