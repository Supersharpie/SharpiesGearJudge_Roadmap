-- =============================================================
-- 1. ROBUST HEADER & MAIN ADDON BRIDGE
-- =============================================================
local addonName, ns = ...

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
-- With the QuestieDB addon loaded, the quest list reads its public QuestDB / NpcDB
-- tables at run time (nothing of it is copied into Roadmap): earlier quests a reward
-- quest needs, quests that lock each other out, reputation needs and quest givers.
-- Without it everything works as before.
-- =============================================================
local QuestieCache = {}
local function QuestieGet(questID, key)
    local db = _G.QuestDB
    if type(db) ~= "table" or type(db.Get) ~= "function" or not questID then return nil end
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
    return type(_G.QuestDB) == "table" and type(_G.QuestDB.Get) == "function"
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
    if type(npcs) == "table" and npcs[1] and type(_G.NpcDB) == "table" and _G.NpcDB.Get then
        local ok, n = pcall(_G.NpcDB.Get, npcs[1], "name")
        if ok and type(n) == "string" then return n end
    end
    local objs = by[2]
    if type(objs) == "table" and objs[1] and type(_G.ObjectDB) == "table" and _G.ObjectDB.Get then
        local ok, n = pcall(_G.ObjectDB.Get, objs[1], "name")
        if ok and type(n) == "string" then return n end
    end
    return nil
end

-- Shared with the Zone Quests window (ZoneQuests.lua).
Roadmap.QuestDone, Roadmap.OnQuest, Roadmap.QuestLockedOut = QuestDone, OnQuest, QuestLockedOut
Roadmap.HasProfession, Roadmap.ProfessionSkill = HasProfession, PROFESSION_SKILL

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
Roadmap.ChainMode = false
Roadmap.ShowBadges = true
-- What a scan includes; saved in SharpiesGearJudgeDB.RoadmapSources (all on by default).
Roadmap.Sources = nil
Roadmap.SortByEfficiency = false
Roadmap.FocusStat = nil
Roadmap.SelectedZone = nil
Roadmap.OverrideSpec = nil 
Roadmap.ScanResults = {}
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
local function IsWorldQuestZone(zoneKey, meta)
    if meta.dungeon then return false end
    return meta.world or (string.sub(zoneKey, -7) == " Quests")
end

-- Whether an item passes the source checkboxes (world quest rows are checked per zone).
local function ItemSourceAllowed(zoneKey, meta, info)
    if not meta or IsWorldQuestZone(zoneKey, meta) or zoneKey == "Geras_Badges" then return true end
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

            local levelMatch = (not Roadmap.UseLevelFilter) or (meta.min >= minLvl and meta.min <= maxLvl)
            local phaseMatch = Roadmap.IsEra or (not meta.phase) or (meta.phase <= Roadmap:GetContentPhase())

            local src = Roadmap:GetSources()
            local sourceMatch
            if isBadgeKey then sourceMatch = true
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
        if Roadmap.HasScanned or Roadmap.Scanning then
            Roadmap:AbortScan(); Roadmap.ZoneRankings = {}; Roadmap.HasScanned = false; Roadmap:UpdateSidebar()
        end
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

function Roadmap:InitContentPhaseDropDown(parent, anchorFrame)
    local phaseDrop = CreateFrame("Frame", "SGJ_RoadmapPhaseDropDown", parent, "UIDropDownMenuTemplate")
    phaseDrop:SetPoint("TOPLEFT", anchorFrame, "BOTTOMLEFT", 0, 5)
    UIDropDownMenu_SetWidth(phaseDrop, 150)
    local phases = {
        { val = 1, text = "P1: Kara / Gruul" },
        { val = 2, text = "P2: SSC / TK" },
        { val = 3, text = "P3: BT / Hyjal" },
        { val = 4, text = "P4: Zul'Aman" },
        { val = 5, text = "P5: Sunwell / MgT" },
    }
    UIDropDownMenu_Initialize(phaseDrop, function(self, level)
        local info = UIDropDownMenu_CreateInfo()
        for _, p in ipairs(phases) do
            info.text = L[p.text]; info.value = p.val
            info.checked = (Roadmap:GetContentPhase() == p.val)
            info.func = function()
                if not SGJ_Settings then SGJ_Settings = {} end
                SGJ_Settings.ContentPhase = p.val
                UIDropDownMenu_SetText(phaseDrop, string.format(L["Phase: %s"], L[p.text]))
                Roadmap.ZoneRankings = {}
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
    UIDropDownMenu_SetText(phaseDrop, label)
    parent.PhaseDropDown = phaseDrop
end

-- Layout: scan settings (left) | character and gear slots (centre) | dungeon leaderboard (right)
local LEFT_W, RIGHT_W = 190, 210
local SLOT_SIZE, SLOT_TOP, SLOT_STEP = 37, -56, 54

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

function Roadmap.InitView(parent)
    local f = CreateFrame("Frame", "SGJ_RoadmapFrame", parent)
    f:SetAllPoints(); f:Hide()

    -- ==========================================
    -- COLUMNS
    -- ==========================================
    f.LeftCol = CreateFrame("Frame", nil, f)
    f.LeftCol:SetPoint("TOPLEFT"); f.LeftCol:SetPoint("BOTTOMLEFT"); f.LeftCol:SetWidth(LEFT_W)
    f.RightCol = CreateFrame("Frame", nil, f)
    f.RightCol:SetPoint("TOPRIGHT"); f.RightCol:SetPoint("BOTTOMRIGHT"); f.RightCol:SetWidth(RIGHT_W)
    f.Center = CreateFrame("Frame", nil, f)
    f.Center:SetPoint("TOPLEFT", f.LeftCol, "TOPRIGHT"); f.Center:SetPoint("BOTTOMRIGHT", f.RightCol, "BOTTOMLEFT")

    for _, col in ipairs({ f.LeftCol, f.RightCol }) do
        local shade = col:CreateTexture(nil, "BACKGROUND"); shade:SetAllPoints(); shade:SetColorTexture(TC("Panel", 0, 0, 0, 0.25))
    end
    local function Divider(col, side)
        local t = col:CreateTexture(nil, "BORDER"); t:SetColorTexture(TC("Edge", 1, 1, 1, 0.08)); t:SetWidth(1)
        t:SetPoint("TOP" .. side, 0, 0); t:SetPoint("BOTTOM" .. side, 0, 0)
    end
    Divider(f.LeftCol, "RIGHT"); Divider(f.RightCol, "LEFT")

    -- ==========================================
    -- CENTRE: CHARACTER MODEL
    -- ==========================================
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
        f.Model = CreateFrame("DressUpModel", "SGJ_RoadmapModel", f.Center, "ModelWithControlsTemplate")
        f.Model:SetPoint("TOPLEFT", f.Center, "TOPLEFT", SLOT_SIZE + 10, -50)
        f.Model:SetPoint("BOTTOMRIGHT", f.Center, "BOTTOMRIGHT", -(SLOT_SIZE + 10), 80)
        f.Model:SetUnit("player")
        -- Old positional SetLight signature: newer clients reject it, so it must not
        -- abort the rest of the model setup.
        pcall(f.Model.SetLight, f.Model, true, false, 0, 0, 0, 1.0, 1.0, 1.0, 1.0)
        -- Stay in the window's strata (it's HIGH): a BACKGROUND model is drawn behind
        -- the whole window. Just above the centre panel so the slot buttons stay on top.
        f.Model:SetFrameLevel(f.Center:GetFrameLevel() + 1)
        f.Model:SetScript("OnMouseWheel", ZoomModel)
        f.Model:SetScript("OnMouseDown", function(self, button) if button == "LeftButton" then self.isRotating = true; local x, y = GetCursorPosition(); self.prevX = x; self:SetScript("OnUpdate", function(self) if self.isRotating then local cx, cy = GetCursorPosition(); self:SetFacing(self:GetFacing() + ((cx - self.prevX) * 0.01)); self.prevX = cx end end) elseif button == "RightButton" then self:Undress(); self:SetUnit("player"); ResetZoom(self) end end)
        f.Model:SetScript("OnMouseUp", function(self) self.isRotating = false; self:SetScript("OnUpdate", nil) end)
    end)

    if not modelSuccess or not f.Model then
        f.Bg = f.Center:CreateTexture(nil, "BACKGROUND")
        f.Bg:SetPoint("TOPLEFT", f.Center, "TOPLEFT", SLOT_SIZE + 10, -50)
        f.Bg:SetPoint("BOTTOMRIGHT", f.Center, "BOTTOMRIGHT", -(SLOT_SIZE + 10), 80)
        f.Bg:SetTexture("Interface\\DressUpFrame\\DressUpBackground-Mage"); f.Bg:SetVertexColor(0.4, 0.4, 0.4)
    end

    f.Title = f.Center:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.Title:SetPoint("TOP", 0, -10); f.Title:SetText(L["Upgrade Roadmap"]); f.Title:SetTextColor(1, 0.82, 0)
    -- Centred title: the underline spans the text, centred under it
    Heading(f.Title, "Gold", f.Title:GetStringWidth())
    if f.Title.Underline then f.Title.Underline:SetWidth(f.Title:GetStringWidth()); f.Title.Underline:ClearAllPoints(); f.Title.Underline:SetPoint("TOP", f.Title, "BOTTOM", 0, -4) end

    f.Summary = f.Center:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.Summary:SetPoint("TOP", f.Title, "BOTTOM", 0, f.Title.Underline and -9 or -4); f.Summary:SetWidth(LEFT_W + 80); f.Summary:SetWordWrap(false)

    -- Quest list: replaces the character model while a quest zone is open.
    local qp = CreateFrame("Frame", nil, f.Center)
    qp:SetPoint("TOPLEFT", f.Center, "TOPLEFT", SLOT_SIZE + 14, -50)
    qp:SetPoint("BOTTOMRIGHT", f.Center, "BOTTOMRIGHT", -(SLOT_SIZE + 14), 80)
    qp:SetFrameLevel(f.Center:GetFrameLevel() + 2)
    qp.Head = qp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    -- Stops short of the Character button at the top right.
    qp.Head:SetPoint("TOPLEFT", 0, 0); qp.Head:SetPoint("RIGHT", qp, "RIGHT", -90, 0)
    qp.Head:SetJustifyH("LEFT"); qp.Head:SetWordWrap(false); qp.Head:SetTextColor(TC("Muted", 0.7, 0.7, 0.7))
    qp.Foot = qp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qp.Foot:SetPoint("BOTTOMLEFT", 0, 0); qp.Foot:SetPoint("RIGHT", qp, "RIGHT", 0, 0)
    qp.Foot:SetJustifyH("LEFT"); qp.Foot:SetTextColor(TC("Muted", 0.5, 0.5, 0.5))
    qp.Scroll = CreateFrame("ScrollFrame", nil, qp, "UIPanelScrollFrameTemplate")
    qp.Scroll:SetPoint("TOPLEFT", 0, -18); qp.Scroll:SetPoint("BOTTOMRIGHT", -24, 16)
    qp.Child = CreateFrame("Frame", nil, qp.Scroll); qp.Child:SetSize(200, 10)
    qp.Scroll:SetScrollChild(qp.Child)
    qp.Scroll:SetScript("OnSizeChanged", function(self, w) if w and w > 50 then qp.Child:SetWidth(w) end end)
    qp.Rows = {}
    qp:Hide()
    f.QuestPanel = qp

    -- Quests / Character: while a quest zone is open, switch between its quest list and
    -- the character model (with the upgrades tried on). Shown only for quest zones.
    local viewBtn = CreateFrame("Button", nil, f.Center, "UIPanelButtonTemplate")
    viewBtn:SetSize(84, 20)
    viewBtn:SetPoint("TOPRIGHT", f.Center, "TOPRIGHT", -(SLOT_SIZE + 14), -46)
    viewBtn:SetFrameLevel(f.Center:GetFrameLevel() + 5)
    local vfs = viewBtn:GetFontString(); if vfs then vfs:SetFontObject("GameFontHighlightSmall") end
    viewBtn:SetScript("OnClick", function()
        Roadmap.ShowCharacter = not Roadmap.ShowCharacter
        Roadmap:RefreshQuestPanel()
    end)
    viewBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(Roadmap.ShowCharacter and L["Show this zone's quests"] or L["Show your character with these upgrades"], 1, 1, 1)
        GameTooltip:Show()
    end)
    viewBtn:SetScript("OnLeave", GameTooltip_Hide)
    viewBtn:Hide()
    f.ViewToggle = viewBtn

    -- Zone Quests: opens the small list of quests you can pick up where you stand.
    if Roadmap.ToggleZoneQuests then
        local zqBtn = CreateFrame("Button", nil, f.Center, "UIPanelButtonTemplate")
        zqBtn:SetSize(96, 20)
        zqBtn:SetPoint("TOPLEFT", f.Center, "TOPLEFT", SLOT_SIZE + 14, -46)
        zqBtn:SetFrameLevel(f.Center:GetFrameLevel() + 5)
        local zfs = zqBtn:GetFontString(); if zfs then zfs:SetFontObject("GameFontHighlightSmall") end
        zqBtn:SetText(L["Zone Quests"])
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

    f.HelpText = f.Center:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.HelpText:SetPoint("BOTTOM", 0, 12)
    f.HelpText:SetText(L["Click a slot: upgrades  |  Right-click: ignore"])
    f.HelpText:SetTextColor(TC("Muted", 0.5, 0.5, 0.5))

    -- ==========================================
    -- LEFT: SCAN SETTINGS (top to bottom in the order you use them)
    -- ==========================================
    local LC = f.LeftCol
    local header = LC:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("TOPLEFT", 12, -12); header:SetText(L["Scan Settings"])
    Heading(header, "Gold", LEFT_W - 24)

    -- 1. Mode (clear of the heading's underline)
    local modeDropDown = CreateFrame("Frame", "SGJ_RoadmapModeDropDown", LC, "UIDropDownMenuTemplate")
    modeDropDown:SetPoint("TOPLEFT", LC, "TOPLEFT", -6, header.Underline and -35 or -30)
    UIDropDownMenu_SetWidth(modeDropDown, 150)
    UIDropDownMenu_Initialize(modeDropDown, function(self, level)
        local info = UIDropDownMenu_CreateInfo()
        local modes = {"PvE", "PvP"}
        for _, mode in ipairs(modes) do
            info.text = string.format(L["%s Weights"], L[mode])
            info.value = mode
            info.checked = (Roadmap.GameMode == mode)
            info.func = function()
                Roadmap.GameMode = mode
                UIDropDownMenu_SetText(modeDropDown, string.format(L["Mode: %s"], L[mode]))
                print(string.format(L["SGJ Roadmap: Switched to %s stat weights. Recalculating..."], L[mode]))
                if Roadmap.PerformSmartScan then
                    Roadmap:PerformSmartScan()
                end
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)
    UIDropDownMenu_SetText(modeDropDown, string.format(L["Mode: %s"], L["PvE"]))
    f.ModeDropDown = modeDropDown

    -- 2. Profile
    local dropDown = CreateFrame("Frame", "SGJ_RoadmapProfileDropDown", LC, "UIDropDownMenuTemplate")
    dropDown:SetPoint("TOPLEFT", modeDropDown, "BOTTOMLEFT", 0, 5)
    UIDropDownMenu_SetWidth(dropDown, 150)
    UIDropDownMenu_Initialize(dropDown, function(self, level) Roadmap:InitDropDownMenu(self, level) end)
    f.ProfileDropDown = dropDown

    -- 3. Focus
    local statDropDown = CreateFrame("Frame", "SGJ_RoadmapStatDropDown", LC, "UIDropDownMenuTemplate")
    statDropDown:SetPoint("TOPLEFT", dropDown, "BOTTOMLEFT", 0, 5)
    UIDropDownMenu_SetWidth(statDropDown, 150)
    UIDropDownMenu_Initialize(statDropDown, function(self, level) Roadmap:InitStatDropDownMenu(self, level) end)
    UIDropDownMenu_SetText(statDropDown, string.format(L["Focus: %s"], L["None (Default)"]))
    f.StatDropDown = statDropDown

    -- 4. Content phase (TBC)
    local lastDrop = statDropDown
    if not Roadmap.IsEra and (MSC.IsTBC or Roadmap.IsTBC) then
        Roadmap:InitContentPhaseDropDown(LC, statDropDown)
        lastDrop = LC.PhaseDropDown
    end

    -- 5. Level range
    local levelRange
    local lvlCheck = MakeCheck(LC, "SGJ_RoadmapLevelFilter", L["Filter by Level"], Roadmap.UseLevelFilter, function(self)
        Roadmap.UseLevelFilter = self:GetChecked(); levelRange:ClearResults(); levelRange:Refresh()
    end)
    lvlCheck:SetPoint("TOPLEFT", lastDrop, "BOTTOMLEFT", 16, -4)
    levelRange = Roadmap:CreateLevelRangeSlider(LC, LEFT_W - 24)
    levelRange:SetPoint("TOPLEFT", lvlCheck, "BOTTOMLEFT", 2, -2)

    -- 6. Toggles
    local chainCheck = MakeCheck(LC, "SGJ_RoadmapChainCheck", L["Chain Mode"], Roadmap.ChainMode, function(self)
        Roadmap.ChainMode = self:GetChecked()
        if Roadmap.ChainMode then Roadmap:InitializeVirtualGear(); print(L["SGJ: Chain Mode ON. Click dungeons to build your set."]) else print(L["SGJ: Chain Mode OFF."]) end
    end)
    chainCheck:SetPoint("TOPLEFT", levelRange, "BOTTOMLEFT", -2, -4)
    AddTooltip(chainCheck, L["Chain Mode"], L["If enabled, clicking a dungeon 'equips' the upgrades virtually."], L["|cff00ff00The next dungeon will compare against this new virtual set.|r"])

    -- Sources: what a scan includes (saved between sessions)
    local function SourcesChanged() Roadmap:AbortScan(); Roadmap.ZoneRankings = {}; Roadmap.HasScanned = false; Roadmap:UpdateSidebar(); levelRange:Refresh() end
    local src = Roadmap:GetSources()
    local lootCheck = MakeCheck(LC, "SGJ_RoadmapLootCheck", L["Dungeon Loot"], src.dungeonLoot, function(self)
        Roadmap:SetSource("dungeonLoot", self:GetChecked()); SourcesChanged()
    end)
    lootCheck:SetPoint("TOPLEFT", chainCheck, "BOTTOMLEFT", 0, 2)
    AddTooltip(lootCheck, L["Dungeon Loot"], L["Include items that drop from dungeon bosses and trash."])

    local dqCheck = MakeCheck(LC, "SGJ_RoadmapDungeonQuestCheck", L["Dungeon Quests"], src.dungeonQuests, function(self)
        Roadmap:SetSource("dungeonQuests", self:GetChecked()); SourcesChanged()
    end)
    dqCheck:SetPoint("TOPLEFT", lootCheck, "BOTTOMLEFT", 0, 2)
    AddTooltip(dqCheck, L["Dungeon Quests"], L["Include rewards from quests for a dungeon or raid."], L["Listed in that dungeon's row, marked \"Quest:\"."])

    local wqCheck = MakeCheck(LC, "SGJ_RoadmapWorldQuestCheck", L["World Quests"], src.worldQuests, function(self)
        Roadmap:SetSource("worldQuests", self:GetChecked()); SourcesChanged()
    end)
    wqCheck:SetPoint("TOPLEFT", dqCheck, "BOTTOMLEFT", 0, 2)
    AddTooltip(wqCheck, L["World Quests"], L["Include rewards from quests out in the world."], L["Each zone has its own \"Quests\" row in the leaderboard."])

    local pvpCheck = MakeCheck(LC, "SGJ_RoadmapPvPQuestCheck", L["PvP Quests"], src.pvpQuests, function(self)
        Roadmap:SetSource("pvpQuests", self:GetChecked()); SourcesChanged()
    end)
    pvpCheck:SetPoint("TOPLEFT", wqCheck, "BOTTOMLEFT", 0, 2)
    AddTooltip(pvpCheck, L["PvP Quests"], L["Include rewards from battleground quests (Alterac Valley)."], L["Off by default: most of these need many battleground games."])
    local lastToggle = pvpCheck

    if Roadmap.IsEra then
        -- Classic Era layout: No Heroic or Badge systems
        Roadmap.ShowHeroic = false
        Roadmap.ShowBadges = false
    else
        -- TBC layout: normal/heroic and badge vendor toggles
        local function ClearRankings() Roadmap:AbortScan(); Roadmap.ZoneRankings = {}; Roadmap.HasScanned = false; Roadmap:UpdateSidebar(); levelRange:Refresh() end

        local heroicCheck = MakeCheck(LC, "SGJ_RoadmapHeroicCheck", L["Heroic Only"], Roadmap.ShowHeroic, function(self)
            Roadmap.ShowHeroic = self:GetChecked(); ClearRankings()
        end)
        heroicCheck:SetPoint("TOPLEFT", lastToggle, "BOTTOMLEFT", 0, 2)

        local badgeCheck = MakeCheck(LC, "SGJ_RoadmapBadgeCheck", L["Include Badges"], Roadmap.ShowBadges, function(self)
            Roadmap.ShowBadges = self:GetChecked(); ClearRankings()
        end)
        badgeCheck:SetPoint("TOPLEFT", heroicCheck, "BOTTOMLEFT", 0, 2)

        local effCheck = MakeCheck(LC, "SGJ_RoadmapEffCheck", L["Sort by Efficiency"], Roadmap.SortByEfficiency, function(self)
            Roadmap.SortByEfficiency = self:GetChecked(); if Roadmap.SelectedZone == "Geras_Badges" then Roadmap:PerformSmartScan() end
        end)
        effCheck:SetPoint("TOPLEFT", badgeCheck, "BOTTOMLEFT", 0, 2)
        AddTooltip(effCheck, L["Badge Efficiency"], L["Sorts badge items by Score gained per Badge spent."])
    end

    -- 7. Actions (pinned to the bottom of the column)
    local resetBtn = CreateFrame("Button", nil, LC, "UIPanelButtonTemplate"); resetBtn:SetSize((LEFT_W - 29) / 2, 24)
    resetBtn:SetPoint("BOTTOMLEFT", 12, 14); resetBtn:SetText(L["Reset"])
    resetBtn:SetScript("OnClick", function() Roadmap:ResetVirtualGear(); Roadmap.ScanResults = {}; Roadmap.SelectedZone = nil; Roadmap.ChainTaken = nil; Roadmap.QuestPanelData = nil; Roadmap:RefreshUI(); print(L["SGJ: Roadmap & Chain Mode Hard Reset."]) end)
    AddTooltip(resetBtn, L["Reset All"], L["Clears chain progress and resets to current gear."])

    local exportBtn = CreateFrame("Button", nil, LC, "UIPanelButtonTemplate"); exportBtn:SetSize((LEFT_W - 29) / 2, 24)
    exportBtn:SetPoint("LEFT", resetBtn, "RIGHT", 5, 0); exportBtn:SetText(L["Export"])
    exportBtn:SetScript("OnClick", function() Roadmap:ShowExportPopup() end)
    AddTooltip(exportBtn, L["Export to Lab"], L["Copy current set to clipboard for use in The Lab."])

    local smartBtn = CreateFrame("Button", nil, LC, "UIPanelButtonTemplate"); smartBtn:SetSize(LEFT_W - 24, 30)
    smartBtn:SetPoint("BOTTOMLEFT", resetBtn, "TOPLEFT", 0, 6)
    smartBtn:SetText(L["Calculate Roadmap"])
    smartBtn:SetScript("OnClick", function() Roadmap:PerformSmartScan() end)
    smartBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(L["Calculate Roadmap"])
        GameTooltip:AddLine(L["Scans all dungeons to find upgrades."], 1, 1, 1)
        if Roadmap.UseLevelFilter then local lo, hi = Roadmap:GetLevelRange(); GameTooltip:AddLine(string.format(L["Dungeon levels: %d - %d"], lo, hi), 1, 0.82, 0)
        else GameTooltip:AddLine(L["Level filter: off"], 0.6, 0.6, 0.6) end
        GameTooltip:Show()
    end)
    smartBtn:SetScript("OnLeave", GameTooltip_Hide)

    -- ==========================================
    -- CENTRE: GEAR SLOTS (7 left, 7 right, weapons under the feet)
    -- ==========================================
    local _, playerClass = UnitClass("player")
    -- Classic clients only ship the generic Relic slot art (no Libram/Totem/Idol/Sigil textures)
    local relicTexture = "Relic"

    f.Slots = {}
    for _, s in ipairs(SLOTS) do
        local btn = CreateFrame("Button", nil, f.Center, nil); btn:SetSize(SLOT_SIZE, SLOT_SIZE)
        if s.col == "L" then btn:SetPoint("TOPLEFT", f.Center, "TOPLEFT", 6, SLOT_TOP - (s.row - 1) * SLOT_STEP)
        elseif s.col == "R" then btn:SetPoint("TOPRIGHT", f.Center, "TOPRIGHT", -6, SLOT_TOP - (s.row - 1) * SLOT_STEP)
        else btn:SetPoint("BOTTOM", f.Center, "BOTTOM", (s.row - 2) * (SLOT_SIZE + 6), 34) end
        btn:SetFrameStrata("HIGH"); btn:SetFrameLevel(100)
        local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -1); bg:SetAllPoints()
        local texName = s.texture
        if s.id == 18 and (playerClass == "SHAMAN" or playerClass == "PALADIN" or playerClass == "DRUID" or playerClass == "DEATHKNIGHT") then texName = relicTexture end
        bg:SetTexture("Interface\\Paperdoll\\UI-PaperDoll-Slot-" .. texName); btn.Background = bg
        local up = btn:CreateTexture(nil, "OVERLAY"); up:SetSize(24, 24); up:SetPoint("CENTER", 0, 0); up:SetTexture("Interface\\AddOns\\SharpiesGearJudge\\Textures\\Upgrade.png"); up:Hide(); btn.UpgradeIcon = up
        local ag = up:CreateAnimationGroup(); local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0.5); a1:SetToAlpha(1.0); a1:SetDuration(0.8); a1:SetSmoothing("IN_OUT"); a1:SetOrder(1); local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(1.0); a2:SetToAlpha(0.5); a2:SetDuration(0.8); a2:SetSmoothing("IN_OUT"); a2:SetOrder(2); ag:SetLooping("REPEAT"); btn.Anim = ag
        btn.SlotID = s.id; btn.SlotName = s.name
        btn:RegisterForClicks("AnyUp")
        btn:SetScript("OnClick", function(self, button)
            if button == "RightButton" then
                -- Toggle the ignore status
                Roadmap.IgnoredSlots[self.SlotID] = not Roadmap.IgnoredSlots[self.SlotID]
                if Roadmap.IgnoredSlots[self.SlotID] then
                    self.icon:SetVertexColor(0.3, 0.3, 0.3)
                    print(string.format(L["SGJ: Ignoring %s."], L[self.SlotName]))
                else
                    self.icon:SetVertexColor(1, 1, 1)
                    print(string.format(L["SGJ: Tracking %s."], L[self.SlotName]))
                end
                Roadmap:RefreshUI()
            else
                Roadmap.OnSlotClick(self)
            end
        end)
        btn:SetScript("OnEnter", function(self) Roadmap.OnSlotEnter(self) end)
        btn:SetScript("OnLeave", GameTooltip_Hide)

        f.Slots[s.id] = btn
    end

    -- ==========================================
    -- RIGHT: DUNGEON LEADERBOARD
    -- ==========================================
    Roadmap:InitSidebar(f.RightCol)

    f.ProgressBar = CreateFrame("StatusBar", nil, f.RightCol)
    if SGJ.Theme then
        -- Thin flat bar: accent gradient on a faint track
        local a = SGJ.Theme.Accent
        f.ProgressBar:SetSize(RIGHT_W - 24, 3)
        f.ProgressBar:SetPoint("TOP", 0, -50)
        f.ProgressBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        f.ProgressBar:GetStatusBarTexture():SetGradient("HORIZONTAL", CreateColor(a[1] * 0.4, a[2] * 0.4, a[3] * 0.4, 1), CreateColor(a[1], a[2], a[3], 1))
        f.ProgressBar:SetMinMaxValues(0, 100); f.ProgressBar:SetValue(0); f.ProgressBar:Hide()
        f.ProgressBar.Bg = f.ProgressBar:CreateTexture(nil, "BACKGROUND"); f.ProgressBar.Bg:SetAllPoints(true); f.ProgressBar.Bg:SetColorTexture(1, 1, 1, 0.06)
    else
        f.ProgressBar:SetSize(RIGHT_W - 24, 12)
        f.ProgressBar:SetPoint("TOP", 0, -46)
        f.ProgressBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        f.ProgressBar:GetStatusBarTexture():SetHorizTile(false)
        f.ProgressBar:SetMinMaxValues(0, 100); f.ProgressBar:SetValue(0); f.ProgressBar:SetStatusBarColor(0, 1, 0); f.ProgressBar:Hide()
        f.ProgressBar.Bg = f.ProgressBar:CreateTexture(nil, "BACKGROUND"); f.ProgressBar.Bg:SetAllPoints(true); f.ProgressBar.Bg:SetColorTexture(0.2, 0.2, 0.2, 0.6)
    end

    f:SetScript("OnShow", function()
        if f.Model then f.Model:SetUnit("player") end
        Roadmap:RefreshProfileDisplay() -- Updates the DropDown Text
        Roadmap:InitializeVirtualGear()
        levelRange:Refresh()
        Roadmap:RefreshUI()
    end)
    -- The slot popup belongs to this view: close it with the view.
    f:HookScript("OnHide", function()
        if Roadmap.Popup then Roadmap.Popup:Hide() end
    end)

    SGJ.ViewRoadmap = f
end

-- =============================================================
-- 3.5 THE ROADMAP SIDEBAR & PROFILE HELPERS
-- =============================================================
function Roadmap:InitSidebar(parent)
    local sb = CreateFrame("Frame", nil, parent)
    sb:SetAllPoints(parent)

    -- Dungeons | Quests: the leaderboard ranks one kind at a time (remembered).
    Roadmap.LeaderTab = (SharpiesGearJudgeDB and SharpiesGearJudgeDB.RoadmapTab) or "dungeons"
    local tabs = {}
    local tabW = math.floor((parent:GetWidth() - 28) / 2)
    for i, t in ipairs({ { key = "dungeons", label = "Dungeons" }, { key = "quests", label = "Quests" } }) do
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
    sub:SetPoint("TOP", 0, -37)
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

function Roadmap:UpdateSidebar()
    if not Roadmap.Sidebar then return end
    local all = Roadmap.ZoneRankings or {}
    local content = Roadmap.Sidebar.Content
    local questTab = (Roadmap.LeaderTab == "quests")

    for _, r in ipairs(Roadmap.Sidebar.Rows) do r:Hide() end

    -- Tabs: the chosen one lit gold, each with how many rows it holds.
    local nQ, nD = 0, 0
    for _, e in ipairs(all) do
        if e.score >= 1 then if IsQuestTabRow(e.key) then nQ = nQ + 1 else nD = nD + 1 end end
    end
    -- After a scan, an empty tab gives way to the other one when that has results.
    if Roadmap.HasScanned and not Roadmap.Scanning then
        if questTab and nQ == 0 and nD > 0 then Roadmap.LeaderTab = "dungeons"; questTab = false
        elseif not questTab and nD == 0 and nQ > 0 then Roadmap.LeaderTab = "quests"; questTab = true end
    end
    for _, t in ipairs(Roadmap.Sidebar.Tabs or {}) do
        local on = (t.key == Roadmap.LeaderTab)
        local n = (t.key == "quests") and nQ or nD
        t.Text:SetText(L[t.label] .. ((Roadmap.HasScanned or n > 0) and (" (" .. n .. ")") or ""))
        if SGJ.Theme then
            -- Chosen tab: faint fill, accent border and text; the other muted on a flat panel
            local th = SGJ.Theme
            if on then t:SetBackdropColor(1, 1, 1, 0.06); t:SetBackdropBorderColor(th.Accent[1], th.Accent[2], th.Accent[3], 0.6); t.Text:SetTextColor(unpack(th.Accent))
            else t:SetBackdropColor(unpack(th.Panel)); t:SetBackdropBorderColor(unpack(th.Edge)); t.Text:SetTextColor(unpack(th.Muted)) end
        elseif on then t:SetBackdropColor(0.30, 0.22, 0.05, 0.85); t:SetBackdropBorderColor(1, 0.82, 0, 0.9)
        else t:SetBackdropColor(0.08, 0.08, 0.08, 0.85); t:SetBackdropBorderColor(1, 1, 1, 0.12) end
    end
    if Roadmap.Sidebar.Sub then
        Roadmap.Sidebar.Sub:SetText(questTab and L["Click a zone for its quests"] or L["Click a dungeon for its loot"])
    end

    local list = {}
    for _, e in ipairs(all) do
        if IsQuestTabRow(e.key) == questTab then table.insert(list, e) end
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
                
                print(string.format(L["SGJ: Viewing %s..."], self.ZoneName or L["Zone"]))
                
                Roadmap.SelectedZone = self.ZoneKey
                Roadmap.ScanResults = {}; 
                Roadmap:ScanZoneData(Roadmap.SelectedZone, Roadmap.UseLevelFilter); 
                Roadmap:FinalizeScan()
                
                if Roadmap.ChainMode then
                    -- The rescan below compares this zone against a set that now holds its
                    -- rewards, so its quest list would come back empty: keep this one, and
                    -- mark the rewards that went into the chain set.
                    local qd = Roadmap.QuestPanelData
                    if qd and qd.zone == Roadmap.SelectedZone then
                        Roadmap.ChainTaken = { zone = qd.zone, rows = qd.rows }
                    else
                        Roadmap.ChainTaken = nil
                    end
                    Roadmap:ApplyBestUpgradesToVirtual()
                    if Roadmap.ChainTaken then
                        local inSet = {}
                        for _, link in pairs(Roadmap.VirtualGear) do if link then inSet[link] = true end end
                        for _, q in ipairs(Roadmap.ChainTaken.rows) do q.addedToChain = inSet[q.link] or false end
                    end
                    print(L["SGJ Chain: Virtual Gear Updated. Recalculating..."])
                    -- [ADD THIS] Automatically trigger the recalculation for the sidebar
                    Roadmap:PerformSmartScan() 
                end
                
                Roadmap:RefreshUI()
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
        elseif questTab and not Roadmap:GetSources().worldQuests then msg = L["World Quests is off in Scan Settings."]
        elseif Roadmap.ChainMode then
            -- Chaining zones fills the set: nothing left in range beats it.
            msg = L["Your chain set already has the best upgrades in this level range. Raise the level range, or press Reset to start over."]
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
                UIDropDownMenu_SetText(SGJ.ViewRoadmap.StatDropDown, string.format(L["Focus: %s"], L[stat.name]))
            end
            print(string.format(L["SGJ Roadmap: Stat Focus set to %s. Click Calculate!"], L[stat.name]))
        end
        UIDropDownMenu_AddButton(info, level)
    end
end

function Roadmap:RefreshProfileDisplay()
    local dd = SGJ.ViewRoadmap.ProfileDropDown
    if not dd then return end
    
    if Roadmap.OverrideSpec then
        UIDropDownMenu_SetText(dd, string.format(L["Profile: %s"], Roadmap:GetPrettyName(Roadmap.OverrideSpec)))
    else
        local _, name = SGJ.GetCurrentWeights()
        UIDropDownMenu_SetText(dd, string.format(L["Profile: %s (Auto)"], Roadmap:GetPrettyName(name)))
    end
end

function Roadmap:InitializeVirtualGear()
    if not next(Roadmap.VirtualGear) then
        for i=1, 18 do Roadmap.VirtualGear[i] = GetInventoryItemLink("player", i) end
    end
    Roadmap:UpdateRealGearCache()
end

function Roadmap:UpdateRealGearCache()
    local realGear = {}
    for i=1, 18 do realGear[i] = GetInventoryItemLink("player", i) end
    local weights = Roadmap:GetActiveProfile()
    local _, stats = SGJ:GetTotalCharacterScore(realGear, weights)
    Roadmap.RealGearStats = stats or {}
end

function Roadmap:ResetVirtualGear()
    Roadmap.VirtualGear = {}
    for i=1, 18 do 
        Roadmap.VirtualGear[i] = GetInventoryItemLink("player", i) 
    end
    Roadmap:UpdateRealGearCache()
    Roadmap:RefreshUI()
end

function Roadmap:GetBaselineItem(slotID)
    if Roadmap.ChainMode then return Roadmap.VirtualGear[slotID] end
    return GetInventoryItemLink("player", slotID)
end

function Roadmap:ApplyBestUpgradesToVirtual()
    for slotID, list in pairs(Roadmap.ScanResults) do
        local idx = Roadmap.BestIndices[slotID] or 1
        if idx > 0 and list[idx] and not Roadmap.IgnoredSlots[slotID] then
            local bestItem = list[idx]
            
            if bestItem.gain > 0 then
                local targetSlot = slotID
                local partners = { [11]=12, [12]=11, [13]=14, [14]=13 }
                local partnerSlot = partners[slotID]

                if partnerSlot then
                    local currentInPartner = Roadmap.VirtualGear[partnerSlot]
                    local currentInSelf = Roadmap.VirtualGear[slotID]
                    
                    -- 1. Check for Unique Conflicts
                    local isNewUnique = Roadmap:IsUnique(bestItem.link)
                    local isPartnerSame = false
                    if currentInPartner then
                        local newID = tonumber(bestItem.link:match("item:(%d+)"))
                        local partnerID = tonumber(currentInPartner:match("item:(%d+)"))
                        if newID == partnerID then isPartnerSame = true end
                    end

                    -- 2. Deployment Logic
                    if isNewUnique and isPartnerSame then
                        -- Do nothing. You already have this unique ring in the other slot.
                        targetSlot = nil 
                    elseif currentInSelf and not currentInPartner then
                        -- If our current slot is full but the other is empty, move there
                        targetSlot = partnerSlot
                    elseif currentInSelf and currentInPartner then
                        -- Both slots full: Replace the one that results in the smaller gain
                        -- (In this case, we default to the simulated slotID)
                        targetSlot = slotID
                    end
                end

                if targetSlot then
                    Roadmap.VirtualGear[targetSlot] = bestItem.link
                    
                    -- Handle Weapon Logic
                    if bestItem.pair then
                        local partnerSlot = (slotID == 16) and 17 or 16
                        Roadmap.VirtualGear[partnerSlot] = bestItem.pair
                    end
                    
                    local _,_,_,_,_,_,_,_,loc = GetItemInfo(bestItem.link)
                    if slotID == 16 and loc == "INVTYPE_2HWEAPON" then
                        Roadmap.VirtualGear[17] = nil
                    end
                end
            end
        end
    end
end

function Roadmap:SaveHistory() if SharpiesGearJudgeDB then SharpiesGearJudgeDB.RoadmapData = Roadmap.ScanResults end end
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
local function ComputeCapRules(specName)
    local caps = { spec = specName, rules = {} }
    local _, playerClass = UnitClass("player")
    local safetyCaps = SGJ.SAFETY_CAPS or {}
    if safetyCaps[playerClass] then
        for _, rule in ipairs(safetyCaps[playerClass]) do
            if rule.stat == "DEFENSE_FLOOR" then
                -- Same floor the tooltips use (Era: level x 5 + 140; Forever: the raid target).
                local b, m = 0, 0; if type(UnitDefense) == "function" then b, m = UnitDefense("player") end
                local currentVal = (tonumber(b) or 0) + (tonumber(m) or 0)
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
    if not (caps and caps.spec == specName) then caps = ComputeCapRules(specName) end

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

-- Inside the scan coroutine, yield once this frame's time budget is used up.
-- Direct calls (sidebar click) run on the main thread and never yield.
local function ScanSliceCheck()
    local co = Roadmap.ScanCo
    if co and coroutine.running() == co and debugprofilestop() - scanSliceStart > SCAN_SLICE_MS then
        coroutine.yield()
    end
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

local function CountMissing(ids)
    local n = 0
    for _, id in ipairs(ids) do
        if not GetItemInfo(id) then n = n + 1 end
    end
    return n
end

-- Stops a running scan so a new one never runs alongside it.
function Roadmap:CancelScan()
    if Roadmap.ScanTicker then Roadmap.ScanTicker:Cancel() end
    Roadmap.ScanTicker = nil
    Roadmap.ScanCo = nil
end

-- A scan setting changed while scanning: stop and drop the half-built leaderboard.
function Roadmap:AbortScan()
    if not (Roadmap.ScanCo or Roadmap.Scanning) then return end
    Roadmap:CancelScan()
    Roadmap.Scanning = false
    Roadmap.CapCache = nil
    if SGJ.ViewRoadmap and SGJ.ViewRoadmap.ProgressBar then SGJ.ViewRoadmap.ProgressBar:Hide() end
end

function Roadmap:PerformSmartScan()
    local weights, specName = Roadmap:GetActiveProfile()
    if not weights then print(L["SGJ: No Stat Profile Found!"]); return end
    Roadmap:CancelScan()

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

    -- Request every item first so uncached items aren't silently skipped.
    local ids, seen = {}, {}
    for _, zData in ipairs(zonesToScan) do
        local lootTable = ZoneLootTable(zData.key)
        if lootTable then
            for itemID in pairs(lootTable) do
                if not seen[itemID] then seen[itemID] = true; ids[#ids + 1] = itemID end
            end
        end
    end
    local pending = RequestItemData(ids)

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
        Roadmap:UpdateSidebar()
        if SGJ.ViewRoadmap.ProgressBar then SGJ.ViewRoadmap.ProgressBar:Hide() end
        print(string.format(L["SGJ: Checked %d dungeons. Leaderboard updated."], total))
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

    local _, playerClass = UnitClass("player")
    local playerFaction = UnitFactionGroup("player")
    local playerRace = select(2, UnitRace("player"))
    local currentPhase = Roadmap:GetContentPhase()
    -- A race starting zone (sidebar click included) shows nothing to other races
    local zoneMeta = ZONE_META[zoneKey]
    local raceBlocked = zoneMeta and zoneMeta.race and select(2, UnitRace("player")) ~= zoneMeta.race
    -- Quest zones ("<Zone> Quests" rows) also get a per-quest list, a set score and counts.
    local isQuestRow = zoneMeta and IsWorldQuestZone(zoneKey, zoneMeta) or false
    -- Holiday and profession rows list their quests at 60, but any level can do them.
    local questLevelExempt = HOLIDAY_ROWS[zoneKey] or ProfessionOfRow(zoneKey)
    local hiddenDone, hiddenOther, choiceTotal = {}, {}, {}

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
                         if equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND" then table.insert(candidates1H, link) end
                         if Roadmap:IsOffhandCandidate(link) then table.insert(candidatesOH, link) end
                         table.insert(itemsToSim, {id=itemID, link=link, loc=equipLoc, info=info})
                     end
                     
                 end
             else
                 if missOut then table.insert(missOut, itemID) end
                 if isSelected then table.insert(missingItems, itemID) end
             end
        end
        ScanSliceCheck()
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
    
    local slotEntries, questBest = {}, {}
    for _, data in ipairs(itemsToSim) do
        local defaultSlot = Roadmap:GetSlotFromLoc(data.loc)
        if defaultSlot then -- ignored slots are skipped per simulated slot (GetSimulationGains)
            -- Pass the baseStats into the simulator!
            local results = Roadmap:GetSimulationGains(data.link, defaultSlot, currentWeights, currentSpec, fillMH, fillOH, currentBaseGear, currentBaseScore, currentBaseStats)
            
            for slotID, res in pairs(results) do
                if res.gain > zoneTotalScore then zoneTotalScore = res.gain end 
                table.insert(zoneItems, { link=data.link, gain=res.gain, badgeCost=data.info.badgeCost, group=data.info.choice })
                if isQuestRow and res.gain > 0 then
                    table.insert(slotEntries, { slot = slotID, gain = res.gain, link = data.link, group = data.info.choice })
                    local qid = data.info.questID
                    if qid and (not questBest[qid] or res.gain > questBest[qid].gain) then
                        questBest[qid] = { questID = qid, gain = res.gain, link = data.link, info = data.info,
                            choices = data.info.choice and choiceTotal[data.info.choice] or nil }
                    end
                end

                if isSelected then
                    if not scanResults[slotID] then scanResults[slotID] = {} end
                    local src = data.info.source
                    if src and data.info.dungeonQuest then src = string.format(L["Quest: %s"], src) end
                    table.insert(scanResults[slotID], {
                        link = data.link, gain = res.gain, pair = res.pair,
                        boss = (src or L["Zone Drop"]) .. " (" .. ZoneDisplayName(ZONE_META[zoneKey] and ZONE_META[zoneKey].name or zoneKey) .. ")",
                        reqLevel = data.info.reqLevel,
                        badgeCost = data.info.badgeCost,
                        group = data.info.choice -- quest ID when this is one of a quest's choose-one rewards
                    })
                end
            end
        end
        ScanSliceCheck()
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
                 if SGJ.ViewRoadmap and SGJ.ViewRoadmap:IsShown() and Roadmap.SelectedZone then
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
-- Sharpie's Leveling Guide (optional): a click on a quest row starts its upgrade run, which walks the quest's
-- chain and goes back to the guide's chapter when the reward is handed in.
local function GuideAPI()
    local api = _G.SharpiesLevelingGuideAPI
    if type(api) == "table" and type(api.StartUpgradeRun) == "function" then return api end
end
function Roadmap.CanGuideQuest() return GuideAPI() ~= nil end
function Roadmap.GuideQuest(q)
    local api = GuideAPI()
    if not api or not q or not q.questID then return end
    local name = q.link and GetItemInfo(q.link) or (q.info and q.info.name)
    local itemID = q.link and tonumber(q.link:match("item:(%d+)"))
    api.StartUpgradeRun(q.questID, name, itemID)
    Roadmap:RefreshQuestPanel()
end

local function QuestRowTooltip(self)
    local q = self.Quest
    if not q then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(q.link)
    GameTooltip:AddLine(" ")
    local qi = SGJ.QuestInfo and SGJ.QuestInfo[q.questID]
    GameTooltip:AddLine(string.format(L["Quest: %s"], q.info.source or "?"), 1, 0.82, 0)
    if qi and qi.level then GameTooltip:AddLine(string.format(L["Quest level %d"], qi.level), 1, 1, 1) end
    if qi and qi.start then
        local where = qi.zone and L[qi.zone] or ""
        if qi.x then where = string.format("%s (%.0f, %.0f)", where, qi.x, qi.y) end
        GameTooltip:AddLine(string.format(L["Starts with %s, %s"], qi.start, where), 1, 1, 1, true)
    else
        local giver = Roadmap.QuestieGiver(q.questID)
        if giver then GameTooltip:AddLine(string.format(L["Starts with %s"], giver), 1, 1, 1, true) end
    end
    if qi and qi.steps then GameTooltip:AddLine(string.format(L["Step %d of a %d-quest chain"], qi.step, qi.steps), 0.7, 0.7, 0.7) end
    if not q.inLog then
        local first, steps = Roadmap.QuestiePrereqs(q.questID)
        if first then
            local fname = Roadmap.QuestieName(first) or ("#" .. first)
            local fgiver = Roadmap.QuestieGiver(first)
            GameTooltip:AddLine(steps == 1 and L["Needs 1 earlier quest first."] or string.format(L["Needs %d earlier quests first."], steps), 1, 0.5, 0.25, true)
            GameTooltip:AddLine(string.format(fgiver and L["Start with: %s (%s)"] or L["Start with: %s"], fname, fgiver), 1, 1, 1, true)
        end
        local faction, standing = Roadmap.QuestieRepShort(q.questID)
        if faction then GameTooltip:AddLine(string.format(L["Needs %s with %s."], standing, faction), 1, 0.5, 0.25, true) end
    end
    if q.choices and q.choices > 1 then GameTooltip:AddLine(string.format(L["Pick this one of the %d rewards."], q.choices), 0.4, 1, 0.4) end
    if Roadmap.CanGuideQuest() then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Click: Sharpie's Leveling Guide takes you through this quest and the ones before it."], 0.5, 0.8, 1, true)
    end
    GameTooltip:Show()
end

function Roadmap:RefreshQuestPanel()
    local f = SGJ.ViewRoadmap
    local qp = f and f.QuestPanel
    if not qp then return end
    local data = Roadmap.QuestPanelData
    -- Chain Mode: the zone just added to the chain set shows what it gave, not its
    -- (now empty) rescan.
    local taken = Roadmap.ChainMode and Roadmap.ChainTaken
    local chained = taken and taken.zone == Roadmap.SelectedZone
    if chained then data = { zone = taken.zone, rows = taken.rows, hiddenDone = 0, hiddenOther = 0 } end
    local isQuestZone = data and data.zone == Roadmap.SelectedZone
    -- The Character button swaps the list for the model; it's kept until switched back.
    local show = isQuestZone and not Roadmap.ShowCharacter
    if f.ViewToggle then
        f.ViewToggle:SetShown(isQuestZone and true or false)
        f.ViewToggle:SetText(Roadmap.ShowCharacter and L["Quests"] or L["Character"])
    end
    qp:SetShown(show and true or false)
    if f.Model then f.Model:SetShown(not show) end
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
                elseif self.Quest then Roadmap.GuideQuest(self.Quest) end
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
        local api = GuideAPI()
        local guiding = api and api.GetUpgradeRun and api.GetUpgradeRun() == q.questID
        if guiding then
            row.Status:SetText("|cff7fd8ff" .. L["In your guide"] .. "|r")
            row:SetBackdropBorderColor(0.5, 0.85, 1, 0.7)
        elseif chained and q.addedToChain then
            row.Status:SetText("|cffffd100" .. L["In your chain set"] .. "|r")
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
        head = { string.format(L["%d added to your chain set"], n) }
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
    if f.Model then f.Model:Undress(); f.Model:SetUnit("player") end
    -- The slot popup lists the old results: close it.
    if Roadmap.Popup then Roadmap.Popup:Hide() end

    local upgradeCount, upgradeGain = 0, 0

    -- [[ FIX: ORDERED REFRESH (1 to 18) ]]
    for id=1, 18 do
        local btn = f.Slots[id]
        if btn then
            btn.UpgradeIcon:Hide(); btn.Anim:Stop(); btn.FilteredItems = nil
            
            -- [[ SHOW BASELINE (Real or Virtual) ]]
            local link = Roadmap:GetBaselineItem(id)
            if link then 
                SetItemButtonTexture(btn, GetItemIcon(link))
                btn.icon:SetDesaturated(false)
                if f.Model then f.Model:TryOn(link) end
                
                -- [[ ENABLE TOOLTIP FOR BASELINE ]]
                btn.FilteredItems = {{ link=link, gain=0, boss=L["Equipped / Chain"], pair=nil }}
            else 
                SetItemButtonTexture(btn, nil)
                btn.Background:Show() 
            end
            
            -- [[ CHECK FOR UPGRADES ]]
            local list = Roadmap.ScanResults[id]
            local ignored = Roadmap.IgnoredSlots[id]
            if list and #list > 0 and not ignored then
                local idx = Roadmap.BestIndices[id] or 1
                
                if idx ~= -1 then
                    local bestEntry = list[idx]
                    if bestEntry and bestEntry.gain > 0 then 
                        -- UPGRADE FOUND
                        btn.UpgradeIcon:Show(); btn.Anim:Play()
                        SetItemButtonTexture(btn, GetItemIcon(bestEntry.link))
                        btn.icon:SetDesaturated(false); btn.icon:SetVertexColor(1, 1, 1)
                        btn.FilteredItems = list 
                        btn.DisplayIndex = idx 
                        upgradeCount = upgradeCount + 1; upgradeGain = upgradeGain + bestEntry.gain
                        if f.Model then f.Model:TryOn(bestEntry.link) end
                    end
                end
            end
            
            -- [[ FORCE PAIR (Dual Wield) ]]
            if Roadmap.ForcedPairs[id] then
                local pLink = Roadmap.ForcedPairs[id]
                SetItemButtonTexture(btn, GetItemIcon(pLink))
                btn.icon:SetDesaturated(false); btn.icon:SetVertexColor(1, 1, 1)
                btn.FilteredItems = {{ link=pLink, gain=0, boss=L["Context Item"], pair=nil }}
                if f.Model then f.Model:TryOn(pLink) end
            end

            -- Ignored (right-clicked) slots stay grayed out.
            if btn.icon then
                if ignored then btn.icon:SetVertexColor(0.3, 0.3, 0.3) else btn.icon:SetVertexColor(1, 1, 1) end
            end
        end
    end

    -- [[ SUMMARY LINE UNDER THE TITLE ]]
    if f.Summary then
        local zone = Roadmap.SelectedZone
        local zoneName = zone and ZoneDisplayName((ZONE_META[zone] and ZONE_META[zone].name) or zone)
        if upgradeCount > 0 then
            local line
            if upgradeCount == 1 then line = string.format(L["%d upgrade, +%.1f"], upgradeCount, upgradeGain)
            else line = string.format(L["%d upgrades, +%.1f"], upgradeCount, upgradeGain) end
            line = THex("Value", "|cff00ff00") .. line .. "|r"
            if zoneName then line = string.format(L["%s: %s"], zoneName, line) end
            f.Summary:SetText(line)
        elseif zoneName and Roadmap.ChainMode and Roadmap.ChainTaken and Roadmap.ChainTaken.zone == zone then
            -- Its rewards are in the chain set now, so nothing more here is an upgrade.
            f.Summary:SetText(string.format(L["%s: %s"], zoneName, "|cffffd100" .. L["added to your chain set"] .. "|r"))
        elseif zoneName then
            f.Summary:SetText(string.format(L["%s: |cff999999no upgrades|r"], zoneName))
        elseif Roadmap.LeaderTab == "quests" then
            f.Summary:SetText(L["|cff999999Pick a zone from the leaderboard|r"])
        else
            f.Summary:SetText(L["|cff999999Pick a dungeon from the leaderboard|r"])
        end
    end
    Roadmap:RefreshQuestPanel()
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
        local link = Roadmap:GetBaselineItem(id) 
        if link then
            local itemString = link:match("(item:[%d:-]+)")
            if itemString then
                table.insert(parts, labName .. "=" .. itemString)
            end
        end
    end
    return table.concat(parts, "&")
end

function Roadmap:ShowExportPopup()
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
    
    local s = Roadmap:GenerateExportString()
    
    Roadmap.ExportFrame:Show()
    Roadmap.ExportFrame.EditBox:SetText(s) 
    Roadmap.ExportFrame.EditBox:SetFocus() 
    Roadmap.ExportFrame.EditBox:HighlightText()
end

-- =============================================================
-- [[ DYNAMIC INTERACTIVE POPUP (SPLIT BUTTONS) ]]
-- =============================================================
function Roadmap.OnSlotClick(self)
    if not self.FilteredItems then return end
    if not Roadmap.Popup then
        Roadmap.Popup = CreateFrame("Frame", "SGJ_RoadmapPopup", UIParent, "BackdropTemplate"); Roadmap.Popup:SetSize(320, 150)
        Roadmap.Popup:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1}); Roadmap.Popup:SetBackdropColor(TC("Window", 0.1, 0.1, 0.1, 0.95)); Roadmap.Popup:SetBackdropBorderColor(TC("Edge", 0, 1, 0, 1))
        Roadmap.Popup:SetFrameStrata("DIALOG"); Roadmap.Popup:SetClampedToScreen(true); Roadmap.Popup:EnableMouse(true)
        Roadmap.Popup:SetScript("OnLeave", function() if not Roadmap.Popup:IsMouseOver() then Roadmap.Popup:Hide() end end)
        Roadmap.Popup.Header = Roadmap.Popup:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); Roadmap.Popup.Header:SetPoint("TOPLEFT", 5, -5); Roadmap.Popup.Header:SetText(L["Top Upgrades (Shift: Link)"]); Roadmap.Popup.Header:SetTextColor(TC("Muted", 0.6, 0.6, 0.6))
        Roadmap.Popup.Rows = {}
        table.insert(UISpecialFrames, "SGJ_RoadmapPopup") -- Escape closes it
    end
    local f = Roadmap.Popup; f:ClearAllPoints(); f:SetPoint("TOPLEFT", self, "TOPRIGHT", 5, 0); f:Show(); for _, r in ipairs(f.Rows) do r:Hide() end
    local y = -25
    for i, item in ipairs(self.FilteredItems) do
        if i > 6 then break end 
        local row = f.Rows[i]
        
        -- Create Row Container and Sub-Buttons if they don't exist
        if not row then
            row = CreateFrame("Frame", nil, f); row:SetSize(310, 20)
            
            -- Primary Item Button (Left)
            row.Btn1 = CreateFrame("Button", nil, row)
            row.Btn1:SetPoint("LEFT", 0, 0); row.Btn1:SetHeight(20)
            row.Btn1.Text = row.Btn1:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.Btn1.Text:SetPoint("LEFT", 0, 0)
            row.Btn1:RegisterForClicks("AnyUp")
            
            -- Plus Sign (Middle)
            row.Plus = row:CreateFontString(nil, "OVERLAY", "GameFontNormal"); row.Plus:SetText("+"); row.Plus:SetTextColor(TC("Muted", 0.5, 0.5, 0.5))
            
            -- Partner Item Button (Right)
            row.Btn2 = CreateFrame("Button", nil, row)
            row.Btn2:SetHeight(20)
            row.Btn2.Text = row.Btn2:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.Btn2.Text:SetPoint("LEFT", 0, 0)
            row.Btn2:RegisterForClicks("AnyUp")
            
            -- Score (Far Right)
            row.Gain = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); row.Gain:SetPoint("RIGHT", 0, 0); row.Gain:SetTextColor(0, 1, 0)
            
            table.insert(f.Rows, row)
        end
        
        row:SetPoint("TOPLEFT", 5, y)
        
        -- SETUP PRIMARY ITEM
        local name1 = GetItemInfo(item.link) or item.link
        row.Btn1.Text:SetText(item.link)
        row.Btn1:SetWidth(row.Btn1.Text:GetStringWidth() + 5)
        
        row.Btn1:SetScript("OnClick", function(b, btn) if IsShiftKeyDown() then ChatEdit_InsertLink(item.link) else if SGJ.ViewRoadmap.Model then SGJ.ViewRoadmap.Model:TryOn(item.link) end end end)
        row.Btn1:SetScript("OnEnter", function() GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(item.link); GameTooltip:Show() end)
        row.Btn1:SetScript("OnLeave", GameTooltip_Hide)
        
        -- SETUP PARTNER ITEM (IF EXISTS)
        if item.pair then
            row.Plus:ClearAllPoints(); row.Plus:SetPoint("LEFT", row.Btn1, "RIGHT", 2, 0); row.Plus:Show()
            
            local name2 = GetItemInfo(item.pair) or item.pair
            row.Btn2:ClearAllPoints(); row.Btn2:SetPoint("LEFT", row.Plus, "RIGHT", 2, 0)
            row.Btn2.Text:SetText(item.pair)
            row.Btn2:SetWidth(row.Btn2.Text:GetStringWidth() + 5)
            row.Btn2:Show()
            
            row.Btn2:SetScript("OnClick", function(b, btn) if IsShiftKeyDown() then ChatEdit_InsertLink(item.pair) else if SGJ.ViewRoadmap.Model then SGJ.ViewRoadmap.Model:TryOn(item.pair) end end end)
            row.Btn2:SetScript("OnEnter", function() GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(item.pair); GameTooltip:Show() end)
            row.Btn2:SetScript("OnLeave", GameTooltip_Hide)
        else
            row.Plus:Hide()
            row.Btn2:Hide()
        end
        
        -- SETUP SCORE
        -- Color logic for downgrade/upgrade
        if item.gain > 0 then row.Gain:SetTextColor(TC("Value", 0, 1, 0)); row.Gain:SetText("+"..string.format("%.1f", item.gain))
        else row.Gain:SetTextColor(1, 0, 0); row.Gain:SetText(string.format("%.1f", item.gain)) end
        
        row:Show()
        y = y - 20
    end
    f:SetHeight(math.abs(y) + 5)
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
	
    if self.FilteredItems then
        local idx = self.DisplayIndex or 1
        local best = self.FilteredItems[idx]
        if not best then best = self.FilteredItems[1] end 
        
        -- [[ UPDATED TOOLTIP LOGIC: Standard Tooltip + Append ]]
        if best.link then
            GameTooltip:SetHyperlink(best.link)
            
            if best.gain > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L["|cff00ff00[Roadmap Upgrade]|r"])
                GameTooltip:AddDoubleLine(L["Score Gain:"], "+"..string.format("%.1f", best.gain), 1, 1, 1, 0, 1, 0)
                GameTooltip:AddDoubleLine(L["Source:"], best.boss or "?", 1, 1, 1, 1, 0.82, 0)
                
                -- [NEW] Display Badge Cost and Efficiency!
                if best.badgeCost then
                    local efficiency = best.gain / best.badgeCost
                    GameTooltip:AddDoubleLine(L["Badge Cost:"], best.badgeCost, 1, 1, 1, 1, 0.82, 0)
                    GameTooltip:AddDoubleLine(L["Efficiency:"], string.format(L["%.2f Score/Badge"], efficiency), 1, 1, 1, 0.5, 1, 0.5)
                end
                
                if best.pair then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(string.format(L["Paired With: %s"], best.pair), 0.6, 0.6, 1)
                end
                
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L["<Left-Click for Options>"], 0.5, 0.5, 0.5)
            else
                -- It's the baseline/equipped item
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L["|cffaaaaaa[Current / Virtual]|r"], 0.6, 0.6, 0.6)
            end
        else
            -- Fallback if link is missing
            GameTooltip:SetText(L[self.SlotName])
            GameTooltip:AddLine(L["Item data missing"], 1, 0, 0)
        end

        if SGJ.ViewRoadmap.Model and best.link then SGJ.ViewRoadmap.Model:TryOn(best.link) end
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
-- With Chain Mode on, the virtual set is yours to build, so gear swaps leave it alone.
-- =============================================================
local gearWatch = CreateFrame("Frame")
gearWatch:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
gearWatch:RegisterEvent("PLAYER_LEVEL_UP")
local gearWatchPending, equipChanged = false, false
gearWatch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        if Roadmap.ChainMode then return end
        equipChanged = true
    end
    Roadmap.BaseStale = true
    if gearWatchPending then return end
    gearWatchPending = true
    C_Timer.After(0.5, function()
        gearWatchPending = false
        local f = SGJ.ViewRoadmap
        if equipChanged and not Roadmap.ChainMode then
            -- Unused while Chain Mode is off; re-taken from your gear when it starts.
            table_wipe(Roadmap.VirtualGear)
        end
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
