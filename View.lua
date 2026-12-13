local addonName, ns = ...
-- =============================================================
-- ROADMAP VIEW PARTS
-- The planned set, the upgrade table (grouped by gear slot), the details panel beside it, and
-- the By slot / Chain Upgrade / My Set switch. Roadmap.lua scans and lays out the tab.
-- Loaded after Roadmap.lua.
-- =============================================================
local SGJ = _G["MSC"] or _G["SharpiesGearJudge"]
local Roadmap = SGJ and SGJ.Roadmap
if not Roadmap then return end

local L = SGJ.L or setmetatable({}, { __index = function(_, k) return k end })
local UI = Roadmap.UI
local TC, THex = UI.TC, UI.THex
local GetItemInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
local GetItemIcon = GetItemIcon or (C_Item and C_Item.GetItemIconByID)

local ROW_H, HEAD_H = 24, 22
local SHOWN_PER_SLOT = 3  -- items listed under a slot until "Show all" is clicked
local GREY = "|cff999999"

local function ItemID(link) return link and tonumber(link:match("item:(%d+)")) or nil end

-- The item and its random suffix ("15140:12722"), so two suffixes of one item are two items.
-- Plain items are just their ID. Other bonus IDs in a link (from the game) are left out.
local suffixSets = {}
local function ItemKey(link)
    local id = ItemID(link)
    local tree = id and Roadmap.SuffixTree and Roadmap.SuffixTree(id)
    if not tree then return id end
    local set = suffixSets[tree]
    if not set then set = {}; for _, bl in ipairs(tree) do set[bl] = true end; suffixSets[tree] = set end
    local fields, i = link:match("item:([%-%d:]+)"), 0
    for v in ((fields or "") .. ":"):gmatch("([^:]*):") do
        i = i + 1
        local n = i >= 14 and tonumber(v) -- bonus IDs start at field 14
        if n and set[n] then return id .. ":" .. n end
    end
    return id
end

-- Item name in its quality colour (no brackets).
local function ColoredName(link)
    local name, _, quality = GetItemInfo(link)
    local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return (c and c.hex or "|cffffffff") .. (name or link or "?") .. "|r"
end

-- =============================================================
-- IGNORED ITEMS ("Ignore this item"; cleared from the Sources menu)
-- =============================================================
local function IgnoredItems()
    local db = SharpiesGearJudgeDB
    if not db then return {} end
    db.RoadmapIgnoredItems = db.RoadmapIgnoredItems or {}
    return db.RoadmapIgnoredItems
end
function Roadmap:IsItemIgnored(itemID) return itemID and IgnoredItems()[itemID] or false end
function Roadmap:CountIgnoredItems()
    local n = 0
    for _ in pairs(IgnoredItems()) do n = n + 1 end
    return n
end
local function RescanIfShown()
    if Roadmap.HasScanned or Roadmap.Scanning then Roadmap:PerformSmartScan() end
end
function Roadmap:IgnoreItem(entry)
    local id = entry and ItemID(entry.link)
    if not id then return end
    IgnoredItems()[id] = true
    print(string.format(L["SGJ: Ignoring %s."], entry.link))
    -- Gone from the lists at once; the rescan then updates the dungeon scores.
    for _, results in ipairs({ Roadmap.AllResults, Roadmap.ScanResults }) do
        for _, list in pairs(results) do
            for i = #list, 1, -1 do if ItemID(list[i].link) == id then table.remove(list, i) end end
        end
    end
    Roadmap:ResolveConflicts()
    Roadmap.Detail = nil
    Roadmap:RefreshUI()
    RescanIfShown()
end
function Roadmap:ClearIgnoredItems()
    if SharpiesGearJudgeDB then SharpiesGearJudgeDB.RoadmapIgnoredItems = {} end
    RescanIfShown()
end

-- =============================================================
-- THE PLANNED SET (My Set). Roadmap.Plan holds the items you plan to get, by slot;
-- Roadmap.VirtualGear is your gear with them in it. It lasts the session; My Set's Save button
-- keeps it per character for the next login (SharpiesGearJudgeDB.RoadmapPlans).
-- =============================================================
local PARTNER = { [11] = 12, [12] = 11, [13] = 14, [14] = 13, [16] = 17, [17] = 16 }

local function IsTwoHander(link)
    if not link then return false end
    local Instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if Instant then return select(4, Instant(link)) == "INVTYPE_2HWEAPON" end
    return select(9, GetItemInfo(link)) == "INVTYPE_2HWEAPON"
end

local planLoaded = false
-- A copy, so changing the set in play never changes the saved one.
local function CopySavedPlan(plan)
    local out = {}
    for slotID, e in pairs(plan or {}) do
        local c = {}
        for k, v in pairs(e) do c[k] = v end
        out[slotID] = c
    end
    return out
end
local function SavedPlan()
    local db, guid = SharpiesGearJudgeDB, UnitGUID and UnitGUID("player")
    return db and guid and db.RoadmapPlans and db.RoadmapPlans[guid] or nil
end
-- The set in play is the saved one (no saved set = an empty set).
function Roadmap:SetIsSaved()
    local saved = SavedPlan() or {}
    for slotID, e in pairs(Roadmap.Plan) do
        if not saved[slotID] or ItemKey(saved[slotID].link) ~= ItemKey(e.link) then return false end
    end
    for slotID in pairs(saved) do if not Roadmap.Plan[slotID] then return false end end
    return true
end
function Roadmap:SaveSet()
    local db, guid = SharpiesGearJudgeDB, UnitGUID and UnitGUID("player")
    if not (db and guid) then return end
    db.RoadmapPlans = db.RoadmapPlans or {}
    db.RoadmapPlans[guid] = next(Roadmap.Plan) and CopySavedPlan(Roadmap.Plan) or nil
    Roadmap:RefreshSetPane()
end

local function WornGear()
    local worn = {}
    for i = 1, 18 do worn[i] = GetInventoryItemLink("player", i) end
    return worn
end

-- Your gear with a plan's items in it.
local function GearFor(plan, worn)
    local gear = {}
    for i = 1, 18 do gear[i] = plan[i] and plan[i].link or worn[i] end
    if IsTwoHander(gear[16]) then gear[17] = nil end
    return gear
end

function Roadmap:BuildSet()
    if not planLoaded then
        local db, guid = SharpiesGearJudgeDB, UnitGUID and UnitGUID("player")
        if db and guid then
            planLoaded = true
            Roadmap.Plan = CopySavedPlan(db.RoadmapPlans and db.RoadmapPlans[guid])
        end
    end
    local plan, worn, changed = Roadmap.Plan, WornGear(), false
    for slotID, e in pairs(plan) do
        if ItemKey(worn[slotID]) == ItemKey(e.link) then plan[slotID] = nil; changed = true end -- you have it now
    end
    Roadmap.VirtualGear = GearFor(plan, worn)
    if changed then
        Roadmap.ModeCache[true] = nil
        Roadmap:UpdateMode()
    end
end

-- By slot compares with your gear; Chain Upgrade and My Set with the planned set. Each keeps its
-- own results, so switching views only scans when there are none yet. An empty plan is your gear.
function Roadmap:UpdateMode()
    if Roadmap.View == "wish" then return false end -- the wish list keeps whichever results there are
    local want = Roadmap.View ~= "slots" and next(Roadmap.Plan) ~= nil
    if want == Roadmap.ChainMode then return false end
    local hadResults = Roadmap.HasScanned or Roadmap.Scanning
    if Roadmap.Scanning then Roadmap:AbortScan(); Roadmap.ModeCache[Roadmap.ChainMode] = nil
    elseif Roadmap.HasScanned then
        Roadmap.ModeCache[Roadmap.ChainMode] = { ZoneRankings = Roadmap.ZoneRankings, AllResults = Roadmap.AllResults, ResultsStale = Roadmap.ResultsStale }
    end
    Roadmap.ChainMode = want
    Roadmap.BaseStale = true
    local c = Roadmap.ModeCache[want]
    if not hadResults then return true end
    if not c then Roadmap:PerformSmartScan(true); return true end
    Roadmap.ZoneRankings, Roadmap.AllResults, Roadmap.ResultsStale = c.ZoneRankings, c.AllResults, c.ResultsStale
    Roadmap.HasScanned = true
    if Roadmap.SelectedZone then
        Roadmap:ScanZoneData(Roadmap.SelectedZone, Roadmap.UseLevelFilter)
        Roadmap:FinalizeScan()
    end
    Roadmap:UpdateSidebar()
    return true
end

-- The plan changed: measure the upgrades left against the new set.
local function PlanChanged()
    Roadmap.ZonePicks = nil
    Roadmap:BuildSet()
    Roadmap:MarkChainTaken()
    Roadmap.ModeCache[true] = nil
    if not Roadmap:UpdateMode() and Roadmap.ChainMode and (Roadmap.HasScanned or Roadmap.Scanning) then Roadmap:PerformSmartScan(true) end
    Roadmap:UpdateSidebar()
    Roadmap:RefreshUI()
end

-- Where an item comes from, when only its link is known (the other weapon of a pair).
local function SourceOf(slotID, link)
    local id = ItemKey(link)
    for _, list in ipairs({ Roadmap.AllResults[slotID] or {}, Roadmap.ScanResults[slotID] or {} }) do
        for _, e in ipairs(list) do if ItemKey(e.link) == id then return e end end
    end
end

local function Put(plan, slotID, entry)
    local partner = PARTNER[slotID]
    for s, e in pairs(plan) do
        -- One reward per choose-one quest, and a unique ring or trinket only once.
        if entry.group and e.group == entry.group then plan[s] = nil
        elseif s == partner and slotID < 16 and ItemID(e.link) == ItemID(entry.link) and Roadmap:IsUnique(entry.link) then plan[s] = nil end
    end
    plan[slotID] = { link = entry.link, gain = 0, boss = entry.boss, questID = entry.questID, choices = entry.choices, group = entry.group, reqLevel = entry.reqLevel }
    if slotID == 16 and IsTwoHander(entry.link) then plan[17] = nil end
    if slotID == 17 and plan[16] and IsTwoHander(plan[16].link) then plan[16] = nil end
    if entry.pair and (slotID == 16 or slotID == 17) and not plan[partner] then
        local from = SourceOf(partner, entry.pair)
        plan[partner] = { link = entry.pair, gain = 0, boss = from and from.boss, questID = from and from.questID, choices = from and from.choices, group = from and from.group, reqLevel = from and from.reqLevel }
    end
end

function Roadmap:AddToSet(entry, slotID)
    Put(Roadmap.Plan, slotID, entry)
    -- In the other views the item is in the set now, not an upgrade to it: keep showing it.
    if Roadmap.View ~= "slots" and Roadmap.Plan[slotID] then Roadmap.Detail = { entry = Roadmap.Plan[slotID], slotID = slotID, keep = true } end
    PlanChanged()
end

function Roadmap:TakeFromSet(slotID)
    local plan = Roadmap.Plan
    plan[slotID] = nil
    -- The off-hand can't stay without the main hand planned for it when you wear a two-hander.
    if slotID == 16 and plan[17] and IsTwoHander(GetInventoryItemLink("player", 16)) then plan[17] = nil end
    if Roadmap.View ~= "slots" then Roadmap.Detail = nil end
    PlanChanged()
end

function Roadmap:ClearSet()
    Roadmap.Plan = {}
    Roadmap.ChainTaken = nil
    if Roadmap.View ~= "slots" then Roadmap.Detail = nil end
    PlanChanged()
end

-- =============================================================
-- WHAT A PLAN IS WORTH. Items are always scored with the whole set around them: a set bonus or
-- the hit cap counts once, however many planned items could have been the one to reach it.
-- =============================================================
local function Scorer()
    local weights, spec = Roadmap:GetScanProfile()
    if not weights then return nil end
    local worn = WornGear()
    return function(plan) return (Roadmap:GetAdjustedScore(GearFor(plan, worn), weights, spec)) end
end
local function CopyPlan(plan)
    local c = {}
    for s, e in pairs(plan) do c[s] = e end
    return c
end
-- The plan with one slot back to another plan's item ({} = the gear you wear). Weapons go together.
local function Revert(plan, slotID, from)
    local c = CopyPlan(plan)
    c[slotID] = from[slotID]
    if slotID == 16 or slotID == 17 then c[16] = from[16]; c[17] = from[17] end
    return c
end
-- Puts back, worst first, every listed slot that scores better with its item from the other plan.
local function Prune(plan, slots, from, score)
    local eps, now, dropped = SGJ.VERDICT_EPS or 0.01, score(plan), {}
    while true do
        local best, bestScore, bestSlot
        for slotID in pairs(slots) do
            if plan[slotID] ~= from[slotID] then
                local try = Revert(plan, slotID, from)
                local s = score(try)
                if s > (bestScore or now + eps) then best, bestScore, bestSlot = try, s, slotID end
            end
        end
        if not best then return plan, now, dropped end
        plan, now = best, bestScore
        dropped[#dropped + 1] = bestSlot
    end
end

-- What the open dungeon or quest zone really adds: its best pick for each slot, taken one at a time,
-- biggest gain first, each measured with the ones before it. Returns the new plan, how many items, gain.
function Roadmap:PickZone()
    if Roadmap.ZonePicks then return Roadmap.ZonePicks end
    local score = Scorer()
    if not score then return nil end
    local plan, left, picked = CopyPlan(Roadmap.Plan), {}, {}
    local base, eps = score(plan), SGJ.VERDICT_EPS or 0.01
    for slotID, list in pairs(Roadmap.ScanResults) do
        local idx = Roadmap.BestIndices[slotID] or 1
        local e = idx > 0 and list[idx] or nil
        -- A crafted random-suffix item has no one suffix to plan: take the next item.
        while e and e.suffixAvg do idx = idx + 1; e = list[idx] end
        if e and e.gain > 0 and not Roadmap.IgnoredSlots[slotID] then left[slotID] = e end
    end
    local now = base
    while true do
        local best, bestScore, bestSlot
        for slotID, e in pairs(left) do
            local try = CopyPlan(plan)
            Put(try, slotID, e)
            local s = score(try)
            if s > (bestScore or now + eps) then best, bestScore, bestSlot = try, s, slotID end
        end
        if not best then break end
        plan, now = best, bestScore
        left[bestSlot] = nil; picked[bestSlot] = true
    end
    plan, now = Prune(plan, picked, Roadmap.Plan, score)
    local n = 0
    for slotID, e in pairs(plan) do if e ~= Roadmap.Plan[slotID] then n = n + 1 end end
    Roadmap.ZonePicks = { plan = plan, count = n, gain = now - base }
    return Roadmap.ZonePicks
end

-- Chain Upgrade, "Add all".
function Roadmap:AddZoneToSet()
    local picks = Roadmap:PickZone()
    if not picks or picks.count == 0 then return end
    local qd = Roadmap.QuestPanelData
    -- Once its rewards are in the set, a quest zone's own list would come back empty: keep this one.
    Roadmap.ChainTaken = qd and qd.zone == Roadmap.SelectedZone and { zone = qd.zone, rows = qd.rows } or nil
    Roadmap.Plan = picks.plan
    Roadmap.Detail = nil
    PlanChanged()
end

-- Planned items the set is better off without (a later item took over what they were planned for).
local function Unhelpful()
    local score = Scorer()
    if not score then return Roadmap.Plan, {} end
    local plan, _, dropped = Prune(Roadmap.Plan, Roadmap.Plan, {}, score)
    return plan, dropped
end
function Roadmap:TakeOutUnhelpful()
    Roadmap.Plan = Unhelpful()
    Roadmap.Detail = nil
    PlanChanged()
end

-- =============================================================
-- SCORES
-- =============================================================
-- The item's own score in that slot: the tooltip's "Item Score".
local function ItemScore(link, slotID)
    local weights, spec = Roadmap:GetScanProfile()
    if not (link and weights and SGJ.SafeGetItemStats and SGJ.GetItemScore) then return nil end
    local ok, score = pcall(function()
        local s = SGJ.GetItemScore(SGJ.SafeGetItemStats(link, slotID, weights, spec), weights, spec, slotID)
        if (slotID == 16 or slotID == 17) and SGJ.GetWeaponSpecBonus then
            s = s + (SGJ:GetWeaponSpecBonus(link, SGJ.CurrentClass, spec, weights, slotID, GetInventoryItemLink("player", slotID == 16 and 17 or 16)) or 0)
        end
        return s
    end)
    return ok and score or nil
end
local function EntryScore(entry, slotID)
    if entry.score == nil then entry.score = ItemScore(entry.link, slotID) or false end
    return entry.score or nil
end

-- What the planned set is worth over the gear you wear (slotID nil), or what one planned item adds
-- to the set: the set with it, against the set with your worn item there. Weapons count together,
-- on the main hand's line.
local function PlanGain(slotID)
    if slotID == 17 and Roadmap.Plan[16] then return nil end
    local score = Scorer()
    if not score then return nil end
    return score(Roadmap.Plan) - score(slotID and Revert(Roadmap.Plan, slotID, {}) or {})
end
local function GainText(g)
    if not g then return "" end
    return (g >= 0 and THex("Value", "|cff00ff00") or "|cffff6060") .. string.format("%+.1f", g) .. "|r"
end

-- What an item adds over the gear you wear: a ring or trinket against the weaker of your two.
-- Returns a function(link, slotID) -> gain, or nil without weights. Used by the wish list.
function Roadmap.GainScorer()
    local score = Scorer()
    if not score then return nil end
    local ok, base = pcall(score, {})
    if not ok or not base then return nil end
    return function(link, slotID)
        if not (link and slotID) then return nil end
        local best
        local slots = (slotID == 11 or slotID == 12) and { 11, 12 } or (slotID == 13 or slotID == 14) and { 13, 14 } or { slotID }
        for _, s in ipairs(slots) do
            local ok2, v = pcall(score, { [s] = { link = link } })
            if ok2 and v and (not best or v - base > best) then best = v - base end
        end
        return best
    end
end

-- Item tooltips compare with the gear you wear; with a planned set, say what the Roadmap's number means.
function Roadmap.AddSetLines(link, slotID, gain)
    if not Roadmap.ChainMode then return end
    local inPlan = slotID and Roadmap.Plan[slotID]
    local planned = inPlan and ItemKey(inPlan.link) == ItemKey(link)
    if planned then gain = PlanGain(slotID) end
    if not gain or (gain <= 0 and not planned) then return end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(planned and L["Adds %s to your planned set"] or L["%s over your planned set"], GainText(gain)), 1, 1, 1)
    if inPlan and not planned then GameTooltip:AddLine(string.format(L["In your set: %s"], ColoredName(inPlan.link)), 0.6, 0.6, 0.6) end
    GameTooltip:AddLine(L["The scores above compare it with the gear you wear now."], 0.6, 0.6, 0.6, true)
end

-- Level the item needs (a quest reward: the level its quest opens, when higher).
local function NeededLevel(entry)
    local need = entry.reqLevel or 0
    local qi = entry.questID and SGJ.QuestInfo and SGJ.QuestInfo[entry.questID]
    if qi and qi.req then need = math.max(need, qi.req) end
    return math.max(need, select(5, GetItemInfo(entry.link)) or 0)
end

-- =============================================================
-- THE TABLE
-- =============================================================
-- Results the open view lists: every zone's, or the open dungeon's (Chain Upgrade).
local function ShownResults()
    if Roadmap.View ~= "chain" then return Roadmap.AllResults end
    return Roadmap.ScanResults
end

-- Flat list of lines: a header per slot, its best items, then "Show all" / "Show fewer".
local function BuildLines()
    local lines = {}
    local bySlot = (Roadmap.View == "slots")
    local results = ShownResults()
    for _, s in ipairs(UI.SLOTS) do
        local worn = Roadmap:GetBaselineItem(s.id)
        local wornID = ItemKey(worn)
        local ignored = Roadmap.IgnoredSlots[s.id]
        local items = {}
        if not ignored then
            for _, e in ipairs(results[s.id] or {}) do
                if e.gain > 0 and ItemKey(e.link) ~= wornID and not Roadmap:IsItemIgnored(ItemID(e.link)) then items[#items + 1] = e end
            end
        end
        if bySlot or #items > 0 then
            lines[#lines + 1] = { kind = "slot", slot = s, worn = worn, ignored = ignored, count = #items }
            local open = Roadmap.OpenSlots[s.id]
            -- One item over the limit is simply listed: a "Show all" line would take the same room.
            local limit = (open or #items <= SHOWN_PER_SLOT + 1) and #items or SHOWN_PER_SLOT
            for i = 1, limit do lines[#lines + 1] = { kind = "item", slot = s, entry = items[i] } end
            if #items > SHOWN_PER_SLOT + 1 then lines[#lines + 1] = { kind = "more", slot = s, count = #items, open = open } end
        end
    end
    return lines
end

local function IsSelected(line)
    local d = Roadmap.Detail
    return d and line.kind == "item" and d.slotID == line.slot.id and ItemKey(d.entry.link) == ItemKey(line.entry.link) or false
end

local function Cell(parent, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH(justify or "LEFT"); fs:SetWordWrap(false)
    return fs
end

-- Columns for the table's width: wide (By slot) has a score column, narrow (By dungeon) doesn't.
local function PlaceCells(cells, width, wide)
    local right = width - 6
    local function FromRight(fs, w)
        fs:ClearAllPoints(); fs:SetPoint("RIGHT", fs:GetParent(), "LEFT", right, 0); fs:SetWidth(w)
        right = right - w - 6
    end
    FromRight(cells.Gain, 48)
    cells.Score:SetShown(wide)
    if wide then FromRight(cells.Score, 48) end
    FromRight(cells.Req, 32)
    local x = 30
    local nameW = math.floor((right - x) * (wide and 0.5 or 0.53))
    cells.Name:ClearAllPoints(); cells.Name:SetPoint("LEFT", cells.Name:GetParent(), "LEFT", x, 0); cells.Name:SetWidth(nameW)
    cells.Source:ClearAllPoints(); cells.Source:SetPoint("LEFT", cells.Source:GetParent(), "LEFT", x + nameW + 8, 0)
    cells.Source:SetWidth(math.max(10, right - x - nameW - 8))
end

local function RowClick(self, button)
    local line = self.Line
    if not line then return end
    if line.kind == "more" then
        Roadmap.OpenSlots[line.slot.id] = (not line.open) or nil
        Roadmap:RefreshTable()
    elseif line.kind == "slot" then
        if button == "RightButton" then Roadmap:ToggleIgnoredSlot(line.slot.id, line.slot.name)
        elseif line.worn and not line.ignored then Roadmap:ShowDetails({ link = line.worn, gain = 0 }, line.slot.id, nil, true) end
    else
        if IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick and HandleModifiedItemClick(line.entry.link) then return end
        if button == "RightButton" and Roadmap.WishMenu then Roadmap:WishMenu(self, line.entry.link, line.slot.id); return end
        Roadmap:ShowDetails(line.entry, line.slot.id)
    end
end

local function RowEnter(self)
    local line = self.Line
    if not line then return end
    if line.kind == "item" then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(line.entry.link)
        Roadmap.AddSetLines(line.entry.link, line.slot.id, line.entry.gain)
        if Roadmap.WishMenu then GameTooltip:AddLine(L["Right-click: add to your wish list"], 0.6, 0.6, 0.6) end
        GameTooltip:Show()
    elseif line.kind == "slot" then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if line.worn then GameTooltip:SetHyperlink(line.worn) else GameTooltip:SetText(L[line.slot.name]) end
        GameTooltip:AddLine(line.ignored and L["Right-click to re-enable scanning."] or L["Right-click: ignore this slot"], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end
end

local function MakeRow(tbl)
    local row = CreateFrame("Button", nil, tbl.Child)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("AnyUp")
    row.Fill = row:CreateTexture(nil, "BACKGROUND"); row.Fill:SetAllPoints()
    row.Bar = row:CreateTexture(nil, "ARTWORK"); row.Bar:SetWidth(2); row.Bar:SetPoint("TOPLEFT"); row.Bar:SetPoint("BOTTOMLEFT")
    row.Bar:SetColorTexture(TC("Accent", 1, 0.82, 0, 1))
    local sep = row:CreateTexture(nil, "BORDER"); sep:SetHeight(1); sep:SetPoint("BOTTOMLEFT"); sep:SetPoint("BOTTOMRIGHT"); sep:SetColorTexture(1, 1, 1, 0.04)
    local hl = row:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.05)
    row.Icon = row:CreateTexture(nil, "ARTWORK"); row.Icon:SetSize(18, 18); row.Icon:SetPoint("LEFT", 6, 0)
    row.Name, row.Source = Cell(row), Cell(row)
    row.Req, row.Score, row.Gain = Cell(row, "RIGHT"), Cell(row, "RIGHT"), Cell(row, "RIGHT")
    row:SetScript("OnClick", RowClick)
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function FillRow(tbl, row, line)
    row.Line = line
    local selected = IsSelected(line)
    row.Bar:SetShown(selected)
    if line.kind == "slot" then row.Fill:SetColorTexture(1, 1, 1, 0.05)
    elseif selected then row.Fill:SetColorTexture(TC("Accent", 1, 0.82, 0, 0.14))
    else row.Fill:SetColorTexture(0, 0, 0, 0) end
    row.Icon:SetShown(line.kind ~= "more")
    row.Icon:SetDesaturated(line.ignored and true or false)
    row.Req:SetText(""); row.Score:SetText(""); row.Gain:SetText(""); row.Source:SetText("")
    PlaceCells(row, tbl.RowWidth, tbl.Wide)

    if line.kind == "slot" then
        row.Icon:SetTexture(line.worn and GetItemIcon(line.worn) or ("Interface\\Paperdoll\\UI-PaperDoll-Slot-" .. line.slot.texture))
        -- The header runs across the name and source columns.
        row.Name:SetWidth(tbl.RowWidth - 30 - (tbl.Wide and 112 or 10))
        local text = THex("Accent", "|cffffd100") .. L[line.slot.name] .. "|r  "
        if line.ignored then text = GREY .. L[line.slot.name] .. "|r  " .. L["|cffff0000(IGNORED)|r"]
        elseif line.worn then text = text .. GREY .. string.format(Roadmap.ChainMode and Roadmap.Plan[line.slot.id] and L["In your set: %s"] or L["Worn: %s"], "|r" .. ColoredName(line.worn))
        else text = text .. GREY .. L["Nothing equipped"] .. "|r" end
        if line.count == 0 and not line.ignored and Roadmap.HasScanned then text = text .. GREY .. "  ·  " .. L["No upgrades found"] .. "|r" end
        row.Name:SetText(text)
        if tbl.Wide and line.worn and line.score == nil then line.score = ItemScore(line.worn, line.slot.id) or false end
        local s = tbl.Wide and line.score
        if s then row.Score:SetText(GREY .. string.format("%.1f", s) .. "|r") end
    elseif line.kind == "more" then
        row.Name:SetText(GREY .. (line.open and L["Show fewer"] or string.format(L["Show all (%d)"], line.count)) .. "|r")
    else
        local e = line.entry
        row.Icon:SetTexture(GetItemIcon(e.link))
        local planned = Roadmap.Plan[line.slot.id]
        planned = planned and ItemKey(planned.link) == ItemKey(e.link)
        row.Name:SetText(ColoredName(e.link) .. (planned and ("  " .. THex("Value", "|cff00ff00") .. L["(in your set)"] .. "|r") or "")
            .. (e.suffixAvg and ("  " .. GREY .. L["(random suffix)"] .. "|r") or ""))
        -- One open dungeon: the boss alone; across all of them: boss and dungeon.
        local src = (not tbl.Wide and e.src) or e.boss or ""
        if e.sources and #e.sources > 1 then src = src .. " +" .. (#e.sources - 1) end
        row.Source:SetText(GREY .. src .. "|r")
        local need = NeededLevel(e)
        if need > 1 then row.Req:SetText((need > (UnitLevel("player") or 1) and "|cffff8040" or GREY) .. need .. "|r") end
        local s = tbl.Wide and EntryScore(e, line.slot.id)
        if s then row.Score:SetText(string.format("%.1f", s)) end
        row.Gain:SetText(THex("Value", "|cff00ff00") .. (e.suffixAvg and "~" or "") .. string.format("+%.1f", e.gain) .. "|r")
    end
end

-- Only the lines in sight have a row: rows are refilled as the list scrolls.
local function DrawRows(tbl)
    local lines = tbl.Lines or {}
    local height = tbl.Scroll:GetHeight() or 0
    if height < ROW_H then height = 520 end
    local first = math.floor((tbl.Scroll:GetVerticalScroll() or 0) / ROW_H)
    local n = math.ceil(height / ROW_H) + 1
    for i = 1, n do
        local line = lines[first + i]
        local row = tbl.Rows[i]
        if line then
            if not row then row = MakeRow(tbl); tbl.Rows[i] = row end
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -(first + i - 1) * ROW_H); row:SetWidth(tbl.RowWidth)
            FillRow(tbl, row, line)
            row:Show()
        elseif row then row:Hide(); row.Line = nil end
    end
    for i = n + 1, #tbl.Rows do tbl.Rows[i]:Hide(); tbl.Rows[i].Line = nil end
end

function Roadmap:CreateTable(parent)
    local t = CreateFrame("Frame", nil, parent)
    t.Rows = {}
    t.Head = CreateFrame("Frame", nil, t)
    t.Head:SetPoint("TOPLEFT"); t.Head:SetPoint("TOPRIGHT"); t.Head:SetHeight(HEAD_H)
    local line = t.Head:CreateTexture(nil, "BORDER"); line:SetHeight(1); line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetColorTexture(TC("Edge", 1, 1, 1, 0.08))
    for key, label in pairs({ Name = "Item", Source = "Source", Req = "Req", Score = "Score", Gain = "Gain" }) do
        local fs = Cell(t.Head, (key == "Name" or key == "Source") and "LEFT" or "RIGHT")
        fs:SetText(L[label]); fs:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
        t.Head[key] = fs
    end
    t.Scroll = CreateFrame("ScrollFrame", nil, t, "UIPanelScrollFrameTemplate")
    t.Scroll:SetPoint("TOPLEFT", 0, -HEAD_H); t.Scroll:SetPoint("BOTTOMRIGHT", -24, 6)
    t.Child = CreateFrame("Frame", nil, t.Scroll); t.Child:SetSize(300, 10)
    t.Scroll:SetScrollChild(t.Child)
    t.Scroll:HookScript("OnVerticalScroll", function() DrawRows(t) end)
    t.Scroll:HookScript("OnSizeChanged", function() DrawRows(t) end)
    t.Empty = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.Empty:SetPoint("TOP", 0, -70); t.Empty:SetWidth(280); t.Empty:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
    function t:SetLayout(width, wide)
        self.RowWidth, self.Wide = width - 26, wide
        self.Child:SetWidth(self.RowWidth)
        PlaceCells(self.Head, self.RowWidth, wide)
    end
    t:SetLayout(600, true)
    return t
end

function Roadmap:RefreshTable()
    local f = SGJ.ViewRoadmap
    local t = f and f.Table
    if not t then return end
    local onQuests = f.QuestPanel and f.QuestPanel:IsShown()
    local show = Roadmap.View == "slots" or (Roadmap.View == "chain" and not onQuests)
    t:SetShown(show)
    if not show then return end
    t.Lines = BuildLines()
    local h = #t.Lines * ROW_H
    t.Child:SetHeight(math.max(1, h))
    -- A shorter list than before: stay inside it.
    local maxScroll = math.max(0, h - (t.Scroll:GetHeight() or 0))
    if (t.Scroll:GetVerticalScroll() or 0) > maxScroll then t.Scroll:SetVerticalScroll(maxScroll) end
    local bar = t.Scroll.ScrollBar
    if bar then bar:SetShown(maxScroll > 0) end
    t.Empty:SetShown(#t.Lines == 0)
    if #t.Lines == 0 then
        if not Roadmap.SelectedZone then t.Empty:SetText(L["Click a dungeon for its loot"])
        elseif Roadmap.ChainMode then t.Empty:SetText(L["Nothing here beats your set."])
        else t.Empty:SetText(L["No upgrades here for your gear."]) end
    end
    DrawRows(t)
end

-- =============================================================
-- THE DETAILS PANEL
-- =============================================================
local OTHERS = 6

function Roadmap:CreateDetails(parent)
    local d = CreateFrame("Frame", nil, parent)
    local w = UI.DETAIL_W - 24
    local shade = d:CreateTexture(nil, "BACKGROUND"); shade:SetAllPoints(); shade:SetColorTexture(TC("Panel", 0, 0, 0, 0.25))
    local edge = d:CreateTexture(nil, "BORDER"); edge:SetWidth(1); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT"); edge:SetColorTexture(TC("Edge", 1, 1, 1, 0.08))

    d.Hint = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.Hint:SetPoint("TOP", 0, -70); d.Hint:SetWidth(w); d.Hint:SetTextColor(TC("Muted", 0.6, 0.6, 0.6)); d.Hint:SetText(L["Click an item for details."])

    local c = CreateFrame("Frame", nil, d); c:SetAllPoints(); d.Body = c
    c.Item = CreateFrame("Button", nil, c); c.Item:SetPoint("TOPLEFT", 12, -12); c.Item:SetSize(w, 36)
    c.Icon = c.Item:CreateTexture(nil, "ARTWORK"); c.Icon:SetSize(36, 36); c.Icon:SetPoint("TOPLEFT")
    c.Name = c.Item:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    c.Name:SetPoint("LEFT", c.Icon, "RIGHT", 8, 0); c.Name:SetWidth(w - 44); c.Name:SetJustifyH("LEFT")
    c.Item:SetScript("OnEnter", function(self)
        local det = Roadmap.Detail
        if det then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetHyperlink(det.entry.link); Roadmap.AddSetLines(det.entry.link, det.slotID, det.entry.gain); GameTooltip:Show() end
    end)
    c.Item:SetScript("OnLeave", GameTooltip_Hide)
    c.Item:SetScript("OnClick", function()
        local det = Roadmap.Detail
        if det and IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick then HandleModifiedItemClick(det.entry.link) end
    end)

    c.Gain = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    c.Gain:SetPoint("TOPLEFT", c.Item, "BOTTOMLEFT", 0, -10); c.Gain:SetWidth(w); c.Gain:SetJustifyH("LEFT")
    c.Text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.Text:SetPoint("TOPLEFT", c.Gain, "BOTTOMLEFT", 0, -8); c.Text:SetWidth(w); c.Text:SetJustifyH("LEFT"); c.Text:SetSpacing(3)

    -- My Set: the slot's upgrades (what the slot popup listed).
    c.OthersHead = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.OthersHead:SetPoint("TOPLEFT", c.Text, "BOTTOMLEFT", 0, -12); c.OthersHead:SetWidth(w); c.OthersHead:SetJustifyH("LEFT")
    c.OthersHead:SetTextColor(TC("Accent", 1, 0.82, 0)); c.OthersHead:SetText(L["Upgrades for this slot"])
    c.Others = {}
    for i = 1, OTHERS do
        local b = CreateFrame("Button", nil, c); b:SetSize(w, 18)
        b:SetPoint("TOPLEFT", c.OthersHead, "BOTTOMLEFT", 0, -4 - (i - 1) * 18)
        b.Fill = b:CreateTexture(nil, "BACKGROUND"); b.Fill:SetAllPoints(); b.Fill:SetColorTexture(TC("Accent", 1, 0.82, 0, 0.14))
        local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        b.Gain = Cell(b, "RIGHT"); b.Gain:SetPoint("RIGHT", -2, 0); b.Gain:SetWidth(40)
        b.Name = Cell(b); b.Name:SetPoint("LEFT", 2, 0); b.Name:SetPoint("RIGHT", b.Gain, "LEFT", -4, 0)
        b:SetScript("OnClick", function(self)
            if IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick and HandleModifiedItemClick(self.Entry.link) then return end
            if self.Entry.infoOnly then Roadmap:TryOn(self.Entry); return end -- one suffix of a crafted item
            Roadmap:ShowDetails(self.Entry, Roadmap.Detail.slotID, Roadmap.Detail.others)
            Roadmap:TryOn(self.Entry)
        end)
        b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetHyperlink(self.Entry.link); GameTooltip:Show() end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        c.Others[i] = b
    end

    -- Buttons, from the bottom up
    c.Ignore = UI.Button(c, w, 22, L["Ignore this item"]); c.Ignore:SetPoint("BOTTOMLEFT", 12, 12)
    UI.AddTooltip(c.Ignore, L["Ignore this item"], L["It won't be suggested again. Bring ignored items back from the Sources menu."])
    c.Ignore:SetScript("OnClick", function() if Roadmap.Detail then Roadmap:IgnoreItem(Roadmap.Detail.entry) end end)
    c.Try = UI.Button(c, w, 22, L["Show on character"]); c.Try:SetPoint("BOTTOMLEFT", c.Ignore, "TOPLEFT", 0, 6)
    c.Wish = UI.Button(c, w, 22, L["Add to wish list"]); c.Wish:SetPoint("BOTTOMLEFT", c.Try, "TOPLEFT", 0, 6)
    UI.AddTooltip(c.Wish, L["Wish List"], L["Keep this item on your wish list. At the Auction House, the Wish List panel searches for everything on it. Right-click a row for more ways to add."])
    c.Wish:SetScript("OnClick", function()
        local det = Roadmap.Detail
        if not (det and Roadmap.AddWish) then return end
        local i = Roadmap:WishIndex(det.entry.link)
        if i then Roadmap:RemoveWish(i) else Roadmap:AddWish(det.entry.link, det.slotID, "exact") end
    end)
    c.Try:SetScript("OnClick", function()
        local det = Roadmap.Detail
        if not det then return end
        if Roadmap.View ~= "set" then Roadmap:SetView("set") end
        Roadmap:TryOn(det.entry)
    end)
    c.Guide = UI.Button(c, w, 22, L["Guide me there"], true) -- RefreshDetails places it
    -- RefreshDetails places it above the lowest free button.
    c.Chain = UI.Button(c, w, 22, L["Add to my set"], true)
    c.Chain:SetScript("OnClick", function()
        local det = Roadmap.Detail
        if not det then return end
        if det.planned then Roadmap:TakeFromSet(det.slotID) else Roadmap:AddToSet(det.entry, det.slotID) end
    end)
    UI.AddTooltip(c.Guide, L["Guide me there"], L["Sharpie's Leveling Guide takes you through this quest and the ones before it."])
    c.Guide:SetScript("OnClick", function()
        if Roadmap.Detail then Roadmap.GuideQuest(Roadmap.Detail.entry); Roadmap:RefreshDetails() end
    end)
    return d
end

function Roadmap:TryOn(entry)
    local m = SGJ.ViewRoadmap and SGJ.ViewRoadmap.Model
    if not (m and entry) then return end
    if entry.pair then m:TryOn(entry.pair) end
    m:TryOn(entry.link)
end

-- The same item in the latest results (a rescan replaces every entry).
local function FindEntry(slotID, id)
    for _, results in ipairs({ ShownResults(), Roadmap.AllResults, Roadmap.ScanResults }) do
        for _, e in ipairs(results[slotID] or {}) do if ItemKey(e.link) == id then return e end end
    end
end

-- others: the slot's list, shown in My Set. keep: stays up though the results don't
-- list the item (worn gear, and items already in the set).
function Roadmap:ShowDetails(entry, slotID, others, keep)
    Roadmap.Detail = entry and { entry = entry, slotID = slotID, others = others, keep = keep } or nil
    Roadmap:RefreshDetails()
    Roadmap:RefreshTable()
end

-- A quest row in the Chain Upgrade view.
function Roadmap:ShowQuestDetails(q)
    local loc = select(9, GetItemInfo(q.link))
    local slotID = Roadmap:GetSlotFromLoc(loc)
    local id = ItemID(q.link)
    local best, bestSlot
    for s, list in pairs(Roadmap.ScanResults) do
        for _, e in ipairs(list) do
            if ItemID(e.link) == id and (not best or e.gain > best.gain) then best, bestSlot = e, s end
        end
    end
    if best then Roadmap:ShowDetails(best, bestSlot)
    elseif slotID then
        Roadmap:ShowDetails({ link = q.link, gain = q.gain, questID = q.questID, reqLevel = q.info.reqLevel, choices = q.choices,
            boss = string.format(L["Quest: %s"], q.info.source or "?") }, slotID, nil, true)
    end
end

-- Auction House price from TradeSkillMaster, or else Auctionator, when installed (their in-game
-- APIs; nothing is stored). A random-suffix item TSM only prices as the base item is marked "any suffix".
-- 12345 -> "1g 23s 45c" (coloured), leaving out empty gold and silver; copper only under 10 gold.
local function Money(copper)
    copper = math.floor(copper + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local t = {}
    if g > 0 then t[#t + 1] = g .. "|cffffd700g|r" end
    if s > 0 or g > 0 then t[#t + 1] = s .. "|cffc7c7cfs|r" end
    if g < 10 and (c > 0 or copper < 100) then t[#t + 1] = c .. "|cffeda55fc|r" end
    return table.concat(t, " ")
end
local function TSMPrice(link, source)
    local ok, v = pcall(TSM_API.GetCustomPriceValue, source, link)
    return ok and type(v) == "number" and v > 0 and v or nil
end
-- Auctionator: the lowest buyout from your own scans, and how many days ago it was seen.
local function AuctionatorPriceLine(link)
    local api = _G.Auctionator and Auctionator.API and Auctionator.API.v1
    if not (api and api.GetAuctionPriceByItemLink) then return nil end
    local head = GREY .. L["Auction House (Auctionator):"] .. "|r "
    local ok, price = pcall(api.GetAuctionPriceByItemLink, "SharpiesGearJudge_Roadmap", link)
    if not ok or type(price) ~= "number" or price <= 0 then return head .. L["no price yet"] end
    local text = string.format(L["%s lowest"], Money(price))
    local age
    if api.GetAuctionAgeByItemLink then
        local ok2, a = pcall(api.GetAuctionAgeByItemLink, "SharpiesGearJudge_Roadmap", link)
        age = ok2 and type(a) == "number" and a or nil
    end
    if age and age >= 1 then text = text .. " " .. GREY .. string.format(L["(%d days ago)"], age) .. "|r" end
    return head .. text
end

local function PriceLine(link)
    local id = ItemID(link)
    local bind = select(14, GetItemInfo(link))
    if not id or bind == 1 then return nil end -- bind on pickup: not sold
    if not (_G.TSM_API and TSM_API.GetCustomPriceValue and TSM_API.ToItemString) then return AuctionatorPriceLine(link) end
    local ok, itemString = pcall(TSM_API.ToItemString, link)
    if not ok or type(itemString) ~= "string" then return nil end
    local anySuffix = Roadmap.SuffixTree and Roadmap.SuffixTree(id) and itemString == ("i:" .. id)
    local low, market = TSMPrice(itemString, "dbminbuyout"), TSMPrice(itemString, "dbmarket")
    if not market then market = TSMPrice(itemString, "dbregionmarketavg") end
    local text
    if low and market then text = string.format(L["%s lowest, %s market"], Money(low), Money(market))
    elseif low then text = string.format(L["%s lowest"], Money(low))
    elseif market then text = string.format(L["%s market"], Money(market))
    else return GREY .. L["Auction House (TSM):"] .. "|r " .. L["no price yet"] end
    if anySuffix then text = text .. " " .. GREY .. L["(any suffix)"] .. "|r" end
    return GREY .. L["Auction House (TSM):"] .. "|r " .. text
end

-- Every scanned suffix of this item that beats your gear, best first (the shown one included).
local function SuffixSiblings(slotID, link)
    local id, seen, list = ItemID(link), {}, {}
    for _, results in ipairs({ ShownResults(), Roadmap.AllResults, Roadmap.ScanResults }) do
        for _, o in ipairs(results[slotID] or {}) do
            local key = ItemKey(o.link)
            if ItemID(o.link) == id and o.gain > 0 and not seen[key] then seen[key] = true; list[#list + 1] = o end
        end
    end
    table.sort(list, function(a, b) return a.gain > b.gain end)
    return list
end

function Roadmap:RefreshDetails()
    local f = SGJ.ViewRoadmap
    local d = f and f.Details
    if not d then return end
    local det = Roadmap.Detail
    if det then
        local fresh = FindEntry(det.slotID, ItemKey(det.entry.link))
        if fresh then det.entry = fresh
        elseif not det.keep then Roadmap.Detail = nil; det = nil end
    end
    d.Body:SetShown(det ~= nil); d.Hint:SetShown(det == nil)
    if not det then return end

    local c, e, slotID = d.Body, det.entry, det.slotID
    local inPlan = Roadmap.Plan[slotID]
    det.planned = inPlan and ItemKey(inPlan.link) == ItemKey(e.link) or false
    -- In the set: its gain is what it adds to the set, and the plan remembers where it's from.
    local gain = e.gain
    if det.planned and gain <= 0 then e = inPlan; gain = PlanGain(slotID) end
    local slotName = UI.SLOT_NAME[slotID] or ""
    c.Icon:SetTexture(GetItemIcon(e.link)); c.Name:SetText(ColoredName(e.link))

    local accent = THex("Accent", "|cffffd100")
    local t = {}
    local function Add(text) t[#t + 1] = text end
    local need = NeededLevel(e)
    Add(GREY .. L[slotName] .. (need > 1 and ("  ·  " .. string.format(L["Requires level %d"], need)) or "") .. "|r")
    local worn = Roadmap:GetBaselineItem(slotID)
    if det.planned then worn = GetInventoryItemLink("player", slotID) end
    local score = ItemScore(e.link, slotID)
    if score then Add(GREY .. L["Item Score:"] .. "|r " .. string.format("%.1f", score)) end
    if e.gain > 0 or det.planned then
        c.Gain:SetText((e.suffixAvg and "~" or "") .. GainText(gain))
        if worn then Add(GREY .. string.format(Roadmap.ChainMode and inPlan and not det.planned and L["In your set: %s"] or L["Worn: %s"], "|r" .. ColoredName(worn)))
        else Add(GREY .. L["Nothing equipped"] .. "|r") end
        if e.pair then Add(string.format(L["Paired With: %s"], ColoredName(e.pair))) end
        if e.suffixAvg then
            Add(" ")
            Add("|cffffd100" .. L["Crafting gives a random suffix."] .. "|r " .. string.format(L["The gain is the average over its %d suffixes; %d of them beat your gear."], e.suffixAvg.n, e.suffixAvg.up))
        end
        if e.badgeCost then
            Add(L["Badge Cost:"] .. " " .. e.badgeCost)
            Add(L["Efficiency:"] .. " " .. string.format(L["%.2f Score/Badge"], e.gain / e.badgeCost))
        end
        local sources = e.sources or { e.boss }
        if #sources > 0 then
            Add(" ")
            Add(accent .. L["Where to get it"] .. "|r")
        end
        for i, s in ipairs(sources) do
            if i > 4 then Add(GREY .. string.format(L["...and %d more"], #sources - 4) .. "|r"); break end
            Add(s)
        end
        local price = PriceLine(e.link)
        if price then Add(price) end
        if e.questID then
            for _, l in ipairs(Roadmap.QuestLines(e.questID, Roadmap.OnQuest(e.questID))) do
                Add(string.format("|cff%02x%02x%02x%s|r", l[2] * 255, l[3] * 255, l[4] * 255, l[1]))
            end
        end
        if e.choices and e.choices > 1 then Add("|cff66ff66" .. string.format(L["Pick this one of the %d rewards."], e.choices) .. "|r") end
    else
        c.Gain:SetText(GREY .. (e.boss or L["Equipped"]) .. "|r")
    end
    c.Text:SetText(table.concat(t, "\n"))

    local guide = e.questID and Roadmap.CanGuideQuest() and (e.gain > 0 or det.planned)
    c.Guide:SetShown(guide and true or false)
    if guide then c.Guide:SetLabel(Roadmap.IsGuiding(e.questID) and L["In your guide"] or L["Guide me there"]) end
    c.Ignore:SetShown(e.gain > 0)
    local wish = Roadmap.AddWish ~= nil
    c.Wish:SetShown(wish)
    if wish then c.Wish:SetLabel(Roadmap:WishIndex(e.link) and L["On wish list"] or L["Add to wish list"]) end
    local below = wish and c.Wish or c.Try
    if guide then c.Guide:ClearAllPoints(); c.Guide:SetPoint("BOTTOMLEFT", below, "TOPLEFT", 0, 6); below = c.Guide end
    local chain = (e.gain > 0 and not e.suffixAvg) or det.planned
    c.Chain:SetShown(chain)
    if chain then
        c.Chain:ClearAllPoints(); c.Chain:SetPoint("BOTTOMLEFT", below, "TOPLEFT", 0, 6)
        c.Chain:SetLabel(det.planned and L["Take out of my set"] or L["Add to my set"])
    end

    local others = Roadmap.View == "set" and det.others or {}
    c.OthersHead:SetText(L["Upgrades for this slot"])
    if e.suffixAvg then
        others = e.suffixAvg.list
        c.OthersHead:SetText(L["Suffixes that beat your gear"])
    elseif Roadmap.View ~= "set" and Roadmap.SuffixTree and Roadmap.SuffixTree(ItemID(e.link) or 0) then
        others = SuffixSiblings(det.slotID, e.link)
        c.OthersHead:SetText(L["Suffixes that beat your gear"])
    end
    local n = 0
    for _, o in ipairs(others) do
        if n >= OTHERS then break end
        if o.gain > 0 and not Roadmap:IsItemIgnored(ItemID(o.link)) then
            n = n + 1
            local b = c.Others[n]
            b.Entry = o
            b.Name:SetText(ColoredName(o.link)); b.Gain:SetText(THex("Value", "|cff00ff00") .. string.format("+%.1f", o.gain) .. "|r")
            b.Fill:SetShown(ItemKey(o.link) == ItemKey(e.link))
            b:Show()
        end
    end
    for i = n + 1, OTHERS do c.Others[i]:Hide() end
    -- A single upgrade that is the item already shown above.
    if n == 1 and ItemKey(c.Others[1].Entry.link) == ItemKey(e.link) then c.Others[1]:Hide(); n = 0 end
    c.OthersHead:SetShown(n > 0)
end

-- =============================================================
-- MY SET: THE PLANNED ITEMS, WHAT THEY ADD, AND WHERE TO GET THEM
-- =============================================================
local SROW_H = 38

function Roadmap:CreateSetPane(parent)
    local p = CreateFrame("Frame", nil, parent)
    local w = UI.WIDTH - UI.DETAIL_W - UI.MODEL_W
    p.Total = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge"); p.Total:SetPoint("TOPLEFT", 8, -14)
    p.Sub = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.Sub:SetPoint("TOPLEFT", p.Total, "BOTTOMLEFT", 0, -4); p.Sub:SetWidth(w - 16); p.Sub:SetJustifyH("LEFT"); p.Sub:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
    p.Empty = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.Empty:SetPoint("TOP", 0, -70); p.Empty:SetWidth(w - 40); p.Empty:SetTextColor(TC("Muted", 0.6, 0.6, 0.6)); p.Empty:SetSpacing(3)
    p.Empty:SetText(L["Nothing planned yet. Pick an item in By slot or Chain Upgrade and press Add to my set."])
    p.Scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
    p.Scroll:SetPoint("TOPLEFT", 4, -58); p.Scroll:SetPoint("BOTTOMRIGHT", -26, 70)
    p.Child = CreateFrame("Frame", nil, p.Scroll); p.Child:SetSize(w - 32, 10); p.Scroll:SetScrollChild(p.Child)
    p.Rows = {}
    -- Only there when some planned items don't help.
    p.Trim = UI.Button(p, w - 16, 22, "", true); p.Trim:SetPoint("BOTTOMLEFT", 8, 68); p.Trim:Hide()
    p.Trim:SetScript("OnClick", function() Roadmap:TakeOutUnhelpful() end)
    UI.AddTooltip(p.Trim, L["Take out items that don't help"], L["Your set scores higher with the gear you wear in those slots."])
    -- The set lasts until you log out or reload; Save keeps it for the next login.
    p.Save = UI.Button(p, w - 16, 22, L["Save my set"]); p.Save:SetPoint("BOTTOMLEFT", 8, 40)
    p.Save:SetScript("OnClick", function() Roadmap:SaveSet() end)
    UI.AddTooltip(p.Save, L["Save my set"], L["Keeps this set for the next time you log in. Without saving, it lasts until you log out or reload."])
    local bw = math.floor((w - 22) / 2)
    p.Clear = UI.Button(p, bw, 22, L["Clear my set"]); p.Clear:SetPoint("BOTTOMLEFT", 8, 12)
    p.Clear:SetScript("OnClick", function() Roadmap:ClearSet() end)
    UI.AddTooltip(p.Clear, L["Clear my set"], L["Takes every planned item out and goes back to the gear you wear."])
    p.Export = UI.Button(p, bw, 22, L["Export"]); p.Export:SetPoint("LEFT", p.Clear, "RIGHT", 6, 0)
    p.Export:SetScript("OnClick", function() Roadmap:ShowExportPopup() end)
    UI.AddTooltip(p.Export, L["Export to Lab"], L["Copy current set to clipboard for use in The Lab."])
    return p
end

local function SetRow(p, i)
    local row = CreateFrame("Button", nil, p.Child)
    row:SetSize(p.Child:GetWidth(), SROW_H - 2); row:SetPoint("TOPLEFT", 0, -(i - 1) * SROW_H)
    row.Fill = row:CreateTexture(nil, "BACKGROUND"); row.Fill:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.05)
    row.Icon = row:CreateTexture(nil, "ARTWORK"); row.Icon:SetSize(28, 28); row.Icon:SetPoint("LEFT", 4, 0)
    row.Gain = Cell(row, "RIGHT"); row.Gain:SetPoint("TOPRIGHT", -4, -5); row.Gain:SetWidth(48)
    row.Name = Cell(row); row.Name:SetPoint("TOPLEFT", 38, -5); row.Name:SetPoint("RIGHT", row.Gain, "LEFT", -4, 0)
    row.Source = Cell(row); row.Source:SetPoint("BOTTOMLEFT", 38, 5); row.Source:SetPoint("RIGHT", -4, 0); row.Source:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
    row:SetScript("OnClick", function(self)
        if IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick and HandleModifiedItemClick(self.Entry.link) then return end
        Roadmap:ShowDetails(self.Entry, self.SlotID, Roadmap.AllResults[self.SlotID], true)
        Roadmap:RefreshSetPane()
    end)
    row:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.Entry.link); Roadmap.AddSetLines(self.Entry.link, self.SlotID); GameTooltip:Show() end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

function Roadmap:RefreshSetPane()
    local f = SGJ.ViewRoadmap
    local p = f and f.SetPane
    if not p or Roadmap.View ~= "set" then return end
    local n = 0
    for _, s in ipairs(UI.SLOTS) do
        local e = Roadmap.Plan[s.id]
        if e then
            n = n + 1
            local row = p.Rows[n]
            if not row then row = SetRow(p, n); p.Rows[n] = row end
            row.Entry, row.SlotID = e, s.id
            row.Icon:SetTexture(GetItemIcon(e.link)); row.Name:SetText(ColoredName(e.link))
            row.Source:SetText(e.boss or L[s.name])
            row.Gain:SetText(GainText(PlanGain(s.id)))
            local det = Roadmap.Detail
            if det and det.slotID == s.id and ItemKey(det.entry.link) == ItemKey(e.link) then row.Fill:SetColorTexture(TC("Accent", 1, 0.82, 0, 0.14))
            else row.Fill:SetColorTexture(1, 1, 1, 0.03) end
            row:Show()
        end
    end
    for i = n + 1, #p.Rows do p.Rows[i]:Hide() end
    local drop = 0
    if n > 0 then local _, d = Unhelpful(); drop = #d end
    p.Trim:SetShown(drop > 0)
    p.Trim:SetLabel(drop == 1 and L["Take out 1 that doesn't help"] or string.format(L["Take out %d that don't help"], drop))
    p.Scroll:SetPoint("BOTTOMRIGHT", -26, drop > 0 and 98 or 70)
    -- Save: shown while the set differs from the saved one (saving an empty set forgets the saved one).
    local saved = Roadmap:SetIsSaved()
    p.Save:SetShown(n > 0 or not saved)
    p.Save:SetLabel(saved and L["Set saved"] or (n == 0 and L["Forget the saved set"]) or L["Save my set"])
    if saved then p.Save:Disable() else p.Save:Enable() end
    p.Save:SetOn(not saved); p.Save.Text:SetAlpha(saved and 0.5 or 1)
    p.Child:SetHeight(math.max(1, n * SROW_H))
    local fits = n * SROW_H <= (p.Scroll:GetHeight() or 0) + 1
    if p.Scroll.ScrollBar then p.Scroll.ScrollBar:SetShown(not fits) end
    if fits then p.Scroll:SetVerticalScroll(0) end
    p.Empty:SetShown(n == 0); p.Clear:SetShown(n > 0); p.Export:SetShown(n > 0)
    p.Total:SetText(n > 0 and GainText(PlanGain()) or "")
    p.Sub:SetText(n == 0 and "" or n == 1 and L["1 item planned, over the gear you wear"] or string.format(L["%d items planned, over the gear you wear"], n))
end

-- =============================================================
-- THE VIEW SWITCH
-- =============================================================
Roadmap.VIEWS = { { key = "slots", label = "By slot" }, { key = "chain", label = "Chain Upgrade" }, { key = "set", label = "My Set" }, { key = "wish", label = "Wish List" } }

function Roadmap:LoadView()
    local saved = SharpiesGearJudgeDB and SharpiesGearJudgeDB.RoadmapView
    Roadmap.View = "slots"
    for _, v in ipairs(Roadmap.VIEWS) do if v.key == saved then Roadmap.View = saved end end
end

-- Shows the frames of the open view; RefreshUI fills them.
function Roadmap:ApplyView()
    local f = SGJ.ViewRoadmap
    if not f then return end
    local view = Roadmap.View
    for _, b in ipairs(f.ViewButtons) do b:SetOn(b.key == view) end
    f.Side:SetShown(view == "chain"); f.Center:SetShown(view == "chain")
    f.CharPane:SetShown(view == "set"); f.SetPane:SetShown(view == "set")
    if f.WishPane then f.WishPane:SetShown(view == "wish") end
    local wide = (view == "slots")
    f.Table:ClearAllPoints()
    f.Table:SetPoint("TOPLEFT", wide and f.Body or f.Center, "TOPLEFT")
    f.Table:SetPoint("BOTTOMRIGHT", f.Center, "BOTTOMRIGHT", 0, wide and 0 or 38) -- "Add all" below it
    f.Table:SetLayout(wide and (UI.WIDTH - UI.DETAIL_W) or (UI.WIDTH - UI.DETAIL_W - UI.SIDE_W), wide)
    f.Table.Scroll:SetVerticalScroll(0)
end

function Roadmap:SetView(view)
    Roadmap.View = view
    if SharpiesGearJudgeDB then SharpiesGearJudgeDB.RoadmapView = view end
    Roadmap:ApplyView()
    Roadmap:UpdateMode()
    Roadmap:RefreshUI()
end

-- After a scan: open the biggest upgrade when nothing is picked yet.
function Roadmap:PickFirstDetail()
    if Roadmap.Detail or Roadmap.View ~= "slots" then return end
    local best, slot
    for slotID, list in pairs(Roadmap.AllResults) do
        local e = list[1]
        if e and not Roadmap.IgnoredSlots[slotID] and (not best or e.gain > best.gain) then best, slot = e, slotID end
    end
    if best then Roadmap.Detail = { entry = best, slotID = slot } end
end

-- Shared with Wish.lua.
Roadmap.ItemKey, Roadmap.ColoredName, Roadmap.Money, Roadmap.ItemScore = ItemKey, ColoredName, Money, ItemScore
