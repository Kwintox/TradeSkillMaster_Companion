local name,C=...
local frame=CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED");frame:RegisterEvent("PLAYER_LOGIN")
for _,event in ipairs({"AUCTION_HOUSE_SHOW","AUCTION_HOUSE_CLOSED","ITEM_SEARCH_RESULTS_UPDATED","COMMODITY_SEARCH_RESULTS_UPDATED"}) do
    pcall(frame.RegisterEvent,frame,event)
end
local initialized=false
local function login()
    if initialized then return end
    if not C.db then C.loadDB() end
    initialized=true
    C.ledger.refresh();C.market.prune()
    C.installTooltip();C.ui.registerNative();C.ui.updateMinimap()
    if C.readOnly then C.message("A newer saved-data schema was detected; settings are read-only.") end
    if C_Timer and C_Timer.After then
        C_Timer.After(2,function()
            C.ledger.refresh()
            if C.db.settings.enabled then C.inventory.refresh() end
        end)
    end
end
frame:SetScript("OnEvent",function(_,event,addon)
    if event=="ADDON_LOADED" and addon==name then
        C.loadDB()
        SLASH_TSMCOMPANION1="/tsmfc"
        SlashCmdList.TSMCOMPANION=function(msg)
            msg=(msg or ""):lower():match("^%s*(.-)%s*$")
            if msg=="refresh" then C.ledger.refresh();C.inventory.refresh();C.message("Refreshed carried inventory and saved ledger.")
            elseif msg=="deals" then C.ui.open("Deals")
            elseif msg=="resetminimap" then C.ui.updateMinimap(true)
            else C.ui.toggle() end
        end
        _G.TSMCompanion_Open=function() C.ui.toggle() end
    elseif event=="PLAYER_LOGIN" then login()
    elseif event=="AUCTION_HOUSE_SHOW" then C.deals.onOpen()
    elseif event=="AUCTION_HOUSE_CLOSED" then C.deals.onClose()
    elseif event=="ITEM_SEARCH_RESULTS_UPDATED" then pcall(C.deals.capture,"Item",addon)
    elseif event=="COMMODITY_SEARCH_RESULTS_UPDATED" then pcall(C.deals.capture,"Commodity",addon)
    end
end)
