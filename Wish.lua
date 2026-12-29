local addonName, ns = ...
-- =============================================================
-- WISH LIST
-- Items you want, several per slot, saved per character. An entry is one item (one suffix of a
-- random-suffix item), any suffix of an item, or a loose entry: any item for a slot with one of
-- some suffixes, in a level range. At the Auction House a panel beside it searches for every
-- entry and marks what is for sale and which of it beats your gear. The player buys.
-- Loaded after View.lua.
-- =============================================================
local SGJ = _G["MSC"] or _G["SharpiesGearJudge"]
local Roadmap = SGJ and SGJ.Roadmap
if not (Roadmap and Roadmap.UI and Roadmap.ItemKey) then return end

local L = SGJ.L or setmetatable({}, { __index = function(_, k) return k end })
local UI = Roadmap.UI
local TC, THex = UI.TC, UI.THex
local GetItemInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
local GetItemIcon = GetItemIcon or (C_Item and C_Item.GetItemIconByID)
local GetItemInfoInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
local ItemKey, ColoredName, Money = Roadmap.ItemKey, Roadmap.ColoredName, Roadmap.Money

local GREY = "|cff999999"
local MAX_WISHES = 60
local MAX_KEYS = 20 -- item listings searched per entry (a loose entry can match many items)
-- The game sends results in batches. Further batches asked for per browse or listing, at most: each is
-- one of the Auction House's 100 searches a minute.
local MAX_MORE = 3

local function ItemID(link) return link and tonumber(tostring(link):match("item:(%d+)")) or nil end
local function Trim(s) return (s:match("^%s*(.-)%s*$")) end
local function Green() return THex("Value", "|cff00ff00") end

-- The slot an item goes in (rings and trinkets: the first of the two).
local function SlotOf(link)
    local loc = GetItemInfoInstant and select(4, GetItemInfoInstant(link))
    if not loc or loc == "" then loc = select(9, GetItemInfo(link)) end
    if not loc or loc == "" then return nil end
    return Roadmap:GetSlotFromLoc(loc)
end

-- "of the Eagle": the item's name in the link without its base name (any client language).
local function SuffixText(link)
    local full = link and link:match("|h%[(.-)%]|h")
    local id = ItemID(link)
    local base = id and GetItemInfo(id)
    if not (full and base) or full == base or not (Roadmap.SuffixTree and Roadmap.SuffixTree(id)) then return nil end
    if full:sub(1, #base) == base then return Trim(full:sub(#base + 1)) end
    if full:sub(-#base) == base then return Trim(full:sub(1, #full - #base)) end
    return nil
end
Roadmap.SuffixText = SuffixText

local function HasAny(name, list)
    if not (name and list) then return false end
    for _, s in ipairs(list) do if s ~= "" and name:find(s, 1, true) then return true end end
    return false
end

-- =============================================================
-- THE LIST (SharpiesGearJudgeDB.RoadmapWishes[guid])
-- =============================================================
local scratch = {}
local function Wishes()
    local db, guid = SharpiesGearJudgeDB, UnitGUID and UnitGUID("player")
    if not (db and guid) then return scratch end
    db.RoadmapWishes = db.RoadmapWishes or {}
    db.RoadmapWishes[guid] = db.RoadmapWishes[guid] or {}
    return db.RoadmapWishes[guid]
end
Roadmap.Wishes = Wishes

local function Changed()
    -- The Roadmap's own panes only while it's open (auction items keep loading during an AH visit).
    if SGJ.ViewRoadmap and SGJ.ViewRoadmap:IsVisible() then
        if Roadmap.RefreshWishPane then Roadmap:RefreshWishPane() end
        if Roadmap.RefreshDetails then Roadmap:RefreshDetails() end
    end
    if Roadmap.RefreshWishAH then Roadmap.RefreshWishAH() end
end

-- The entry that holds this item: this exact suffix, or any suffix of it.
function Roadmap:WishIndex(link)
    local id, key = ItemID(link), ItemKey(link)
    if not id then return nil end
    for i, w in ipairs(Wishes()) do
        if not w.loose and ItemID(w.link) == id and (w.any or w.key == key) then return i end
    end
    return nil
end

-- mode: "exact" (this item, this suffix), "any" (any suffix of it), "loose" (any item for the
-- slot with this suffix, level -2 to +3 of this one; joins a loose entry for the same slot and levels).
function Roadmap:AddWish(link, slotID, mode)
    local id = ItemID(link)
    slotID = slotID or SlotOf(link)
    if not (id and slotID) then return end
    local list = Wishes()
    if #list >= MAX_WISHES then print(string.format(L["SGJ: Your wish list is full (%d items)."], MAX_WISHES)); return end
    local _, _, _, _, req = GetItemInfo(link)
    if mode == "loose" then
        local suffix = SuffixText(link)
        if not suffix then mode = "any" else
            local lo, hi = math.max(1, (req or 1) - 2), (req or 1) + 3
            for _, w in ipairs(list) do
                if w.loose and w.slot == slotID and w.min == lo and w.max == hi then
                    if not HasAny(suffix, w.suffixes) then table.insert(w.suffixes, suffix) end
                    print(string.format(L["SGJ: Added %s to your wish list."], string.format(L["Any %s item"], L[UI.SLOT_NAME[slotID] or ""]) .. " (" .. table.concat(w.suffixes, ", ") .. ")"))
                    Changed(); return
                end
            end
            table.insert(list, { loose = true, slot = slotID, suffixes = { suffix }, min = lo, max = hi, itemID = id })
            print(string.format(L["SGJ: Added %s to your wish list."], string.format(L["Any %s item"], L[UI.SLOT_NAME[slotID] or ""]) .. " (" .. suffix .. ")"))
            Changed(); return
        end
    end
    local isSuffixItem = Roadmap.SuffixTree and Roadmap.SuffixTree(id)
    -- The item without a suffix (a crafted random-suffix row): any of its suffixes.
    local any = isSuffixItem and (mode == "any" or ItemKey(link) == id) and true or false
    local have = Roadmap:WishIndex(link)
    if have then
        local w = list[have]
        if any and not w.any then w.any = true; Changed() end
        return
    end
    if any then -- one entry per item: an "any suffix" entry replaces the single suffixes
        for i = #list, 1, -1 do if not list[i].loose and ItemID(list[i].link) == id then table.remove(list, i) end end
    end
    table.insert(list, { link = link, key = ItemKey(link), slot = slotID, any = any or nil })
    print(string.format(L["SGJ: Added %s to your wish list."], link .. (any and (" " .. L["(any suffix)"]) or "")))
    Changed()
end

function Roadmap:RemoveWish(i)
    local list = Wishes()
    if not list[i] then return end
    Roadmap.WishSearch.gone[table.remove(list, i)] = true
    Changed()
end

function Roadmap:ClearWishes()
    local db, guid = SharpiesGearJudgeDB, UnitGUID and UnitGUID("player")
    for _, w in ipairs(Wishes()) do Roadmap.WishSearch.gone[w] = true end
    if db and db.RoadmapWishes and guid then db.RoadmapWishes[guid] = nil end
    for k in pairs(scratch) do scratch[k] = nil end
    Changed()
end

-- Name and second line of an entry.
local function WishLabel(w)
    local slotName = L[UI.SLOT_NAME[w.slot] or ""]
    if w.loose then
        return string.format(L["Any %s item"], slotName),
            table.concat(w.suffixes or {}, ", ") .. "  ·  " .. string.format(L["Level %d-%d"], w.min or 1, w.max or 1)
    end
    local sub = slotName
    if w.any then sub = sub .. "  ·  " .. L["any suffix"] end
    return ColoredName(w.link), sub
end
local function WishIcon(w)
    if w.loose then return w.itemID and GetItemIcon(w.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark" end
    return GetItemIcon(w.link)
end

-- Right-click on a Roadmap row: the ways to add the item.
local menuFrame
function Roadmap:WishMenu(owner, link, slotID)
    local opts = { { title = true, text = ColoredName(link) } }
    local have = Roadmap:WishIndex(link)
    if have then table.insert(opts, { text = L["Take off wish list"], func = function() Roadmap:RemoveWish(have) end })
    else table.insert(opts, { text = L["Add to wish list"], func = function() Roadmap:AddWish(link, slotID, "exact") end }) end
    local suffix = SuffixText(link)
    if suffix then
        local req = select(5, GetItemInfo(link)) or 1
        table.insert(opts, { text = L["Add any suffix of this item"], func = function() Roadmap:AddWish(link, slotID, "any") end })
        table.insert(opts, { text = string.format(L["Add any %s with \"%s\", level %d-%d"], L[UI.SLOT_NAME[slotID] or ""], suffix, math.max(1, req - 2), req + 3),
            func = function() Roadmap:AddWish(link, slotID, "loose") end })
    end
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            for _, o in ipairs(opts) do
                if o.title then root:CreateTitle(o.text) else root:CreateButton(o.text, o.func) end
            end
        end)
        return
    end
    if not menuFrame then menuFrame = CreateFrame("Frame", "SGJ_RoadmapWishMenu", UIParent, "UIDropDownMenuTemplate") end
    UIDropDownMenu_Initialize(menuFrame, function(_, level)
        for _, o in ipairs(opts) do
            local info = UIDropDownMenu_CreateInfo()
            info.text, info.notCheckable = o.text, true
            if o.title then info.isTitle = true else info.func = o.func end
            UIDropDownMenu_AddButton(info, level)
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, menuFrame, "cursor", 0, 0)
end

-- Shift-click an item link (chat, bags, anywhere) while the Wish List view is open: it's added.
local linkingHit = false -- our own row click hands TSM a link: not a new wish
local function OnInsertLink(link)
    if linkingHit then return end
    local f = SGJ.ViewRoadmap
    if not (f and f:IsVisible() and Roadmap.View == "wish" and type(link) == "string" and link:find("|Hitem:")) then return end
    local slotID = SlotOf(link)
    if slotID then Roadmap:AddWish(link, slotID, "exact") end
end
-- Both, where both exist: one may call the other, and adding an item twice does nothing.
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", OnInsertLink) end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", OnInsertLink) end

-- Auctionator shopping list: "List name^"Item"^"Item"" (item names, exact match). Loose
-- entries have no one name and are left out.
function Roadmap:WishAuctionatorString()
    local terms, seen = { L["Sharpie's Wish List"] }, {}
    for _, w in ipairs(Wishes()) do
        local id = not w.loose and ItemID(w.link)
        local name = id and GetItemInfo(id)
        if name and not seen[name] then seen[name] = true; terms[#terms + 1] = "\"" .. name .. "\"" end
    end
    return table.concat(terms, "^"), #terms - 1
end

-- =============================================================
-- AUCTION HOUSE SEARCH (C_AuctionHouse). One query at a time, each when the AH's message
-- throttle is ready. An entry: a browse for its item (by name) or, for a loose entry, for its
-- slot and level range; then a search of each matching listing for the actual auctions.
-- =============================================================
-- gone: entries taken off the list; a running search skips what is left of them.
local AHS = { hits = {}, queue = {}, open = false, gone = setmetatable({}, { __mode = "k" }) }
Roadmap.WishSearch = AHS

local function Sort(order, fallback, reverse)
    local o = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder[order]
    return { sortOrder = o or fallback, reverseSort = reverse or false }
end
local function BrowseSorts() return { Sort("Price", 0), Sort("Name", 1) } end
local function ItemSorts() return { Sort("Buyout", 4), Sort("Bid", 3) } end

-- Auction House filters for a slot, as the game's own window sends them: always item class AND
-- subclass (an armor slot without its armor type finds nothing). Armor: { 4, type, inventory type };
-- weapons: { 2, type }, their slot checked on the results. Cloaks count as cloth.
local function ArmorTypes(...)
    local t = {}
    for sub = 1, 4 do for _, inv in ipairs({ ... }) do t[#t + 1] = { 4, sub, inv } end end
    return t
end
local SLOT_FILTERS = {
    [1] = ArmorTypes(1), [3] = ArmorTypes(3), [5] = ArmorTypes(5, 20), [6] = ArmorTypes(6), [7] = ArmorTypes(7),
    [8] = ArmorTypes(8), [9] = ArmorTypes(9), [10] = ArmorTypes(10),
    [2] = { { 4, 0, 2 } }, [15] = { { 4, 1, 16 } },
    [11] = { { 4, 0, 11 } }, [12] = { { 4, 0, 11 } }, [13] = { { 4, 0, 12 } }, [14] = { { 4, 0, 12 } },
    [16] = { { 2, 0 }, { 2, 1 }, { 2, 4 }, { 2, 5 }, { 2, 6 }, { 2, 7 }, { 2, 8 }, { 2, 10 }, { 2, 13 }, { 2, 15 } },
    [17] = { { 4, 6 }, { 4, 0, 23 }, { 2, 0 }, { 2, 4 }, { 2, 7 }, { 2, 13 }, { 2, 15 } },
    [18] = { { 2, 2 }, { 2, 3 }, { 2, 16 }, { 2, 18 }, { 2, 19 } },
}
-- Can your class use this item type at this level? (Plate and mail come at 40.)
local ARMOR_TYPE = { WARRIOR = 4, PALADIN = 4, SHAMAN = 3, HUNTER = 3, ROGUE = 2, DRUID = 2 }
local function DualWields(level)
    local _, class = UnitClass("player")
    if class == "ROGUE" then return true end
    if (class == "WARRIOR" or class == "HUNTER") and level >= 20 then return true end
    return Roadmap:CanDualWield() == true
end
local function TypeUsable(classID, sub, level, slot)
    local _, class = UnitClass("player")
    if classID == 2 then
        if slot == 17 and not DualWields(level) then return false end -- a weapon in the off hand
        local valid = SGJ.CurrentClass and SGJ.CurrentClass.ValidWeapons
        return not valid or (valid[sub] and true or false)
    end
    if sub == 6 then return class == "WARRIOR" or class == "PALADIN" or class == "SHAMAN" end
    if sub < 1 or sub > 4 then return true end
    local best = ARMOR_TYPE[class] or 1
    if best > 2 and level < 40 then best = best - 1 end
    return sub <= best
end
-- The level a loose entry plans for, and whether it is for you: one made from an item you can't use is for another character.
local function ForYou(w)
    local level = math.max(UnitLevel("player") or 1, w.max or 1)
    if w.itemID and GetItemInfoInstant then
        local classID, sub = select(6, GetItemInfoInstant(w.itemID))
        if (classID == 2 or classID == 4) and sub then return TypeUsable(classID, sub, level, w.slot), level end
    end
    return true, level
end
-- A loose entry's filters: only what you can wear, so other armor types don't use up its searches.
-- An entry for another character keeps every type.
local function ClassFilters(w)
    local own, level = ForYou(w)
    local t = {}
    for _, f in ipairs(SLOT_FILTERS[w.slot] or {}) do
        if not own or TypeUsable(f[1], f[2], level, w.slot) then t[#t + 1] = { classID = f[1], subClassID = f[2], inventoryType = f[3] } end
    end
    return t
end
local PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

local function SameKey(a, b)
    return a and b and a.itemID == b.itemID and (a.itemLevel or 0) == (b.itemLevel or 0) and (a.itemSuffix or 0) == (b.itemSuffix or 0)
end

-- The suffixes an entry wants (nil: any).
local function WantedSuffixes(w)
    if w.loose then return w.suffixes end
    if w.any then return nil end
    local s = SuffixText(w.link)
    return s and { s } or nil
end

-- A listing's name, suffix included; nil while the game loads it (asking requests it).
local function KeyName(key)
    local ki = C_AuctionHouse.GetItemKeyInfo and C_AuctionHouse.GetItemKeyInfo(key)
    return ki and ki.itemName or nil
end

-- Does an item for this slot go in the entry's slot? One-handers (a main hand slot) fit the off hand of a dual-wielder too.
local function SlotFits(w, id)
    local slot = SlotOf("item:" .. id)
    if slot == w.slot or (slot and slot == PAIR[w.slot]) then return true end
    if w.slot ~= 17 or not GetItemInfoInstant or select(4, GetItemInfoInstant(id)) ~= "INVTYPE_WEAPON" then return false end
    local own, level = ForYou(w)
    return not own or DualWields(level)
end

-- Does a browse result's listing fit the entry? Second value: its suffix can't be told yet.
local function KeyFits(w, key)
    local id = key.itemID
    if w.loose then
        if not (Roadmap.SuffixTree and Roadmap.SuffixTree(id)) or not SlotFits(w, id) then return false end
    elseif id ~= ItemID(w.link) then return false end
    -- A listing named with another suffix is skipped; one with no suffix in its name is searched.
    local want = WantedSuffixes(w)
    if not want then return true end
    local name, base = KeyName(key), GetItemInfo(id)
    if name and HasAny(name, want) then return true end
    if name and base and name ~= base then return false end
    return true, not (name and base)
end

-- Does an auction's item fit the entry?
local function LinkFits(w, link, key)
    if not link then return false end
    if w.loose then
        -- The listing's name settles it too: a link's own name can be empty until its item loads.
        if not HasAny(link:match("|h%[(.-)%]|h"), w.suffixes) and not HasAny(KeyName(key), w.suffixes) then return false end
        local req = select(5, GetItemInfo(link))
        return not req or (math.max(req, 1) >= (w.min or 0) and req <= (w.max or 999)) -- no level needed: 0
    end
    if ItemID(link) ~= ItemID(w.link) then return false end
    return w.any or ItemKey(link) == w.key
end

local Next
-- Whose messages are out (the game answers in order): true = ours, false = someone else's (the game's
-- favorites search on open, the player's own searches, Daylight UI's). Ours aren't sent while another's
-- is out, and result events in the same frame as another's answer aren't read as ours. A stopped search's
-- message still out counts as another's (a table; dropped after 8 s, in case its answer never comes).
local out, sending, foreignTail = {}, false, false
local function ForeignOut()
    for _, mine in ipairs(out) do if mine ~= true then return true end end
    return false
end
-- Each search is a run: timers of a stopped one do nothing, also when a new one has started.
local runID = 0
local function Later(delay, fn)
    local id = runID
    C_Timer.After(delay, function() if id == runID then fn() end end)
end
local function EndRun()
    runID = runID + 1
    for i = 1, #out do
        if out[i] == true then
            local old = {}
            out[i] = old
            C_Timer.After(8, function()
                for k = #out, 1, -1 do if out[k] == old then table.remove(out, k) end end
            end)
        end
    end
end
local function Done()
    EndRun()
    AHS.running, AHS.current, AHS.pending, AHS.naming = false, nil, nil, nil
    wipe(AHS.queue)
    if Roadmap.RefreshWishAH then Roadmap.RefreshWishAH() end
end
function Roadmap.StopWishSearch() Done() end

-- Is a further batch of results waiting? fn: the game's HasFull... call.
local function MoreWaiting(job, fn, ...)
    if (job.page or 0) >= MAX_MORE or not fn then return false end
    local ok, full = pcall(fn, ...)
    return ok and full == false
end

-- The listings of a browse are read and their names known: ask for more, or search them.
local function EndNames(job)
    local w, found, unnamed = job.wish, {}, {}
    for _, r in ipairs(job.found) do
        local fits, unknown = KeyFits(w, r.itemKey)
        if fits then found[#found + 1] = r; unnamed[r] = unknown or nil end
    end
    if #found < MAX_KEYS and MoreWaiting(job, C_AuctionHouse.HasFullBrowseResults) then
        table.insert(AHS.queue, 1, { kind = "morebrowse", wish = w, found = found, seen = job.seen, page = (job.page or 0) + 1 })
        return
    end
    -- Listings whose suffix never loaded go last, so they can't use up the entry's searches.
    table.sort(found, function(a, b)
        if (unnamed[a] or false) ~= (unnamed[b] or false) then return not unnamed[a] end
        return (a.minPrice or 0) < (b.minPrice or 0)
    end)
    -- The entry's listings are searched next, before the next entry.
    for i = math.min(#found, MAX_KEYS), 1, -1 do
        table.insert(AHS.queue, 1, { kind = "search", wish = w, key = found[i].itemKey })
    end
end

-- Waits (up to NAME_TRIES x 0.25 s) for the game to load the listings' names.
local NAME_TRIES = 8
local function WaitNames(job)
    AHS.naming = job
    local waiting = false
    if (job.tries or 0) < NAME_TRIES and not AHS.gone[job.wish] then
        for _, r in ipairs(job.found) do -- all of them: each call requests that listing's name
            local fits, unknown = KeyFits(job.wish, r.itemKey)
            if fits and unknown then waiting = true end
        end
    end
    if waiting then
        job.tries = (job.tries or 0) + 1
        Later(0.25, function() if AHS.naming == job then WaitNames(job) end end)
        return
    end
    AHS.naming = nil
    if not AHS.gone[job.wish] then pcall(EndNames, job) end
    Next()
end

-- job.seen: results already read (each batch adds to the end of the game's list).
local function OnBrowse(job)
    local w, found = job.wish, job.found or {}
    local ok, results = pcall(C_AuctionHouse.GetBrowseResults)
    results = ok and results or {}
    for i = (job.seen or 0) + 1, #results do
        local r = results[i]
        if r.itemKey and KeyFits(w, r.itemKey) then found[#found + 1] = r end
    end
    table.insert(AHS.queue, 1, { kind = "names", wish = w, found = found, seen = #results, page = job.page })
end

local function OnSearch(job)
    local w, key = job.wish, job.key
    local hits = AHS.hits[w] or {}
    AHS.hits[w] = hits
    local n = tonumber(C_AuctionHouse.GetNumItemSearchResults(key)) or 0
    local got = job.got or false
    for i = (job.seen or 0) + 1, n do
        local r = C_AuctionHouse.GetItemSearchResultInfo(key, i)
        if r and LinkFits(w, r.itemLink, key) then
            local price = r.buyoutAmount
            hits[#hits + 1] = { link = r.itemLink, price = price or r.bidAmount or r.minBid, bidOnly = not price, key = key, auctionID = r.auctionID }
            got = true
        end
    end
    -- Cheapest come first: an entry wanting one exact copy stops at the first; "any suffix" and
    -- several-suffix entries read on, since a pricier suffix can be the better upgrade.
    local exact = not w.loose and not w.any
    if not (exact and got) and MoreWaiting(job, C_AuctionHouse.HasFullItemSearchResults, key) then
        table.insert(AHS.queue, 1, { kind = "moresearch", wish = w, key = key, seen = n, got = got, page = (job.page or 0) + 1 })
    end
end

-- A further browse batch failed or never came: search the listings found so far.
local function EndBrowse(job)
    pcall(OnBrowse, { wish = job.wish, found = job.found, seen = math.huge, page = MAX_MORE })
end

function Next()
    AHS.pending = nil
    if not (AHS.open and AHS.running) then return end
    local job = table.remove(AHS.queue, 1)
    while job and AHS.gone[job.wish] do
        if job.kind == "browse" then AHS.step = (AHS.step or 0) + 1 end -- keeps "Searching 3 of 5" counting right
        job = table.remove(AHS.queue, 1)
    end
    if not job then Done(); return end
    if job.wish ~= AHS.current then AHS.step = (AHS.step or 0) + 1 end
    AHS.current = job.wish
    if Roadmap.RefreshWishAH then Roadmap.RefreshWishAH() end
    if job.kind == "names" then WaitNames(job); return end
    local function Send()
        if not (AHS.open and AHS.running) then return end
        if AHS.gone[job.wish] then Next(); return end -- taken off the list while waiting below
        if (C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady())
            or ForeignOut() or foreignTail then
            Later(0.25, Send); return
        end
        local token = {}
        job.token = token
        AHS.pending = job
        sending = true
        local ok = pcall(function()
            if job.kind == "browse" then C_AuctionHouse.SendBrowseQuery(job.query)
            elseif job.kind == "morebrowse" then C_AuctionHouse.RequestMoreBrowseResults()
            elseif job.kind == "moresearch" then C_AuctionHouse.RequestMoreItemSearchResults(job.key)
            else C_AuctionHouse.SendSearchQuery(job.key, ItemSorts(), false) end
        end)
        sending = false
        if not ok then Later(0.1, Next); return end
        -- No answer: go on without it.
        C_Timer.After(8, function()
            if AHS.pending and AHS.pending.token == token then
                if job.kind == "morebrowse" then EndBrowse(job) end
                Next()
            end
        end)
    end
    Send()
end

function Roadmap.StartWishSearch()
    if not (AHS.open and C_AuctionHouse and C_AuctionHouse.SendBrowseQuery) then return end
    EndRun()
    wipe(AHS.queue); wipe(AHS.hits)
    AHS.pending = nil
    AHS.naming = nil
    AHS.missing, AHS.queued, AHS.step, AHS.current = {}, {}, 0, nil
    for _, w in ipairs(Wishes()) do
        if w.loose then
            local lo = (w.min or 1) > 1 and w.min or nil -- from level 1: items with no level requirement too
            table.insert(AHS.queue, { kind = "browse", wish = w, query = { searchString = "", sorts = BrowseSorts(), minLevel = lo, maxLevel = w.max, filters = {}, itemClassFilters = ClassFilters(w) } })
        else
            local id = ItemID(w.link)
            local name = id and GetItemInfo(id)
            if name then
                table.insert(AHS.queue, { kind = "browse", wish = w, query = { searchString = name, sorts = BrowseSorts(), filters = {} } })
            else
                AHS.missing[w] = true
                if C_Item and C_Item.RequestLoadItemDataByID and id then C_Item.RequestLoadItemDataByID(id) end
            end
        end
    end
    for _, job in ipairs(AHS.queue) do AHS.queued[job.wish] = true end
    AHS.total = #AHS.queue
    AHS.running = AHS.total > 0
    if AHS.running then Next() else Done() end
end

local ahEvents = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_FAILURE", "ITEM_SEARCH_RESULTS_UPDATED", "GET_ITEM_INFO_RECEIVED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "ITEM_SEARCH_RESULTS_ADDED",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT", "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED", "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" }) do
    pcall(ahEvents.RegisterEvent, ahEvents, e)
end
local infoPending = false
ahEvents:SetScript("OnEvent", function(_, event, arg1)
    if event == "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT" then
        out[#out + 1] = sending
        if sending and AHS.pending then AHS.pending.tracked = true end
        return
    elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED" then
        local mine = table.remove(out, 1)
        if mine ~= nil and mine ~= true and not foreignTail then
            foreignTail = true
            C_Timer.After(0, function() foreignTail = false end)
        end
        return
    elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        table.remove(out)
        return
    end
    if event == "AUCTION_HOUSE_SHOW" then
        wipe(out)
        AHS.open = true
        if C_AuctionHouse and C_AuctionHouse.SendSearchQuery and Roadmap.ShowWishAH then Roadmap.ShowWishAH() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        AHS.open = false
        wipe(out)
        Done()
        if Roadmap.HideWishAH then Roadmap.HideWishAH() end
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        -- Auction items load as they come: redraw once a moment later, not per item.
        if infoPending or not (AHS.open or (SGJ.ViewRoadmap and SGJ.ViewRoadmap:IsVisible() and Roadmap.View == "wish")) then return end
        infoPending = true
        C_Timer.After(0.5, function() infoPending = false; Changed() end)
    else
        local job = AHS.pending
        -- Another's answer this frame: these results aren't ours.
        if not job or foreignTail then return end
        if job.kind == "browse" and event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
            AHS.pending = nil; pcall(OnBrowse, job); Later(0.05, Next)
        elseif job.kind == "browse" and event == "AUCTION_HOUSE_BROWSE_FAILURE" then
            AHS.pending = nil; Later(0.05, Next)
        elseif job.kind == "search" and event == "ITEM_SEARCH_RESULTS_UPDATED" and SameKey(arg1, job.key) then
            AHS.pending = nil; pcall(OnSearch, job); Later(0.05, Next)
        -- A further batch: answered with ..._ADDED (UPDATED taken too, in case the client sends that)
        elseif job.kind == "morebrowse" and (event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") then
            AHS.pending = nil; pcall(OnBrowse, job); Later(0.05, Next)
        elseif job.kind == "morebrowse" and event == "AUCTION_HOUSE_BROWSE_FAILURE" then
            AHS.pending = nil; EndBrowse(job); Later(0.05, Next)
        elseif job.kind == "moresearch" and (event == "ITEM_SEARCH_RESULTS_ADDED" or event == "ITEM_SEARCH_RESULTS_UPDATED") and SameKey(arg1, job.key) then
            AHS.pending = nil; pcall(OnSearch, job); Later(0.05, Next)
        end
    end
end)

-- An entry's hits with what each adds over your gear, upgrades first, then cheapest.
local function ScoredHits(w, scorer)
    local hits = AHS.hits[w]
    if not hits then return nil end
    for _, h in ipairs(hits) do
        if h.gain == nil and scorer and GetItemInfo(h.link) then h.gain = scorer(h.link, w.slot) or false end
    end
    table.sort(hits, function(a, b)
        local ua, ub = (a.gain or 0) > 0, (b.gain or 0) > 0
        if ua ~= ub then return ua end
        if (a.bidOnly or false) ~= (b.bidOnly or false) then return not a.bidOnly end -- buyouts first
        return (a.price or 0) < (b.price or 0)
    end)
    return hits
end

-- The second line of an entry at the AH (and in the Wish List view after a search).
local function HitText(w, scorer)
    if AHS.missing and AHS.missing[w] then return GREY .. L["Item not loaded yet: search again"] .. "|r" end
    if AHS.running and AHS.current == w then return "|cffffd100" .. L["Searching..."] .. "|r" end
    local hits = ScoredHits(w, scorer)
    if not hits then
        if AHS.running then return GREY .. L["Waiting..."] .. "|r" end
        return (AHS.queued and AHS.queued[w]) and GREY .. L["None for sale"] .. "|r" or GREY .. L["Not searched yet"] .. "|r"
    end
    if #hits == 0 then return GREY .. L["None for sale"] .. "|r" end
    local best = hits[1]
    local ups = 0
    for _, h in ipairs(hits) do if (h.gain or 0) > 0 then ups = ups + 1 end end
    if ups == 0 then
        return GREY .. string.format(#hits == 1 and L["1 for sale, not an upgrade"] or L["%d for sale, none an upgrade"], #hits) .. "|r"
    end
    local text = Green() .. string.format("+%.1f", best.gain) .. "|r " .. string.format(L["for %s"], Money(best.price or 0))
    if best.bidOnly then text = text .. " " .. GREY .. L["(bid)"] .. "|r" end
    if ups > 1 then text = text .. GREY .. " · " .. string.format(L["%d upgrades for sale"], ups) .. "|r" end
    return text
end

Roadmap.WishHitText = HitText

-- TSM's own Auction House window is open (TSM moves the game's window off screen).
local function TSMAH()
    if not (TSM_API and TSM_API.IsUIVisible) then return false end
    local ok, shown = pcall(TSM_API.IsUIVisible, "AUCTION")
    return ok and shown == true
end

local function HitTooltip(owner, w, scorer)
    local hits = ScoredHits(w, scorer)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if hits and hits[1] then GameTooltip:SetHyperlink(hits[1].link)
    elseif not w.loose then GameTooltip:SetHyperlink(w.link)
    else GameTooltip:SetText((WishLabel(w))) end
    if hits and #hits > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["For sale"], 1, 0.82, 0)
        for i, h in ipairs(hits) do
            if i > 8 then GameTooltip:AddLine(string.format(L["...and %d more"], #hits - 8), 0.6, 0.6, 0.6); break end
            local g = h.gain and h.gain > 0 and (Green() .. string.format("+%.1f", h.gain) .. "|r") or (GREY .. "-" .. "|r")
            GameTooltip:AddDoubleLine(ColoredName(h.link) .. "  " .. g, Money(h.price or 0) .. (h.bidOnly and (" " .. L["(bid)"]) or ""), 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine(L["Click: open it in the Auction House"], 0.6, 0.6, 0.6)
    end
    -- TSM searches a linked item by its base name (all suffixes); its Advanced Item Search takes the full name.
    if not w.loose and TSMAH() then
        GameTooltip:AddLine(L["TSM: open Advanced Item Search first to search this exact suffix."], 0.6, 0.6, 0.6, true)
    end
    GameTooltip:AddLine(L["Right-click: take off wish list"], 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

-- Opens the best hit's listing in the Auction House's own Buy view.
-- Daylight UI's Auction House window (it hides the game's), when it's the one on screen.
local function DaylightAH()
    local f = _G.DaylightUIAuctionHouse
    if type(f) == "table" and f.IsShown and f:IsShown() then return f end
    return nil
end

-- ForeverForge Auction's window, when it's the one on screen (it parks the game's window off screen,
-- still open, while its own is up; its BLIZZARD UI button swaps back).
local function ForgeAH()
    local A = _G.ForeverForgeAuction
    local w = type(A) == "table" and type(A.Window) == "table" and A.Window or nil
    local f = w and w.frame
    if not (type(f) == "table" and f.IsShown and f:IsShown()) then return nil end
    local ok, hidden = pcall(w.IsBlizzardHidden, w)
    if ok and hidden == false then return nil end
    return f
end

-- The window the panel docks to: Daylight UI's or ForeverForge's (each hides the game's), else the game's.
local function AHHost()
    return DaylightAH() or ForgeAH() or AuctionHouseFrame
end


local function OpenHit(w, scorer)
    local hits = ScoredHits(w, scorer)
    local h = hits and hits[1]
    -- Nothing found (or not searched yet): still search the wished item, so you can look yourself.
    local link = (h and h.link) or (not w.loose and w.link) or nil
    if not link then return end
    -- TSM: hand it the link as a shift-click would; its Browse page searches it.
    if TSMAH() then
        local handled = false
        linkingHit = true
        for _, fn in ipairs({ ChatEdit_InsertLink or false, HandleModifiedItemClick or false }) do
            if fn then
                local ok, r = pcall(fn, link)
                if ok and r then handled = true; break end
            end
        end
        linkingHit = false
        if not handled then
            print(string.format(L["|cff00ccffSGJ:|r Search for %s in TSM's Browse tab to buy it."], link))
        end
        return
    end
    -- The game's Buy view is hidden under Daylight UI's window: say what to search for there.
    if DaylightAH() then
        print(string.format(L["|cff00ccffSGJ:|r Search for %s in the Buy tab to buy it."], link))
        return
    end
    -- ForeverForge: open its Browse tab and search the name the link shows (suffix included), as its
    -- own Movers view does. If that can't run, say what to search for.
    if ForgeAH() then
        local fw = _G.ForeverForgeAuction.Window
        local name = link:match("|h%[(.-)%]|h") or GetItemInfo(link)
        local done = false
        if name and name ~= "" then
            done = pcall(function()
                if fw:Current() ~= "browse" then fw:Select("browse") end
                local page = fw.pages and fw.pages.browse
                if not (page and page.view and page.view.SearchFor) then error("no Browse search") end
                page.view:SearchFor(name)
            end)
        end
        if not done then
            print(string.format(L["|cff00ccffSGJ:|r Search for %s in ForeverForge's Browse tab to buy it."], link))
        end
        return
    end
    local f = AuctionHouseFrame
    if not f then return end
    if h and f.SelectBrowseResult then
        pcall(f.SelectBrowseResult, f, { itemKey = h.key, minPrice = h.price or 0 })
        return
    end
    -- No auction found: type the item's name into the Buy tab's search and run it.
    local name = GetItemInfo(link)
    local bar = f.SearchBar
    if name and bar and bar.SearchBox and bar.StartSearch then
        pcall(function()
            if f.SetDisplayMode and AuctionHouseFrameDisplayMode then f:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy) end
            bar.SearchBox:SetText(name)
            bar:StartSearch()
        end)
    end
end

-- =============================================================
-- THE WISH LIST VIEW (Roadmap tab)
-- =============================================================
local WROW_H = 38

function Roadmap:CreateWishPane(parent)
    local p = CreateFrame("Frame", nil, parent)
    local w = UI.WIDTH - UI.DETAIL_W
    p.Total = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge"); p.Total:SetPoint("TOPLEFT", 12, -14)
    p.Sub = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.Sub:SetPoint("TOPLEFT", p.Total, "BOTTOMLEFT", 0, -4); p.Sub:SetWidth(w - 24); p.Sub:SetJustifyH("LEFT"); p.Sub:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
    p.Sub:SetText(L["Shift-click an item link to add it. Right-click a row in By slot or Chain Upgrade for more ways to add."])
    p.Empty = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.Empty:SetPoint("TOP", 0, -90); p.Empty:SetWidth(w - 80); p.Empty:SetTextColor(TC("Muted", 0.6, 0.6, 0.6)); p.Empty:SetSpacing(3)
    p.Empty:SetText(L["Your wish list is empty. Add items from the details panel (Add to wish list), by right-clicking a row, or by shift-clicking an item link while this list is open."])
    p.Scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
    p.Scroll:SetPoint("TOPLEFT", 4, -58); p.Scroll:SetPoint("BOTTOMRIGHT", -26, 42)
    p.Child = CreateFrame("Frame", nil, p.Scroll); p.Child:SetSize(w - 32, 10); p.Scroll:SetScrollChild(p.Child)
    p.Rows = {}
    local bw = math.floor((w - 22) / 2)
    p.Clear = UI.Button(p, bw, 22, L["Clear wish list"]); p.Clear:SetPoint("BOTTOMLEFT", 8, 12)
    p.Clear:SetScript("OnClick", function() Roadmap:ClearWishes() end)
    UI.AddTooltip(p.Clear, L["Clear wish list"], L["Takes every item off this character's wish list."])
    p.Export = UI.Button(p, bw, 22, L["Copy for Auctionator"]); p.Export:SetPoint("LEFT", p.Clear, "RIGHT", 6, 0)
    p.Export:SetScript("OnClick", function()
        Roadmap:ShowExportPopup((Roadmap:WishAuctionatorString()), L["Auctionator shopping list"])
    end)
    UI.AddTooltip(p.Export, L["Copy for Auctionator"], L["A shopping list to import in Auctionator (Shopping, Import). Loose entries (any item for a slot) are left out."])
    return p
end

local function WishRow(p, i)
    local row = CreateFrame("Button", nil, p.Child)
    row:SetSize(p.Child:GetWidth(), WROW_H - 2); row:SetPoint("TOPLEFT", 0, -(i - 1) * WROW_H)
    row:RegisterForClicks("AnyUp")
    row.Fill = row:CreateTexture(nil, "BACKGROUND"); row.Fill:SetAllPoints(); row.Fill:SetColorTexture(1, 1, 1, 0.03)
    local hl = row:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.05)
    row.Icon = row:CreateTexture(nil, "ARTWORK"); row.Icon:SetSize(28, 28); row.Icon:SetPoint("LEFT", 4, 0)
    row.Remove = CreateFrame("Button", nil, row, "UIPanelCloseButton"); row.Remove:SetSize(22, 22); row.Remove:SetPoint("RIGHT", -2, 0)
    row.Remove:SetScript("OnClick", function(self) Roadmap:RemoveWish(self:GetParent().Index) end)
    row.Remove:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(L["Take off wish list"]); GameTooltip:Show() end)
    row.Remove:SetScript("OnLeave", GameTooltip_Hide)
    local function Cell(justify)
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); fs:SetJustifyH(justify or "LEFT"); fs:SetWordWrap(false)
        return fs
    end
    row.Gain = Cell("RIGHT"); row.Gain:SetPoint("TOPRIGHT", -28, -5); row.Gain:SetWidth(52)
    row.Name = Cell(); row.Name:SetPoint("TOPLEFT", 38, -5); row.Name:SetPoint("RIGHT", row.Gain, "LEFT", -4, 0)
    row.Source = Cell(); row.Source:SetPoint("BOTTOMLEFT", 38, 5); row.Source:SetPoint("RIGHT", -28, 0); row.Source:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
    row:SetScript("OnClick", function(self, button)
        local wsh = self.Wish
        if not wsh then return end
        if button == "RightButton" then Roadmap:RemoveWish(self.Index); return end
        if wsh.loose then return end
        if IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick and HandleModifiedItemClick(wsh.link) then return end
        Roadmap:ShowDetails({ link = wsh.link, gain = self.GainValue or 0 }, wsh.slot, nil, true)
        Roadmap:RefreshWishPane()
    end)
    row:SetScript("OnEnter", function(self)
        if AHS.hits[self.Wish] then HitTooltip(self, self.Wish, Roadmap.GainScorer()); return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.Wish.loose then GameTooltip:SetText((WishLabel(self.Wish))) else GameTooltip:SetHyperlink(self.Wish.link) end
        GameTooltip:AddLine(L["Right-click: take off wish list"], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

function Roadmap:RefreshWishPane()
    local f = SGJ.ViewRoadmap
    local p = f and f.WishPane
    if not p or Roadmap.View ~= "wish" then return end
    local list = Wishes()
    local scorer = Roadmap.GainScorer()
    local det = Roadmap.Detail
    for i, wsh in ipairs(list) do
        local row = p.Rows[i]
        if not row then row = WishRow(p, i); p.Rows[i] = row end
        row.Wish, row.Index = wsh, i
        local name, sub = WishLabel(wsh)
        row.Icon:SetTexture(WishIcon(wsh)); row.Name:SetText(name)
        if (AHS.queued and AHS.queued[wsh]) or (AHS.missing and AHS.missing[wsh]) then sub = sub .. "  ·  " .. HitText(wsh, scorer) end
        row.Source:SetText(sub)
        local g = not wsh.loose and scorer and GetItemInfo(wsh.link) and scorer(wsh.link, wsh.slot) or nil
        row.GainValue = g
        if g then row.Gain:SetText((g > 0 and Green() or "|cffff6060") .. string.format("%+.1f", g) .. "|r") else row.Gain:SetText("") end
        local on = det and not wsh.loose and det.slotID == wsh.slot and ItemKey(det.entry.link) == ItemKey(wsh.link)
        if on then row.Fill:SetColorTexture(TC("Accent", 1, 0.82, 0, 0.14)) else row.Fill:SetColorTexture(1, 1, 1, 0.03) end
        row:Show()
    end
    for i = #list + 1, #p.Rows do p.Rows[i]:Hide(); p.Rows[i].Wish = nil end
    local n = #list
    p.Child:SetHeight(math.max(1, n * WROW_H))
    local fits = n * WROW_H <= (p.Scroll:GetHeight() or 0) + 1
    if p.Scroll.ScrollBar then p.Scroll.ScrollBar:SetShown(not fits) end
    if fits then p.Scroll:SetVerticalScroll(0) end
    p.Empty:SetShown(n == 0); p.Clear:SetShown(n > 0); p.Export:SetShown(n > 0)
    p.Total:SetText(n == 0 and L["Wish List"] or n == 1 and L["1 item on your wish list"] or string.format(L["%d items on your wish list"], n))
end

-- =============================================================
-- THE AUCTION HOUSE PANEL (beside the Auction House window)
-- =============================================================
local AROW_H = 36
local ah

local function SavedClosed(v)
    local db = SharpiesGearJudgeDB
    if not db then return false end
    if v ~= nil then db.RoadmapWishAHClosed = v or nil end
    return db.RoadmapWishAHClosed and true or false
end

-- The Roadmap's Wish List view, from the Auction House.
local function OpenWishList()
    if not SGJ.OpenMainWindow then return end
    SGJ.OpenMainWindow("ViewRoadmap")
    Roadmap:SetView("wish")
end

local function AHRow(i)
    local row = CreateFrame("Button", nil, ah.Child)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetSize(ah.Child:GetWidth(), AROW_H - 2); row:SetPoint("TOPLEFT", 0, -(i - 1) * AROW_H)
    row.Fill = row:CreateTexture(nil, "BACKGROUND"); row.Fill:SetAllPoints(); row.Fill:SetColorTexture(1, 1, 1, 0.03)
    local hl = row:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
    row.Icon = row:CreateTexture(nil, "ARTWORK"); row.Icon:SetSize(26, 26); row.Icon:SetPoint("LEFT", 4, 0)
    row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.Name:SetPoint("TOPLEFT", 36, -4); row.Name:SetPoint("RIGHT", -24, 0)
    row.Name:SetJustifyH("LEFT"); row.Name:SetWordWrap(false)
    row.Hit = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.Hit:SetPoint("BOTTOMLEFT", 36, 4); row.Hit:SetPoint("RIGHT", -24, 0)
    row.Hit:SetJustifyH("LEFT"); row.Hit:SetWordWrap(false)
    row.Remove = CreateFrame("Button", nil, row, "UIPanelCloseButton"); row.Remove:SetSize(20, 20); row.Remove:SetPoint("RIGHT", -2, 0)
    row.Remove:SetScript("OnClick", function(self) GameTooltip:Hide(); Roadmap:RemoveWish(self:GetParent().Index) end)
    row.Remove:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(L["Take off wish list"]); GameTooltip:Show() end)
    row.Remove:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnClick", function(self, button)
        if not self.Wish then return end
        if button ~= "RightButton" then OpenHit(self.Wish, Roadmap.GainScorer()); return end
        GameTooltip:Hide()
        Roadmap:RemoveWish(self.Index)
        -- the next entry moved up under the mouse: its tooltip
        if self.Wish and self:IsMouseOver() then HitTooltip(self, self.Wish, Roadmap.GainScorer()) end
    end)
    row:SetScript("OnEnter", function(self) HitTooltip(self, self.Wish, Roadmap.GainScorer()) end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

-- Beside whichever Auction House window is on screen: the game's, or Daylight UI's (which hides the
-- game's), so the panel isn't parented to either and is hidden when the Auction House closes.
local ahWatch, ahFloating, ahTSM, ahScale, ahHost = nil, false, false, 1, nil
-- The panel takes the host window's scale, so a window scaled on its own (BlizzMove) scales the panel's text too.
local function SetAHScale(s)
    if not (s and s > 0) then s = 1 end
    ahScale = s
    ah:SetScale(s); ah.Tab:SetScale(s)
end
local function HostScale(host)
    local hs, us = host and host.GetEffectiveScale and host:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not (type(hs) == "number" and type(us) == "number" and us > 0) then return 1 end
    return hs / us
end
-- Under TSM the panel stands on its own: dragged where you like, the spot kept.
local function FloatAH()
    ahFloating = true
    SetAHScale(1)
    ah:SetFrameStrata("HIGH"); ah.Tab:SetFrameStrata("HIGH")
    ah:SetFrameLevel(50); ah.Tab:SetFrameLevel(50)
    ah:ClearAllPoints()
    local pos = SharpiesGearJudgeDB and SharpiesGearJudgeDB.RoadmapWishAHPos
    if type(pos) == "table" and type(pos[1]) == "string" then
        ah:SetPoint(pos[1], UIParent, pos[1], tonumber(pos[2]) or 0, tonumber(pos[3]) or 0)
    else
        ah:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -140)
    end
    ah:SetHeight(460)
    ah.Tab:ClearAllPoints(); ah.Tab:SetPoint("TOPRIGHT", ah, "TOPRIGHT", 0, 0)
end

local function AnchorAH()
    if not ah then return end
    ahTSM = TSMAH()
    if ahTSM then FloatAH(); return end
    ahFloating = false
    local host = AHHost()
    ahHost = host
    if not host then return end
    SetAHScale(HostScale(host))
    local strata, level = host:GetFrameStrata(), tonumber(host:GetFrameLevel()) or 0
    if type(strata) == "string" then ah:SetFrameStrata(strata); ah.Tab:SetFrameStrata(strata) end
    ah:SetFrameLevel(level + 10); ah.Tab:SetFrameLevel(level + 10)
    ah:ClearAllPoints()
    ah:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0); ah:SetPoint("BOTTOMLEFT", host, "BOTTOMRIGHT", 4, 0)
    ah.Tab:ClearAllPoints(); ah.Tab:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, -30)
end

local function CreateAHPanel()
    local host = UIParent
    ah = CreateFrame("Frame", "SGJ_WishListAH", host, "BackdropTemplate")
    ah:SetWidth(310)
    ah:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    ah:SetBackdropColor(TC("Window", 0.04, 0.04, 0.04, 0.94)); ah:SetBackdropBorderColor(TC("Edge", 1, 1, 1, 0.18))
    ah:EnableMouse(true)
    ah:SetMovable(true); ah:SetClampedToScreen(true); ah:RegisterForDrag("LeftButton")
    ah:SetScript("OnDragStart", function(self) if ahFloating then self:StartMoving() end end)
    ah:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if not ahFloating then return end
        local point, _, _, x, y = self:GetPoint(1)
        if SharpiesGearJudgeDB and point then SharpiesGearJudgeDB.RoadmapWishAHPos = { point, math.floor(x + 0.5), math.floor(y + 0.5) } end
        -- StartMoving re-anchors to UIParent by the nearest corner: keep it that way.
    end)
    ah.Title = ah:CreateFontString(nil, "OVERLAY", "GameFontNormal"); ah.Title:SetPoint("TOPLEFT", 10, -10)
    ah.Title:SetText(L["Wish List"]); ah.Title:SetTextColor(TC("Accent", 1, 0.82, 0))
    local close = CreateFrame("Button", nil, ah, "UIPanelCloseButton"); close:SetSize(24, 24); close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() SavedClosed(true); ah:Hide(); ah.Tab:Show() end)
    ah.Open = UI.Button(ah, 150, 20, L["Open Wish List"]); ah.Open:SetPoint("TOPRIGHT", -28, -5)
    ah.Open:SetScript("OnClick", OpenWishList)
    ah.Title:SetPoint("TOPRIGHT", ah.Open, "TOPLEFT", -6, -5); ah.Title:SetJustifyH("LEFT"); ah.Title:SetWordWrap(false)
    UI.AddTooltip(ah.Open, L["Open Wish List"], L["Opens your full wish list in the Roadmap."])
    ah.Status = ah:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); ah.Status:SetPoint("TOPLEFT", 10, -30); ah.Status:SetPoint("RIGHT", -10, 0)
    ah.Status:SetJustifyH("LEFT"); ah.Status:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
    ah.Search = UI.Button(ah, 290, 22, L["Search the Auction House"], true); ah.Search:SetPoint("TOPLEFT", 10, -48)
    ah.Search:SetScript("OnClick", function()
        if AHS.running then Roadmap.StopWishSearch() else Roadmap.StartWishSearch() end
    end)
    UI.AddTooltip(ah.Search, L["Search the Auction House"], L["Looks for every item on your wish list, one at a time, and marks the ones that beat your gear. Nothing is bought: click a row to open it in the Auction House."])
    ah.Scroll = CreateFrame("ScrollFrame", nil, ah, "UIPanelScrollFrameTemplate")
    ah.Scroll:SetPoint("TOPLEFT", 6, -78); ah.Scroll:SetPoint("BOTTOMRIGHT", -26, 8)
    ah.Child = CreateFrame("Frame", nil, ah.Scroll); ah.Child:SetSize(276, 10); ah.Scroll:SetScrollChild(ah.Child)
    ah.Empty = ah:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); ah.Empty:SetPoint("TOP", 0, -100); ah.Empty:SetWidth(270)
    ah.Empty:SetTextColor(TC("Muted", 0.6, 0.6, 0.6)); ah.Empty:SetText(L["Your wish list is empty. Add items in the Roadmap's Wish List view."])
    ah.Rows = {}
    -- Brings the panel back once closed.
    ah.Tab = UI.Button(host, 84, 22, L["Wish List"])
    ah.Tab:SetScript("OnClick", function() SavedClosed(false); ah.Tab:Hide(); ah:Show(); Roadmap.RefreshWishAH() end)
end

function Roadmap.RefreshWishAH()
    if not (ah and ah:IsShown()) then return end
    local list = Wishes()
    local scorer = Roadmap.GainScorer()
    for i, w in ipairs(list) do
        local row = ah.Rows[i]
        if not row then row = AHRow(i); ah.Rows[i] = row end
        row.Wish, row.Index = w, i
        local name = WishLabel(w)
        row.Icon:SetTexture(WishIcon(w)); row.Name:SetText(name)
        row.Hit:SetText(HitText(w, scorer))
        local h = ScoredHits(w, scorer)
        local up = h and h[1] and (h[1].gain or 0) > 0
        if up then row.Fill:SetColorTexture(TC("Value", 0, 1, 0, 0.08)) else row.Fill:SetColorTexture(1, 1, 1, 0.03) end
        row:Show()
    end
    for i = #list + 1, #ah.Rows do ah.Rows[i]:Hide(); ah.Rows[i].Wish = nil end
    ah.Child:SetHeight(math.max(1, #list * AROW_H))
    ah.Empty:SetShown(#list == 0)
    ah.Search:SetShown(#list > 0)
    ah.Search:SetLabel(AHS.running and L["Stop"] or L["Search the Auction House"])
    if AHS.running then ah.Status:SetText(string.format(L["Searching %d of %d..."], math.min(AHS.step or 0, AHS.total or 0), AHS.total or 0))
    elseif #list == 0 then ah.Status:SetText("")
    else ah.Status:SetText(#list == 1 and L["1 item on your wish list"] or string.format(L["%d items on your wish list"], #list)) end
end

function Roadmap.ShowWishAH(retried)
    -- The Auction House window loads with its first opening; give it a frame if it isn't there yet.
    if not AuctionHouseFrame then if not retried then C_Timer.After(0, function() Roadmap.ShowWishAH(true) end) end; return end
    if not ah then CreateAHPanel() end
    AnchorAH()
    local closed = SavedClosed() or #Wishes() == 0
    ah:SetShown(not closed); ah.Tab:SetShown(closed)
    Roadmap.RefreshWishAH()
    -- Daylight UI may open its window after this event: anchor again once it has.
    if not retried then C_Timer.After(0.2, function() if AHS.open then AnchorAH() end end) end
    -- TSM's "switch to the default UI" button and its TSM tab swap windows while the Auction House
    -- stays open, and the window may be scaled while open: dock, float or rescale when that happens.
    if not ahWatch and C_Timer.NewTicker then
        ahWatch = C_Timer.NewTicker(0.5, function()
            if not AHS.open then return end
            if ahTSM ~= TSMAH() then AnchorAH(); return end
            -- ForeverForge's BLIZZARD UI button (or its window opening late) swapped the window on screen
            if not ahFloating and AHHost() ~= ahHost then AnchorAH(); return end
            -- the Auction House window was scaled (BlizzMove's scroll wheel): follow it
            if not ahFloating and math.abs(HostScale(AHHost()) - ahScale) > 0.001 then AnchorAH() end
        end)
    end
end

function Roadmap.WishAHFloating() return ahFloating end

function Roadmap.HideWishAH()
    if ah then
        ah:Hide(); ah.Tab:Hide()
        if ahWatch then ahWatch:Cancel(); ahWatch = nil end
    end
end
