-- =============================================================
-- 1. ROBUST HEADER & MAIN ADDON BRIDGE
-- =============================================================
local addonName, ns = ...

-- QuestieDB (optional): ask for it once, here; every file reads ns.LibQuestieDB.
if GetLibQuestieDB then
    ns.LibQuestieDB = GetLibQuestieDB(6, addonName) -- nil if refused; QuestieDB tells the player why
else
    ns.LibQuestieDB = _G.LibQuestieDB -- a QuestieDB from before 1.1.12
end

-- Connect to Main Addon's Global Variable
local SGJ = _G["MSC"] 

if not SGJ then 
    SGJ = _G["SharpiesGearJudge"]
end

if not SGJ then 
    print("|cffff0000[Roadmap]|r Error: Main Addon (MSC) not found! Please enable SharpiesGearJudge.")
    return 
end

local L = SGJ.L or setmetatable({}, { __index = function(t, k) return k end })

-- Core theme helpers: an older core without SGJ.Theme keeps the fallback colours.
local function Heading(fs, color, width) if SGJ.StyleHeading then SGJ.StyleHeading(fs, color, width) end end
local function TC(key, r, g, b, a) local c = SGJ.Theme and SGJ.Theme[key]; if c then return c[1], c[2], c[3], c[4] or a end return r, g, b, a end
local function THex(key, fallback) local c = SGJ.Theme and SGJ.Theme[key]; if not c then return fallback end return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end

-- Zone/dungeon names are translated at display time. "<Zone> Quests" rows are shown
-- through the "%s Quests" format so only the zone part needs a translation.
local function ZoneDisplayName(name)
    if not name then return name end
    if string.sub(name, -7) == " Quests" then
        return string.format(L["%s Quests"], L[string.sub(name, 1, -8)])
    end
    return L[name]
end

SGJ.DungeonDB = SGJ.DungeonDB or {}
if ns.DungeonDB then
    for k, v in pairs(ns.DungeonDB) do SGJ.DungeonDB[k] = v end
end
-- Dungeon quest rewards (D5_Quests_Forever.lua) join their dungeon's loot table.
-- They carry a questID, which the Dungeon Quests / Dungeon Loot checkboxes use.
if ns.QuestDB then
    for zone, items in pairs(ns.QuestDB) do
        local loot = SGJ.DungeonDB[zone] or {}
        SGJ.DungeonDB[zone] = loot
        for itemID, info in pairs(items) do
            if not loot[itemID] then
                -- source holds the quest name; shown as L["Quest: %s"] (translated) at display
                info.dungeonQuest = true
                loot[itemID] = info
            end
        end
    end
end
-- WoW Forever raids and content that aren't in the game yet (2026-12-19, Discord report: Ahn'Qiraj and Naxxramas rewards
-- suggested at 60). foreverchanges and Wowhead list them, so the generated data files keep them; they are dropped here at
-- load, before anything can scan them. When one goes live, delete its lines.
if SGJ.IsForever then
    local LATER_ZONES = { "Ahn'Qiraj Quests", "Ruins of Ahn'Qiraj", "Naxxramas Quests", "Blackwing Lair Quests", "Zul'Gurub",
        "Silithus Quests",   -- every reward is from the Ahn'Qiraj war or Cenarion Hold
        "Invasion Quests",   -- the Scourge Invasion (Naxxramas)
        "Legendary Quests",  -- Atiesh (Naxxramas), Thunderfury (Molten Core)
        "Epic Quests" }      -- Malfurion's Signet Ring (the Emerald Dragons)
    for _, zone in ipairs(LATER_ZONES) do
        SGJ.DungeonDB[zone] = nil
        if ns.DungeonDB then ns.DungeonDB[zone] = nil end -- the zone list and the scan fall back to this table
    end

    -- Quests that need that content but are listed under an ordinary zone: { first, last } quest IDs
    local LATER_QUESTS = {
        { 7782, 7782 }, { 7784, 7784 },                   -- The Lord of Blackrock (Nefarian's head)
        { 8053, 8079 }, { 8183, 8183 }, { 8201, 8201 },   -- Zul'Gurub: Paragons of Power, Heart of Hakkar, Collection of Heads
        { 8620, 8620 }, { 8729, 8729 }, { 8736, 8736 },   -- The Only Prescription, the Scepter of the Shifting Sands chain
        { 8747, 8766 },                                   -- Brood of Nozdormu rings (Temple of Ahn'Qiraj)
        { 9227, 9228 },                                   -- Argent Dawn Armaments of Battle (Naxxramas)
    }
    local function IsLaterQuest(id)
        for _, r in ipairs(LATER_QUESTS) do if id >= r[1] and id <= r[2] then return true end end
        return false
    end
    for _, items in pairs(SGJ.DungeonDB) do
        for itemID, info in pairs(items) do
            if info.questID and IsLaterQuest(info.questID) then items[itemID] = nil end
        end
    end

    -- Crafted gear whose materials (or recipe) come from there, by the client's reagent table (build 71427)
    local LATER_CRAFTS = {
        -- Molten Core: Fiery Core, Lava Core, Core Leather, Sulfuron Ingot
        16979, 16980, 16982, 16983, 16984, 16988, 16989, 17013, 17014, 17015, 17016, 17193, 18263, 18282, 19148, 19149, 19156, 19157, 19162, 19163, 19164, 19165, 19166, 19167, 19168, 19169, 19170, 20039,
        -- Zul'Gurub: Bloodvine, Primal Bat / Tiger Leather, Souldarite
        19682, 19683, 19684, 19685, 19686, 19687, 19688, 19689, 19690, 19691, 19692, 19693, 19694, 19695, 19998, 19999, 22660, 22756, 22759,
        -- Ahn'Qiraj and Silithus: Obsidian Shards, Silithid parts, Dreamscale; then Cenarion Circle recipes
        20380, 20476, 20477, 20478, 20479, 20480, 20481, 22191, 22194, 22195, 22196, 22197, 22198,
        22757, 22758, 22760, 22761,
        -- Naxxramas: Frozen Rune
        22652, 22654, 22655, 22658, 22661, 22662, 22663, 22664, 22665, 22666, 22669, 22670, 22671,
    }
    local crafted = SGJ.DungeonDB["Crafted"]
    if crafted then for _, itemID in ipairs(LATER_CRAFTS) do crafted[itemID] = nil end end
end
-- Quest details (giver, level, chain step) from D5_Quests_Forever.lua, read by the quest list.
if ns.QuestInfo then
    SGJ.QuestInfo = SGJ.QuestInfo or {}
    for questID, qi in pairs(ns.QuestInfo) do SGJ.QuestInfo[questID] = qi end
end

-- Has this character turned the quest in? (Forever, Era and TBC all have
-- C_QuestLog.IsQuestFlaggedCompleted; the old global is the fallback.)
local function QuestDone(questID)
    local fn = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
    if not fn then return false end
    local ok, done = pcall(fn, questID)
    return ok and done and true or false
end


-- Profession quest rows ("Fishing Quests") only show for characters who have that
-- profession. Skill line IDs, matched through GetProfessions where the client has it,
-- else by the skill's name (English or translated) in the skill list.
local PROFESSION_SKILL = {
    ["Alchemy"] = 171, ["Blacksmithing"] = 164, ["Enchanting"] = 333, ["Engineering"] = 202,
    ["Herbalism"] = 182, ["Leatherworking"] = 165, ["Mining"] = 186, ["Skinning"] = 393,
    ["Tailoring"] = 197, ["Jewelcrafting"] = 755, ["Cooking"] = 185, ["Fishing"] = 356, ["First Aid"] = 129,
}
local function ProfessionOfRow(zoneKey)
    local name = type(zoneKey) == "string" and zoneKey:match("^(.-) Quests$")
    return name and PROFESSION_SKILL[name] and name or nil
end
local function HasProfession(name)
    local id = PROFESSION_SKILL[name]
    if GetProfessions and GetProfessionInfo then
        local ok, p1, p2, p3, p4, p5, p6 = pcall(GetProfessions)
        if ok then
            for _, idx in pairs({ p1, p2, p3, p4, p5, p6 }) do
                local ok2, _, _, _, _, _, _, skillLine = pcall(GetProfessionInfo, idx)
                if ok2 and skillLine == id then return true end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        local want = { [name:lower()] = true, [tostring(L[name] or name):lower()] = true }
        for i = 1, GetNumSkillLines() do
            local skill = GetSkillLineInfo(i)
            if type(skill) == "string" and want[skill:lower()] then return true end
        end
    end
    return false
end
-- Skill in a profession (nil when the character doesn't have it).
local function ProfessionRank(name)
    local id = PROFESSION_SKILL[name]
    if GetProfessions and GetProfessionInfo then
        local ok, p1, p2, p3, p4, p5, p6 = pcall(GetProfessions)
        if ok then
            for _, idx in pairs({ p1, p2, p3, p4, p5, p6 }) do
                local ok2, _, _, rank, _, _, _, skillLine = pcall(GetProfessionInfo, idx)
                if ok2 and skillLine == id then return tonumber(rank) or 0 end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        local want = { [name:lower()] = true, [tostring(L[name] or name):lower()] = true }
        for i = 1, tonumber(GetNumSkillLines()) or 0 do
            local skill, _, _, rank = GetSkillLineInfo(i)
            if type(skill) == "string" and want[skill:lower()] then return tonumber(rank) or 0 end
        end
    end
    return nil
end

-- Holiday quest rows only show while the event runs, read from the in-game calendar
-- (client Holidays IDs; the Scourge Invasion has none, so it's matched by the event's title).
local HOLIDAY_ROWS = {
    ["Darkmoon Faire Quests"] = { ids = { [263] = true, [264] = true } },
    ["Lunar Festival Quests"] = { ids = { [327] = true } },
    ["Midsummer Quests"]      = { ids = { [341] = true } },
    ["Invasion Quests"]       = { title = "Invasion" },
}
-- Long quest chains: their rows are marked in the list.
local CHAIN_ROWS = { ["Epic Quests"] = true, ["Legendary Quests"] = true }
-- Battleground quest rewards: their own source checkbox.
local PVP_ROWS = { ["Alterac Valley Quests"] = true }

local holidayCache, holidayCacheTime
-- Holidays on the calendar today: { [holidayID] = true, titles = { lower-case title, ... } },
-- or nil when this client has no calendar (then holiday rows always show).
local function TodaysHolidays()
    local Cal = C_Calendar
    if not (Cal and Cal.GetNumDayEvents and Cal.GetDayEvent) then return nil end
    local now = GetTime and GetTime() or 0
    if holidayCache and holidayCacheTime and now - holidayCacheTime < 60 then return holidayCache end
    local day, month, year
    if C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime then
        local ok, t = pcall(C_DateAndTime.GetCurrentCalendarTime)
        if ok and t then day, month, year = t.monthDay, t.month, t.year end
    end
    day = day or tonumber(date("%d")); month = month or tonumber(date("%m")); year = year or tonumber(date("%Y"))
    -- Month offsets count from the month the calendar shows, which the player may have paged away from.
    local offset = 0
    if Cal.GetMonthInfo then
        local ok, info = pcall(Cal.GetMonthInfo, 0)
        if ok and type(info) == "table" and info.month and info.year then
            offset = (year * 12 + month) - (info.year * 12 + info.month)
        end
    end
    local found = { titles = {} }
    local okN, n = pcall(Cal.GetNumDayEvents, offset, day)
    for i = 1, (okN and n or 0) do
        local ok, ev = pcall(Cal.GetDayEvent, offset, day, i)
        if ok and type(ev) == "table" and ev.calendarType == "HOLIDAY" then
            if ev.eventID then found[ev.eventID] = true end
            if type(ev.title) == "string" then table.insert(found.titles, ev.title:lower()) end
        end
    end
    holidayCache, holidayCacheTime = found, now
    return found
end
local function HolidayRowActive(zoneKey)
    local h = HOLIDAY_ROWS[zoneKey]
    if not h then return true end
    local today = TodaysHolidays()
    if not today then return true end
    if h.ids then for id in pairs(h.ids) do if today[id] then return true end end end
    if h.title then
        local want = tostring(L[h.title] or h.title):lower()
        for _, t in ipairs(today.titles) do if t:find(want, 1, true) or t:find(h.title:lower(), 1, true) then return true end end
    end
    return false
end
-- Load the calendar once so today's holidays can be read; a new day's events refresh it.
do
    local calWatch = CreateFrame("Frame")
    calWatch:RegisterEvent("PLAYER_LOGIN")
    pcall(calWatch.RegisterEvent, calWatch, "CALENDAR_UPDATE_EVENT_LIST")
    calWatch:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_LOGIN" then
            if C_Calendar and C_Calendar.OpenCalendar then pcall(C_Calendar.OpenCalendar) end
        else
            holidayCache = nil
        end
    end)
end

-- Is the quest in this character's quest log right now?
local function OnQuest(questID)
    if C_QuestLog and C_QuestLog.IsOnQuest then
        local ok, on = pcall(C_QuestLog.IsOnQuest, questID)
        if ok then return on and true or false end
    end
    if GetQuestLogIndexByID then
        local ok, idx = pcall(GetQuestLogIndexByID, questID)
        return ok and idx and idx > 0 or false
    end
    return false
end

-- The zone part of a "<Zone> Quests" row, and whether the player is in that zone.
local function QuestRowZone(zoneKey)
    return type(zoneKey) == "string" and zoneKey:match("^(.-) Quests$") or nil
end
local function InQuestRowZone(zoneKey)
    local z = QuestRowZone(zoneKey)
    local here = GetRealZoneText and GetRealZoneText()
    return z and here and (here == L[z] or here == z) or false
end

local Roadmap = {}
SGJ.Roadmap = Roadmap

-- =============================================================
-- [[ QUESTIEDB (optional companion) ]]
-- With the QuestieDB addon loaded, the quest list reads it (ns.LibQuestieDB, asked for
-- at the top of this file) at run time (nothing of it is copied into Roadmap): earlier quests a reward
-- quest needs, quests that lock each other out, reputation needs and quest givers.
-- Without it everything works as before.
-- =============================================================
-- QuestieDB's Quest / Npc / Item / Object table, or nil without QuestieDB.
local function QDB(name)
    local lib = ns.LibQuestieDB
    local db = type(lib) == "table" and lib[name]
    if type(db) == "table" and type(db.Get) == "function" then return db end
    return nil
end

local QuestieCache = {}
local function QuestieGet(questID, key)
    local db = QDB("Quest")
    if not db or not questID then return nil end
    local c = QuestieCache[questID]
    if not c then c = {}; QuestieCache[questID] = c end
    local v = c[key]
    if v == nil then
        local ok, got = pcall(db.Get, questID, key)
        v = (ok and got ~= nil) and got or false
        c[key] = v
    end
    return v or nil
end
function Roadmap.HasQuestie()
    return QDB("Quest") ~= nil
end

-- A quest another one locks out (one of a choose-one set already done) can't be taken.
local function QuestLockedOut(questID)
    local ex = QuestieGet(questID, "exclusiveTo")
    if type(ex) ~= "table" then return false end
    for _, other in ipairs(ex) do
        if other ~= questID and QuestDone(other) then return true end
    end
    return false
end

-- The first earlier quest still missing, or nil. preQuestSingle: any one of them;
-- preQuestGroup: all of them (a negative ID there must NOT be done).
local function MissingPrereq(questID)
    local single = QuestieGet(questID, "preQuestSingle")
    if type(single) == "table" and #single > 0 then
        local any = false
        for _, p in ipairs(single) do if QuestDone(p) then any = true; break end end
        if not any then return single[1] end
    end
    local group = QuestieGet(questID, "preQuestGroup")
    if type(group) == "table" then
        for _, p in ipairs(group) do
            if p > 0 and not QuestDone(p) then return p end
        end
    end
    return nil
end

-- Walks back to the earlier quest that can be done now. Returns it and how many
-- quests come before the reward quest (nil when nothing is missing).
function Roadmap.QuestiePrereqs(questID)
    local first = MissingPrereq(questID)
    if not first then return nil end
    local steps, seen = 1, { [questID] = true }
    while steps < 30 do
        seen[first] = true
        local before = MissingPrereq(first)
        if not before or seen[before] then break end
        first, steps = before, steps + 1
    end
    return first, steps
end

local REP_LABEL = { { 42000, 8 }, { 21000, 7 }, { 9000, 6 }, { 3000, 5 }, { 0, 4 } }
-- Reputation the quest needs and this character lacks: faction name, standing label.
function Roadmap.QuestieRepShort(questID)
    local req = QuestieGet(questID, "requiredMinRep")
    if type(req) ~= "table" or not req[1] or not req[2] or req[2] <= 0 then return nil end
    local name, cur
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, req[1])
        if ok and d then name, cur = d.name, d.currentStanding end
    end
    if not name and GetFactionInfoByID then
        local ok, n, _, _, _, _, value = pcall(GetFactionInfoByID, req[1])
        if ok then name, cur = n, value end
    end
    if cur and cur >= req[2] then return nil end
    local label
    for _, t in ipairs(REP_LABEL) do
        if req[2] >= t[1] then label = _G["FACTION_STANDING_LABEL" .. t[2]]; break end
    end
    return name or "?", label or tostring(req[2])
end

function Roadmap.QuestieName(questID)
    local n = QuestieGet(questID, "name")
    return type(n) == "string" and n or nil
end

-- Name of the NPC (or object) that starts the quest.
function Roadmap.QuestieGiver(questID)
    local by = QuestieGet(questID, "startedBy")
    if type(by) ~= "table" then return nil end
    local npcs = by[1]
    local npcDB, objDB = QDB("Npc"), QDB("Object")
    if type(npcs) == "table" and npcs[1] and npcDB then
        local ok, n = pcall(npcDB.Get, npcs[1], "name")
        if ok and type(n) == "string" then return n end
    end
    local objs = by[2]
    if type(objs) == "table" and objs[1] and objDB then
        local ok, n = pcall(objDB.Get, objs[1], "name")
        if ok and type(n) == "string" then return n end
    end
    return nil
end

-- Shared with the Zone Quests window (ZoneQuests.lua).
Roadmap.QuestDone, Roadmap.OnQuest, Roadmap.QuestLockedOut = QuestDone, OnQuest, QuestLockedOut
Roadmap.HasProfession, Roadmap.ProfessionSkill, Roadmap.ProfessionRank = HasProfession, PROFESSION_SKILL, ProfessionRank

local _, _, _, interfaceVersion = GetBuildInfo()
Roadmap.IsEra = (SGJ.IsEra or SGJ.IsForever)
Roadmap.IsTBC = SGJ.IsTBC

-- [[ OPTIMIZATION: Localize Globals for Speed ]]
local ipairs, pairs, next, tonumber = ipairs, pairs, next, tonumber
local table_insert, table_sort, table_wipe = table.insert, table.sort, table.wipe
local GetItemInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
local GetInventoryItemLink = GetInventoryItemLink
local GetItemIcon = GetItemIcon or (C_Item and C_Item.GetItemIconByID)
local SetItemButtonTexture = function(btn, tex) if not btn.icon then btn.icon = btn:CreateTexture(nil, "BACKGROUND"); btn.icon:SetAllPoints() end btn.icon:SetTexture(tex) end

-- [[ OPTIMIZATION: Recyclable Tables ]]
local Scratch_SimGear = {} 
local UniqueCache = {}

-- =============================================================
-- 2. LAYOUT & CONFIG
-- =============================================================

-- [NEW] Added PvP GameMode State Tracker
Roadmap.FocusStat = nil
Roadmap.GameMode = "PvE" -- Default to PvE Mode
Roadmap.SelectedZone = nil
-- col: L/R = columns beside the model (row 1 at top), W = weapon row under the feet
local SLOTS = {
    { id=1,  name="Head",      col="L", row=1, texture="Head" },
    { id=2,  name="Neck",      col="L", row=2, texture="Neck" },
    { id=3,  name="Shoulder",  col="L", row=3, texture="Shoulder" },
    { id=15, name="Back",      col="L", row=4, texture="Chest" },
    { id=5,  name="Chest",     col="L", row=5, texture="Chest" },
    { id=9,  name="Wrist",     col="L", row=6, texture="Wrists" },
    { id=10, name="Hands",     col="L", row=7, texture="Hands" },
    { id=6,  name="Waist",     col="R", row=1, texture="Waist" },
    { id=7,  name="Legs",      col="R", row=2, texture="Legs" },
    { id=8,  name="Feet",      col="R", row=3, texture="Feet" },
    { id=11, name="Ring 1",    col="R", row=4, texture="Finger" },
    { id=12, name="Ring 2",    col="R", row=5, texture="Finger" },
    { id=13, name="Trinket 1", col="R", row=6, texture="Trinket" },
    { id=14, name="Trinket 2", col="R", row=7, texture="Trinket" },
    { id=16, name="Main Hand", col="W", row=1, texture="MainHand" },
    { id=17, name="Off Hand",  col="W", row=2, texture="SecondaryHand" },
    { id=18, name="Ranged",    col="W", row=3, texture="Ranged" },
}

local ZONE_META = {
    -- === VANILLA ===
    ["Ragefire Chasm"]    = { name="Ragefire Chasm",    min=13 },
    ["Deadmines"]        = { name="The Deadmines",     min=17 },
    ["Wailing Caverns"]   = { name="Wailing Caverns",   min=17 },
    ["Hall of Thanes"]    = { name="Hall of Thanes",    min=13 }, -- Forever only
    ["Ruins of Lordaeron"]= { name="Ruins of Lordaeron", min=15 }, -- Forever only
    ["Excavation Site"]   = { name="Excavation Site: Wetlands", min=26 }, -- Forever only (2 Oct patch)
    ["City of Dalaran"]   = { name="City of Dalaran",   min=28 }, -- Forever only (8 Oct patch)
    -- Forever only: loot from foreverchanges' dungeon pages plus the drops Wowhead saw that they lack (2026-11-27; Wowhead only, 11-16)
    ["The Drowned City"]  = { name="The Drowned City",  min=35 },
    ["Krol'dok Stronghold"] = { name="Krol'dok Stronghold", min=40 },
    ["Alcaz Prison"]      = { name="Alcaz Prison",      min=48 },
    ["Blackmaw Hold"]     = { name="Blackmaw Hold",     min=55 },
    ["Shaper's Terrace"]  = { name="The Shaper's Terrace", min=58 }, -- Forever only (loot on foreverchanges since late November)
    ["Shadowfang Keep"]   = { name="Shadowfang Keep",   min=22 },
    ["Blackfathom Deeps"] = { name="Blackfathom Deeps", min=24 },
    ["The Stockade"]      = { name="The Stockade",      min=24 },
    ["Gnomeregan"]       = { name="Gnomeregan",        min=29 },
    ["Razorfen Kraul"]    = { name="Razorfen Kraul",    min=30 },
    ["Scarlet Monastery"] = { name="Scarlet Monastery", min=28 },
    ["Razorfen Downs"]    = { name="Razorfen Downs",    min=40 },
    ["Uldaman"]          = { name="Uldaman",           min=42 },
    ["Zul'Farrak"]        = { name="Zul'Farrak",        min=44 },
    ["Maraudon"]         = { name="Maraudon",          min=46 },
    ["The Temple of Atal'Hakkar"]  = { name="The Temple of Atal'Hakkar",     min=50 },
    ["Blackrock Depths"]  = { name="Blackrock Depths",  min=52 },
    ["Dire Maul"]         = { name="Dire Maul",         min=55 },
    ["Scholomance"]      = { name="Scholomance",       min=58 },
    ["Stratholme"]       = { name="Stratholme",        min=58 },
    ["Blackrock Spire"]   = { name="Blackrock Spire",   min=58 },
    ["Zul'Gurub"]         = { name="Zul'Gurub (20-Man)",         min=60, phase=0 },
    ["Ruins of Ahn'Qiraj"]= { name="Ruins of Ahn'Qiraj (AQ20)", min=60, phase=0 },

    -- === TBC NORMAL ===
    ["HellfireRamparts"] = { name="Hellfire Ramparts", min=60 },
    ["BloodFurnace"]     = { name="Blood Furnace",     min=61 },
    ["SlavePens"]        = { name="Slave Pens",        min=62 },
    ["Underbog"]         = { name="The Underbog",      min=63 },
    ["ManaTombs"]        = { name="Mana-Tombs",        min=64 },
    ["AuchenaiCrypts"]   = { name="Auchenai Crypts",   min=65 },
    ["OldHillsbrad"]     = { name="Old Hillsbrad",     min=66 },
    ["SethekkHalls"]     = { name="Sethekk Halls",     min=67 },
    ["ShadowLabyrinth"]  = { name="Shadow Labyrinth",  min=68 },
    ["ShatteredHalls"]   = { name="Shattered Halls",   min=68 },
    ["Steamvault"]       = { name="The Steamvault",    min=68 },
    ["Mechanar"]         = { name="The Mechanar",      min=69 },
    ["Botanica"]         = { name="The Botanica",      min=70 },
    ["Arcatraz"]         = { name="The Arcatraz",      min=70 },
    ["BlackMorass"]      = { name="The Black Morass",  min=70 },
    ["MagistersTerrace"] = { name="Magisters' Terrace", min=70, phase=5 },

    -- === TBC HEROIC ===
    ["Ramparts_HC"]      = { name="Heroic: Ramparts",   min=70 },
    ["BloodFurnace_HC"]  = { name="Heroic: Furnace",    min=70 },
    ["SlavePens_HC"]     = { name="Heroic: Slave Pens", min=70 },
    ["Underbog_HC"]      = { name="Heroic: Underbog",   min=70 },
    ["ManaTombs_HC"]     = { name="Heroic: Mana-Tombs", min=70 },
    ["AuchenaiCrypts_HC"]= { name="Heroic: Crypts",     min=70 },
    ["OldHillsbrad_HC"]  = { name="Heroic: Hillsbrad",  min=70 },
    ["SethekkHalls_HC"]  = { name="Heroic: Sethekk",    min=70 },
    ["ShadowLab_HC"]     = { name="Heroic: Shadow Lab", min=70 },
    ["ShatteredHalls_HC"]= { name="Heroic: Shattered",  min=70 },
    ["Steamvault_HC"]    = { name="Heroic: Steamvault", min=70 },
    ["Mechanar_HC"]      = { name="Heroic: Mechanar",   min=70 },
    ["Botanica_HC"]      = { name="Heroic: Botanica",   min=70 },
    ["Arcatraz_HC"]      = { name="Heroic: Arcatraz",   min=70 },
    ["BlackMorass_HC"]   = { name="Heroic: Morass",     min=70 },
    ["Magisters_HC"]     = { name="Heroic: MgT",        min=70, phase=5 },
	
	-- === VIRTUAL ZONES ===
    ["Geras_Badges"] = { name = "G'eras (Badge Vendor)", min = 70, phase = 1 },
	-- side = only that faction can do these quests; tbc = Burning Crusade content
	["Elwynn Forest Quests"]  = { name = "Elwynn Forest Quests", min = 1, side = "Alliance" },
	["Dun Morogh Quests"]  = { name = "Dun Morogh Quests", min = 1, side = "Alliance" },
	["Teldrassil Quests"]  = { name = "Teldrassil Quests", min = 1, side = "Alliance" },
	["Bloodmyst Isle Quests"]  = { name = "Bloodmyst Isle Quests", min = 1, side = "Alliance", tbc = true },
}

-- Default TBC launch dungeons to phase 1 (MgT explicitly set to 5 above)
local TBC_LAUNCH_KEYS = {
    HellfireRamparts=true, BloodFurnace=true, SlavePens=true, Underbog=true, ManaTombs=true,
    AuchenaiCrypts=true, OldHillsbrad=true, SethekkHalls=true, ShadowLabyrinth=true,
    ShatteredHalls=true, Steamvault=true, Mechanar=true, Botanica=true, Arcatraz=true,
    BlackMorass=true, Ramparts_HC=true, BloodFurnace_HC=true, SlavePens_HC=true,
    Underbog_HC=true, ManaTombs_HC=true, AuchenaiCrypts_HC=true, OldHillsbrad_HC=true,
    SethekkHalls_HC=true, ShadowLab_HC=true, ShatteredHalls_HC=true, Steamvault_HC=true,
    Mechanar_HC=true, Botanica_HC=true, Arcatraz_HC=true, BlackMorass_HC=true,
}
-- Data files can add their own zones (D5_Quests_Forever.lua: "<Zone> Quests").
if ns.ZoneMeta then
    for key, meta in pairs(ns.ZoneMeta) do
        if not ZONE_META[key] then ZONE_META[key] = meta end
    end
end
for key, meta in pairs(ZONE_META) do
    if not meta.phase then
        if TBC_LAUNCH_KEYS[key] then meta.phase = 1
        else meta.phase = 0 end -- vanilla + quest zones
    end
end

Roadmap.UseLevelFilter = true
Roadmap.LevelFloor = nil   -- loaded from SharpiesGearJudgeDB.RoadmapLevelFloor on first use (default 1)
Roadmap.LevelCeiling = nil -- nil = follow the player's level
Roadmap.ShowHeroic = false
Roadmap.ChainMode = false -- measuring against the planned set (View.lua: UpdateMode). The Lab reads this.
Roadmap.ShowBadges = true
-- What a scan includes; saved in SharpiesGearJudgeDB.RoadmapSources (all on by default).
Roadmap.Sources = nil
Roadmap.SortByEfficiency = false
Roadmap.FocusStat = nil
Roadmap.SelectedZone = nil
Roadmap.OverrideSpec = nil 
Roadmap.ScanResults = {}  -- the open dungeon's upgrades by slot (The Lab reads these)
Roadmap.AllResults = {}   -- every scanned zone's upgrades by slot (the By slot table)
Roadmap.OpenSlots = {}    -- slots opened with "Show all" in the table
Roadmap.View = "slots"    -- "slots" | "chain" | "set"; saved in SharpiesGearJudgeDB.RoadmapView
Roadmap.Plan = {}         -- the planned set, by slot: { link, boss, questID, ... }; only slots that differ from your gear
Roadmap.ModeCache = {}    -- results by ChainMode: one scan against your gear, one against the planned set
Roadmap.BestIndices = {} 
Roadmap.MissingItems = {} 
Roadmap.ZoneRankings = {} 
Roadmap.ForcedPairs = {} 
Roadmap.VirtualGear = {} 
Roadmap.IgnoredSlots = {}
Roadmap.RealGearStats = {} 

-- =============================================================
-- 3. UI INITIALIZATION (DROPDOWNS AND FRAMES)
-- =============================================================

local function SetCheckLabel(btn, text)
    if btn.Text then btn.Text:SetText(text)
    else local g = _G[btn:GetName().."Text"]; if g then g:SetText(text) end end
end

-- A scan setting changed: drop the results so the lists ask for a new Calculate.
function Roadmap:ClearResults()
    Roadmap:AbortScan()
    Roadmap.ZoneRankings = {}; Roadmap.AllResults = {}
    Roadmap.HasScanned = false; Roadmap.ResultsStale = false
    Roadmap.ModeCache = {}
    Roadmap:UpdateSidebar()
    Roadmap:RefreshUI()
end

-- The results no longer match your gear, level, focus or chain set: say so, but keep them.
function Roadmap:MarkStale()
    if next(Roadmap.AllResults) then Roadmap.ResultsStale = true end
    for _, c in pairs(Roadmap.ModeCache) do c.ResultsStale = true end
end

-- [[ LEVEL RANGE: floor/ceiling for the dungeon list ]]
-- The floor is saved between sessions. The ceiling follows your level until you move it.
function Roadmap:GetLevelSliderCap() return Roadmap.IsTBC and 70 or 60 end

function Roadmap:GetLevelRange()
    local cap = Roadmap:GetLevelSliderCap()
    if Roadmap.LevelFloor == nil then
        Roadmap.LevelFloor = (SharpiesGearJudgeDB and SharpiesGearJudgeDB.RoadmapLevelFloor) or 1
    end
    local hi = math.max(1, math.min(cap, Roadmap.LevelCeiling or UnitLevel("player")))
    local lo = math.max(1, math.min(hi, Roadmap.LevelFloor))
    return lo, hi
end

function Roadmap:SetLevelRange(lo, hi)
    local cap = Roadmap:GetLevelSliderCap()
    lo = math.max(1, math.min(cap, math.floor(lo + 0.5)))
    hi = math.max(lo, math.min(cap, math.floor(hi + 0.5)))
    Roadmap.LevelFloor = lo
    if hi == math.min(cap, UnitLevel("player")) then Roadmap.LevelCeiling = nil else Roadmap.LevelCeiling = hi end
    if SharpiesGearJudgeDB then SharpiesGearJudgeDB.RoadmapLevelFloor = lo end
end

-- [[ SOURCES: dungeon loot, dungeon quest rewards, world quest rewards ]]
function Roadmap:GetSources()
    if not Roadmap.Sources then
        local saved = SharpiesGearJudgeDB and SharpiesGearJudgeDB.RoadmapSources
        Roadmap.Sources = {
            dungeonLoot   = not (saved and saved.dungeonLoot == false),
            dungeonQuests = not (saved and saved.dungeonQuests == false),
            worldQuests   = not (saved and saved.worldQuests == false),
            pvpQuests     = (saved and saved.pvpQuests == true) or false,  -- battleground quests: off unless chosen
        }
        -- Random-suffix gear to buy: Forever only, so Era and TBC count no extra source
        if ns.SuffixTrees then Roadmap.Sources.suffixGreens = not (saved and saved.suffixGreens == false) end
        -- Vendor gear (D7_Vendors_Forever.lua); "only what I can buy now" is off unless chosen
        if ns.VendorNPC then
            Roadmap.Sources.vendors = not (saved and saved.vendors == false)
            Roadmap.Sources.vendorsNow = (saved and saved.vendorsNow == true) or false
        end
        -- Crafted gear (D8_Crafted_Forever.lua); "only my professions" is off unless chosen
        if ns.CraftRecipe then
            Roadmap.Sources.crafted = not (saved and saved.crafted == false)
            Roadmap.Sources.craftedMine = (saved and saved.craftedMine == true) or false
        end
    end
    return Roadmap.Sources
end

function Roadmap:SetSource(key, on)
    Roadmap:GetSources()[key] = on and true or false
    if SharpiesGearJudgeDB then
        SharpiesGearJudgeDB.RoadmapSources = SharpiesGearJudgeDB.RoadmapSources or {}
        SharpiesGearJudgeDB.RoadmapSources[key] = on and true or false
    end
end

-- "<Zone> Quests" rows hold world quest rewards; a row marked dungeon = true holds
-- the quest rewards of a raid or dungeon that has no loot row of its own.
-- Levels past the top of the level range a dungeon may start at and still be checked.
local DUNGEON_AHEAD = 7
Roadmap.DUNGEON_AHEAD = DUNGEON_AHEAD

local function IsWorldQuestZone(zoneKey, meta)
    if meta.dungeon then return false end
    return meta.world or (string.sub(zoneKey, -7) == " Quests")
end

-- Whether an item passes the source checkboxes (world quest rows are checked per zone).
local function ItemSourceAllowed(zoneKey, meta, info)
    if not meta or meta.suffix or meta.vendor or meta.crafted or IsWorldQuestZone(zoneKey, meta) or zoneKey == "Geras_Badges" then return true end
    local src = Roadmap:GetSources()
    if info.questID then return src.dungeonQuests end
    return src.dungeonLoot
end

-- Zones the next Calculate will check (mode, level range, phase and source filters applied).
function Roadmap:GetZonesToScan()
    local minLvl, maxLvl = Roadmap:GetLevelRange()
    local zones = {}
    for zoneKey, meta in pairs(ZONE_META) do
        if (SGJ.DungeonDB and SGJ.DungeonDB[zoneKey]) or (ns.DungeonDB and ns.DungeonDB[zoneKey]) then
            local isHeroicKey = string.find(zoneKey, "_HC")
            local isBadgeKey = (zoneKey == "Geras_Badges")
            local modeMatch = false

            if Roadmap.IsEra then
                modeMatch = (not isHeroicKey) and (not isBadgeKey) and ((meta.phase or 0) == 0)
            else
                if isBadgeKey then
                    modeMatch = Roadmap.ShowBadges
                else
                    modeMatch = (Roadmap.ShowHeroic and isHeroicKey) or (not Roadmap.ShowHeroic and not isHeroicKey and not isBadgeKey)
                end
            end

            -- The Auction House row spans every level; its items are filtered by level in the scan.
            -- Dungeons look ahead (DUNGEON_AHEAD): at 10 you plan for Ragefire (13) and Deadmines (17).
            local top = IsWorldQuestZone(zoneKey, meta) and maxLvl or (maxLvl + DUNGEON_AHEAD)
            local levelMatch = meta.suffix or meta.vendor or meta.crafted or (not Roadmap.UseLevelFilter) or (meta.min >= minLvl and meta.min <= top)
            local phaseMatch = Roadmap.IsEra or (not meta.phase) or (meta.phase <= Roadmap:GetContentPhase())

            local src = Roadmap:GetSources()
            local sourceMatch
            if isBadgeKey then sourceMatch = true
            elseif meta.suffix then sourceMatch = src.suffixGreens
            elseif meta.vendor then sourceMatch = src.vendors
            elseif meta.crafted then sourceMatch = src.crafted
            elseif PVP_ROWS[zoneKey] then sourceMatch = src.pvpQuests
            elseif IsWorldQuestZone(zoneKey, meta) then sourceMatch = src.worldQuests
            elseif meta.dungeon then sourceMatch = src.dungeonQuests
            else sourceMatch = src.dungeonLoot or src.dungeonQuests end

            -- Race starting zones (Zephras Isle: Skyborne only) can't be reached by other races
            local raceMatch = (not meta.race) or (select(2, UnitRace("player")) == meta.race)
            -- One faction's quest zones, and Burning Crusade zones outside TBC (Bloodmyst Isle)
            local sideMatch = (not meta.side) or (UnitFactionGroup("player") == meta.side)
            local expansionMatch = (not meta.tbc) or Roadmap.IsTBC
            -- Profession quests ("Fishing Quests"): only with that profession
            local prof = ProfessionOfRow(zoneKey)
            local professionMatch = (not prof) or HasProfession(prof)
            -- Holiday quests (Darkmoon Faire, Lunar Festival, Midsummer, Scourge Invasion): only while it runs
            local holidayMatch = HolidayRowActive(zoneKey)

            if modeMatch and levelMatch and phaseMatch and sourceMatch and raceMatch and sideMatch and expansionMatch and professionMatch and holidayMatch then
                table.insert(zones, {key=zoneKey, meta=meta})
            end
        end
    end
    return zones
end

-- Level bar: drag either handle, click the bar to move the nearer one, right-click to reset.
-- Dragging one handle past the other pushes it along.
function Roadmap:CreateLevelRangeSlider(parent, width)
    local W, THUMB_W = width or 140, 7
    local cap = Roadmap:GetLevelSliderCap()

    local holder = CreateFrame("Frame", "SGJ_RoadmapLevelRange", parent)
    holder:SetSize(W, 36)

    local track = CreateFrame("Button", nil, holder)
    track:SetSize(W, 20); track:SetPoint("TOPLEFT")
    track:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local edge = track:CreateTexture(nil, "BACKGROUND", nil, -1); edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1); edge:SetColorTexture(TC("Edge", 0.33, 0.33, 0.33, 1))
    local bg = track:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(TC("Panel", 0.1, 0.1, 0.1, 1))
    local fill = track:CreateTexture(nil, "ARTWORK"); fill:SetColorTexture(TC("Accent", 1, 0.82, 0, 0.3))

    -- Label sits on its own layer so the handles never cover it
    local textLayer = CreateFrame("Frame", nil, track)
    textLayer:SetAllPoints(); textLayer:SetFrameLevel(track:GetFrameLevel() + 3)
    local text = textLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); text:SetPoint("CENTER")

    local count = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    count:SetPoint("TOPLEFT", track, "BOTTOMLEFT", 0, -3); count:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))

    local span = W - THUMB_W
    local function XForValue(v) return THUMB_W / 2 + (v - 1) / math.max(1, cap - 1) * span end
    local function ValueAtCursor()
        local x = GetCursorPosition() / track:GetEffectiveScale()
        local frac = (x - track:GetLeft() - THUMB_W / 2) / span
        return 1 + math.max(0, math.min(1, frac)) * (cap - 1)
    end

    local thumbs = {}
    function holder:Refresh()
        local lo, hi = Roadmap:GetLevelRange()
        local x1, x2 = XForValue(lo), XForValue(hi)
        thumbs[1]:SetPoint("CENTER", track, "LEFT", x1, 0)
        thumbs[2]:SetPoint("CENTER", track, "LEFT", x2, 0)
        fill:ClearAllPoints()
        fill:SetPoint("TOPLEFT", track, "TOPLEFT", x1, 0)
        fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", x1, 0)
        fill:SetWidth(math.max(1, x2 - x1))
        local n = #Roadmap:GetZonesToScan()
        if Roadmap.UseLevelFilter then
            text:SetText(string.format(L["Levels %d - %d"], lo, hi))
            track:SetAlpha(1)
        else
            text:SetText(L["All levels"])
            track:SetAlpha(0.45)
        end
        if n == 1 then count:SetText(string.format(L["%d dungeon to check"], n)) else count:SetText(string.format(L["%d dungeons to check"], n)) end
    end

    -- A new range makes the last results stale: clear them so the list asks for a new Calculate.
    function holder:ClearResults()
        if Roadmap.HasScanned or Roadmap.Scanning then Roadmap:ClearResults() end
    end

    local function SetRange(lo, hi)
        local oldLo, oldHi = Roadmap:GetLevelRange()
        Roadmap:SetLevelRange(lo, hi)
        local newLo, newHi = Roadmap:GetLevelRange()
        if newLo ~= oldLo or newHi ~= oldHi then holder:ClearResults() end
        holder:Refresh()
    end

    local function MoveThumb(which, v)
        local lo, hi = Roadmap:GetLevelRange()
        if which == 1 then SetRange(v, math.max(hi, v))
        else SetRange(math.min(lo, v), v) end
    end

    for i = 1, 2 do
        local t = CreateFrame("Button", nil, track)
        t:SetSize(THUMB_W, 24); t:SetFrameLevel(track:GetFrameLevel() + 2)
        local tex = t:CreateTexture(nil, "OVERLAY"); tex:SetAllPoints(); tex:SetColorTexture(TC("Accent", 0.85, 0.68, 0.0, 1))
        t:SetScript("OnEnter", function() tex:SetColorTexture(TC("Value", 1, 0.85, 0.1, 1)) end)
        t:SetScript("OnLeave", function() tex:SetColorTexture(TC("Accent", 0.85, 0.68, 0.0, 1)) end)
        t:SetScript("OnMouseDown", function(self)
            -- Only move when the rounded level changes: each move recounts the zones.
            local last
            self:SetScript("OnUpdate", function()
                local v = math.floor(ValueAtCursor() + 0.5)
                if v ~= last then last = v; MoveThumb(i, v) end
            end)
        end)
        t:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
        t:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
        thumbs[i] = t
    end

    track:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            SetRange(1, UnitLevel("player")); return
        end
        local v = ValueAtCursor()
        local lo, hi = Roadmap:GetLevelRange()
        MoveThumb((math.abs(v - lo) <= math.abs(v - hi)) and 1 or 2, v)
    end)
    track:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(L["Dungeon Levels"])
        GameTooltip:AddLine(L["Only dungeons whose minimum level is inside this range are checked,"], 1, 1, 1)
        GameTooltip:AddLine(L["and items that require a higher level than the top value are skipped."], 1, 1, 1)
        GameTooltip:AddLine(L["Raise the low end to focus on endgame dungeons."], 0, 1, 0)
        GameTooltip:AddLine(L["Raise the high end to plan upgrades ahead of your level."], 0, 1, 0)
        GameTooltip:AddLine(L["Right-click to reset to 1 - your level."], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    track:SetScript("OnLeave", GameTooltip_Hide)

    holder:SetScript("OnShow", function(self) self:Refresh() end)
    holder:Refresh()
    Roadmap.LevelBar = holder
    return holder
end

function Roadmap:GetContentPhase()
    if SGJ_Settings and SGJ_Settings.ContentPhase then return SGJ_Settings.ContentPhase end
    return 1
end

function Roadmap:InitContentPhaseDropDown(parent, width)
    local phases = {
        { val = 1, text = "P1: Kara / Gruul" },
        { val = 2, text = "P2: SSC / TK" },
        { val = 3, text = "P3: BT / Hyjal" },
        { val = 4, text = "P4: Zul'Aman" },
        { val = 5, text = "P5: Sunwell / MgT" },
    }
    local phaseDrop
    phaseDrop = Roadmap.UI.Drop(parent, "SGJ_RoadmapPhaseDropDown", width, function(self, level)
        local info = UIDropDownMenu_CreateInfo()
        for _, p in ipairs(phases) do
            info.text = L[p.text]; info.value = p.val
            info.checked = (Roadmap:GetContentPhase() == p.val)
            info.func = function()
                if not SGJ_Settings then SGJ_Settings = {} end
                SGJ_Settings.ContentPhase = p.val
                phaseDrop:SetLabel(string.format(L["Phase: %s"], L[p.text]))
                Roadmap:ClearResults()
                if MSC and MSC.BuildGemOptionsForPhase then
                    MSC:BuildGemOptionsForPhase(p.val)
                    if MSC.BumpScoringRevision then MSC:BumpScoringRevision() end
                end
                print(string.format(L["SGJ Roadmap: Content phase set to %s. Click Calculate to refresh."], L[p.text]))
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)
    local cur = Roadmap:GetContentPhase()
    local label = L["Phase: P1"]
    for _, p in ipairs(phases) do if p.val == cur then label = string.format(L["Phase: %s"], L[p.text]) break end end
    phaseDrop:SetLabel(label)
    return phaseDrop
end

-- Layout: filters and the view switch across the top; below them the upgrade table or the
-- character (centre), the leaderboard (left, not in the By slot view) and the details (right).
local WIDTH, BAR_H, SIDE_W, DETAIL_W = 830, 106, 210, 214
local SLOT_SIZE, SLOT_TOP, SLOT_STEP = 37, -12, 55
local MODEL_W = 340 -- My Set: the model; the list of planned items beside it

local function AddTooltip(frame, title, ...)
    local lines = { ... }
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(title)
        for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
end

local function MakeCheck(parent, name, label, checked, onClick)
    local cb = CreateFrame("CheckButton", name, parent, "ChatConfigCheckButtonTemplate")
    cb:SetChecked(checked); SetCheckLabel(cb, label)
    local fs = cb.Text or _G[name .. "Text"]; if fs and SGJ.Theme then fs:SetTextColor(TC("Text")) end
    cb:SetScript("OnClick", onClick)
    return cb
end

-- =============================================================
-- FLAT CONTROLS (shared with View.lua)
-- =============================================================
local UI = { TC = TC, THex = THex, AddTooltip = AddTooltip, SLOTS = SLOTS, SLOT_NAME = {}, WIDTH = WIDTH, SIDE_W = SIDE_W, DETAIL_W = DETAIL_W, MODEL_W = MODEL_W }
for _, s in ipairs(SLOTS) do UI.SLOT_NAME[s.id] = s.name end
Roadmap.UI = UI

-- accent: the tab's main button. SetOn lights a button that is one of a set.
function UI.Button(parent, w, h, text, accent)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.08)
    b.Text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.Text:SetPoint("LEFT", 6, 0); b.Text:SetPoint("RIGHT", -6, 0); b.Text:SetWordWrap(false)
    function b:SetLabel(t) self.Text:SetText(t) end
    function b:SetOn(on)
        self:SetBackdropColor(TC("Panel", 0.08, 0.08, 0.08, 0.85))
        if on then
            local r, g, bl = TC("Accent", 1, 0.82, 0)
            self:SetBackdropBorderColor(r, g, bl, 0.7); self.Text:SetTextColor(r, g, bl)
        else
            self:SetBackdropBorderColor(1, 1, 1, 0.18); self.Text:SetTextColor(TC("Text", 0.92, 0.92, 0.92))
        end
    end
    b:SetOn(accent); b:SetLabel(text or "")
    return b
end

-- A flat button that opens a menu; init fills it (UIDropDownMenu_AddButton).
function UI.Drop(parent, name, w, init)
    local b = UI.Button(parent, w, 24, "")
    b.Text:SetJustifyH("LEFT"); b.Text:SetPoint("RIGHT", -20, 0)
    local arrow = b:CreateTexture(nil, "OVERLAY"); arrow:SetSize(14, 14); arrow:SetPoint("RIGHT", -4, 0)
    arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow"); arrow:SetRotation(-math.pi / 2)
    if SGJ.Theme then arrow:SetDesaturated(true); arrow:SetVertexColor(TC("Accent", 1, 0.82, 0)) end -- 3.6.0: arrow in the accent colour
    local menu = CreateFrame("Frame", name, parent, "UIDropDownMenuTemplate")
    UIDropDownMenu_Initialize(menu, init, "MENU")
    b:SetScript("OnClick", function(self) ToggleDropDownMenu(1, nil, menu, self, 0, 0) end)
    b.Menu = menu
    return b
end

-- The Sources menu: what a scan includes.
local function SourceOptions()
    local opts = {
        { key = "dungeonLoot",   label = "Dungeon Loot",   tip = L["Include items that drop from dungeon bosses and trash."] },
        { key = "dungeonQuests", label = "Dungeon Quests", tip = L["Include rewards from quests for a dungeon or raid."] .. " " .. L["Listed in that dungeon's row, marked \"Quest:\"."] },
        { key = "worldQuests",   label = "World Quests",   tip = L["Include rewards from quests out in the world."] .. " " .. L["Each zone has its own \"Quests\" row in the leaderboard."] },
        { key = "pvpQuests",     label = "PvP Quests",     tip = L["Include rewards from battleground quests (Alterac Valley)."] .. " " .. L["Off by default: most of these need many battleground games."] },
    }
    -- Random-suffix gear ("of the Bear"): WoW Forever only (D6_Suffix_Forever.lua)
    if ns.SuffixTrees then
        table.insert(opts, { key = "suffixGreens", label = "Random-Suffix Greens", tip = L["Include random-suffix gear (\"of the Bear\", \"of the Eagle\" ...) you can buy on the Auction House. Every suffix that beats your gear gets its own row."] .. " " .. L["Listed in the \"Auction House\" row of the leaderboard."] })
    end
    -- Vendor and reputation gear: WoW Forever only (D7_Vendors_Forever.lua)
    if ns.VendorNPC then
        table.insert(opts, { key = "vendors", label = "Vendors and Reputation", tip = L["Include gear sold by vendors, such as reputation quartermasters, with its price and the reputation it needs."] .. " " .. L["Listed in the \"Vendors\" row of the leaderboard."] })
        table.insert(opts, { key = "vendorsNow", label = "Only Gear I Can Buy Now", tip = L["Leave out vendor gear that needs more reputation, a higher PvP rank or quests you haven't done."] })
    end
    -- Crafted gear: WoW Forever only (D8_Crafted_Forever.lua)
    if ns.CraftRecipe then
        table.insert(opts, { key = "crafted", label = "Crafted Gear", tip = L["Include gear made with a profession, with the skill it needs and where to learn it. Gear that binds when made only shows if you have the profession."] .. " " .. L["Listed in the \"Crafted\" row of the leaderboard."] })
        table.insert(opts, { key = "craftedMine", label = "Only My Professions", tip = L["Leave out crafted gear from professions you don't have."] })
    end
    if not Roadmap.IsEra then
        table.insert(opts, { flag = "ShowHeroic", label = "Heroic Only" })
        table.insert(opts, { flag = "ShowBadges", label = "Include Badges" })
        table.insert(opts, { flag = "SortByEfficiency", label = "Sort by Efficiency", tip = L["Sorts badge items by Score gained per Badge spent."] })
    end
    return opts
end

function Roadmap.InitView(parent)
    local f = CreateFrame("Frame", "SGJ_RoadmapFrame", parent)
    f:SetAllPoints(); f:Hide()
    Roadmap:LoadView()
    if Roadmap.IsEra then
        -- Classic Era and Forever: no Heroic or badge systems
        Roadmap.ShowHeroic = false
        Roadmap.ShowBadges = false
    end

    -- ==========================================
    -- FRAMES
    -- ==========================================
    f.Bar = CreateFrame("Frame", nil, f)
    f.Bar:SetPoint("TOPLEFT"); f.Bar:SetPoint("TOPRIGHT"); f.Bar:SetHeight(BAR_H)
    local edge = f.Bar:CreateTexture(nil, "BORDER"); edge:SetColorTexture(TC("Edge", 1, 1, 1, 0.08)); edge:SetHeight(1)
    edge:SetPoint("BOTTOMLEFT"); edge:SetPoint("BOTTOMRIGHT")

    f.Body = CreateFrame("Frame", nil, f)
    f.Body:SetPoint("TOPLEFT", f.Bar, "BOTTOMLEFT"); f.Body:SetPoint("BOTTOMRIGHT")
    f.Side = CreateFrame("Frame", nil, f.Body)
    f.Side:SetPoint("TOPLEFT"); f.Side:SetPoint("BOTTOMLEFT"); f.Side:SetWidth(SIDE_W)
    local shade = f.Side:CreateTexture(nil, "BACKGROUND"); shade:SetAllPoints(); shade:SetColorTexture(TC("Panel", 0, 0, 0, 0.25))
    f.Details = Roadmap:CreateDetails(f.Body)
    f.Details:SetPoint("TOPRIGHT"); f.Details:SetPoint("BOTTOMRIGHT"); f.Details:SetWidth(DETAIL_W)
    f.Center = CreateFrame("Frame", nil, f.Body)
    f.Center:SetPoint("TOPLEFT", SIDE_W, 0); f.Center:SetPoint("BOTTOMRIGHT", -DETAIL_W, 0)
    f.Table = Roadmap:CreateTable(f.Body)
    f.CharPane = CreateFrame("Frame", nil, f.Body)
    f.CharPane:SetPoint("TOPLEFT"); f.CharPane:SetPoint("BOTTOMLEFT"); f.CharPane:SetWidth(MODEL_W)
    f.SetPane = Roadmap:CreateSetPane(f.Body)
    f.SetPane:SetPoint("TOPLEFT", MODEL_W, 0); f.SetPane:SetPoint("BOTTOMRIGHT", -DETAIL_W, 0)
    if Roadmap.CreateWishPane then -- Wish.lua
        f.WishPane = Roadmap:CreateWishPane(f.Body)
        f.WishPane:SetPoint("TOPLEFT"); f.WishPane:SetPoint("BOTTOMRIGHT", -DETAIL_W, 0)
    end

    -- ==========================================
    -- TOP ROW: weights, profile, focus, content phase, Calculate
    -- ==========================================
    local Bar = f.Bar
    local modeDropDown
    modeDropDown = UI.Drop(Bar, "SGJ_RoadmapModeDropDown", 112, function(self, level)
        local info = UIDropDownMenu_CreateInfo()
        for _, mode in ipairs({ "PvE", "PvP" }) do
            info.text = string.format(L["%s Weights"], L[mode])
            info.value = mode
            info.checked = (Roadmap.GameMode == mode)
            info.func = function()
                Roadmap.GameMode = mode
                modeDropDown:SetLabel(string.format(L["Mode: %s"], L[mode]))
                print(string.format(L["SGJ Roadmap: Switched to %s stat weights. Recalculating..."], L[mode]))
                Roadmap:PerformSmartScan()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)
    modeDropDown:SetPoint("TOPLEFT", 12, -8)
    modeDropDown:SetLabel(string.format(L["Mode: %s"], L[Roadmap.GameMode]))
    f.ModeDropDown = modeDropDown

    local hasPhases = not Roadmap.IsEra and (MSC.IsTBC or Roadmap.IsTBC)
    local dropDown = UI.Drop(Bar, "SGJ_RoadmapProfileDropDown", hasPhases and 180 or 250, function(self, level) Roadmap:InitDropDownMenu(self, level) end)
    dropDown:SetPoint("LEFT", modeDropDown, "RIGHT", 6, 0)
    f.ProfileDropDown = dropDown

    local statDropDown = UI.Drop(Bar, "SGJ_RoadmapStatDropDown", hasPhases and 160 or 220, function(self, level) Roadmap:InitStatDropDownMenu(self, level) end)
    statDropDown:SetPoint("LEFT", dropDown, "RIGHT", 6, 0)
    statDropDown:SetLabel(string.format(L["Focus: %s"], L["None (Default)"]))
    f.StatDropDown = statDropDown

    if hasPhases then
        local phaseDrop = Roadmap:InitContentPhaseDropDown(Bar, 140)
        phaseDrop:SetPoint("LEFT", statDropDown, "RIGHT", 6, 0)
        f.PhaseDropDown = phaseDrop
    end

    local smartBtn = UI.Button(Bar, 168, 24, L["Calculate Roadmap"], true)
    smartBtn:SetPoint("TOPRIGHT", -12, -8)
    smartBtn:SetScript("OnClick", function() Roadmap:PerformSmartScan() end)
    smartBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(L["Calculate Roadmap"])
        GameTooltip:AddLine(L["Scans all dungeons to find upgrades."], 1, 1, 1)
        if Roadmap.UseLevelFilter then local lo, hi = Roadmap:GetLevelRange(); GameTooltip:AddLine(string.format(L["Dungeon levels: %d - %d"], lo, hi + (Roadmap.DUNGEON_AHEAD or 0)), 1, 0.82, 0)
        else GameTooltip:AddLine(L["Level filter: off"], 0.6, 0.6, 0.6) end
        GameTooltip:Show()
    end)
    smartBtn:SetScript("OnLeave", GameTooltip_Hide)

    -- ==========================================
    -- SECOND ROW: level range, sources
    -- ==========================================
    local function NarrowLabel(cb, w)
        local fs = cb.Text or _G[cb:GetName() .. "Text"]
        if fs then fs:SetWidth(w); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false) end
    end
    local levelRange
    local lvlCheck = MakeCheck(Bar, "SGJ_RoadmapLevelFilter", L["Filter by Level"], Roadmap.UseLevelFilter, function(self)
        Roadmap.UseLevelFilter = self:GetChecked(); levelRange:ClearResults(); levelRange:Refresh()
    end)
    lvlCheck:SetPoint("TOPLEFT", 10, -38); NarrowLabel(lvlCheck, 112)
    levelRange = Roadmap:CreateLevelRangeSlider(Bar, 260)
    levelRange:SetPoint("TOPLEFT", 156, -40)

    local sourcesDrop
    local function SourcesLabel()
        local n = 0
        for _, on in pairs(Roadmap:GetSources()) do if on then n = n + 1 end end
        sourcesDrop:SetLabel(string.format(L["Sources: %d on"], n))
    end
    sourcesDrop = UI.Drop(Bar, "SGJ_RoadmapSourcesDropDown", 136, function(self, level)
        for _, o in ipairs(SourceOptions()) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = L[o.label]; info.isNotRadio = true; info.keepShownOnClick = true
            if o.tip then info.tooltipTitle = L[o.label]; info.tooltipText = o.tip; info.tooltipOnButton = true end
            if o.key then info.checked = Roadmap:GetSources()[o.key] and true or false else info.checked = Roadmap[o.flag] and true or false end
            info.func = function()
                if o.key then Roadmap:SetSource(o.key, not Roadmap:GetSources()[o.key]); SourcesLabel()
                else Roadmap[o.flag] = not Roadmap[o.flag] end
                if o.flag == "SortByEfficiency" then
                    if Roadmap.SelectedZone == "Geras_Badges" then Roadmap:PerformSmartScan() end
                else Roadmap:ClearResults(); levelRange:Refresh() end
            end
            UIDropDownMenu_AddButton(info, level)
        end
        -- The way back for items hidden with "Ignore this item"
        local n = Roadmap:CountIgnoredItems()
        if n > 0 then
            local info = UIDropDownMenu_CreateInfo()
            info.text = string.format(L["Clear ignored items (%d)"], n); info.notCheckable = true
            info.func = function() Roadmap:ClearIgnoredItems() end
            UIDropDownMenu_AddButton(info, level)
        end
    end)
    sourcesDrop:SetPoint("TOPLEFT", 432, -38)
    SourcesLabel()

    -- ==========================================
    -- THIRD ROW: view switch, summary, Zone Quests
    -- ==========================================
    f.ViewButtons = {}
    local viewW = #Roadmap.VIEWS > 3 and 92 or 106
    for i, v in ipairs(Roadmap.VIEWS) do
        local b = UI.Button(Bar, viewW, 22, L[v.label])
        b:SetPoint("TOPLEFT", 12 + (i - 1) * (viewW + 4), -78)
        b.key = v.key
        b:SetScript("OnClick", function() Roadmap:SetView(v.key) end)
        f.ViewButtons[i] = b
    end
    f.Summary = Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local summaryX = 12 + #Roadmap.VIEWS * (viewW + 4) + 4
    f.Summary:SetPoint("TOPLEFT", summaryX, -83); f.Summary:SetWidth(WIDTH - summaryX - 134); f.Summary:SetWordWrap(false); f.Summary:SetJustifyH("LEFT")

    -- Zone Quests: opens the small list of quests you can pick up where you stand.
    if Roadmap.ToggleZoneQuests then
        local zqBtn = UI.Button(Bar, 112, 22, L["Zone Quests"])
        zqBtn:SetPoint("TOPRIGHT", -12, -78)
        zqBtn:SetScript("OnClick", function() Roadmap.ToggleZoneQuests() end)
        zqBtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L["Zone Quests"], 1, 1, 1)
            GameTooltip:AddLine(L["Every quest you can pick up in the zone you're in."], nil, nil, nil, true)
            GameTooltip:AddLine("/sgjq", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        zqBtn:SetScript("OnLeave", GameTooltip_Hide)
    end

    -- Scan progress: a thin line along the bottom of the filters
    f.ProgressBar = CreateFrame("StatusBar", nil, Bar)
    f.ProgressBar:SetHeight(2); f.ProgressBar:SetPoint("BOTTOMLEFT"); f.ProgressBar:SetPoint("BOTTOMRIGHT")
    f.ProgressBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    f.ProgressBar:SetStatusBarColor(TC("Accent", 0, 1, 0, 1))
    f.ProgressBar:SetMinMaxValues(0, 100); f.ProgressBar:SetValue(0); f.ProgressBar:Hide()

    -- ==========================================
    -- MY SET VIEW: MODEL AND GEAR SLOTS
    -- ==========================================
    local CP = f.CharPane
    -- Mouse-wheel zoom: some clients' DressUpModel has no Get/SetPortraitZoom (a wheel turn
    -- errored); then the camera distance is scaled instead.
    local function ZoomModel(m, delta)
        if m.GetPortraitZoom and m.SetPortraitZoom then
            local z = (m:GetPortraitZoom() or 0) + (delta > 0 and 0.1 or -0.1)
            m:SetPortraitZoom(math.max(m.minZoom or 0, math.min(m.maxZoom or 1, z)))
        elseif m.SetCamDistanceScale then
            m.sgjZoom = math.max(0.4, math.min(1.6, (m.sgjZoom or 1) - delta * 0.1))
            m:SetCamDistanceScale(m.sgjZoom)
        end
    end
    local function ResetZoom(m)
        if m.SetPortraitZoom then m:SetPortraitZoom(0) end
        if m.SetCamDistanceScale then m.sgjZoom = 1; m:SetCamDistanceScale(1) end
    end
    local modelSuccess = pcall(function()
        f.Model = CreateFrame("DressUpModel", "SGJ_RoadmapModel", CP, "ModelWithControlsTemplate")
        f.Model:SetPoint("TOPLEFT", CP, "TOPLEFT", SLOT_SIZE + 10, -10)
        f.Model:SetPoint("BOTTOMRIGHT", CP, "BOTTOMRIGHT", -(SLOT_SIZE + 10), 80)
        f.Model:SetUnit("player")
        -- Old positional SetLight signature: newer clients reject it, so it must not
        -- abort the rest of the model setup.
        pcall(f.Model.SetLight, f.Model, true, false, 0, 0, 0, 1.0, 1.0, 1.0, 1.0)
        -- Stay in the window's strata (it's HIGH): a BACKGROUND model is drawn behind
        -- the whole window. Just above the centre panel so the slot buttons stay on top.
        f.Model:SetFrameLevel(CP:GetFrameLevel() + 1)
        f.Model:SetScript("OnMouseWheel", ZoomModel)
        f.Model:SetScript("OnMouseDown", function(self, button) if button == "LeftButton" then self.isRotating = true; local x, y = GetCursorPosition(); self.prevX = x; self:SetScript("OnUpdate", function(self) if self.isRotating then local cx, cy = GetCursorPosition(); self:SetFacing(self:GetFacing() + ((cx - self.prevX) * 0.01)); self.prevX = cx end end) elseif button == "RightButton" then self:Undress(); self:SetUnit("player"); ResetZoom(self) end end)
        f.Model:SetScript("OnMouseUp", function(self) self.isRotating = false; self:SetScript("OnUpdate", nil) end)
    end)

    if not modelSuccess or not f.Model then
        f.Bg = CP:CreateTexture(nil, "BACKGROUND")
        f.Bg:SetPoint("TOPLEFT", CP, "TOPLEFT", SLOT_SIZE + 10, -10)
        f.Bg:SetPoint("BOTTOMRIGHT", CP, "BOTTOMRIGHT", -(SLOT_SIZE + 10), 80)
        f.Bg:SetTexture("Interface\\DressUpFrame\\DressUpBackground-Mage"); f.Bg:SetVertexColor(0.4, 0.4, 0.4)
    end

    f.HelpText = CP:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.HelpText:SetPoint("BOTTOM", 0, 12)
    f.HelpText:SetText(L["Click a slot: upgrades  |  Right-click: ignore"])
    f.HelpText:SetTextColor(TC("Muted", 0.5, 0.5, 0.5))

    -- 7 slots left, 7 right, weapons under the feet
    local _, playerClass = UnitClass("player")
    -- Classic clients only ship the generic Relic slot art (no Libram/Totem/Idol/Sigil textures)
    local relicUser = playerClass == "SHAMAN" or playerClass == "PALADIN" or playerClass == "DRUID" or playerClass == "DEATHKNIGHT"

    f.Slots = {}
    for _, s in ipairs(SLOTS) do
        if s.id == 18 and relicUser then s.texture = "Relic" end
        local btn = CreateFrame("Button", nil, CP, nil); btn:SetSize(SLOT_SIZE, SLOT_SIZE)
        if s.col == "L" then btn:SetPoint("TOPLEFT", CP, "TOPLEFT", 6, SLOT_TOP - (s.row - 1) * SLOT_STEP)
        elseif s.col == "R" then btn:SetPoint("TOPRIGHT", CP, "TOPRIGHT", -6, SLOT_TOP - (s.row - 1) * SLOT_STEP)
        else btn:SetPoint("BOTTOM", CP, "BOTTOM", (s.row - 2) * (SLOT_SIZE + 6), 34) end
        btn:SetFrameStrata("HIGH"); btn:SetFrameLevel(100)
        local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -1); bg:SetAllPoints()
        bg:SetTexture("Interface\\Paperdoll\\UI-PaperDoll-Slot-" .. s.texture); btn.Background = bg
        local up = btn:CreateTexture(nil, "OVERLAY"); up:SetSize(24, 24); up:SetPoint("CENTER", 0, 0); up:SetTexture("Interface\\AddOns\\SharpiesGearJudge\\Textures\\Upgrade.png"); up:Hide(); btn.UpgradeIcon = up
        local ag = up:CreateAnimationGroup(); local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0.5); a1:SetToAlpha(1.0); a1:SetDuration(0.8); a1:SetSmoothing("IN_OUT"); a1:SetOrder(1); local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(1.0); a2:SetToAlpha(0.5); a2:SetDuration(0.8); a2:SetSmoothing("IN_OUT"); a2:SetOrder(2); ag:SetLooping("REPEAT"); btn.Anim = ag
        btn.SlotID = s.id; btn.SlotName = s.name
        btn:RegisterForClicks("AnyUp")
        btn:SetScript("OnClick", function(self, button)
            if button == "RightButton" then Roadmap:ToggleIgnoredSlot(self.SlotID, self.SlotName) else Roadmap.OnSlotClick(self) end
        end)
        btn:SetScript("OnEnter", function(self) Roadmap.OnSlotEnter(self) end)
        btn:SetScript("OnLeave", GameTooltip_Hide)

        f.Slots[s.id] = btn
    end

    -- ==========================================
    -- CHAIN UPGRADE VIEW: A QUEST ZONE'S QUESTS (in place of the table)
    -- ==========================================
    local qp = CreateFrame("Frame", nil, f.Center)
    qp:SetPoint("TOPLEFT", 10, -8)
    qp:SetPoint("BOTTOMRIGHT", -4, 40)
    qp.Head = qp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    qp.Head:SetPoint("TOPLEFT", 0, 0); qp.Head:SetPoint("RIGHT", qp, "RIGHT", 0, 0)
    qp.Head:SetJustifyH("LEFT"); qp.Head:SetWordWrap(false); qp.Head:SetTextColor(TC("Muted", 0.7, 0.7, 0.7))
    qp.Foot = qp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qp.Foot:SetPoint("BOTTOMLEFT", 0, 0); qp.Foot:SetPoint("RIGHT", qp, "RIGHT", 0, 0)
    qp.Foot:SetJustifyH("LEFT"); qp.Foot:SetTextColor(TC("Muted", 0.5, 0.5, 0.5))
    qp.Scroll = CreateFrame("ScrollFrame", nil, qp, "UIPanelScrollFrameTemplate")
    qp.Scroll:SetPoint("TOPLEFT", 0, -18); qp.Scroll:SetPoint("BOTTOMRIGHT", -24, 30)
    qp.Child = CreateFrame("Frame", nil, qp.Scroll); qp.Child:SetSize(WIDTH - SIDE_W - DETAIL_W - 38, 10)
    qp.Scroll:SetScrollChild(qp.Child)
    qp.Rows = {}
    qp:Hide()
    f.QuestPanel = qp

    -- Chain Upgrade: everything the open dungeon or quest zone offers, in one click.
    f.AddAll = UI.Button(f.Center, WIDTH - SIDE_W - DETAIL_W - 20, 24, "", true)
    f.AddAll:SetPoint("BOTTOM", 0, 8); f.AddAll:Hide()
    f.AddAll:SetScript("OnClick", function() Roadmap:AddZoneToSet() end)

    -- ==========================================
    -- LEFT: LEADERBOARD
    -- ==========================================
    Roadmap:InitSidebar(f.Side)

    f:SetScript("OnShow", function()
        if f.Model then f.Model:SetUnit("player") end
        Roadmap:RefreshProfileDisplay() -- Updates the DropDown Text
        Roadmap:InitializeVirtualGear()
        Roadmap:UpdateMode() -- a saved set counts from the first scan
        levelRange:Refresh()
        Roadmap:RefreshUI()
    end)
    -- An open menu belongs to this tab: close it with the tab.
    f:SetScript("OnHide", function() if CloseDropDownMenus then CloseDropDownMenus() end end)

    SGJ.ViewRoadmap = f
    Roadmap:ApplyView()
end

-- =============================================================
-- 3.5 THE ROADMAP SIDEBAR & PROFILE HELPERS
-- =============================================================
function Roadmap:InitSidebar(parent)
    local sb = CreateFrame("Frame", nil, parent)
    sb:SetAllPoints(parent)

    -- Dungeons | Quests | Trade (Auction House, Crafted, Vendors): the leaderboard ranks one kind at a time (remembered).
    Roadmap.LeaderTab = (SharpiesGearJudgeDB and SharpiesGearJudgeDB.RoadmapTab) or "dungeons"
    local tabs = {}
    local tabW = math.floor((parent:GetWidth() - 32) / 3)
    for i, t in ipairs({ { key = "dungeons", label = "Dungeons" }, { key = "quests", label = "Quests" }, { key = "trade", label = "Trade" } }) do
        local btn = CreateFrame("Button", nil, sb, "BackdropTemplate")
        btn:SetSize(tabW, 22)
        btn:SetPoint("TOPLEFT", 12 + (i - 1) * (tabW + 4), -10)
        btn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        local hl = btn:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        btn.Text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); btn.Text:SetPoint("CENTER")
        btn.key, btn.label = t.key, t.label
        btn:SetScript("OnClick", function(self)
            Roadmap.LeaderTab = self.key
            if SharpiesGearJudgeDB then SharpiesGearJudgeDB.RoadmapTab = self.key end
            Roadmap:UpdateSidebar()
            if not Roadmap.SelectedZone then Roadmap:RefreshUI() end  -- "Pick a dungeon / zone" line
        end)
        tabs[i] = btn
    end

    local sub = sb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sub:SetPoint("TOP", 0, -37); sub:SetWidth(parent:GetWidth() - 16)
    sub:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))

    local empty = sb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    empty:SetPoint("TOP", 0, -70); empty:SetWidth(parent:GetWidth() - 24)
    empty:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))

    local scroll = CreateFrame("ScrollFrame", "SGJ_RoadmapScroll", sb, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -64)
    scroll:SetPoint("BOTTOMRIGHT", -26, 10)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(parent:GetWidth() - 32, 400)
    scroll:SetScrollChild(content)

    Roadmap.Sidebar = { Frame = sb, Content = content, Rows = {}, Empty = empty, Tabs = tabs, Sub = sub }
    Roadmap:UpdateSidebar()
end

-- A leaderboard row on the Quests tab: a "<Zone> Quests" row (dungeon quest rewards stay with their dungeon).
local function IsQuestTabRow(key)
    local meta = ZONE_META[key]
    return meta and IsWorldQuestZone(key, meta) or false
end
-- Which tab a leaderboard row sits on: the Auction House, Crafted and Vendors rows are "trade".
local function RowTab(key)
    local meta = ZONE_META[key]
    if meta and (meta.suffix or meta.vendor or meta.crafted) then return "trade" end
    return IsQuestTabRow(key) and "quests" or "dungeons"
end
local TAB_ORDER = { "dungeons", "quests", "trade" }
local TAB_SUB = { dungeons = "Click a dungeon for its loot", quests = "Click a zone for its quests", trade = "Click a row for what to buy or make" }

function Roadmap:UpdateSidebar()
    if not Roadmap.Sidebar then return end
    local all = Roadmap.ZoneRankings or {}
    local content = Roadmap.Sidebar.Content
    local questTab = (Roadmap.LeaderTab == "quests")

    for _, r in ipairs(Roadmap.Sidebar.Rows) do r:Hide() end

    -- Tabs: the chosen one lit gold, each with how many rows it holds.
    if not TAB_SUB[Roadmap.LeaderTab] then Roadmap.LeaderTab = "dungeons" end
    local count = { dungeons = 0, quests = 0, trade = 0 }
    for _, e in ipairs(all) do
        if e.score >= 1 then local k = RowTab(e.key); count[k] = count[k] + 1 end
    end
    -- After a scan, an empty tab gives way to the first one with results.
    if Roadmap.HasScanned and not Roadmap.Scanning and count[Roadmap.LeaderTab] == 0 then
        for _, k in ipairs(TAB_ORDER) do if count[k] > 0 then Roadmap.LeaderTab = k; break end end
    end
    questTab = (Roadmap.LeaderTab == "quests")
    for _, t in ipairs(Roadmap.Sidebar.Tabs or {}) do
        local on = (t.key == Roadmap.LeaderTab)
        local n = count[t.key] or 0
        -- The count when it fits in the narrow tab (three share the sidebar)
        t.Text:SetText(L[t.label] .. ((Roadmap.HasScanned or n > 0) and (" (" .. n .. ")") or ""))
        if t.Text:GetStringWidth() > t:GetWidth() - 6 then t.Text:SetText(L[t.label]) end
        if SGJ.Theme then
            -- Chosen tab: faint fill, accent border and text; the other muted on a flat panel
            local th = SGJ.Theme
            if on then t:SetBackdropColor(1, 1, 1, 0.06); t:SetBackdropBorderColor(th.Accent[1], th.Accent[2], th.Accent[3], 0.6); t.Text:SetTextColor(unpack(th.Accent))
            else t:SetBackdropColor(unpack(th.Panel)); t:SetBackdropBorderColor(unpack(th.Edge)); t.Text:SetTextColor(unpack(th.Muted)) end
        elseif on then t:SetBackdropColor(0.30, 0.22, 0.05, 0.85); t:SetBackdropBorderColor(1, 0.82, 0, 0.9)
        else t:SetBackdropColor(0.08, 0.08, 0.08, 0.85); t:SetBackdropBorderColor(1, 1, 1, 0.12) end
    end
    if Roadmap.Sidebar.Sub then
        Roadmap.Sidebar.Sub:SetText(L[TAB_SUB[Roadmap.LeaderTab]])
    end

    local list = {}
    for _, e in ipairs(all) do
        if RowTab(e.key) == Roadmap.LeaderTab then table.insert(list, e) end
    end
    table.sort(list, function(a,b) return a.score > b.score end)

    local y = 0
    for i, entry in ipairs(list) do
        if entry.score < 1 then break end 
        
        local row = Roadmap.Sidebar.Rows[i]
        if not row then
            row = CreateFrame("Button", nil, content)
            row:SetSize(content:GetWidth(), 32)
            row:SetFrameLevel(content:GetFrameLevel() + 10)

            row.Sel = row:CreateTexture(nil, "BACKGROUND")
            row.Sel:SetAllPoints(); row.Sel:SetColorTexture(1, 0.82, 0, 0.12); row.Sel:Hide()
            if SGJ.Theme then
                -- Selected: faint fill with an accent bar on the left; a faint separator under every row
                row.Sel:SetColorTexture(1, 1, 1, 0.06)
                row.SelBar = row:CreateTexture(nil, "ARTWORK"); row.SelBar:SetWidth(2)
                row.SelBar:SetPoint("TOPLEFT"); row.SelBar:SetPoint("BOTTOMLEFT"); row.SelBar:SetColorTexture(TC("Accent", 1, 1, 1, 1)); row.SelBar:Hide()
                row.Sep = row:CreateTexture(nil, "BORDER"); row.Sep:SetHeight(1); row.Sep:SetColorTexture(1, 1, 1, 0.05)
                row.Sep:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -1); row.Sep:SetPoint("TOPRIGHT", row, "BOTTOMRIGHT", 0, -1)
            end

            row.Icon = row:CreateTexture(nil, "OVERLAY")
            row.Icon:SetSize(24, 24)
            row.Icon:SetPoint("LEFT", 2, 0)

            row.Text = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.Text:SetPoint("TOPLEFT", 30, -3)
            row.Text:SetPoint("RIGHT", -2, 0); row.Text:SetJustifyH("LEFT"); row.Text:SetWordWrap(false)

            row.Score = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.Score:SetPoint("TOPLEFT", row.Text, "BOTTOMLEFT", 0, -2)
            row.Score:SetTextColor(TC("Value", 0, 1, 0))

            row:RegisterForClicks("AnyUp")
            
            row:SetScript("OnEnter", function(self) 
                self.Text:SetTextColor(1,1,1)
                if self.TopItems then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(self.ZoneName)
                    if self.IsChain then GameTooltip:AddLine(L["Rewards at the end of long quest chains."], 0.6, 0.6, 0.6, true) end
                    if self.IsHere then GameTooltip:AddLine(L["You're here"], 1, 0.82, 0) end
                    GameTooltip:AddLine(L["Top Upgrades:"], 1, 1, 1)
                    for _, item in ipairs(self.TopItems) do
                        local name = GetItemInfo(item.link) or item.link
                        GameTooltip:AddDoubleLine(name, "+"..string.format("%.1f", item.gain), 1, 1, 1, 0, 1, 0)
                    end
                    GameTooltip:Show()
                end
            end)
            
            row:SetScript("OnLeave", function(self)
                if self.TextColor then self.Text:SetTextColor(unpack(self.TextColor)) else self.Text:SetTextColor(1,0.82,0) end
                GameTooltip:Hide()
            end)
            
            row:SetScript("OnClick", function(self)
                if not self.ZoneKey then return end
                
                Roadmap.SelectedZone = self.ZoneKey
                Roadmap.Detail = nil; Roadmap.ChainTaken = nil
                if SGJ.ViewRoadmap and SGJ.ViewRoadmap.Table then SGJ.ViewRoadmap.Table.Scroll:SetVerticalScroll(0) end
                Roadmap.ScanResults = {}; 
                Roadmap:ScanSelectedZone() -- FinalizeScan redraws the list when it's done
                Roadmap:UpdateSidebar()
            end)
            
            table.insert(Roadmap.Sidebar.Rows, row)
        end
        
        row.ZoneKey = entry.key
        row.ZoneName = ZoneDisplayName(entry.name)
        row.TopItems = entry.topItems

        row:SetPoint("TOPLEFT", 0, y)
        row.IsChain = CHAIN_ROWS[entry.key] or false
        -- On the Quests tab a row is named by its zone alone, with its quests, those in
        -- your log, and whether you're there under the score.
        local label = row.ZoneName
        if questTab and QuestRowZone(entry.key) then label = L[QuestRowZone(entry.key)] end
        row.Text:SetText(i..". " .. label .. (row.IsChain and (" |cff999999" .. L["(quest chains)"] .. "|r") or ""))
        local meta = {}
        local ex = entry.extra
        if ex and ex.quests then
            table.insert(meta, ex.quests == 1 and L["1 quest"] or string.format(L["%d quests"], ex.quests))
            if ex.inLog and ex.inLog > 0 then table.insert(meta, string.format(L["%d in log"], ex.inLog)) end
        end
        local metaText = (#meta > 0) and ("|cff999999  " .. table.concat(meta, " · ") .. "|r") or ""
        row.Score:SetText("+"..string.format("%.1f", entry.score) .. metaText)
        -- The zone you're in: the map arrow on the right (and a tooltip line).
        row.IsHere = questTab and InQuestRowZone(entry.key) or false
        if not row.Here then
            row.Here = row:CreateTexture(nil, "OVERLAY"); row.Here:SetSize(24, 24); row.Here:SetPoint("RIGHT", -2, 0)
            row.Here:SetTexture("Interface\\Minimap\\MinimapArrow")
            row.Score:SetPoint("RIGHT", row, "RIGHT", -28, 0); row.Score:SetJustifyH("LEFT"); row.Score:SetWordWrap(false)
        end
        row.Here:SetShown(row.IsHere)

        if entry.bestLink then
            row.Icon:SetTexture(GetItemIcon(entry.bestLink))
        else
            row.Icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        end
        
        local sel = (entry.key == Roadmap.SelectedZone)
        row.Sel:SetShown(sel)
        if row.SelBar then
            -- Selected row in the accent colour, the rest in plain text colour
            row.SelBar:SetShown(sel)
            row.TextColor = sel and SGJ.Theme.Accent or SGJ.Theme.Text
            row.Text:SetTextColor(unpack(row.TextColor))
        end
        row:Show()
        y = y - 34
    end

    content:SetHeight(math.max(1, math.abs(y)))

    local empty = Roadmap.Sidebar.Empty
    if y < 0 or Roadmap.Scanning then empty:Hide()
    else
        local msg
        if not Roadmap.HasScanned then msg = L["Press Calculate Roadmap to rank dungeons by upgrades."]
        elseif questTab and not Roadmap:GetSources().worldQuests then msg = L["World Quests is off in the Sources menu."]
        elseif Roadmap.ChainMode then
            -- Chaining zones fills the set: nothing left in range beats it.
            msg = L["Your set already has the best upgrades in this level range. Raise the level range, or clear your set."]
        else msg = L["No upgrades found in this level range."] end
        empty:SetText(msg)
        empty:Show()
    end
end

-- =============================================================
-- 4. UTILITIES & MATH (PROFILE SUPPORT)
-- =============================================================
function Roadmap:GetActiveProfile()
    local weights, spec = nil, nil
    local usedOverride = false

    if Roadmap.OverrideSpec and SGJ.CurrentClass then
        if SGJ.CurrentClass.Weights and SGJ.CurrentClass.Weights[Roadmap.OverrideSpec] then
            weights = SGJ.CurrentClass.Weights[Roadmap.OverrideSpec]
            spec = Roadmap.OverrideSpec
            usedOverride = true
        elseif SGJ.CurrentClass.LevelingBrackets and SGJ.CurrentClass.LevelingBrackets[Roadmap.OverrideSpec] then
            weights = SGJ.CurrentClass.LevelingBrackets[Roadmap.OverrideSpec]
            spec = Roadmap.OverrideSpec
            usedOverride = true
        end
    end
    
    if not weights and SGJ.GetCurrentWeights then 
        weights, spec = SGJ.GetCurrentWeights() 
    end

    local flat = weights
    if weights and weights[Roadmap.GameMode] and type(weights[Roadmap.GameMode]) == "table" then
        flat = weights[Roadmap.GameMode]
    end

    if flat and usedOverride and SGJ.ApplyWeightPipeline then
        -- The core's pipeline: class hooks, the PvP model (Gear for PvP or a PvP profile) and buffs.
        flat = select(1, SGJ:ApplyWeightPipeline(flat, spec))
    elseif flat and usedOverride and SGJ.CurrentClass and SGJ.CurrentClass.ApplyScalers then
        local w = {}
        for k, v in pairs(flat) do w[k] = v end
        flat = select(1, SGJ.CurrentClass:ApplyScalers(w, spec))
        if SGJ.BuffEngine and SGJ.BuffEngine.ApplyStatSynergy then
            SGJ.BuffEngine:ApplyStatSynergy(flat, spec)
        end
    end

    return flat, spec
end

function Roadmap:InitDropDownMenu(self, level)
    local info = UIDropDownMenu_CreateInfo()
    local list = {}
    local seen = {} -- Deduplication
    
    local function AddToList(sourceTable)
        if sourceTable then
            for k, _ in pairs(sourceTable) do
                if not seen[k] then
                    table.insert(list, {id=k, name=Roadmap:GetPrettyName(k)})
                    seen[k] = true
                end
            end
        end
    end

    -- 1. Scan Weights & Leveling
    if SGJ.CurrentClass then
        AddToList(SGJ.CurrentClass.Weights)
        AddToList(SGJ.CurrentClass.LevelingBrackets)
    end
    
    -- 2. Fallback Scan (if CurrentClass incomplete)
    if #list == 0 and SGJ.ClassProfiles then
        local _, class = UnitClass("player")
        if SGJ.ClassProfiles[class] then
            AddToList(SGJ.ClassProfiles[class].Weights)
            AddToList(SGJ.ClassProfiles[class].LevelingBrackets)
        end
    end
    
    table.sort(list, function(a,b) return tostring(a.name) < tostring(b.name) end)
    
    -- Option: Auto
    local _, currentSpec = SGJ.GetCurrentWeights()
    info.text = string.format(L["Auto (%s)"], Roadmap:GetPrettyName(currentSpec) or L["Unknown"])
    info.value = nil
    info.checked = (Roadmap.OverrideSpec == nil)
    info.func = function()
        Roadmap.OverrideSpec = nil
        Roadmap:RefreshProfileDisplay()
        print(L["SGJ: Profile set to Auto. Recalculating..."])
        Roadmap:PerformSmartScan() 
    end
    UIDropDownMenu_AddButton(info, level)
    
    -- Options: Profiles
    if #list == 0 then
        info = UIDropDownMenu_CreateInfo()
        info.text = L["(No Profiles Found)"]
        info.disabled = true
        info.notCheckable = true
        UIDropDownMenu_AddButton(info, level)
    end

    for _, entry in ipairs(list) do
        info = UIDropDownMenu_CreateInfo()
        info.text = entry.name
        info.value = entry.id
        info.checked = (Roadmap.OverrideSpec == entry.id)
        info.func = function()
            Roadmap.OverrideSpec = entry.id
            Roadmap:RefreshProfileDisplay()
            print(string.format(L["SGJ: Profile set to %s. Recalculating..."], entry.name))
            Roadmap:PerformSmartScan() 
        end
        UIDropDownMenu_AddButton(info, level)
    end
end

-- Focus Stat Dropdown Menu (Added Spell Pen and Resilience)
function Roadmap:InitStatDropDownMenu(self, level)
    local info = UIDropDownMenu_CreateInfo()
    
    local stats
    if Roadmap.IsEra then
        stats = {
            { id = nil, name = "None (Default)" },
            { id = "ITEM_MOD_HIT_RATING_SHORT", name = "Melee/Ranged Hit" },
            { id = "ITEM_MOD_HIT_SPELL_RATING_SHORT", name = "Spell Hit" },
            { id = "ITEM_MOD_CRIT_RATING_SHORT", name = "Melee/Ranged Crit" },
            { id = "ITEM_MOD_SPELL_CRIT_RATING_SHORT", name = "Spell Crit" },
            { id = "ITEM_MOD_WEAPON_SKILL_RATING_SHORT", name = "Weapon Skill" },
            { id = "ITEM_MOD_ATTACK_POWER_SHORT", name = "Attack Power" },
            { id = "ITEM_MOD_SPELL_POWER_SHORT", name = "Spell Power / Damage" },
            { id = "ITEM_MOD_SPELL_HEALING_DONE_SHORT", name = "Healing Power" },
            { id = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", name = "Defense" },
            { id = "ITEM_MOD_BLOCK_VALUE_SHORT", name = "Block Value" },
            { id = "ITEM_MOD_STAMINA_SHORT", name = "Stamina" },
            { id = "ITEM_MOD_SPIRIT_SHORT", name = "Spirit" },
            { id = "ITEM_MOD_POWER_REGEN0_SHORT", name = "Mana Per 5 (MP5)" },
            { id = "ITEM_MOD_HEALTH_REGENERATION_SHORT", name = "HP Per 5 (HP5)" },
        }
    else
        stats = {
            { id = nil, name = "None (Default)" },
            { id = "ITEM_MOD_HIT_RATING_SHORT", name = "Melee/Ranged Hit" },
            { id = "ITEM_MOD_HIT_SPELL_RATING_SHORT", name = "Spell Hit" },
            { id = "ITEM_MOD_CRIT_RATING_SHORT", name = "Melee/Ranged Crit" },
            { id = "ITEM_MOD_SPELL_CRIT_RATING_SHORT", name = "Spell Crit" },
            { id = "ITEM_MOD_HASTE_RATING_SHORT", name = "Melee/Ranged Haste" },
            { id = "ITEM_MOD_SPELL_HASTE_RATING_SHORT", name = "Spell Haste" },
            { id = "ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT", name = "Armor Penetration" },
            { id = "ITEM_MOD_SPELL_PENETRATION_SHORT", name = "Spell Penetration" },
            { id = "ITEM_MOD_RESILIENCE_RATING_SHORT", name = "Resilience Rating" },
            { id = "ITEM_MOD_ATTACK_POWER_SHORT", name = "Attack Power" },
            { id = "ITEM_MOD_SPELL_POWER_SHORT", name = "Spell Power / Damage" },
            { id = "ITEM_MOD_SPELL_HEALING_DONE_SHORT", name = "Healing Power" },
            { id = "ITEM_MOD_EXPERTISE_RATING_SHORT", name = "Expertise Rating" },
            { id = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", name = "Defense Rating" },
            { id = "ITEM_MOD_BLOCK_VALUE_SHORT", name = "Block Value" },
            { id = "ITEM_MOD_STAMINA_SHORT", name = "Stamina" },
            { id = "ITEM_MOD_POWER_REGEN0_SHORT", name = "Mana Per 5 (MP5)" },
        }
    end
    
    for _, stat in ipairs(stats) do
        info.text = L[stat.name]
        info.value = stat.id
        info.checked = (Roadmap.FocusStat == stat.id)
        info.func = function()
            Roadmap.FocusStat = stat.id
            if SGJ.ViewRoadmap and SGJ.ViewRoadmap.StatDropDown then
                SGJ.ViewRoadmap.StatDropDown:SetLabel(string.format(L["Focus: %s"], L[stat.name]))
            end
            print(string.format(L["SGJ Roadmap: Stat Focus set to %s. Click Calculate!"], L[stat.name]))
            Roadmap:MarkStale(); Roadmap:RefreshUI()
        end
        UIDropDownMenu_AddButton(info, level)
    end
end

function Roadmap:RefreshProfileDisplay()
    local dd = SGJ.ViewRoadmap.ProfileDropDown
    if not dd then return end
    
    if Roadmap.OverrideSpec then
        dd:SetLabel(string.format(L["Profile: %s"], Roadmap:GetPrettyName(Roadmap.OverrideSpec)))
    else
        local _, name = SGJ.GetCurrentWeights()
        dd:SetLabel(string.format(L["Profile: %s (Auto)"], Roadmap:GetPrettyName(name)))
    end
end

function Roadmap:InitializeVirtualGear()
    Roadmap:BuildSet() -- View.lua: your gear with the planned items in it
    Roadmap:UpdateRealGearCache()
end

function Roadmap:UpdateRealGearCache()
    local realGear = {}
    for i=1, 18 do realGear[i] = GetInventoryItemLink("player", i) end
    local weights = Roadmap:GetActiveProfile()
    local _, stats = SGJ:GetTotalCharacterScore(realGear, weights)
    Roadmap.RealGearStats = stats or {}
end

function Roadmap:GetBaselineItem(slotID)
    if Roadmap.ChainMode then return Roadmap.VirtualGear[slotID] end
    return GetInventoryItemLink("player", slotID)
end

-- The quest list kept from before its rewards went into the set: mark the ones in it now.
function Roadmap:MarkChainTaken()
    if not Roadmap.ChainTaken then return end
    local inSet = {}
    for _, link in pairs(Roadmap.VirtualGear) do if link then inSet[link] = true end end
    for _, q in ipairs(Roadmap.ChainTaken.rows) do q.addedToChain = inSet[q.link] or false end
end

-- Scan results aren't kept between sessions (nothing read them back): drop what older versions saved.
function Roadmap:SaveHistory() if SharpiesGearJudgeDB then SharpiesGearJudgeDB.RoadmapData = nil end end
function Roadmap:LoadHistory() 
    if SharpiesGearJudgeDB and SharpiesGearJudgeDB.RoadmapData then 
        Roadmap.ScanResults = SharpiesGearJudgeDB.RoadmapData 
        Roadmap:ResolveConflicts()
    end 
end

function Roadmap:GetPrettyName(specKey)
    if not specKey then return L["Unknown"] end
    if SGJ.PrettyNames and SGJ.PrettyNames[specKey] then return SGJ.PrettyNames[specKey] end
    if SGJ.CurrentClass and SGJ.CurrentClass.PrettyNames and SGJ.CurrentClass.PrettyNames[specKey] then return SGJ.CurrentClass.PrettyNames[specKey] end
    return tostring(specKey) 
end

function Roadmap:GetSlotFromLoc(equipLoc)
    if not equipLoc then return nil end
    local map = { INVTYPE_HEAD=1, INVTYPE_NECK=2, INVTYPE_SHOULDER=3, INVTYPE_BODY=4, INVTYPE_CHEST=5, INVTYPE_ROBE=5, INVTYPE_WAIST=6, INVTYPE_LEGS=7, INVTYPE_FEET=8, INVTYPE_WRIST=9, INVTYPE_HAND=10, INVTYPE_FINGER=11, INVTYPE_TRINKET=13, INVTYPE_CLOAK=15, INVTYPE_WEAPON=16, INVTYPE_SHIELD=17, INVTYPE_2HWEAPON=16, INVTYPE_WEAPONMAINHAND=16, INVTYPE_WEAPONOFFHAND=17, INVTYPE_HOLDABLE=17, INVTYPE_RANGED=18, INVTYPE_RANGEDRIGHT=18, INVTYPE_THROWN=18, INVTYPE_RELIC=18 }
    -- Wands, guns and crossbows are INVTYPE_RANGEDRIGHT; the core's map covers anything else.
    return map[equipLoc] or (SGJ.SlotMap and SGJ.SlotMap[equipLoc])
end

-- Dual Wield (spell 674) is a passive every dual wielder knows: Rogues from level 1,
-- Warriors and Hunters from their trainer at 20. Shamans get it from a talent.
local DUAL_WIELD_SPELL = 674
local function KnowsDualWield()
    if type(IsPlayerSpell) == "function" then
        local ok, known = pcall(IsPlayerSpell, DUAL_WIELD_SPELL)
        if ok and known then return true end
        if ok then return false end
    end
    if type(IsSpellKnown) == "function" then
        local ok, known = pcall(IsSpellKnown, DUAL_WIELD_SPELL)
        if ok then return known and true or false end
    end
    return nil -- no API: caller falls back to class and level
end

function Roadmap:CanDualWield()
    local _, class = UnitClass("player")
    local level = UnitLevel("player")
    local known = KnowsDualWield()
    if known then return true end
    if known == nil then
        if class == "ROGUE" then return true end
        if class == "WARRIOR" or class == "HUNTER" then return level >= 20 end
    elseif class ~= "SHAMAN" then
        return false
    end
    if class == "SHAMAN" then
        if SGJ.GetTalentRank then
            local rank = SGJ:GetTalentRank("Dual Wield")
            return (rank and rank > 0)
        end
        return false 
    end
    return false
end

function Roadmap:IsOffhandCandidate(link)
    local _,_,_,_,_,_,_,_,equipLoc = GetItemInfo(link)
    if equipLoc == "INVTYPE_SHIELD" or equipLoc == "INVTYPE_HOLDABLE" or equipLoc == "INVTYPE_WEAPONOFFHAND" then return true end
    if equipLoc == "INVTYPE_WEAPON" and Roadmap:CanDualWield() then return true end
    return false
end

function Roadmap:IsMainhandCandidate(link)
    local _,_,_,_,_,_,_,_,equipLoc = GetItemInfo(link)
    if equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND" then return true end
    if equipLoc == "INVTYPE_2HWEAPON" then return true end 
    return false
end

-- Shield tanks (Protection Warriors and Paladins, Shaman tank profiles) need the
-- shield for Shield Block, Shield Slam, Holy Shield and their block stats, so the
-- Roadmap never suggests a two-hander for them (same rule as the tooltips),
-- unless Gear Judge's "Shield Tanks: No Two-Handers" option is turned off.
function Roadmap:IsShieldTankSpec(specName)
    if not specName then return false end
    -- Gear Judge option "Shield Tanks: No Two-Handers" (on by default).
    if SGJ_Settings and SGJ_Settings.ShieldTankNo2H == false then return false end
    local _, class = UnitClass("player")
    if class ~= "WARRIOR" and class ~= "PALADIN" and class ~= "SHAMAN" then return false end
    local up = string.upper(specName)
    return (string.find(up, "TANK") or string.find(up, "PROT")) ~= nil
end

-- The gear the scan compares against. A shield tank wearing a two-hander is
-- treated as having empty weapon slots, so the Roadmap builds the best one-hand
-- and shield set instead of measuring it against the two-hander.
function Roadmap:BuildBaseGear(specName)
    local gear = {}
    for i = 1, 18 do gear[i] = Roadmap:GetBaselineItem(i) end
    if gear[16] and Roadmap:IsShieldTankSpec(specName) and select(9, GetItemInfo(gear[16])) == "INVTYPE_2HWEAPON" then
        gear[16] = nil; gear[17] = nil
    end
    return gear
end

function Roadmap:IsStrictTwoHandSpec(specName)
    local _, class = UnitClass("player")
    if not specName then return false end
    if class == "WARRIOR" and (specName:find("Arms") or specName == "ARMS") then return true end
    if class == "PALADIN" and (specName:find("Retribution") or specName == "RETRIBUTION") then return true end
    return false
end

-- [[ OPTIMIZATION: Tooltip Caching ]]
local scannerTip = CreateFrame("GameTooltip", "SGJ_RoadmapScanner", nil, "GameTooltipTemplate")
scannerTip:SetOwner(WorldFrame, "ANCHOR_NONE")

function Roadmap:IsUnique(link)
    if not link then return false end
    local itemID = tonumber(link:match("item:(%d+)"))
    if itemID and UniqueCache[itemID] ~= nil then return UniqueCache[itemID] end
    
    scannerTip:ClearLines()
    scannerTip:SetHyperlink(link)
    for i=1, scannerTip:NumLines() do
        local line = _G["SGJ_RoadmapScannerTextLeft"..i]
        local txt = line and line:GetText()
        -- Forever can hand back secret (protected) strings that error when compared.
        if txt and type(MSC_IsSecret) == "function" and MSC_IsSecret(txt) then txt = nil end
        if txt and (txt == ITEM_UNIQUE or txt == ITEM_UNIQUE_EQUIPPED or (ITEM_UNIQUE and txt:find(ITEM_UNIQUE, 1, true)) or (ITEM_UNIQUE_EQUIPPED and txt:find(ITEM_UNIQUE_EQUIPPED, 1, true))) then
            if itemID then UniqueCache[itemID] = true end
            return true
        end
    end
    if itemID then UniqueCache[itemID] = false end
    return false
end

-- The player's current value and cap for each safety-cap rule. These come from the
-- character, not the simulated gear, so a scan reads them once (Roadmap.CapCache).
local capMemo
local function ComputeCapRules(specName)
    local caps = { spec = specName, rules = {} }
    local _, playerClass = UnitClass("player")
    local safetyCaps = SGJ.SAFETY_CAPS or {}
    if safetyCaps[playerClass] then
        for _, rule in ipairs(safetyCaps[playerClass]) do
            if rule.stat == "DEFENSE_FLOOR" then
                -- Same floor the tooltips use (Era: level x 5 + 140; Forever: the raid target).
                local b, m = 0, 0; local core = _G.SharpiesGearJudge; local ud = (core and core.UnitDefense) or UnitDefense; if type(ud) == "function" then b, m = ud("player") end
                local currentVal = (SGJ.SanitizeStat and (SGJ.SanitizeStat(b) + SGJ.SanitizeStat(m))) or ((tonumber(b) or 0) + (tonumber(m) or 0))
                local floor = (SGJ.GetDefenseFloor and SGJ:GetDefenseFloor(rule)) or rule.base or 0
                table_insert(caps.rules, { rule = rule, currentVal = currentVal, trueCap = floor, capped = (currentVal >= floor) })
            elseif not SGJ.IsForever then
                -- Forever hit is Hit Rating on a curve: GetAdjustedScore handles it with
                -- MSC.ForeverHitCapCorrection, like the tooltips do.
                local currentVal = SGJ:GetPlayerStat(rule.stat == "ITEM_MOD_HIT_RATING_SHORT" and "HIT" or "SPELL_HIT")
                local trueCap = rule.base
                if SGJ.BuffEngine and (rule.stat == "ITEM_MOD_HIT_SPELL_RATING_SHORT" or rule.stat == "ITEM_MOD_HIT_RATING_SHORT") then
                    trueCap = SGJ.BuffEngine:GetEffectiveHitRatingBase(rule.stat, rule.talent, rule.tVal, specName)
                elseif rule.talent then
                    trueCap = trueCap - (SGJ:GetTalentRank(rule.talent) * (rule.tVal or 0))
                end
                table_insert(caps.rules, { rule = rule, currentVal = currentVal, trueCap = trueCap, capped = (currentVal >= trueCap) })
            end
        end
    end
    return caps
end

-- Total Hit Rating of a stats table (Forever: 10 rating = 1%).
local function ForeverHitRating(t)
    return (t["ITEM_MOD_HIT_RATING_SHORT"] or 0) + (t["ITEM_MOD_HIT_SPELL_RATING_SHORT"] or 0)
        + (t["ITEM_MOD_HIT_MELEE_RATING_SHORT"] or 0) + (t["ITEM_MOD_HIT_RANGED_RATING_SHORT"] or 0)
end

local DEF_KEY = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT"

-- [[ OPTIMIZATION: Global Caps Access ]]
-- Safety caps are measured against the gear you actually wear (Roadmap.RealGearStats):
-- the player's live value, minus what the real gear gives, plus what this set gives.
function Roadmap:GetAdjustedScore(gearTable, weights, specName)
    local score, stats = SGJ:GetTotalCharacterScore(gearTable, weights, specName)
    local st = stats or {}
    local real = Roadmap.RealGearStats or {}
    local caps = Roadmap.CapCache
    if not (caps and caps.spec == specName) then
        -- Outside a scan (My Set, wish list, details) a redraw scores many sets in one frame:
        -- work the cap rules out once per frame and spec.
        local now = GetTime()
        if not (capMemo and capMemo.spec == specName and capMemo.at == now) then
            capMemo = ComputeCapRules(specName); capMemo.at = now
        end
        caps = capMemo
    end

    -- Forever: value hit on its true curve against the equipped total (same as the tooltips).
    if SGJ.IsForever and SGJ.ForeverHitCapCorrection and weights then
        local correction = SGJ.ForeverHitCapCorrection(weights, ForeverHitRating(real), ForeverHitRating(st))
        score = score + (tonumber(correction) or 0)
    end
    -- Forever expertise on its dodge / parry curve (2026-11-17), as the tooltips do
    if SGJ.IsForever and SGJ.ForeverExpertiseCorrection and weights then
        local correction = SGJ.ForeverExpertiseCorrection(weights, SGJ.ExpertiseRatingOf(real), SGJ.ExpertiseRatingOf(st))
        score = score + (tonumber(correction) or 0)
    end

    for _, c in ipairs(caps.rules) do
        if c.capped then
            local rule = c.rule
            local realGearVal, proposedGearVal
            if rule.stat == "DEFENSE_FLOOR" then
                -- Only for profiles that value Defense (tanks).
                if weights and (weights[DEF_KEY] or 0) > 0 then
                    realGearVal, proposedGearVal = real[DEF_KEY] or 0, st[DEF_KEY] or 0
                    if not SGJ.IsVanillaRules then -- TBC: 2.36 Defense Rating = 1 Defense
                        realGearVal, proposedGearVal = realGearVal / 2.36, proposedGearVal / 2.36
                    end
                end
            else
                realGearVal, proposedGearVal = real[rule.stat] or 0, st[rule.stat] or 0
            end

            if realGearVal then
                local futureVal = c.currentVal - realGearVal + proposedGearVal
                if futureVal < (c.trueCap - 0.1) then
                    score = score - rule.penalty
                end
            end
        end
    end
    -- [BUG FIX] Return the stats table so the Scanner can analyze specific stat gains!
    return score, stats
end

-- [[ OPTIMIZATION: Scratch Table Recycling ]]
function Roadmap:GetSimulationGains(itemLink, defaultSlotID, weights, specName, gapFillerMH, gapFillerOH, baseGear, baseScore, baseStats)
    local results = {} 
    
    local slotsToCheck = { defaultSlotID }
    if defaultSlotID == 11 then table.insert(slotsToCheck, 12) 
    elseif defaultSlotID == 13 then table.insert(slotsToCheck, 14) 
    elseif defaultSlotID == 16 then 
        local _,_,_,_,_,_,_,_,equipLoc = GetItemInfo(itemLink)
        if equipLoc == "INVTYPE_WEAPON" and Roadmap:CanDualWield() then table.insert(slotsToCheck, 17) end 
    end

    local newItemID = tonumber(itemLink:match("item:(%d+)"))

    for _, targetSlot in ipairs(slotsToCheck) do
      -- Right-clicked (ignored) slots are skipped by the slot the item would go in,
      -- so ignoring Ring 2 still lets rings go to Ring 1.
      if not Roadmap.IgnoredSlots[targetSlot] then
        -- Reused scratch table: GetTotalCharacterScore keeps no reference to the gear table.
        local simGear = Scratch_SimGear
        table_wipe(simGear)
        for k,v in pairs(baseGear) do simGear[k] = v end
        simGear[targetSlot] = itemLink
        
        local mh = simGear[16]
        local mhLoc = mh and select(9, GetItemInfo(mh))
        local mhIs2H = (mhLoc == "INVTYPE_2HWEAPON")
        local newItemLoc = select(9, GetItemInfo(itemLink))
        local newItemIs2H = (newItemLoc == "INVTYPE_2HWEAPON")
        local pairedItem = nil 

        if targetSlot == 16 then
            if newItemIs2H then
                simGear[17] = nil 
            else
                if not simGear[17] and gapFillerOH and gapFillerOH ~= itemLink then
                    simGear[17] = gapFillerOH; pairedItem = gapFillerOH 
                end
            end
        elseif targetSlot == 17 then
            if mhIs2H then
                if gapFillerMH and gapFillerMH ~= itemLink then
                    local _,_,_,_,_,_,_,_,fillLoc = GetItemInfo(gapFillerMH)
                    if fillLoc ~= "INVTYPE_2HWEAPON" then
                        simGear[16] = gapFillerMH; pairedItem = gapFillerMH 
                    else
                        simGear[16] = nil 
                    end
                else
                    simGear[16] = nil 
                end
            end
        end

        local slotPairs = { [11]=12, [12]=11, [13]=14, [14]=13, [16]=17, [17]=16 }
        local partner = slotPairs[targetSlot]
        
        if partner and simGear[partner] then
             local pLink = simGear[partner]
             local pID = tonumber(pLink:match("item:(%d+)"))
             
             if newItemID and pID and newItemID == pID and Roadmap:IsUnique(itemLink) then
                 simGear[partner] = nil
             end
        end

        local newScore, newStats = Roadmap:GetAdjustedScore(simGear, weights, specName)
        local gain = newScore - baseScore
        
        local allowedByFocus = true
        if Roadmap.FocusStat and baseStats and newStats then
            local oldVal = baseStats[Roadmap.FocusStat] or 0
            local newVal = newStats[Roadmap.FocusStat] or 0
            
            if newVal <= oldVal then
                allowedByFocus = false
                
                if Roadmap.FocusStat == "ITEM_MOD_SPELL_DAMAGE_DONE" or Roadmap.FocusStat == "ITEM_MOD_SPELL_HEALING_DONE" then
                    if (newStats["ITEM_MOD_SPELL_POWER_SHORT"] or 0) > (baseStats["ITEM_MOD_SPELL_POWER_SHORT"] or 0) then allowedByFocus = true end
                elseif Roadmap.FocusStat == "ITEM_MOD_HIT_SPELL_RATING_SHORT" then
                    if (newStats["ITEM_MOD_HIT_RATING_SHORT"] or 0) > (baseStats["ITEM_MOD_HIT_RATING_SHORT"] or 0) then allowedByFocus = true end
                end
            end
        end
        
        -- the core tooltip's own upgrade threshold (MSC.VERDICT_EPS, 0.01): was 0.1, so small upgrades were left out
        if allowedByFocus and gain > (SGJ.VERDICT_EPS or 0.01) then
            results[targetSlot] = { gain = gain, pair = pairedItem }
        end
      end
    end
    return results
end

function Roadmap:ResolveConflicts()
    Roadmap.ZonePicks = nil
    Roadmap.BestIndices = {}
    Roadmap.ForcedPairs = {} -- Reset forced visuals
    
    local function ResolvePair(s1, s2)
        Roadmap.BestIndices[s1] = 1
        Roadmap.BestIndices[s2] = 1
        
        local list1 = Roadmap.ScanResults[s1]
        local list2 = Roadmap.ScanResults[s2]
        
        if not list1 or not list2 or #list1 == 0 or #list2 == 0 then return end
        
        local item1 = list1[1]
        local item2 = list2[1]
        
        local id1 = tonumber(item1.link:match("item:(%d+)"))
        local id2 = tonumber(item2.link:match("item:(%d+)"))
        
        if id1 and id2 and id1 == id2 and Roadmap:IsUnique(item1.link) then
            local gain1_Pri = item1.gain
            local gain2_Sec = (list2[2] and list2[2].gain) or 0
            local totalA = gain1_Pri + gain2_Sec
            
            local gain1_Sec = (list1[2] and list1[2].gain) or 0
            local gain2_Pri = item2.gain
            local totalB = gain1_Sec + gain2_Pri
            
            if totalA >= totalB then
                Roadmap.BestIndices[s2] = 2
            else
                Roadmap.BestIndices[s1] = 2
            end
        end
    end
    
    ResolvePair(11, 12) 
    ResolvePair(13, 14) 
    
    -- Weapon Visual Sync
    local mhList = Roadmap.ScanResults[16] or {}
    local ohList = Roadmap.ScanResults[17] or {}
    
    local bestMH = mhList[1]
    local bestOH = ohList[1]
    
    if bestMH then
        -- Check if MH has a forced pair
        if bestMH.pair then
            Roadmap.ForcedPairs[17] = bestMH.pair -- Force OH slot to show pair
        end
        
        local _,_,_,_,_,_,_,_,loc = GetItemInfo(bestMH.link)
        if loc == "INVTYPE_2HWEAPON" then
            local score2H = bestMH.gain
            local scoreDW = (bestOH and bestOH.gain) or -999
            
            if score2H >= scoreDW then
                Roadmap.BestIndices[17] = -1
                Roadmap.ForcedPairs[17] = nil -- 2H wins, no forced OH
            else
                -- DW Wins: the two-hander is not part of the set (not counted, not
                -- equipped by Chain Mode). Show the OH's main-hand filler if it has one.
                Roadmap.BestIndices[16] = -1
                if bestOH and bestOH.pair then
                    Roadmap.ForcedPairs[16] = bestOH.pair
                end
            end
        end
    end

    Roadmap:ResolveChoiceGroups()
end

-- A quest that lets you choose one reward gives its choices the same group. Only
-- one slot may use a group: slots claim their pick from the biggest gain down, and
-- a slot whose pick is already claimed falls back to its next-best item.
function Roadmap:ResolveChoiceGroups()
    local order = {}
    for slotID, list in pairs(Roadmap.ScanResults) do
        local idx = Roadmap.BestIndices[slotID] or 1
        if idx > 0 and list[idx] and list[idx].gain > 0 then table_insert(order, slotID) end
    end
    table_sort(order, function(a, b)
        return Roadmap.ScanResults[a][Roadmap.BestIndices[a] or 1].gain > Roadmap.ScanResults[b][Roadmap.BestIndices[b] or 1].gain
    end)

    local claimed = {}
    for _, slotID in ipairs(order) do
        local list = Roadmap.ScanResults[slotID]
        local idx = Roadmap.BestIndices[slotID] or 1
        while list[idx] and list[idx].group and claimed[list[idx].group] do idx = idx + 1 end
        if list[idx] and list[idx].gain > 0 then
            Roadmap.BestIndices[slotID] = idx
            if list[idx].group then claimed[list[idx].group] = true end
        else
            Roadmap.BestIndices[slotID] = -1
        end
    end
end

-- =============================================================
-- 5. THE SCANNER (Coroutines & Merged Loops)
-- =============================================================
local currentWeights, currentSpec, currentBaseGear, currentBaseScore, currentBaseStats

local SCAN_SLICE_MS = 6 -- scan work per frame before yielding
local scanSliceStart = 0

-- Weights and spec of the last scan (or click), else the ones in use: for the table's item scores.
function Roadmap:GetScanProfile()
    if currentWeights then return currentWeights, currentSpec end
    return Roadmap:GetActiveProfile()
end

-- Adds one upgrade to the all-zones results: an item found in several places is one entry
-- with its best gain and every source.
local function CollectResult(all, slotID, entry)
    local slot = all[slotID]
    if not slot then slot = {}; all[slotID] = slot end
    local have = slot[entry.link]
    if not have then
        entry.sources = { entry.boss }
        slot[entry.link] = entry
        return
    end
    if entry.gain > have.gain then have.gain, have.pair = entry.gain, entry.pair end
    if not have.questID then have.questID, have.choices = entry.questID, entry.choices end
    have.reqLevel = math.min(have.reqLevel or 0, entry.reqLevel or 0)
    for _, s in ipairs(have.sources) do if s == entry.boss then return end end
    table_insert(have.sources, entry.boss)
end

local function SortedResults(all)
    local out = {}
    for slotID, byLink in pairs(all) do
        local list = {}
        for _, e in pairs(byLink) do list[#list + 1] = e end
        table_sort(list, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.link < b.link end)
        out[slotID] = list
    end
    return out
end

-- Inside the scan coroutine, yield once this frame's time budget is used up.
-- Direct calls (sidebar click) run on the main thread and never yield.
local function ScanSliceCheck()
    local co = coroutine.running()
    if co and (co == Roadmap.ScanCo or co == Roadmap.ZoneCo) and debugprofilestop() - scanSliceStart > SCAN_SLICE_MS then
        coroutine.yield()
    end
end

-- Cross-zone weapon pairs (2026-12-13). Wearing a two-hander, a one-hander only beats it with an off-hand, and each
-- zone could only pair it with its own off-hands, so a staff Mage saw only staves. A full scan keeps every one-hander
-- and off-hand it simulates (Roadmap.PendingWeapons); at the end the best few of each, from any zone, are scored
-- together, and a pair that beats the two-hander goes in both slots (each row "Paired With" the other).
local PAIR_TOP = 8
function Roadmap:PairWeaponsAcrossZones(all, cand)
    if not (all and cand and currentBaseGear and currentWeights and currentBaseScore) then return end
    if Roadmap.IgnoredSlots[16] or Roadmap.IgnoredSlots[17] then return end
    local function Top(map, slot)
        local list = {}
        for _, e in pairs(map) do
            if not e.solo then e.solo = Roadmap:GetAdjustedScore({ [slot] = e.link }, currentWeights, currentSpec) or 0 end
            list[#list + 1] = e
            ScanSliceCheck()
        end
        table_sort(list, function(a, b) if a.solo ~= b.solo then return a.solo > b.solo end return a.link < b.link end)
        while #list > PAIR_TOP do table.remove(list) end
        return list
    end
    local mhs, ohs = Top(cand.mh, 16), Top(cand.oh, 17)
    if #mhs == 0 or #ohs == 0 then return end
    local eps = SGJ.VERDICT_EPS or 0.01
    local sim, best = {}, {}
    for _, m in ipairs(mhs) do
        local mid = tonumber(m.link:match("item:(%d+)"))
        for _, o in ipairs(ohs) do
            local oid = tonumber(o.link:match("item:(%d+)"))
            local sameUnique = mid and oid and mid == oid and Roadmap:IsUnique(m.link)
            local sameChoice = m.group and o.group and m.group == o.group
            if m.link ~= o.link and not sameUnique and not sameChoice then
                table_wipe(sim)
                for k, v in pairs(currentBaseGear) do sim[k] = v end
                sim[16], sim[17] = m.link, o.link
                local gain = (Roadmap:GetAdjustedScore(sim, currentWeights, currentSpec) or 0) - currentBaseScore
                if gain > eps then
                    if not best[m] or gain > best[m].gain then best[m] = { gain = gain, with = o } end
                    if not best[o] or gain > best[o].gain then best[o] = { gain = gain, with = m } end
                end
            end
            ScanSliceCheck()
        end
    end
    local function Put(slot, list)
        for _, e in ipairs(list) do
            local b = best[e]
            if b then
                CollectResult(all, slot, { link = e.link, gain = b.gain, pair = b.with.link, src = e.src, boss = e.boss,
                    reqLevel = e.reqLevel, badgeCost = e.badgeCost, questID = e.questID, choices = e.choices, group = e.group })
            end
        end
    end
    Put(16, mhs); Put(17, ohs)
end

local function ZoneLootTable(zoneKey)
    return (SGJ.DungeonDB and SGJ.DungeonDB[zoneKey]) or (ns.DungeonDB and ns.DungeonDB[zoneKey])
end

-- Asks the server for any of these items not cached yet; returns those IDs.
local function RequestItemData(ids)
    local missing = {}
    local request = C_Item and C_Item.RequestLoadItemDataByID
    for _, id in ipairs(ids) do
        if not GetItemInfo(id) then
            if request then pcall(request, id) end
            missing[#missing + 1] = id
        end
    end
    return missing
end

-- [[ RANDOM-SUFFIX GEAR (WoW Forever, D6_Suffix_Forever.lua) ]]
-- A suffix ("of the Bear") is a bonus list of the item's bonus tree. Each suffix is its own link, scored
-- like any item. A quick score (GetItemStats + the core's item score) first drops the suffixes that can't
-- beat what you wear, then the best few per slot get the full set simulation.
local SUFFIX_LEVEL_WINDOW = 12  -- the Auction House row looks at items up to this many levels below your range's top
local SUFFIX_SLOT_CAP = 12      -- most suffix links per slot and zone that get the full simulation
local SUFFIX_MARGIN = 0.97      -- keep a suffix whose quick score is within 3% of what you wear (sets, caps)
local GetStatsFn = (C_Item and C_Item.GetItemStats) or GetItemStats

local function SuffixTree(itemID)
    local t = ns.SuffixItemTree and ns.SuffixItemTree[itemID]
    return t and ns.SuffixTrees and ns.SuffixTrees[t]
end
Roadmap.SuffixTree = SuffixTree

local function SuffixLink(itemID, bonusListID)
    return "item:" .. itemID .. "::::::::::::1:" .. bonusListID
end

-- A suffix's stats without asking the game for each item x suffix (that was 13-17k GetItemStats calls per
-- Calculate). A suffix stat is round(budget * share / 10000), with each item's budget shipped in D6
-- (ns.SuffixBudget). The game is asked once per suffix, on the item with the biggest budget that has it
-- (ns.SuffixSample, so rounding hardly matters), and once per item for its armor and weapon DPS. Both are
-- kept for the session: client data doesn't change while you play. Until they're known, the item's own
-- link is asked, as before.
local suffixShare, suffixBase = {}, {}
local BASE_KEYS = { RESISTANCE0_NAME = true, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = true }
local estStats = {}
local function ReadStats(itemID, bonusListID)
    local ok, stats = pcall(GetStatsFn, SuffixLink(itemID, bonusListID))
    if ok and type(stats) == "table" and next(stats) then return stats end
    return nil
end
local function LearnShare(bonusListID)
    local id = ns.SuffixSample and ns.SuffixSample[bonusListID]
    local budget = id and ns.SuffixBudget and ns.SuffixBudget[id]
    if not budget then suffixShare[bonusListID] = false; return end
    local stats = ReadStats(id, bonusListID)
    if not stats then
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
        return -- not loaded yet: try again next time
    end
    local share = {}
    for k, v in pairs(stats) do if not BASE_KEYS[k] and type(v) == "number" then share[k] = v / budget end end
    suffixShare[bonusListID] = share
end
local function SuffixStats(itemID, bonusListID)
    local budget = ns.SuffixBudget and ns.SuffixBudget[itemID]
    if budget and suffixShare[bonusListID] == nil then LearnShare(bonusListID) end
    local share, base = suffixShare[bonusListID], suffixBase[itemID]
    if not (budget and share and base) then
        local stats = ReadStats(itemID, bonusListID)
        if stats and budget and not base then
            base = {}
            for k, v in pairs(stats) do if BASE_KEYS[k] then base[k] = v end end
            suffixBase[itemID] = base
        end
        return stats
    end
    for k in pairs(estStats) do estStats[k] = nil end
    for k, v in pairs(base) do estStats[k] = v end
    for k, v in pairs(share) do estStats[k] = (estStats[k] or 0) + math.floor(v * budget + 0.5) end
    return estStats
end

-- Where an Auction House row item comes from: crafted, a named boss, one dungeon, or a world drop.
function Roadmap.SuffixSourceText(info)
    if info.craft then return string.format(L["Crafted: %s"], L[info.craft]) end
    if info.source then
        return info.zone and (info.source .. ", " .. L[info.zone]) or info.source
    end
    if info.zone then return string.format(L["Drops in %s"], L[info.zone]) end
    return info.rare and L["World drop (rarely on the AH)"] or L["World drop"]
end

-- ============================================================
-- VENDOR GEAR (WoW Forever, D7_Vendors_Forever.lua). With QuestieDB installed, its vendor
-- list adds sellers and the vendor's map coordinates.
-- ============================================================
function Roadmap.FormatMoney(copper)
    copper = math.floor((copper or 0) + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local t = {}
    if g > 0 then t[#t + 1] = g .. "|cffffd700g|r" end
    if s > 0 or g > 0 then t[#t + 1] = s .. "|cffc7c7cfs|r" end
    if g < 10 and (c > 0 or copper < 100) then t[#t + 1] = c .. "|cffeda55fc|r" end
    return table.concat(t, " ")
end

local function QuestieNpc(id, field)
    local db = QDB("Npc")
    if not db then return nil end
    local ok, v = pcall(db.Get, id, field)
    return ok and v or nil
end

-- Standing with a faction (game standing ID: 4 Neutral, 5 Friendly ... 8 Exalted) and its name.
local function FactionStanding(factionID)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, factionID)
        if ok and type(d) == "table" and d.reaction then return d.reaction, d.name end
    end
    if GetFactionInfoByID then
        local ok, name, _, standing = pcall(GetFactionInfoByID, factionID)
        if ok and standing then return standing, name end
    end
    return nil, nil
end

local function PlayerPvPRank()
    local r = tonumber(UnitPVPRank and UnitPVPRank("player")) or 0
    if GetPVPLifetimeStats then
        local ok, _, _, best = pcall(GetPVPLifetimeStats)
        if ok and type(best) == "number" and best > r then r = best end
    end
    return r
end

-- What stops this character buying it now: reputation text, PvP rank text, quest text (nil when nothing does).
-- unlock (Dungeon Set 0.5 variants): the quests that reward the set's own piece for that slot; any one done will do.
local function VendorGate(info)
    local rep, rank, quest
    if info.faction and info.standing then
        local cur, name = FactionStanding(info.faction)
        if not cur or cur < info.standing then
            name = name or (ns.VendorFaction and ns.VendorFaction[info.faction]) or "?"
            local need = _G["FACTION_STANDING_LABEL" .. info.standing] or tostring(info.standing)
            local have = cur and _G["FACTION_STANDING_LABEL" .. cur]
            rep = have and string.format(L["Requires %s with %s (you: %s)"], need, name, have)
                or string.format(L["Requires %s with %s"], need, name)
        end
    end
    if info.pvpRank and PlayerPvPRank() < info.pvpRank then
        local rankName = GetPVPRankInfo and GetPVPRankInfo(info.pvpRank)
        if type(rankName) ~= "string" then rankName = tostring(info.pvpRank) end
        rank = string.format(L["Requires PvP rank: %s"], rankName)
    end
    if info.unlock then
        local done = false
        for _, id in ipairs(info.unlock) do if QuestDone(id) then done = true; break end end
        if not done then quest = L["Needs the Dungeon Set 0.5 quests"] end
    end
    return rep, rank, quest
end
function Roadmap.VendorCanBuyNow(info)
    local rep, rank, quest = VendorGate(info)
    return not rep and not rank and not quest
end

-- "100 Tarnished Undermine Real": a vendor cost in a currency, by the game's own name for it.
local function CurrencyText(id, amount)
    local name
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, d = pcall(C_CurrencyInfo.GetCurrencyInfo, id)
        if ok and type(d) == "table" and type(d.name) == "string" and d.name ~= "" then name = d.name end
    end
    return string.format("%d %s", amount or 0, name or (id == 3469 and "Tarnished Undermine Real") or "?")
end

local function ZoneName(areaID)
    if not areaID or areaID <= 0 then return nil end
    if C_Map and C_Map.GetAreaInfo then
        local ok, n = pcall(C_Map.GetAreaInfo, areaID)
        if ok and type(n) == "string" and n ~= "" then return n end
    end
    return ns.VendorZone and ns.VendorZone[areaID] and L[ns.VendorZone[areaID]] or nil
end

-- The vendor this character can use: our list first, then QuestieDB's (name, zone, x, y).
local function PickVendor(itemID, info)
    local letter = UnitFactionGroup("player") == "Horde" and "H" or "A"
    for _, id in ipairs(info.vendors or {}) do
        local n = ns.VendorNPC and ns.VendorNPC[id]
        if n and ((letter == "A" and n[3]) or (letter == "H" and n[4])) then
            return id, (ns.VendorNPCLocal and ns.VendorNPCLocal[id]) or n[1], n[2]
        end
    end
    local itemDB = QDB("Item")
    if itemDB then
        local ok, list = pcall(itemDB.Get, itemID, "vendors")
        for _, id in ipairs(ok and type(list) == "table" and list or {}) do
            local friendly = QuestieNpc(id, "friendlyToFaction")
            if type(friendly) == "string" and friendly:find(letter, 1, true) then -- nil: hostile to both
                local name = QuestieNpc(id, "name")
                if type(name) == "string" then return id, (ns.VendorNPCLocal and ns.VendorNPCLocal[id]) or name, QuestieNpc(id, "zoneID") end
            end
        end
    end
    local first = info.vendors and info.vendors[1]
    local n = first and ns.VendorNPC and ns.VendorNPC[first]
    if n then return first, (ns.VendorNPCLocal and ns.VendorNPCLocal[first]) or n[1], n[2] end
end

-- "Vendor: Zippie Fizzbolt, Winterspring (61, 38), 6g 14s 90c" and what you still need.
function Roadmap.VendorSourceText(itemID, info)
    local npc, name, zone = PickVendor(itemID, info)
    local parts = { string.format(L["Vendor: %s"], name or "?") }
    local zname = ZoneName(type(zone) == "number" and zone or nil)
    if zname then
        local spawns = npc and QuestieNpc(npc, "spawns")
        local at = type(spawns) == "table" and spawns[zone] and spawns[zone][1]
        if type(at) == "table" and type(at[1]) == "number" and type(at[2]) == "number" and at[1] >= 0 then
            zname = string.format("%s (%d, %d)", zname, at[1], at[2])
        end
        parts[#parts + 1] = zname
    end
    if info.price and info.price > 1 then parts[#parts + 1] = Roadmap.FormatMoney(info.price) end
    if info.currency then parts[#parts + 1] = CurrencyText(info.currency, info.amount) end
    local text = table.concat(parts, ", ")
    local rep, rank, quest = VendorGate(info)
    if rep then text = text .. " · " .. rep end
    if rank then text = text .. " · " .. rank end
    if quest then text = text .. " · " .. quest end
    return text
end

-- ============================================================
-- CRAFTED GEAR (WoW Forever, D8_Crafted_Forever.lua): the skill it needs and where the
-- recipe comes from. Recipe sources are our own list (Wowhead Forever), no QuestieDB.
-- ============================================================
local craftRanks, craftRanksAt = {}, -100
local function CraftRank(prof)
    local now = GetTime and GetTime() or 0
    if now - craftRanksAt > 5 then craftRanks, craftRanksAt = {}, now end
    if craftRanks[prof] == nil then
        local name = ns.CraftProfession and ns.CraftProfession[prof]
        craftRanks[prof] = (name and ProfessionRank(name)) or false
    end
    return craftRanks[prof] or nil
end

-- Gear that binds when made needs the profession; "Only My Professions" leaves out the rest too.
function Roadmap.CraftAllowed(info)
    local has = info.prof and CraftRank(info.prof) ~= nil
    if info.bop and not has then return false end
    if Roadmap:GetSources().craftedMine and not has then return false end
    return true
end

local function NpcLocalName(id, english)
    return (id and ns.VendorNPCLocal and ns.VendorNPCLocal[id]) or english
end

-- A recipe vendor this character's faction can use (our list only).
local function RecipeVendor(rec)
    local letter = UnitFactionGroup("player") == "Horde" and "H" or "A"
    for _, id in ipairs(rec.vendors or {}) do
        local n = ns.VendorNPC and ns.VendorNPC[id]
        if n and ((letter == "A" and n[3]) or (letter == "H" and n[4])) then return id, n end
    end
end

local function QuestTitle(questID)
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, questID)
        if ok and type(t) == "string" and t ~= "" then return t end
    end
    local qi = SGJ.QuestInfo and SGJ.QuestInfo[questID]
    return qi and type(qi.name) == "string" and qi.name or nil
end

-- Where the recipe comes from: a vendor, a quest, an NPC that drops it, or a world drop.
local function RecipeSourceText(rid)
    local rec = ns.CraftRecipe and ns.CraftRecipe[rid]
    if rec then
        local id, n = RecipeVendor(rec)
        if id then
            local parts = { string.format(L["Recipe sold by %s"], NpcLocalName(id, n[1])) }
            local zname = ZoneName(n[2])
            if zname then parts[#parts + 1] = zname end
            if rec.price and rec.price > 1 then parts[#parts + 1] = Roadmap.FormatMoney(rec.price) end
            return table.concat(parts, ", ")
        end
        if rec.quest then
            local title = QuestTitle(rec.quest)
            return title and string.format(L["Recipe from the quest %s"], title) or L["Recipe from a quest"]
        end
        if rec.dropName then
            local zname = ZoneName(rec.dropZone)
            local local_ = rec.dropNpc and ns.VendorNPCLocal and ns.VendorNPCLocal[rec.dropNpc]
            local isEnglish = (GetLocale and GetLocale() or "enUS"):sub(1, 2) == "en"
            local name = local_ or (isEnglish and rec.dropName) or nil
            if name then
                return zname and string.format(L["Recipe drops from %s"], name) .. ", " .. zname
                    or string.format(L["Recipe drops from %s"], name)
            end
            if zname then return string.format(L["Recipe drops in %s"], zname) end
        end
        if rec.worldDrop then return L["Recipe: world drop"] end
        if rec.vendors and rec.vendors[1] then  -- only the other faction sells it
            local n = ns.VendorNPC and ns.VendorNPC[rec.vendors[1]]
            if n then return string.format(L["Recipe sold by %s"], NpcLocalName(rec.vendors[1], n[1])) end
        end
    end
    local name = GetItemInfo(rid)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, rid) end
    return type(name) == "string" and string.format(L["Recipe: %s"], name) or L["Needs a recipe"]
end

-- "Crafted: Leatherworking 125 (you: 90) · Trainer, 1g 50s"
function Roadmap.CraftSourceText(itemID, info)
    local profName = ns.CraftProfession and ns.CraftProfession[info.prof] or "?"
    local text = string.format(L["Crafted: %s"], L[profName] .. " " .. (info.skill or 0))
    local rank = info.prof and CraftRank(info.prof)
    if rank and rank < (info.skill or 0) then text = text .. " " .. string.format(L["(you: %d)"], rank) end
    local how
    if info.trainer then
        how = info.trainer > 0 and (L["Trainer"] .. ", " .. Roadmap.FormatMoney(info.trainer)) or L["Trainer"]
    elseif info.recipe then
        how = RecipeSourceText(info.recipe)
    elseif info.questTaught then
        how = L["Learned from a quest"]
    end
    return how and (text .. " · " .. how) or text
end

-- Auction House and Crafted row items outside the level window aren't requested or scanned.
local function SuffixRowSkips(zoneKey, info, maxLvl)
    local meta = ZONE_META[zoneKey]
    return meta and (meta.suffix or meta.crafted) and info.reqLevel and info.reqLevel < maxLvl - SUFFIX_LEVEL_WINDOW
end

local function CountMissing(ids)
    local n = 0
    for _, id in ipairs(ids) do
        if not GetItemInfo(id) then n = n + 1 end
    end
    return n
end

-- Stops a running scan so a new one never runs alongside it.
function Roadmap:CancelScan()
    Roadmap:CancelZoneScan()
    if Roadmap.ScanTicker then Roadmap.ScanTicker:Cancel() end
    Roadmap.ScanTicker = nil
    Roadmap.ScanCo = nil
    Roadmap.PendingResults = nil
    Roadmap.PendingWeapons = nil
end

function Roadmap:CancelZoneScan()
    if Roadmap.ZoneTicker then Roadmap.ZoneTicker:Cancel() end
    Roadmap.ZoneTicker, Roadmap.ZoneCo = nil, nil
end

-- A zone clicked in the sidebar: scored in the same time slices as Calculate, so a big row (the
-- Auction House's 1,600 items) spreads over a few frames instead of freezing one. During a full
-- scan it runs at once, as before.
function Roadmap:ScanSelectedZone()
    local key = Roadmap.SelectedZone
    if not key then return end
    Roadmap:CancelZoneScan()
    if Roadmap.ScanCo or not (coroutine and debugprofilestop) then
        Roadmap:ScanZoneData(key, Roadmap.UseLevelFilter)
        Roadmap:FinalizeScan()
        return
    end
    local co = coroutine.create(function()
        Roadmap:ScanZoneData(key, Roadmap.UseLevelFilter)
        if Roadmap.SelectedZone == key then Roadmap:FinalizeScan() end
    end)
    Roadmap.ZoneCo = co
    local function Step()
        scanSliceStart = debugprofilestop()
        local ok, err = coroutine.resume(co)
        if not ok then print(L["SGJ Error:"], err) end
        return coroutine.status(co) == "dead"
    end
    if Step() then Roadmap.ZoneCo = nil; return end -- small zones finish in the first slice
    local ticker
    ticker = C_Timer.NewTicker(0.01, function()
        if Roadmap.ZoneCo ~= co then ticker:Cancel(); return end
        if Step() then ticker:Cancel(); Roadmap.ZoneTicker, Roadmap.ZoneCo = nil, nil end
    end)
    Roadmap.ZoneTicker = ticker
end

-- A scan setting changed while scanning: stop and drop the half-built leaderboard.
function Roadmap:AbortScan()
    if not (Roadmap.ScanCo or Roadmap.Scanning) then return end
    Roadmap:CancelScan()
    Roadmap.Scanning = false
    Roadmap.CapCache = nil
    if SGJ.ViewRoadmap and SGJ.ViewRoadmap.ProgressBar then SGJ.ViewRoadmap.ProgressBar:Hide() end
end

-- keepOther: only the planned set changed, so the results against your own gear still hold.
function Roadmap:PerformSmartScan(keepOther)
    local weights, specName = Roadmap:GetActiveProfile()
    if not weights then print(L["SGJ: No Stat Profile Found!"]); return end
    Roadmap:CancelScan()
    if not keepOther then Roadmap.ModeCache = {} end

    Roadmap.BaseStale = false
    currentWeights = weights
    currentSpec = specName
    Roadmap:UpdateRealGearCache()
    Roadmap.CapCache = ComputeCapRules(currentSpec)

    currentBaseGear = {}
    currentBaseGear = Roadmap:BuildBaseGear(currentSpec)
    -- Save the base stats so we can compare them later for the Focus Filter
    currentBaseScore, currentBaseStats = Roadmap:GetAdjustedScore(currentBaseGear, currentWeights, currentSpec)

    Roadmap:RefreshProfileDisplay()
    
    Roadmap.ZoneRankings = {}
    Roadmap.Scanning = true
    Roadmap:UpdateSidebar()
    if SGJ.ViewRoadmap.ProgressBar then SGJ.ViewRoadmap.ProgressBar:Show() end
    Roadmap:StartCoroutineScan()
end

function Roadmap:StartCoroutineScan()
    Roadmap:CancelScan()
    local zonesToScan = Roadmap:GetZonesToScan()

    local total = #zonesToScan
    local current = 0
    Roadmap.PendingResults = {} -- becomes AllResults when the scan ends
    Roadmap.PendingWeapons = { mh = {}, oh = {} } -- one-handers and off-hands for the cross-zone pairs

    -- Request every item first so uncached items aren't silently skipped.
    local ids, seen = {}, {}
    local _, scanMax = Roadmap:GetLevelRange()
    for _, zData in ipairs(zonesToScan) do
        local lootTable = ZoneLootTable(zData.key)
        if lootTable then
            for itemID, info in pairs(lootTable) do
                local zm = ZONE_META[zData.key]
                local skip = SuffixRowSkips(zData.key, info, scanMax) or (Roadmap.UseLevelFilter and info.reqLevel and info.reqLevel > scanMax and zm and (zm.suffix or zm.crafted))
                    or (zm and zm.crafted and not Roadmap.CraftAllowed(info))
                if not seen[itemID] and not skip then seen[itemID] = true; ids[#ids + 1] = itemID end
            end
        end
    end
    local pending = RequestItemData(ids)
    -- Random-suffix items: the items each suffix's stat shares are read from (see SuffixStats). Asked for,
    -- not waited on: until they arrive the scan reads each item's own link.
    if ns.SuffixSample and C_Item and C_Item.RequestLoadItemDataByID then
        for _, id in pairs(ns.SuffixSample) do
            if not seen[id] and not GetItemInfo(id) then seen[id] = true; pcall(C_Item.RequestLoadItemDataByID, id) end
        end
    end

    local function AddRanking(zData, score, bestLink, topItems, extra)
        if score and score > 0 then
            table.insert(Roadmap.ZoneRankings, {
                key=zData.key, name=zData.meta.name,
                score=score, bestLink=bestLink, topItems=topItems, extra=extra
            })
        end
    end

    local co = coroutine.create(function()
        -- Wait until the items arrive, stop arriving for 0.3 s, or 2 s pass.
        if #pending > 0 then
            local t0 = GetTime()
            local lastChange, lastCount, lastCheck = t0, #pending, t0
            while true do
                coroutine.yield()
                local now = GetTime()
                if now - lastCheck >= 0.1 then
                    lastCheck = now
                    local n = CountMissing(pending)
                    if n < lastCount then lastCount, lastChange = n, now end
                    if n == 0 or now - lastChange >= 0.3 or now - t0 >= 2 then break end
                end
            end
        end

        local retryZones, missed = {}, {}
        for _, zData in ipairs(zonesToScan) do
            current = current + 1
            if SGJ.ViewRoadmap.ProgressBar then SGJ.ViewRoadmap.ProgressBar:SetValue((current/total)*100) end

            local before = #missed
            local score, bestLink, topItems, extra = Roadmap:ScanZoneData(zData.key, Roadmap.UseLevelFilter, missed)
            AddRanking(zData, score, bestLink, topItems, extra)
            if #missed > before then table.insert(retryZones, zData) end
            -- The open dungeon's slot results were just rebuilt: sort and resolve them.
            if zData.key == Roadmap.SelectedZone then Roadmap:FinalizeScan() end

            ScanSliceCheck()
        end

        -- Some items were still missing: wait for them once (max 2 s), then rescan those zones.
        if #retryZones > 0 then
            RequestItemData(missed)
            local t0 = GetTime()
            while CountMissing(missed) > 0 and GetTime() - t0 < 2 do coroutine.yield() end
            if CountMissing(missed) < #missed then
                for _, zData in ipairs(retryZones) do
                    local score, bestLink, topItems, extra = Roadmap:ScanZoneData(zData.key, Roadmap.UseLevelFilter)
                    for i = #Roadmap.ZoneRankings, 1, -1 do
                        if Roadmap.ZoneRankings[i].key == zData.key then table.remove(Roadmap.ZoneRankings, i) end
                    end
                    AddRanking(zData, score, bestLink, topItems, extra)
                    if zData.key == Roadmap.SelectedZone then Roadmap:FinalizeScan() end
                    ScanSliceCheck()
                end
            end
        end

        Roadmap.HasScanned = true
        Roadmap.Scanning = false
        Roadmap.CapCache = nil
        Roadmap:PairWeaponsAcrossZones(Roadmap.PendingResults, Roadmap.PendingWeapons)
        Roadmap.PendingWeapons = nil
        Roadmap.AllResults = SortedResults(Roadmap.PendingResults or {})
        Roadmap.PendingResults = nil
        Roadmap.ResultsStale = Roadmap.BaseStale and true or false -- gear swapped while it ran
        Roadmap:UpdateSidebar()
        Roadmap:PickFirstDetail()
        Roadmap:RefreshUI()
        if SGJ.ViewRoadmap.ProgressBar then SGJ.ViewRoadmap.ProgressBar:Hide() end
        -- No chat line: the bar and the list show the scan is done (it printed on every Calculate and view switch).
    end)

    local ticker
    ticker = C_Timer.NewTicker(0.01, function()
        if Roadmap.ScanCo ~= co or coroutine.status(co) == "dead" then
            ticker:Cancel()
            if Roadmap.ScanTicker == ticker then Roadmap.ScanTicker = nil; Roadmap.ScanCo = nil end
        else
            scanSliceStart = debugprofilestop()
            local ok, err = coroutine.resume(co)
            if not ok then
                print(L["SGJ Error:"], err)
                ticker:Cancel()
                Roadmap.ScanTicker = nil; Roadmap.ScanCo = nil; Roadmap.CapCache = nil
                Roadmap.Scanning = false
                if SGJ.ViewRoadmap.ProgressBar then SGJ.ViewRoadmap.ProgressBar:Hide() end
            end
        end
    end)
    Roadmap.ScanCo = co
    Roadmap.ScanTicker = ticker
end

-- missOut (optional): item IDs the server hasn't sent yet are appended to it.
function Roadmap:ScanZoneData(zoneKey, applySmartFilter, missOut)
    local lootTable = SGJ.DungeonDB and SGJ.DungeonDB[zoneKey]
    if not lootTable and ns.DungeonDB then lootTable = ns.DungeonDB[zoneKey] end
    if not lootTable then return end

    local inScan = Roadmap.ScanCo and coroutine.running() == Roadmap.ScanCo
    local collect = inScan and Roadmap.PendingResults or nil

    -- Gear or level changed since the last snapshot (Roadmap.BaseStale): rebuild the
    -- weights and base gear, but never in the middle of a running scan.
    if not currentWeights or (Roadmap.BaseStale and not Roadmap.ScanCo) then
        Roadmap.BaseStale = false
        currentWeights, currentSpec = Roadmap:GetActiveProfile()
        if not currentWeights then return end
        Roadmap:UpdateRealGearCache()
        currentBaseGear = Roadmap:BuildBaseGear(currentSpec)
        currentBaseScore, currentBaseStats = Roadmap:GetAdjustedScore(currentBaseGear, currentWeights, currentSpec)
    end

    -- Outside a scan, read the cap state fresh for this call; restored before returning.
    local prevCaps = Roadmap.CapCache
    if not (inScan and prevCaps) then Roadmap.CapCache = ComputeCapRules(currentSpec) end

    local _, maxLvl = Roadmap:GetLevelRange()
    local zoneTotalScore = 0
    local zoneItems = {}

    -- Held locally: the scan can pause mid-zone and a sidebar click may replace these.
    local isSelected = (Roadmap.SelectedZone == zoneKey)
    local scanResults, missingItems
    if isSelected then
        Roadmap.ScanResults = {}
        Roadmap.MissingItems = {}
        scanResults, missingItems = Roadmap.ScanResults, Roadmap.MissingItems
    end

    local candidates1H = {}
    local candidatesOH = {}
    local itemsToSim = {}

    -- Random-suffix items: quick-score every suffix against what you wear (or plan) in its slot(s).
    local suffixPending, wornQuick = {}, {}
    local function QuickScore(link, slotID)
        if not link or not MSC or not MSC.GetItemScore then return nil end
        local ok, stats = pcall(GetStatsFn, link)
        if not ok or type(stats) ~= "table" then return nil end
        return MSC.GetItemScore(stats, currentWeights, currentSpec, slotID) or 0
    end
    local function SuffixQuick(itemID, bonusListID, slotID)
        if not MSC or not MSC.GetItemScore then return nil end
        local stats = SuffixStats(itemID, bonusListID)
        if not stats then return nil end
        return MSC.GetItemScore(stats, currentWeights, currentSpec, slotID) or 0
    end
    local function WornQuick(slotID)
        if wornQuick[slotID] == nil then
            local worn = currentBaseGear and currentBaseGear[slotID]
            wornQuick[slotID] = worn and QuickScore(worn, slotID) or 0
        end
        return wornQuick[slotID]
    end
    -- Crafted random-suffix items: crafting gives a random suffix, so the item is one row worth the
    -- average over all its suffixes (each counted as equally likely; the odds aren't published). A
    -- suffix that can't beat your gear adds 0 (you'd keep what you wear). Only those that might are simulated.
    local craftGroups = {}
    local function QueueCraftSuffixes(itemID, equipLoc, info, tree)
        local slotID = Roadmap:GetSlotFromLoc(equipLoc)
        if not slotID then return end
        local bar = WornQuick(slotID)
        local other = (slotID == 11 and 12) or (slotID == 13 and 14)
            or (equipLoc == "INVTYPE_WEAPON" and Roadmap:CanDualWield() and 17) or nil
        if other then bar = math.min(bar, WornQuick(other)) end
        local g = { id = itemID, loc = equipLoc, info = info, n = #tree, links = {}, slots = {} }
        for _, bonusListID in ipairs(tree) do
            local slink = SuffixLink(itemID, bonusListID)
            local q = SuffixQuick(itemID, bonusListID, slotID)
            if q and q > 0 and q >= bar * SUFFIX_MARGIN then g.links[#g.links + 1] = slink end
            ScanSliceCheck()
        end
        if #g.links > 0 then craftGroups[#craftGroups + 1] = g end
    end

    local function QueueSuffixes(pending, itemID, equipLoc, info, tree)
        local slotID = Roadmap:GetSlotFromLoc(equipLoc)
        if not slotID then return end
        local bar = WornQuick(slotID)
        -- Rings, trinkets and dual-wield one-handers: beat the weaker of the two
        local other = (slotID == 11 and 12) or (slotID == 13 and 14)
            or (equipLoc == "INVTYPE_WEAPON" and Roadmap:CanDualWield() and 17) or nil
        if other then bar = math.min(bar, WornQuick(other)) end
        for _, bonusListID in ipairs(tree) do
            local slink = SuffixLink(itemID, bonusListID)
            local q = SuffixQuick(itemID, bonusListID, slotID)
            if q and q > 0 and q >= bar * SUFFIX_MARGIN then
                pending[#pending + 1] = { id = itemID, slink = slink, loc = equipLoc, info = info, q = q, slot = slotID }
            end
            ScanSliceCheck()
        end
    end

    local _, playerClass = UnitClass("player")
    local playerFaction = UnitFactionGroup("player")
    local playerRace = select(2, UnitRace("player"))
    local currentPhase = Roadmap:GetContentPhase()
    -- A race starting zone (sidebar click included) shows nothing to other races
    local zoneMeta = ZONE_META[zoneKey]
    local raceBlocked = zoneMeta and zoneMeta.race and select(2, UnitRace("player")) ~= zoneMeta.race
    -- Quest zones ("<Zone> Quests" rows) also get a per-quest list, a set score and counts.
    local isQuestRow = zoneMeta and IsWorldQuestZone(zoneKey, zoneMeta) or false
    -- Holiday rows list their quests at 60, but any level can do them. Profession quests have
    -- real levels (the Rare Fish quests are 60), so the level range applies to them.
    local questLevelExempt = HOLIDAY_ROWS[zoneKey]
    local hiddenDone, hiddenOther, choiceTotal = {}, {}, {}
    -- Chain Mode: a choose-one quest whose reward is in the set offers no other reward.
    local chosen = {}
    if Roadmap.ChainMode then
        for _, link in pairs(Roadmap.VirtualGear) do
            local id = link and tonumber(link:match("item:(%d+)"))
            local info = id and lootTable[id]
            if info and info.choice then chosen[info.choice] = id end
        end
    end

    for itemID, info in pairs(lootTable) do
        if info.choice then choiceTotal[info.choice] = (choiceTotal[info.choice] or 0) + 1 end
        if info.questID then
            if (info.side and info.side ~= playerFaction) or (info.class and info.class ~= playerClass) or (info.race and info.race ~= playerRace) then
                hiddenOther[info.questID] = true
            elseif QuestDone(info.questID) or QuestLockedOut(info.questID) then
                hiddenDone[info.questID] = true
            end
        end
        local allowed = not raceBlocked
        if applySmartFilter and info.reqLevel and info.reqLevel > maxLvl then allowed = false end
        if allowed and SuffixRowSkips(zoneKey, info, maxLvl) then allowed = false end
        if allowed and zoneMeta and zoneMeta.vendor and Roadmap:GetSources().vendorsNow and not Roadmap.VendorCanBuyNow(info) then allowed = false end
        if allowed and zoneMeta and zoneMeta.crafted and not Roadmap.CraftAllowed(info) then allowed = false end
        -- Quest rewards often need a lower level than their quest: skip quests that can't be
        -- picked up by the top of the range, or that are more than 3 levels above it (red).
        if applySmartFilter and allowed and info.questID and not questLevelExempt then
            local qi = SGJ.QuestInfo and SGJ.QuestInfo[info.questID]
            if qi and ((qi.req and qi.req > maxLvl) or (qi.level and qi.level > maxLvl + 3)) then allowed = false end
        end
        -- Quest rewards: side = one faction's quest, class = a class quest.
        if info.side and info.side ~= playerFaction then allowed = false end
        if info.class and info.class ~= playerClass then allowed = false end
        -- race = a quest only that race gets outside its starting zone (Skyborne's arrival chain, 2026-10-17)
        if info.race and info.race ~= playerRace then allowed = false end
        -- A quest this character has already turned in can't reward it again.
        if allowed and info.questID and QuestDone(info.questID) then allowed = false end
        -- QuestieDB: a quest locked out by one already done (choose-one sets) can't be taken either.
        if allowed and info.questID and QuestLockedOut(info.questID) then allowed = false end
        -- Dungeon rows mix boss loot and quest rewards; the source checkboxes pick which.
        if allowed and not ItemSourceAllowed(zoneKey, ZONE_META[zoneKey], info) then allowed = false end
        if allowed and info.choice and chosen[info.choice] and chosen[info.choice] ~= itemID then allowed = false end
        -- "Ignore this item" in the details panel
        if allowed and Roadmap:IsItemIgnored(itemID) then allowed = false end
        
        if allowed then
            local itemPhase = info.phase
            if not itemPhase and zoneKey == "Geras_Badges" then
                itemPhase = 1
                if itemID >= 34000 then itemPhase = 5
                elseif itemID >= 33000 then itemPhase = 4
                end
            end
            if itemPhase and itemPhase > currentPhase then allowed = false end
        end
        
        if allowed then
             local _, link, _, _, _, _, _, _, equipLoc = GetItemInfo(itemID)
             if link then
                 if SGJ.IsItemUsable(link) then
                     
                     -- [ADD] Hard filter to prevent Hunters from simulating Thrown weapons
                     local isHunterThrown = (playerClass == "HUNTER" and equipLoc == "INVTYPE_THROWN")
                     -- Shield tanks never get a two-hander suggested.
                     local isTank2H = (equipLoc == "INVTYPE_2HWEAPON" and Roadmap:IsShieldTankSpec(currentSpec))
                     
                     if not isHunterThrown and not isTank2H then
                         local tree = SuffixTree(itemID)
                         if tree and zoneMeta and zoneMeta.crafted then
                             QueueCraftSuffixes(itemID, equipLoc, info, tree)
                         elseif tree then
                             -- Random-suffix item: one candidate per suffix that might beat your gear
                             QueueSuffixes(suffixPending, itemID, equipLoc, info, tree)
                         else
                             if equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND" then table.insert(candidates1H, link) end
                             if Roadmap:IsOffhandCandidate(link) then table.insert(candidatesOH, link) end
                             table.insert(itemsToSim, {id=itemID, link=link, loc=equipLoc, info=info})
                         end
                     end
                     
                 end
             else
                 if missOut then table.insert(missOut, itemID) end
                 if isSelected then table.insert(missingItems, itemID) end
             end
        end
        ScanSliceCheck()
    end

    -- The best few suffix links per slot go on to the full simulation, each as its own item.
    if #suffixPending > 0 then
        table_sort(suffixPending, function(a, b) if a.q ~= b.q then return a.q > b.q end return a.slink < b.slink end)
        local perSlot = {}
        for _, s in ipairs(suffixPending) do
            local n = (perSlot[s.slot] or 0) + 1
            if n <= SUFFIX_SLOT_CAP then
                perSlot[s.slot] = n
                local _, hl = GetItemInfo(s.slink)
                local link = hl or s.slink
                if s.loc == "INVTYPE_WEAPON" or s.loc == "INVTYPE_WEAPONMAINHAND" then table.insert(candidates1H, link) end
                if Roadmap:IsOffhandCandidate(link) then table.insert(candidatesOH, link) end
                table.insert(itemsToSim, { id = s.id, link = link, loc = s.loc, info = s.info, suffix = true })
            end
        end
    end

    -- Crafted suffix groups: every suffix that might beat your gear is simulated (not a fill candidate:
    -- you can't pick which one you get).
    for _, g in ipairs(craftGroups) do
        for _, slink in ipairs(g.links) do
            local _, hl = GetItemInfo(slink)
            table.insert(itemsToSim, { id = g.id, link = hl or slink, loc = g.loc, info = g.info, group = g })
        end
    end

    local fillMH, fillOH = nil, nil
    if not Roadmap:IsStrictTwoHandSpec(currentSpec) then
        local bestS = 0
        for _, link in ipairs(candidates1H) do
            local s = Roadmap:GetAdjustedScore({[16]=link}, currentWeights, currentSpec)
            if s > bestS then bestS = s; fillMH = link end
            ScanSliceCheck()
        end
        bestS = 0
        for _, link in ipairs(candidatesOH) do
            local s = Roadmap:GetAdjustedScore({[17]=link}, currentWeights, currentSpec)
            if s > bestS then bestS = s; fillOH = link end
            ScanSliceCheck()
        end
    end
    
    -- Where an item comes from, for its rows ("Boss (Zone)")
    local function SourceText(data)
        local src = data.info.source
        if zoneMeta and zoneMeta.suffix then src = Roadmap.SuffixSourceText(data.info) end
        if zoneMeta and zoneMeta.vendor then src = Roadmap.VendorSourceText(data.id, data.info) end
        if zoneMeta and zoneMeta.crafted then src = Roadmap.CraftSourceText(data.id, data.info) end
        if src and data.info.dungeonQuest then src = string.format(L["Quest: %s"], src) end
        return src or L["Zone Drop"]
    end
    local function BossText(src)
        return src .. " (" .. ZoneDisplayName(ZONE_META[zoneKey] and ZONE_META[zoneKey].name or zoneKey) .. ")"
    end

    -- Cross-zone weapon pairs: while a full scan runs and you wear a two-hander, keep each one-hander and off-hand
    local pairCand = collect and Roadmap.PendingWeapons or nil
    if pairCand then
        local mh = currentBaseGear and currentBaseGear[16]
        if not (mh and select(9, GetItemInfo(mh)) == "INVTYPE_2HWEAPON") or Roadmap:IsStrictTwoHandSpec(currentSpec) then pairCand = nil end
    end
    local function KeepForPairs(data)
        if not pairCand or data.group then return end
        local kinds = {}
        if data.loc == "INVTYPE_WEAPON" or data.loc == "INVTYPE_WEAPONMAINHAND" then kinds[#kinds + 1] = "mh" end
        if Roadmap:IsOffhandCandidate(data.link) then kinds[#kinds + 1] = "oh" end
        if #kinds == 0 then return end
        local src = SourceText(data)
        for _, k in ipairs(kinds) do
            if not pairCand[k][data.link] then
                pairCand[k][data.link] = { link = data.link, src = src, boss = BossText(src), reqLevel = data.info.reqLevel,
                    badgeCost = data.info.badgeCost, questID = data.info.questID,
                    choices = data.info.choice and choiceTotal[data.info.choice] or nil, group = data.info.choice }
            end
        end
    end

    local slotEntries, questBest = {}, {}
    -- One simulated item's results (results[slotID] = { gain, pair }) into the zone's lists.
    -- data.avg: a crafted random-suffix item, its gain the average over its suffixes (per slot).
    local function Emit(data, results)
        for slotID, res in pairs(results) do
            if res.gain > zoneTotalScore then zoneTotalScore = res.gain end
            table.insert(zoneItems, { link=data.link, gain=res.gain, badgeCost=data.info.badgeCost, group=data.info.choice })
            if isQuestRow and res.gain > 0 then
                table.insert(slotEntries, { slot = slotID, gain = res.gain, link = data.link, group = data.info.choice })
                local qid = data.info.questID
                if qid and (not questBest[qid] or res.gain > questBest[qid].gain) then
                    questBest[qid] = { questID = qid, slotID = slotID, gain = res.gain, link = data.link, info = data.info,
                        choices = data.info.choice and choiceTotal[data.info.choice] or nil }
                end
            end

            if isSelected or collect then
                local src = SourceText(data)
                local function Entry()
                    return {
                        link = data.link, gain = res.gain, pair = res.pair, src = src,
                        boss = BossText(src),
                        reqLevel = data.info.reqLevel,
                        badgeCost = data.info.badgeCost,
                        questID = data.info.questID,
                        choices = data.info.choice and choiceTotal[data.info.choice] or nil,
                        group = data.info.choice, -- quest ID when this is one of a quest's choose-one rewards
                        suffixAvg = data.avg and data.avg[slotID] or nil,
                    }
                end
                if isSelected then
                    if not scanResults[slotID] then scanResults[slotID] = {} end
                    table.insert(scanResults[slotID], Entry())
                end
                if collect then CollectResult(collect, slotID, Entry()) end
            end
        end
    end

    for _, data in ipairs(itemsToSim) do
        local defaultSlot = Roadmap:GetSlotFromLoc(data.loc)
        if defaultSlot then -- ignored slots are skipped per simulated slot (GetSimulationGains)
            -- Pass the baseStats into the simulator!
            local results = Roadmap:GetSimulationGains(data.link, defaultSlot, currentWeights, currentSpec, fillMH, fillOH, currentBaseGear, currentBaseScore, currentBaseStats)
            if data.group then
                -- One suffix of a crafted item: kept for the item's average below.
                for slotID, res in pairs(results) do
                    local acc = data.group.slots[slotID] or { sum = 0, up = 0, list = {} }
                    data.group.slots[slotID] = acc
                    if res.gain > 0 then acc.sum = acc.sum + res.gain; acc.up = acc.up + 1 end
                    acc.list[#acc.list + 1] = { link = data.link, gain = res.gain, infoOnly = true }
                end
            else
                Emit(data, results)
                KeepForPairs(data)
            end
        end
        ScanSliceCheck()
    end
    -- Each crafted suffix item: one row, worth the average gain over all its suffixes.
    for _, g in ipairs(craftGroups) do
        local _, baseLink = GetItemInfo(g.id)
        local results, avg = {}, {}
        for slotID, acc in pairs(g.slots) do
            if acc.up > 0 then
                table_sort(acc.list, function(a, b) return a.gain > b.gain end)
                results[slotID] = { gain = acc.sum / g.n }
                avg[slotID] = { n = g.n, up = acc.up, list = acc.list }
            end
        end
        if baseLink and next(results) then Emit({ id = g.id, link = baseLink, loc = g.loc, info = g.info, avg = avg }, results) end
    end
    Roadmap.CapCache = prevCaps

    if Roadmap.SortByEfficiency and zoneKey == "Geras_Badges" then
        table_sort(zoneItems, function(a,b) return (a.gain / (a.badgeCost or 1)) > (b.gain / (b.badgeCost or 1)) end)
    else
        table_sort(zoneItems, function(a,b) return a.gain > b.gain end)
    end
    
    -- Top three, with at most one of any quest's choose-one rewards. A ring, trinket or
    -- one-hander simulated in two slots is listed once (the list is sorted, so the
    -- first entry for a link is its best gain).
    local topItems, usedGroups, usedLinks = {}, {}, {}
    for _, item in ipairs(zoneItems) do
        if #topItems >= 3 then break end
        if not (item.group and usedGroups[item.group]) and not usedLinks[item.link] then
            table.insert(topItems, item)
            usedLinks[item.link] = true
            if item.group then usedGroups[item.group] = true end
        end
    end
    
    local extra
    if isQuestRow then
        -- A quest zone is worth what doing its quests would add: the best upgrade per slot,
        -- each item and each choose-one quest used once.
        table_sort(slotEntries, function(a, b) return a.gain > b.gain end)
        local usedSlot, usedLink, usedGroup, setScore = {}, {}, {}, 0
        for _, e in ipairs(slotEntries) do
            if not usedSlot[e.slot] and not usedLink[e.link] and not (e.group and usedGroup[e.group]) then
                usedSlot[e.slot], usedLink[e.link] = true, true
                if e.group then usedGroup[e.group] = true end
                setScore = setScore + e.gain
            end
        end
        zoneTotalScore = setScore
        local rows, inLog = {}, 0
        for _, q in pairs(questBest) do
            q.inLog = OnQuest(q.questID)
            if q.inLog then inLog = inLog + 1 end
            table.insert(rows, q)
        end
        table_sort(rows, function(a, b) return a.gain > b.gain end)
        local nDone, nOther = 0, 0
        for _ in pairs(hiddenDone) do nDone = nDone + 1 end
        for _ in pairs(hiddenOther) do nOther = nOther + 1 end
        extra = { quests = #rows, inLog = inLog }
        if isSelected then
            Roadmap.QuestPanelData = { zone = zoneKey, rows = rows, hiddenDone = nDone, hiddenOther = nOther }
        end
    elseif isSelected then
        Roadmap.QuestPanelData = nil
    end

    return zoneTotalScore, (zoneItems[1] and zoneItems[1].link), topItems, extra
end

function Roadmap:FinalizeScan()
    for slotID, list in pairs(Roadmap.ScanResults) do
        table.sort(list, function(a,b) return a.gain > b.gain end)
    end
    Roadmap:ResolveConflicts()
    Roadmap:SaveHistory()
    Roadmap:RefreshUI()
    
    if #Roadmap.MissingItems > 0 then
        Roadmap.RetryAttempts = (Roadmap.RetryAttempts or 0) + 1
        if Roadmap.RetryAttempts <= 3 then
            print(string.format(L["|cff00ccffSGJ:|r Waiting for server data (%d items)... Retrying automatically (%d/3)."], #Roadmap.MissingItems, Roadmap.RetryAttempts))
            C_Timer.After(1.0, function() 
                 -- A running scan retries missing items itself and redoes this zone.
                 if SGJ.ViewRoadmap and SGJ.ViewRoadmap:IsShown() and Roadmap.SelectedZone and not Roadmap.ScanCo then
                     Roadmap:ScanZoneData(Roadmap.SelectedZone, Roadmap.UseLevelFilter)
                     Roadmap:FinalizeScan()
                 end
            end)
        else
            Roadmap.RetryAttempts = 0
        end
    else
        Roadmap.RetryAttempts = 0
    end
end

-- =============================================================
-- [[ QUEST LIST (centre, for a quest zone) ]]
-- One row per quest with an upgrade: its best reward and gain, "best of N" for a
-- choose-one quest, the quest's name, level and chain step, and whether it's in your
-- log, available, or needs a higher level. The tooltip adds the giver and where.
-- =============================================================
local QROW_H = 42
-- Sharpie's Leveling Guide (optional): "Guide me there" starts the quest's upgrade run, which walks the quest's
-- chain and goes back to the guide's chapter when the reward is handed in.
local function GuideAPI()
    local api = _G.SharpiesLevelingGuideAPI
    if type(api) == "table" and type(api.StartUpgradeRun) == "function" then return api end
end
function Roadmap.CanGuideQuest() return GuideAPI() ~= nil end
function Roadmap.IsGuiding(questID)
    local api = GuideAPI()
    return api and api.GetUpgradeRun and api.GetUpgradeRun() == questID or false
end
function Roadmap.GuideQuest(q)
    local api = GuideAPI()
    if not api or not q or not q.questID then return end
    local name = q.link and GetItemInfo(q.link) or (q.info and q.info.name)
    local itemID = q.link and tonumber(q.link:match("item:(%d+)"))
    local ok, why = api.StartUpgradeRun(q.questID, name, itemID)
    if ok == false and why == "not ready" then print(L["|cff00ccffSGJ:|r The Leveling Guide is still loading. Try again in a moment."]) end
    Roadmap:RefreshQuestPanel()
end

-- What a quest needs, for the quest tooltip and the details panel: { text, r, g, b } lines.
function Roadmap.QuestLines(questID, inLog)
    local out = {}
    local function Add(text, r, g, b) out[#out + 1] = { text, r, g, b } end
    local qi = SGJ.QuestInfo and SGJ.QuestInfo[questID]
    if qi and qi.level then Add(string.format(L["Quest level %d"], qi.level), 1, 1, 1) end
    if qi and qi.start then
        local where = qi.zone and L[qi.zone] or ""
        if qi.x then where = string.format("%s (%.0f, %.0f)", where, qi.x, qi.y) end
        Add(string.format(L["Starts with %s, %s"], qi.start, where), 1, 1, 1)
    else
        local giver = Roadmap.QuestieGiver(questID)
        if giver then Add(string.format(L["Starts with %s"], giver), 1, 1, 1) end
    end
    if qi and qi.steps then Add(string.format(L["Step %d of a %d-quest chain"], qi.step, qi.steps), 0.7, 0.7, 0.7) end
    if not inLog then
        local first, steps = Roadmap.QuestiePrereqs(questID)
        if first then
            local fname = Roadmap.QuestieName(first) or ("#" .. first)
            local fgiver = Roadmap.QuestieGiver(first)
            Add(steps == 1 and L["Needs 1 earlier quest first."] or string.format(L["Needs %d earlier quests first."], steps), 1, 0.5, 0.25)
            Add(string.format(fgiver and L["Start with: %s (%s)"] or L["Start with: %s"], fname, fgiver), 1, 1, 1)
        end
        local faction, standing = Roadmap.QuestieRepShort(questID)
        if faction then Add(string.format(L["Needs %s with %s."], standing, faction), 1, 0.5, 0.25) end
    end
    return out
end

local function QuestRowTooltip(self)
    local q = self.Quest
    if not q then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(q.link)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(L["Quest: %s"], q.info.source or "?"), 1, 0.82, 0)
    for _, l in ipairs(Roadmap.QuestLines(q.questID, q.inLog)) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], true) end
    if q.choices and q.choices > 1 then GameTooltip:AddLine(string.format(L["Pick this one of the %d rewards."], q.choices), 0.4, 1, 0.4) end
    if not q.addedToChain then Roadmap.AddSetLines(q.link, q.slotID, q.gain) end
    GameTooltip:Show()
end

function Roadmap:RefreshQuestPanel()
    local f = SGJ.ViewRoadmap
    local qp = f and f.QuestPanel
    if not qp then return end
    local data = Roadmap.QuestPanelData
    -- Chain Mode: the zone just added to the chain set shows what it gave, not its
    -- (now empty) rescan.
    local taken = Roadmap.ChainTaken
    local chained = taken and taken.zone == Roadmap.SelectedZone
    if chained then data = { zone = taken.zone, rows = taken.rows, hiddenDone = 0, hiddenOther = 0 } end
    local isQuestZone = data and data.zone == Roadmap.SelectedZone
    -- A quest zone's quests take the table's place in the Chain Upgrade view.
    local show = isQuestZone and Roadmap.View == "chain"
    qp:SetShown(show and true or false)
    if not show then return end
    if not qp.Empty then
        qp.Empty = qp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        qp.Empty:SetPoint("TOP", 0, -40); qp.Empty:SetWidth(220); qp.Empty:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
    end
    qp.Empty:SetShown(#data.rows == 0)
    qp.Empty:SetText(L["No quest upgrades here for your gear."])

    local level = UnitLevel("player") or 1
    local w = qp.Child:GetWidth()
    local lo, hi, inLog = nil, nil, 0
    for i, q in ipairs(data.rows) do
        local row = qp.Rows[i]
        if not row then
            row = CreateFrame("Button", nil, qp.Child, "BackdropTemplate")
            row:SetHeight(QROW_H - 4)
            row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
            row:SetBackdropColor(TC("Panel", 0.08, 0.08, 0.08, 0.85))
            local hl = row:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
            row.Icon = row:CreateTexture(nil, "ARTWORK"); row.Icon:SetSize(28, 28); row.Icon:SetPoint("LEFT", 5, 0)
            row.Gain = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.Gain:SetPoint("TOPRIGHT", -6, -5)
            row.Status = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); row.Status:SetPoint("BOTTOMRIGHT", -6, 5)
            row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.Name:SetPoint("TOPLEFT", row.Icon, "TOPRIGHT", 6, -1); row.Name:SetPoint("RIGHT", row.Gain, "LEFT", -6, 0)
            row.Name:SetJustifyH("LEFT"); row.Name:SetWordWrap(false)
            row.Sub = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.Sub:SetPoint("BOTTOMLEFT", row.Icon, "BOTTOMRIGHT", 6, 1); row.Sub:SetPoint("RIGHT", row.Status, "LEFT", -6, 0)
            row.Sub:SetJustifyH("LEFT"); row.Sub:SetWordWrap(false); row.Sub:SetTextColor(TC("Muted", 0.65, 0.65, 0.65))
            row:SetScript("OnEnter", QuestRowTooltip)
            row:SetScript("OnLeave", GameTooltip_Hide)
            row:SetScript("OnClick", function(self)
                if IsModifiedClick("CHATLINK") and self.Quest and ChatEdit_InsertLink then ChatEdit_InsertLink(self.Quest.link)
                elseif self.Quest then
                    Roadmap:ShowQuestDetails(self.Quest)
                end
            end)
            qp.Rows[i] = row
        end
        row.Quest = q
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -(i - 1) * QROW_H); row:SetWidth(w)
        row.Icon:SetTexture(GetItemIcon(q.link))
        local name, _, quality = GetItemInfo(q.link)
        local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        name = (color and color.hex or "|cffffffff") .. (name or "?") .. "|r"
        if q.choices and q.choices > 1 then name = name .. " |cff999999" .. string.format(L["best of %d"], q.choices) .. "|r" end
        row.Name:SetText(name)
        row.Gain:SetText(string.format("%s+%.1f|r", THex("Value", "|cff00ff00"), q.gain))
        local qi = SGJ.QuestInfo and SGJ.QuestInfo[q.questID]
        local sub = { q.info.source or "?" }
        if qi and qi.level then
            table.insert(sub, string.format(L["level %d"], qi.level))
            lo = math.min(lo or qi.level, qi.level); hi = math.max(hi or qi.level, qi.level)
        end
        if qi and qi.steps then table.insert(sub, string.format(L["step %d/%d"], qi.step, qi.steps)) end
        row.Sub:SetText(table.concat(sub, " · "))
        local need = math.max(q.info.reqLevel or 0, (qi and qi.req) or 0)
        local preFirst, preSteps, repFaction, repStanding
        if not q.inLog and not (chained and q.addedToChain) then
            preFirst, preSteps = Roadmap.QuestiePrereqs(q.questID)
            repFaction, repStanding = Roadmap.QuestieRepShort(q.questID)
        end
        local guiding = Roadmap.IsGuiding(q.questID)
        if guiding then
            row.Status:SetText("|cff7fd8ff" .. L["In your guide"] .. "|r")
            row:SetBackdropBorderColor(0.5, 0.85, 1, 0.7)
        elseif chained and q.addedToChain then
            row.Status:SetText("|cffffd100" .. L["In your set"] .. "|r")
            row:SetBackdropBorderColor(1, 0.82, 0, 0.7)
        elseif q.inLog then
            row.Status:SetText("|cff55ff55" .. L["In your log"] .. "|r"); inLog = inLog + 1
            row:SetBackdropBorderColor(0.33, 0.85, 0.33, 0.7)
        elseif preFirst then
            row.Status:SetText("|cffff8040" .. (preSteps == 1 and L["After 1 quest"] or string.format(L["After %d quests"], preSteps)) .. "|r")
            row:SetBackdropBorderColor(TC("Edge", 1, 1, 1, 0.12))
        elseif repFaction then
            row.Status:SetText("|cffff8040" .. string.format(L["Needs %s"], repStanding) .. "|r")
            row:SetBackdropBorderColor(TC("Edge", 1, 1, 1, 0.12))
        elseif need > level then
            row.Status:SetText("|cff999999" .. string.format(L["At level %d"], need) .. "|r")
            row:SetBackdropBorderColor(TC("Edge", 1, 1, 1, 0.12))
        else
            row.Status:SetText("|cff7fb2ff" .. L["Available"] .. "|r")
            row:SetBackdropBorderColor(TC("Edge", 1, 1, 1, 0.12))
        end
        row:Show()
    end
    for i = #data.rows + 1, #qp.Rows do qp.Rows[i]:Hide() end
    qp.Child:SetHeight(math.max(1, #data.rows * QROW_H))
    -- No scroll bar when the list fits.
    local bar = qp.Scroll.ScrollBar
    if bar then
        local fits = #data.rows * QROW_H <= (qp.Scroll:GetHeight() or 0) + 1
        bar:SetShown(not fits)
        if fits then qp.Scroll:SetVerticalScroll(0) end
    end

    local head = { #data.rows == 1 and L["1 quest with an upgrade"] or string.format(L["%d quests with upgrades"], #data.rows) }
    if chained then
        local n = 0
        for _, q in ipairs(data.rows) do if q.addedToChain then n = n + 1 end end
        head = { string.format(L["%d added to your set"], n) }
    end
    if lo then table.insert(head, lo == hi and string.format(L["level %d"], lo) or string.format(L["levels %d-%d"], lo, hi)) end
    if inLog > 0 then table.insert(head, string.format(L["%d in your log"], inLog)) end
    qp.Head:SetText(table.concat(head, " · "))
    local foot = {}
    if data.hiddenDone > 0 then table.insert(foot, string.format(L["%d done"], data.hiddenDone)) end
    if data.hiddenOther > 0 then table.insert(foot, string.format(L["%d for another faction, class or race"], data.hiddenOther)) end
    local footText = #foot > 0 and string.format(L["Hidden: %s"], table.concat(foot, ", ")) or ""
    -- Without the companion addon, say what it would add.
    if not Roadmap.HasQuestie() then
        footText = (footText ~= "" and (footText .. "\n") or "") .. L["Install QuestieDB to see which earlier quests a reward needs."]
    end
    qp.Foot:SetText(footText)
end

-- =============================================================
-- [[ RESTORED UI REFRESH HELPER ]]
-- =============================================================
function Roadmap:RefreshUI()
    local f = SGJ.ViewRoadmap
    if not f then return end
    -- What the open dungeon adds to the set, all its picks together (View.lua).
    local picks = Roadmap.View == "chain" and not Roadmap.Scanning and Roadmap:PickZone() or nil
    local upgradeCount, upgradeGain = picks and picks.count or 0, picks and picks.gain or 0

    -- My Set: the model and the slots wear the planned set. Dressed only while it shows.
    if Roadmap.View == "set" then
        local model = f.Model
        if model then model:Undress(); model:SetUnit("player") end
        for id = 1, 18 do
            local btn = f.Slots[id]
            if btn then
                local link = Roadmap.VirtualGear[id]
                local planned = Roadmap.Plan[id]
                SetItemButtonTexture(btn, link and GetItemIcon(link) or nil)
                if not link then btn.Background:Show() elseif model then model:TryOn(link) end
                btn.Entry = planned or (link and { link = link, gain = 0 }) or nil
                btn.UpgradeIcon:SetShown(planned and true or false)
                if btn.icon then
                    btn.icon:SetDesaturated(false)
                    if Roadmap.IgnoredSlots[id] then btn.icon:SetVertexColor(0.3, 0.3, 0.3) else btn.icon:SetVertexColor(1, 1, 1) end
                end
            end
        end
    end
    f.AddAll:SetShown(Roadmap.View == "chain" and upgradeCount > 0 and not Roadmap.Scanning)
    f.AddAll:SetLabel(upgradeCount == 1 and L["Add to my set"] or string.format(L["Add all %d to my set"], upgradeCount))

    -- [[ SUMMARY LINE UNDER THE TITLE ]]
    if f.Summary then
        local zone = Roadmap.SelectedZone
        local zoneName = zone and ZoneDisplayName((ZONE_META[zone] and ZONE_META[zone].name) or zone)
        if Roadmap.View == "slots" then
            local n = 0
            for slotID, list in pairs(Roadmap.AllResults) do
                if #list > 0 and not Roadmap.IgnoredSlots[slotID] then n = n + 1 end
            end
            if Roadmap.ResultsStale and not Roadmap.Scanning then f.Summary:SetText("|cffff8040" .. L["Out of date: press Calculate Roadmap"] .. "|r")
            elseif n > 0 then f.Summary:SetText(THex("Value", "|cff00ff00") .. (n == 1 and L["Upgrades for 1 slot"] or string.format(L["Upgrades for %d slots"], n)) .. "|r")
            elseif Roadmap.HasScanned then f.Summary:SetText("|cff999999" .. L["No upgrades found in this level range."] .. "|r")
            else f.Summary:SetText("|cff999999" .. L["Press Calculate Roadmap to find upgrades"] .. "|r") end
        elseif Roadmap.View == "set" then
            f.Summary:SetText("|cff999999" .. L["Items you planned to get. Nothing here is equipped."] .. "|r")
        elseif Roadmap.View == "wish" then
            f.Summary:SetText("|cff999999" .. L["Items you want. The Auction House searches for them."] .. "|r")
        elseif Roadmap.ResultsStale and not Roadmap.Scanning then
            f.Summary:SetText("|cffff8040" .. L["Out of date: press Calculate Roadmap"] .. "|r")
        elseif upgradeCount > 0 then
            local line
            if upgradeCount == 1 then line = string.format(L["%d upgrade, +%.1f"], upgradeCount, upgradeGain)
            else line = string.format(L["%d upgrades, +%.1f"], upgradeCount, upgradeGain) end
            line = THex("Value", "|cff00ff00") .. line .. "|r"
            if zoneName then line = string.format(L["%s: %s"], zoneName, line) end
            f.Summary:SetText(line)
        elseif zoneName and Roadmap.ChainTaken and Roadmap.ChainTaken.zone == zone then
            -- Its rewards are in the set now, so nothing more here is an upgrade.
            f.Summary:SetText(string.format(L["%s: %s"], zoneName, "|cffffd100" .. L["added to your set"] .. "|r"))
        elseif zoneName then
            f.Summary:SetText(string.format(L["%s: |cff999999no upgrades|r"], zoneName))
        elseif Roadmap.LeaderTab == "quests" then
            f.Summary:SetText(L["|cff999999Pick a zone from the leaderboard|r"])
        elseif Roadmap.LeaderTab == "trade" then
            f.Summary:SetText(L["|cff999999Pick a row from the leaderboard|r"])
        else
            f.Summary:SetText(L["|cff999999Pick a dungeon from the leaderboard|r"])
        end
    end
    Roadmap:RefreshQuestPanel()
    Roadmap:RefreshTable()
    Roadmap:RefreshSetPane()
    if Roadmap.RefreshWishPane then Roadmap:RefreshWishPane() end
    Roadmap:RefreshDetails()
end

-- =============================================================
-- [[ DYNAMIC EXPORT ]]
-- =============================================================
local ID_TO_LAB_SLOT = {
    [1]="HeadSlot", [2]="NeckSlot", [3]="ShoulderSlot", [15]="BackSlot", [5]="ChestSlot",
    [9]="WristSlot", [10]="HandsSlot", [6]="WaistSlot", [7]="LegsSlot", [8]="FeetSlot",
    [11]="Finger0Slot", [12]="Finger1Slot", [13]="Trinket0Slot", [14]="Trinket1Slot",
    [16]="MainHandSlot", [17]="SecondaryHandSlot", [18]="RangedSlot"
}

function Roadmap:GenerateExportString()
    local parts = {"SGJ:1"}
    for id, labName in pairs(ID_TO_LAB_SLOT) do
        local link = Roadmap.VirtualGear[id]
        if link then
            local itemString = link:match("(item:[%d:-]+)")
            if itemString then
                table.insert(parts, labName .. "=" .. itemString)
            end
        end
    end
    return table.concat(parts, "&")
end

-- text/title: some other text to copy (the wish list for Auctionator); the Lab string by default.
function Roadmap:ShowExportPopup(text, title)
    if not Roadmap.ExportFrame then
        local f = CreateFrame("Frame", "SGJ_RoadmapExport", UIParent, "BackdropTemplate"); f:SetSize(400, 200); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1}); f:SetBackdropColor(TC("Window", 0, 0, 0, 0.9)); f:SetBackdropBorderColor(TC("Edge", 0.6, 0.6, 0.6, 1))

        f.Title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); f.Title:SetPoint("TOP", 0, -10); f.Title:SetText(L["Export to The Lab"]); Heading(f.Title, "Gold", nil)
        
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate"); scroll:SetPoint("TOPLEFT", 20, -40); scroll:SetPoint("BOTTOMRIGHT", -40, 40)
        local eb = CreateFrame("EditBox", nil, scroll); eb:SetSize(340, 200); eb:SetMultiLine(true); eb:SetFontObject("GameFontHighlight"); eb:SetAutoFocus(false); scroll:SetScrollChild(eb); f.EditBox = eb
        
        -- CLOSE BUTTON
        local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); close:SetSize(80, 22); close:SetPoint("BOTTOM", 45, 10); close:SetText(L["Close"]); 
        close:SetScript("OnClick", function() f:Hide() end)
        
        -- SELECT ALL BUTTON (The "Helper" Copy Button)
        local selectBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); selectBtn:SetSize(80, 22); selectBtn:SetPoint("RIGHT", close, "LEFT", -10, 0); selectBtn:SetText(L["Select All"])
        selectBtn:SetScript("OnClick", function()
            eb:SetFocus()
            eb:HighlightText()
            print(L["SGJ: Text selected. Press Ctrl+C to copy."])
        end)
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

        Roadmap.ExportFrame = f
        table.insert(UISpecialFrames, "SGJ_RoadmapExport") -- Escape closes it
    end
    
    local s = text or Roadmap:GenerateExportString()
    Roadmap.ExportFrame.Title:SetText(title or L["Export to The Lab"])
    
    Roadmap.ExportFrame:Show()
    Roadmap.ExportFrame.EditBox:SetText(s) 
    Roadmap.ExportFrame.EditBox:SetFocus() 
    Roadmap.ExportFrame.EditBox:HighlightText()
end

-- A gear slot in My Set: its item in the details panel, with the slot's upgrades below it.
function Roadmap.OnSlotClick(self)
    local entry = self.Entry
    if entry and IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick and HandleModifiedItemClick(entry.link) then return end
    local others = Roadmap.AllResults[self.SlotID]
    if not entry and others and others[1] then Roadmap:ShowDetails(others[1], self.SlotID, others); return end
    Roadmap:ShowDetails(entry, self.SlotID, others, true)
end

-- Right-click on a slot (My Set or table): leave it out, or bring it back.
function Roadmap:ToggleIgnoredSlot(slotID, slotName)
    Roadmap.IgnoredSlots[slotID] = not Roadmap.IgnoredSlots[slotID]
    Roadmap.ZonePicks = nil
    print(string.format(Roadmap.IgnoredSlots[slotID] and L["SGJ: Ignoring %s."] or L["SGJ: Tracking %s."], L[slotName]))
    -- A slot ignored during the last scan has no results to bring back.
    if not Roadmap.IgnoredSlots[slotID] and not Roadmap.AllResults[slotID] then Roadmap:MarkStale() end
    Roadmap:RefreshUI()
end

function Roadmap.OnSlotEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if Roadmap.IgnoredSlots[self.SlotID] then
        GameTooltip:SetText(L[self.SlotName])
        GameTooltip:AddLine(L["|cffff0000(IGNORED)|r"], 1, 0, 0)
        GameTooltip:AddLine(L["Right-click to re-enable scanning."], 1, 1, 1)
        GameTooltip:Show()
        return -- Stop here, don't show anything else
    end
	
    if self.Entry then
        GameTooltip:SetHyperlink(self.Entry.link)
        if Roadmap.Plan[self.SlotID] then
            Roadmap.AddSetLines(self.Entry.link, self.SlotID)
            if self.Entry.boss then GameTooltip:AddLine(self.Entry.boss, 0.7, 0.7, 0.7, true) end
        end
    else
        GameTooltip:SetText(L[self.SlotName])
    end
    GameTooltip:Show()
end

-- =============================================================
-- [[ GEAR / LEVEL WATCH ]]
-- A new item or a level-up makes the saved base gear and weights stale: the next
-- dungeon click (or Calculate) rebuilds them. Coalesced to one update per 0.5 s
-- (equipping a set fires one event per slot) and never in the middle of a scan.
-- The planned set keeps its items; one you put on is done and leaves the plan.
-- =============================================================
local gearWatch = CreateFrame("Frame")
gearWatch:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
gearWatch:RegisterEvent("PLAYER_LEVEL_UP")
local gearWatchPending, equipChanged = false, false
gearWatch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        equipChanged = true
    end
    Roadmap.BaseStale = true
    Roadmap:MarkStale()
    if gearWatchPending then return end
    gearWatchPending = true
    C_Timer.After(0.5, function()
        gearWatchPending = false
        local f = SGJ.ViewRoadmap
        if equipChanged then Roadmap:BuildSet() end
        equipChanged = false
        if Roadmap.Scanning or Roadmap.ScanCo then return end -- the scan's own snapshot stays put
        if f and f:IsShown() then
            Roadmap:InitializeVirtualGear() -- also refreshes RealGearStats
            if Roadmap.LevelBar then Roadmap.LevelBar:Refresh() end
            Roadmap:RefreshUI()
        end
    end)
end)

if SGJ.RegisterPluginTab then SGJ.RegisterPluginTab("Roadmap", "Interface\\Icons\\INV_Misc_Map_01", Roadmap.InitView, "ViewRoadmap", nil) end

-- 3.6.0: the Gear Judge Home page's card (core 3.12.0): the biggest upgrade per slot from the last Calculate
-- Roadmap, biggest first, with where it comes from; before a scan, a nudge to run one.
if SGJ.AddHomeBlock then
    SGJ.AddHomeBlock({ key = "roadmap", title = "Roadmap", color = "Green", order = 40, icon = "Interface\\Icons\\INV_Misc_Map_01", update = function(card)
        local best = {}
        for slotID, list in pairs(Roadmap.AllResults or {}) do
            local e = not Roadmap.IgnoredSlots[slotID] and list[1]
            if e and e.link and (e.gain or 0) > 0 then best[#best + 1] = e end
        end
        if #best == 0 then
            card:Text(L["Press Calculate Roadmap to find upgrades"], { 0.6, 0.6, 0.62 })
        else
            table.sort(best, function(a, b) return a.gain > b.gain end)
            for i = 1, math.min(4, #best) do
                local e = best[i]
                card:Line(e.link, string.format("+%.1f", e.gain), { 0.3, 1, 0.3 }, e.link)
                if e.src and e.src ~= "" then card:Text("    " .. e.src, { 0.6, 0.6, 0.62 }) end
            end
        end
        card:Button("Roadmap", function() if SGJ.OpenMainWindow then SGJ.OpenMainWindow("ViewRoadmap") end end)
        return true
    end })
end
