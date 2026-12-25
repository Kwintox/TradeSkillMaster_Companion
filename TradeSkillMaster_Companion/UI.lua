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
    frame:SetPoint("TOPLEFT",U.frame,"TOPLEFT",16,-83)
    frame:SetPoint("BOTTOMRIGHT",U.frame,"BOTTOMRIGHT",-16,15)
    return frame
end
-- Reuse page frames on reopening. Rebuild only inventory list rows after a refresh.
local money=C.money
local neutral={.74,.79,.84}
local green={.32,.87,.64}
local red={1,.42,.42}
local actionLabel=C.actionLabels
local function color(label,rgb) label:SetTextColor(unpack(rgb)) end

local function surface(parent,x,y,w,h,r,g,b)
    local fill=parent:CreateTexture(nil,"BACKGROUND")
    fill:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    fill:SetSize(w,h)
    fill:SetColorTexture(r,g,b,1)
    return fill
end
local function flatButton(parent,label,x,y,w,onClick)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(w,26)
    b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    b:SetNormalFontObject("GameFontHighlightSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b:SetDisabledFontObject("GameFontNormalSmall")
    surface(b,0,0,w,26,.10,.15,.19)
    local active=surface(b,0,-24,w,2,.32,.87,.64)
    active:Hide()
    b.selected=active
    local highlight=b:CreateTexture(nil,"HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(.9,.95,1,.10)
    b:SetText(label)
    b:SetScript("OnClick",onClick)
    return b
end
local function setHeader()
    U.status:SetText(C.market.tsmStatus())
end
local function itemName(label,name)
    -- Avoid splitting a hyperlink or a multibyte character.
    label:SetText(name)
    if label.SetMaxLines then label:SetMaxLines(1) end
end
local function inventory(parent)
    local opts={action=U.filter,sort="Value"}
    text(parent,"GameFontNormalLarge","Your bags",0,-4,310)
    local summary=text(parent,"GameFontHighlightSmall","",350,-9,240)
    summary:SetJustifyH("RIGHT")
    local refreshRows
    flatButton(parent,"Refresh",608,0,82,function() refreshRows(true) end)

    local filter,menu
    local routes=C.inventory.routes
    local cards={}
    for i,action in ipairs(routes) do
        local x=(i-1)*234
        local card=CreateFrame("Button",nil,parent)
        card:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-39)
        card:SetSize(222,38)
        surface(card,0,0,222,38,.085,.125,.16)
        card.selected=surface(card,0,-36,222,2,unpack(C.colors[action]))
        local value=text(card,"GameFontHighlight","",115,-11,97)
        value:SetJustifyH("RIGHT")
        card.value=value
        local label=text(card,"GameFontHighlightSmall",actionLabel[action],10,-12,105)
        color(label,C.colors[action])
        local highlight=card:CreateTexture(nil,"HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(.9,.95,1,.10)
        card:SetScript("OnClick",function()
            if opts.route==action then opts.route=nil else opts.route=action end
            opts.action="All"
            U.filter="All"
            filter:SetText(opts.route and actionLabel[opts.route] or "All actions")
            menu:Hide()
            refreshRows(false)
        end)
        card:SetScript("OnEnter",function(self)
            if not GameTooltip then return end
            local count=C.inventory.routeCounts[action] or 0
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(count..(count==1 and " item entry" or " item entries"))
            GameTooltip:Show()
        end)
        card:SetScript("OnLeave",function(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        cards[action]=card
    end

    local search=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    search:SetSize(216,26)
    search:SetPoint("TOPLEFT",parent,"TOPLEFT",6,-91)
    search:SetAutoFocus(false)
    local placeholder=text(search,"GameFontDisableSmall","Search bags",6,-7,197)
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    filter=flatButton(parent,"All actions",236,-91,140,function()
        if menu:IsShown() then menu:Hide() else menu:Show() end
    end)
    local arrow=filter:CreateTexture(nil,"ARTWORK")
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    arrow:SetSize(14,14)
    arrow:SetPoint("RIGHT",filter,"RIGHT",-5,0)
    menu=CreateFrame("Frame",nil,filter,"BackdropTemplate")
    menu:SetSize(140,138)
    menu:SetPoint("TOPLEFT",filter,"BOTTOMLEFT",0,-2)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
    menu:SetBackdropColor(.045,.065,.09,1)
    for i,action in ipairs({"All","AH","Disenchant","Vendor","Hold"}) do
        local label=actionLabel[action] or "All actions"
        flatButton(menu,label,2,-2-(i-1)*27,136,function()
            U.filter=action
            opts.action=action
            opts.route=nil
            filter:SetText(label)
            menu:Hide()
            refreshRows(false)
        end)
    end
    parent:SetScript("OnHide",function() menu:Hide();search:ClearFocus() end)
    menu:Hide()

    surface(parent,0,-130,690,25,.085,.12,.15)
    text(parent,"GameFontHighlightSmall","Item",10,-137,305)
    text(parent,"GameFontHighlightSmall","Do this",418,-137,130)
    local valueHeader=text(parent,"GameFontHighlightSmall","Est. total",555,-137,110)
    valueHeader:SetJustifyH("RIGHT")
    local empty=text(parent,"GameFontDisable","No items to show.",10,-176,660)
    local scroll=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",parent,"TOPLEFT",0,-157)
    scroll:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-26,5)
    local body=CreateFrame("Frame",nil,scroll)
    body:SetSize(668,1)
    scroll:SetScrollChild(body)
    local pool={}
    function refreshRows(reload)
        if reload then C.ledger.refresh();C.inventory.refresh();setHeader() end
        for _,action in ipairs(routes) do
            local card=cards[action]
            card.value:SetText(money(C.inventory.totals[action]))
            card.selected:SetShown(opts.route==action)
        end
        local routeLabel=opts.route=="AH" and "AH" or actionLabel[opts.route]
        valueHeader:SetText(routeLabel and routeLabel.." total" or "Est. total")
        local rows=C.inventory.select(C.inventory.rows,opts)
        for index,r in ipairs(rows) do
            local row=pool[index]
            if not row then
                row=CreateFrame("Button",nil,body)
                row:SetSize(668,29)
                row:SetPoint("TOPLEFT",body,"TOPLEFT",0,-(index-1)*29)
                if index%2==0 then surface(row,0,0,668,29,.065,.09,.12) end
                row.name=text(row,"GameFontHighlight","",10,-8,335)
                row.qty=text(row,"GameFontHighlightSmall","",355,-9,52)
                color(row.qty,neutral)
                row.action=text(row,"GameFontHighlightSmall","",418,-9,130)
                row.value=text(row,"GameFontHighlight","",555,-8,110)
                row.value:SetJustifyH("RIGHT")
                row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
                row:SetScript("OnEnter",function(self)
                    if GameTooltip and self.link and not menu:IsShown() then
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                        GameTooltip:SetHyperlink(self.link)
                        GameTooltip:Show()
                    end
                end)
                row:SetScript("OnLeave",function(self)
                    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
                end)
                pool[index]=row
            end
            row.link=r.link
            row.companionInventoryItem=r
            local value=C.inventory.displayTotal(r,opts.route)
            itemName(row.name,r.name or r.link or "Unknown item")
            row.qty:SetText(r.quantity>1 and "x"..r.quantity or "")
            row.action:SetText(actionLabel[r.action] or "Hold")
            color(row.action,C.colors[r.action] or C.colors.Hold)
            row.value:SetText(value and money(value) or "—")
            color(row.value,r.action=="Hold" and neutral or {1,1,1})
            row:Show()
        end
        for i=#rows+1,#pool do
            pool[i]:Hide()
            pool[i].link=nil
            pool[i].companionInventoryItem=nil
        end
        empty:SetShown(#rows==0)
        summary:SetText("Est. bag value  |cffffffff"..money(C.inventory.bagValue).."|r")
        body:SetHeight(math.max(1,#rows*29))
        scroll:SetVerticalScroll(0)
    end
    search:SetScript("OnTextChanged",function(self)
        menu:Hide()
        opts.query=self:GetText()
        placeholder:SetShown(opts.query=="")
        refreshRows(false)
    end)
    U.refreshInventory=refreshRows
    refreshRows(true)
end
local function market(parent)
    text(parent,"GameFontNormalLarge","Last 30 days",0,-4,300)
    flatButton(parent,"Refresh",608,0,82,function() C.ledger.refresh();U.refreshMarket() end)
    local function metric(label,x)
        surface(parent,x,-40,222,72,.085,.125,.16)
        local title=text(parent,"GameFontHighlightSmall",label,x+12,-52,200)
        color(title,neutral)
        return text(parent,"GameFontNormalLarge","—",x+12,-76,200)
    end
    local net=metric("AH earnings",0)
    local change=text(parent,"GameFontHighlightSmall","",12,-95,200)
    local quantity=metric("Items sold",234)
    local profit=metric("Profit on tracked buys",468)
    local sellerTitle=text(parent,"GameFontNormal","Top sales",0,-131,210)
    local info=text(parent,"GameFontDisableSmall","",0,-162,680)
    local sellers={}
    for i=1,5 do
        local y=-158-(i-1)*28
        local f=CreateFrame("Frame",nil,parent)
        f:SetSize(690,27)
        f:SetPoint("TOPLEFT",parent,"TOPLEFT",0,y)
        surface(f,0,0,690,27,.065,.09,.12)
        local name=text(f,"GameFontHighlight","",10,-7,470)
        local value=text(f,"GameFontHighlightSmall","",480,-8,198)
        value:SetJustifyH("RIGHT")
        sellers[i]={frame=f,name=name,value=value}
    end
    local details=CreateFrame("Frame",nil,parent)
    details:SetAllPoints()
    local detailsButton
    local function showDetails(show)
        details:SetShown(show)
        sellerTitle:SetShown(not show)
        for _,row in ipairs(sellers) do row.frame:SetShown(not show and row.hasSale==true) end
        info:SetShown(not show and not sellers[1].hasSale)
        detailsButton:SetText(show and "Top sales" or "Details")
    end
    detailsButton=flatButton(parent,"Details",608,-124,82,function() showDetails(not details:IsShown()) end)
    detailsButton:SetFrameLevel(details:GetFrameLevel()+1)
    text(details,"GameFontNormal","About these numbers",0,-131,450)
    local function detail(label,y)
        surface(details,0,y,690,28,.065,.09,.12)
        text(details,"GameFontHighlightSmall",label,10,y-8,238)
        return text(details,"GameFontHighlightSmall","",252,y-8,420)
    end
    local gross=detail("Sales before AH cut",-160)
    local coverage=detail("Items with a tracked buy",-190)
    local snapshots=detail("Automatic AH history",-220)
    local source=detail("Sales data",-250)
    local de=detail("Recorded disenchants",-280)
    local previous=detail("Previous 30-day AH earnings",-310)
    local collector=detail("Optional TSM collector",-340)
    local waiting={}
    local learning=text(parent,"GameFontHighlightSmall","",0,-378,685)
    text(parent,"GameFontDisableSmall","Hold Shift on an item to see why it got its advice.",0,-398,685)
    U.refreshMarket=function()
        setHeader()
        local L=C.ledger
        local sales,ranked=L.salesSummary()
        waiting={}
        local p=L.profit
        net:SetText(sales and money(sales.net) or "—")
        local delta=sales and sales.change
        if delta then
            local rounded=math.floor(math.abs(delta)+.5)
            local prefix=rounded==0 and "" or delta>0 and "+" or "-"
            change:SetText(prefix..rounded.."% vs previous 30 days")
            color(change,rounded==0 and neutral or delta>0 and green or red)
        else
            change:SetText("")
        end
        previous:SetText(sales and sales.previousNet and money(sales.previousNet) or "No prior sales to compare")
        quantity:SetText(sales and tostring(sales.quantity) or "—")
        local pnl=p and p.matched>0 and p.profit
        profit:SetText(pnl and ((pnl<0 and "-" or pnl>0 and "+" or "")..money(math.abs(pnl))) or "—")
        color(profit,pnl and (pnl>0 and green or pnl<0 and red or neutral) or neutral)
        for i,row in ipairs(sellers) do
            local sale=ranked[i]
            row.hasSale=sale~=nil
            if sale then
                local id=tonumber(sale.item:match("^i:(%d+)"))
                local getName=C_Item and C_Item.GetItemNameByID
                local name=id and ((getName and getName(id)) or (GetItemInfo and GetItemInfo(id)))
                if id and not name then waiting[id]=true end
                itemName(row.name,name or (id and ("Item #"..id) or sale.item))
                row.value:SetText(money(sale.net))
            end
        end
        info:SetText(sales and "No auction sales recorded yet." or "No saved auction sales data.")
        gross:SetText(sales and money(sales.gross) or "Unavailable")
        coverage:SetText(p and (p.matched.." of "..(p.matched+p.unmatched).." sold") or "Purchase history unavailable")
        snapshots:SetText(C.market.searchStatus())
        collector:SetText(C.market.feedStatus())
        source:SetText(L.priceReady and "Last saved TSM records" or "Unavailable")
        de:SetText(tostring(C.disenchant.historyCount()))
        local status
        if not C.db.settings.useAdaptiveSales then status="Off"
        elseif not L.priceReady or not L.expiryReady then status="Waiting for saved sales and expiries"
        else status="On · Needs 5 sales or expiries per item" end
        learning:SetText("Advice from your history  |cffffffff"..status.."|r")
        showDetails(details:IsShown())
    end
    parent:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    parent:SetScript("OnEvent",function(self,_,id,success)
        if success and waiting[id] and self:IsVisible() then U.refreshMarket() end
    end)
    details:Hide()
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
    local keys={{"ahCut","AH commission (%)"},{"expiryDays","Expiry history (days)"},{"holdDip","Min. dip before rebound (%)"},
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
    flatButton(parent,"Deal rules",566,-365,124,function() U.showPage("Deal Rules") end)
    local feedback=text(parent,"GameFontHighlightSmall","Numeric settings take effect on Save.",0,-369,330)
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
    text(parent,"GameFontNormalLarge","Find deals",0,-4,350)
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
    local review=checkbox(parent,"Show uncertain deals",414,-108,C.db.settings.dealShowReview,function(v)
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
                    color(row.route,r.review and C.colors.Hold or C.colors[r.route] or C.colors.Hold)
                    row.cost:SetText(C.money(r.cost));row.profit:SetText(C.money(r.profit))
                    row.roi:SetText(string.format("+%.0f%%",r.roi));color(row.roi,r.review and C.colors.Hold or green);row:Show()
                end
            end
        end
        for i=index+1,#pool do pool[i]:Hide();pool[i].result=nil end
        body:SetHeight(math.max(1,index*23))
        if not D.open then hint:SetText("")
        elseif not current and count>0 then hint:SetText("Click Analyze to check these results.")
        elseif count==0 then hint:SetText("Run a search in the Auction House or TSM.")
        elseif hidden>0 then hint:SetText(index.." deals shown · "..hidden.." uncertain")
        elseif index==0 then hint:SetText("No deals met your rules for this view.")
        else hint:SetText(index.." deals shown") end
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
    text(parent,"GameFontNormalLarge","Deal Finder rules",0,-4,530)
    flatButton(parent,"Settings",566,0,124,function() U.showPage("Settings") end)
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
    for title,b in pairs(U.tabs) do
        local selected=title==page or (title=="Settings" and page=="Deal Rules")
        b.selected:SetShown(selected)
        if title==page then b:Disable() else b:Enable() end
    end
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
        local header=text(f,"GameFontNormalLarge","TSM Forever Companion",16,-13)
        header:SetTextColor(.32,.87,.64)
        local version=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        version:SetPoint("LEFT",header,"RIGHT",10,0)
        version:SetText("v"..C.version)
        color(version,neutral)
        U.status=text(f,"GameFontHighlightSmall","",390,-18,294)
        U.status:SetJustifyH("RIGHT")
        color(U.status,neutral)
        local elapsed=0
        f:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=15 then elapsed=0;setHeader() end
        end)
        local close=CreateFrame("Button",nil,f,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-3,-3)
        U.tabs={};for i,label in ipairs({"Inventory","Deals","Market","Settings"}) do
            U.tabs[label]=flatButton(f,label,16+(i-1)*175,-45,165,function() U.showPage(label) end)
        end
        if UISpecialFrames then table.insert(UISpecialFrames,"TSMCompanionMainFrame") end
    end
    U.frame:Show();U.showPage(U.page)
end
function U.toggle() if U.frame and U.frame:IsShown() then U.frame:Hide() else U.open() end end
function U.updateMinimap(reset)
    if not Minimap then return end
    local settings=C.db.settings
    if reset and not C.readOnly then settings.minimapAngle=C.defaults.minimapAngle end
    local function place(button,angle)
        local width,height=Minimap:GetSize()
        button:ClearAllPoints()
        button:SetPoint("CENTER",Minimap,"CENTER",math.cos(angle)*width/2,math.sin(angle)*height/2)
    end
    if not U.minimap then
        local b=CreateFrame("Button","TSMCompanionMinimapButton",Minimap)
        b:SetSize(31,31)
        b:SetFrameLevel(Minimap:GetFrameLevel()+6)
        local background=b:CreateTexture(nil,"BACKGROUND")
        background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        background:SetSize(20,20)
        background:SetPoint("TOPLEFT",7,-5)
        local icon=b:CreateTexture(nil,"ARTWORK")
        icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
        icon:SetTexCoord(.05,.95,.05,.95)
        icon:SetSize(17,17)
        icon:SetPoint("TOPLEFT",7,-6)
        local rim=b:CreateTexture(nil,"OVERLAY")
        rim:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        rim:SetSize(53,53)
        rim:SetPoint("TOPLEFT")
        b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnClick",function() U.toggle() end)
        b:SetScript("OnEnter",function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:SetText("TSM Forever Companion")
            GameTooltip:AddLine("Click to open. Drag to move.",.74,.79,.84)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        b:SetScript("OnDragStart",function(self)
            if C.readOnly then return end
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            self:SetScript("OnUpdate",function()
                local cx,cy=Minimap:GetCenter()
                if not cx or not cy then return end
                local x,y=GetCursorPosition()
                local scale=Minimap:GetEffectiveScale()
                local width,height=Minimap:GetSize()
                if width<=0 or height<=0 then return end
                x,y=(x/scale-cx)/width,(y/scale-cy)/height
                if x*x+y*y<.01 then return end
                local angle=math.atan2(y,x)
                C.db.settings.minimapAngle=angle
                place(self,angle)
            end)
        end)
        b:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
        b:SetScript("OnHide",function(self) self:SetScript("OnUpdate",nil) end)
        U.minimap=b
    end
    place(U.minimap,settings.minimapAngle)
    U.minimap:SetShown(settings.minimap)
end
function U.registerNative()
    if not Settings or not Settings.RegisterCanvasLayoutCategory or not Settings.RegisterAddOnCategory then return end
    local panel=CreateFrame("Frame");panel.name="TSM Forever Companion"
    text(panel,"GameFontNormalLarge","TSM Forever Companion",15,-15,450)
    button(panel,"Open Companion",15,-50,180,function() U.open() end)
    local ok,category=pcall(Settings.RegisterCanvasLayoutCategory,panel,panel.name)
    if ok and category then pcall(Settings.RegisterAddOnCategory,category) end
end
