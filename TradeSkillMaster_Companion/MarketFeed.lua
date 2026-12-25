-- Read optional locally generated data from the separate companion data addon.
-- A public release never includes market snapshots.
local _, C = ...
local data = _G.TSMCompanionLocalMarketFeed
C.marketFeedLoaded=type(data)=="table" and data.schema==1 and type(data.realms)=="table"
C.feed=C.marketFeedLoaded and data or {schema=1,realms={}}
