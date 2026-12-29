# Sharpie's Gear Judge [Roadmap] - Version History

## 🚀 v3.8.1

### 🐛 Fixes
- **Dungeon Set 0.5 variants (WoW Forever):** the 144 extra pieces sold by Mokvar and Deliana, such as Faceguard of Heroism, were missing. They show in the **Vendors** row for your class, with a note when you still need the set's quests. (Thanks, Lower!)
- **Pix Xizzix (WoW Forever):** the belts, rings, trinkets, cloak and relics sold in Booty Bay for Tarnished Undermine Reals were missing too. They show with their token cost.
- **Only Gear I Can Buy Now** also leaves out vendor gear whose quests you haven't done.
- **Wish List at the Auction House:** entries for any item in a slot with a suffix, such as any cloak "of the Bear", found no auctions. They now search the item types your class can wear and wait for each listing's suffix.

## 🚀 v3.8.0

### ✨ New
- **ForeverForge Auction support:** the Wish List panel now sits beside ForeverForge's Auction House window, follows it when you switch to Blizzard's window and back, and clicking a row searches the item in ForeverForge's Browse tab.

## 🚀 v3.7.2

### ✨ New
- **33 more quests with gear rewards (WoW Forever):** mostly level 54-60 quests in Mount Hyjal, plus Azshara, Blackmaw Hold, Winterspring and a few others.
- **Hyjal Summit row (WoW Forever):** the Tier 1 helms and shoulders you get by turning in a corrupted piece from the raid.

### 🐛 Fixes
- **Missing quest rewards (WoW Forever):** 19 quests now list all their gear. 24 items were missing, such as Voone's Vice Grips, Fordring's Seal and Conqueror's Pendant.
- **Wrong faction (WoW Forever):** 17 quests that only one faction can do no longer show to the other.
- **Levels (WoW Forever):** corrected the level of 20 quests, so they show up at the right time.
- **Pick one reward (WoW Forever):** 11 quests now say that you choose one of their rewards.

## 🚀 v3.7.1

### 🐛 Fixes
- **Wish List at the Auction House:** when you scale the Auction House window on its own (with BlizzMove, for example), the Wish List panel beside it now scales with it, text included. Before, only its height grew.

## 🚀 v3.7.0

### ✨ New
- **Wish List at the Auction House (WoW Forever):** right-click an item, or click its **x**, to take it off your wish list without leaving the Auction House. A new **Open Wish List** button opens the full list in the Roadmap.

### 🐛 Fixes
- **No more gear you can't get yet (WoW Forever):** the Roadmap suggested quest rewards and crafted gear from content that isn't in the game yet: Ahn'Qiraj (and Silithus), Naxxramas, Blackwing Lair, Zul'Gurub and Molten Core. They no longer show. (Thanks, Malt!)

## 🚀 v3.6.2

### 🐛 Fixes
- The Defense floor rows no longer read your Defense as 0 on clients where the game's Defense value comes back empty: they read it the way the Skills window does.

## 🚀 v3.6.1

### 🔧 QuestieDB
- Reads QuestieDB the new way it asks addons to (QuestieDB 1.1.12 and later), so a later QuestieDB won't name Roadmap as needing an update. Older QuestieDB versions still work.

## 🚀 v3.6.0

### 🛒 Random-Suffix Greens (WoW Forever)
- **Auction House row:** the leaderboard gets an "Auction House" row with the random-suffix gear you can buy ("of the Bear", "of the Eagle" ...), about 1,600 bind-on-equip items. Every suffix that beats your gear gets its own row, scored like any other item, so they show up in By slot, Chain Upgrade and My Set next to dungeon and quest gear.
- **Exact numbers:** the suffix stats come from the game itself, so "Cutthroat's Mantle of the Bear" is scored with its real +7 Strength and +7 Stamina.
- **Where it comes from:** "World drop", the boss or dungeon that drops it, or the profession that makes it. Items that hardly ever sell on the Auction House say so.
- **Auction House price (with TradeSkillMaster):** the details panel shows the item's lowest and market price from TSM, for any item that can be sold. When TSM only knows the item without its suffix, the price says "any suffix". Without TSM, the lowest price from your Auctionator scans shows instead, with how many days ago it was seen.
- **Other suffixes:** click a suffix item and the details panel lists every suffix of it that beats your gear, best first. Two suffixes of one item are now separate items everywhere (selection, "in your set", your planned set).
- **Dungeon drops too:** random-suffix drops in a dungeon's loot (such as Atal'ai Spaulders) are now scored per suffix instead of as the plain item without stats.
- On by default; turn it off with **Random-Suffix Greens** in the Sources menu. It looks at items up to 12 levels below the top of your level range, and keeps the best 12 suffixes per slot.
- **Quick to calculate:** the Roadmap works out which suffixes are worth a closer look from the suffix rules instead of asking the game about every item and suffix, so Calculate asks the game for item stats about 20 times less often with this row on.

### 🏪 Vendors and Reputation (WoW Forever)
- **Vendors row:** the leaderboard gets a "Vendors" row with the gear vendors sell, from armor merchants to the new Forever quartermasters (Ratchet, Booty Bay, Gadgetzan, Everlook, Powderfuse) and the battleground supply officers. It's scored like everything else, so it shows up in By slot, Chain Upgrade and My Set.
- **Where and how much:** each item names a vendor you can use (your faction's), its zone and its price, for example "Vendor: Zippie Fizzbolt, Winterspring, 6g 14s 90c". With QuestieDB installed, the vendor's map coordinates are added too.
- **What you still need:** gear that needs reputation says so, for example "Requires Honored with The League of Arathor (you: Friendly)". PvP-rank gear shows the rank.
- **Only Gear I Can Buy Now:** a Sources menu option (off by default) that leaves out gear you don't have the reputation or rank for yet. "Vendors and Reputation" itself is on by default.
- NPC names are shown in your game language.

### 🔨 Crafted Gear (WoW Forever)
- **Crafted row:** the leaderboard gets a "Crafted" row with about 1,300 pieces of gear made with Blacksmithing, Leatherworking, Tailoring, Engineering and Enchanting, including the new Forever patterns. It's scored like everything else, so it shows up in By slot, Chain Upgrade and My Set.
- **Skill and recipe:** each item shows the skill it needs (and yours when you're short, for example "Leatherworking 130 (you: 90)") and where to learn it: the trainer and fee, the vendor that sells the recipe (your faction's), the quest, the NPC that drops it, or a world drop.
- **Bind on pickup:** gear that binds when made only shows if you have the profession. **Only My Professions** in the Sources menu (off by default) leaves out every other profession's gear too. "Crafted Gear" itself is on by default.
- Like the Auction House row, it looks at items up to 12 levels below the top of your level range.
- **Random-suffix crafted gear** (Wild Leather and the like): crafting gives a random suffix, so each item is one row, marked "(random suffix)", with the average gain over all its suffixes ("~+12.6"). The details panel says how many of them beat your gear and lists the best ones. It can't be added to your set, since you don't pick the suffix.

### ⭐ Wish List
- **Wish List view:** a fourth view next to My Set keeps the items you want, as many per slot as you like, saved per character. Each shows what it adds over the gear you wear.
- **Adding items:** the "Add to wish list" button in the details panel, a right-click on any item row, or a shift-click on an item link (chat, bags) while the Wish List is open.
- **Random-suffix items:** a right-click on one also offers "any suffix of this item" or a loose entry such as "any Shoulder with 'of the Bear', level 27-32", which takes in every item for that slot with that suffix.
- **Auction House (WoW Forever):** a Wish List panel opens beside the Auction House. "Search the Auction House" looks for every entry, one at a time, and shows what's for sale, the cheapest upgrade and what it adds. Click an entry to open it in the Auction House's own Buy view; nothing is bought for you.
- **Auctionator:** "Copy for Auctionator" gives a shopping list to import (Shopping, Import).

### 🏠 Home Page
- A **Roadmap** card on the Gear Judge Home page (core 3.12.0): the biggest upgrade per slot from your last Calculate Roadmap, biggest first, with where it comes from, and a button to open the Roadmap.

### 🧰 New Layout
- **By slot:** one table with every gear slot, what you wear in it, and its best upgrades from every dungeon and quest scanned, with source, required level, score and gain. "Show all" opens the rest of a slot.
- **Chain Upgrade:** the dungeon and quest zone ranking. Click one to see what it adds, then add single items or all of them to your set. "Add all" scores the items together, so a set bonus counts once. The ranking then shows what still beats that set. This replaces the Chain Mode checkbox; clicking a dungeon no longer adds its items by itself.
- **My Set:** your character wearing the planned set, the gain over the gear you wear, what each item adds to the set, and where to get it. Items that no longer help can be taken out in one click. An item leaves the set once you equip it. The set lasts until you log out or reload; **Save my set** keeps it for that character's next login.
- **Details panel:** click an item to see its score, what you wear now, every place it comes from, and its quest. Buttons add it to your set or your wish list, show it on your character, start the guide (WoW Forever, with Sharpie's Leveling Guide) or ignore it. It replaces the slot popup, and a quest click now opens it instead of starting the guide.
- **Filters on top:** mode, profile, focus, level range and sources sit above the list. The loot and quest checkboxes are in the **Sources** menu.
- **Ignore an item:** it isn't suggested again. Bring ignored items back from the Sources menu.
- The list tells you when it's out of date, for example after you change gear or level up.
- The menu arrows use your class colour, and with Gear Judge 3.12.0 the checkbox and scrollbars match the flat buttons.

### 🐛 Fixes
- Wearing a two-hander (a staff, say), a one-hander and an off-hand that only beat it together now show up when they drop in different places: Calculate pairs the best ones from every dungeon, quest, vendor and crafted list, and each row says what it's paired with. Before, only two-handers were listed.
- Level range: profession quests well above the range are now left out too, so a level 60 Rare Fish quest no longer suggests the Lucky Fishing Hat at level 23. Holiday quests still show at any level.
- Less chat spam: Calculate and switching views no longer print "Checked N dungeons", and clicking a zone no longer prints "Viewing ...".
- Guide me there: if the Leveling Guide is still loading, it now says so instead of doing nothing.
- Faster My Set, wish list and details panel: the hit and expertise cap rules are worked out once per redraw instead of for every set scored.
- Clicking a zone redraws the list once instead of twice, and a dungeon still loading items no longer starts a second retry during Calculate.
- Old scan results are no longer written to your saved settings (nothing read them back), which keeps that file smaller.
- The wish list no longer redraws the Roadmap's panels while it's closed during an Auction House visit.
- Wish List with Daylight UI's Auction House: the panel and its tab now sit beside Daylight UI's window (they were hidden with the game's own). Clicking a row there tells you what to search for in the Buy tab.
- The Chain Upgrade leaderboard has a third tab, **Trade**, for the Auction House, Crafted and Vendors rows. They used to sit under Dungeons.
- Dungeons up to 7 levels past the top of your level range are now checked, so at level 10 you can plan for Ragefire Chasm, Wailing Caverns and the Deadmines. Before, only dungeons you could already enter were checked, which left the Dungeons tab empty at low levels.
- Wish List with TSM's Auction House window: the panel was off screen (TSM moves the game's window away). It now stands on its own, where you can drag it and it remembers the spot, and docks again if you switch TSM to the game's window. Clicking a row searches that item in TSM's Browse tab.
- Clicking a Wish List row with nothing found now searches the item anyway (in TSM's Browse tab, or the game's Buy tab), so you can look for yourself.
- With TSM, a Wish List row's tooltip notes that TSM's Advanced Item Search takes the item's full name (one suffix), where its Browse search shows every suffix.
- Wish List searches wait while another search is out (the game's own on opening, yours, Daylight UI's) and no longer take its answer for theirs.
- Wish List searches now read past the first batch of results, so a copy further down a long list (a pricier "of the Bear" among many cheaper suffixes) is no longer missed. At most 3 more batches per item, to stay within the Auction House's search limit.
- Clicking a big row (Auction House, Crafted) is worked out over a few frames, like Calculate, instead of freezing the game for a moment.

## 🚀 v3.5.1

### 🐛 Fixes
- Level range: quest rewards from quests well above the range no longer show. A reward is skipped when its quest can't be picked up by the top of the range, or is more than 3 levels above it (holiday and profession quests excepted).
- Moving the level bar or ticking Filter by Level clears the old results, so the list no longer looks unchanged until you press Calculate again.

## 🚀 v3.5.0

### 🧭 Guide Me (WoW Forever)
- Click a quest in the Quests tab and Sharpie's Leveling Guide takes you there: to the first quest of its chain, through each quest, and to the reward. Then it goes back to the chapter you were on.
- The quest you're being guided to shows "In your guide".
- Needs Sharpie's Leveling Guide. With QuestieDB installed, the earlier quests of the chain are included.

## 🚀 v3.4.2

### ✨ Dungeon Loot (WoW Forever)
- Krol'dok Stronghold, The Drowned City, Alcaz Prison and Blackmaw Hold now list their full boss loot from foreverchanges.pro, plus the rare and zone drops players have seen (Krol'dok Stronghold went from 9 items to 28).
- The Shaper's Terrace (58-60) is added, with 16 items.

## 🚀 v3.4.1

### 🐛 Fixes
- Russian and Traditional Chinese: "...and N more" is worded the same as in XP Bar and Roster, so the three addons no longer overwrite each other's text.

## 🚀 v3.4.0

### 📍 Zone Quests (WoW Forever)
- **New Zone Quests window** (`/sgjq`, or the Zone Quests button in Roadmap): every quest you can pick up in the zone you're in, for your class, race and level.
- Optional minimap button, off by default: tick "Minimap button" in the window or type `/sgjq minimap`. Right-click the button to hide it again.
- Done quests, quests that need earlier quests, reputation or a profession you lack, and holiday and repeatable quests are left out. The footer counts what was hidden; hover it to see which quests need another quest first (and the quest to start with) or a higher level.
- Quests that start from an item (a drop) or that a giver only offers while you carry one (like An Apple Treat, signet and coin turn-ins, sealed crates) are listed dimmed as "From an item" or "Needs item"; the tooltip names the item.
- Quests in your log are listed first. Gray quests and quests that open within 2 levels are shown dimmed at the bottom.
- Each row shows the quest level and giver with map coordinates. Hover for the objectives; click to set a waypoint to the giver (TomTom when installed, else the game's map pin, which DaylightUI's marker and arrow follow).
- Updates when you change zone, take or turn in a quest, or level up.
- Needs the free QuestieDB addon, which knows every quest and who gives it.

## 🚀 v3.3.1

### 🐛 Fixes
- WoW Forever: Expertise is valued on its cap curve in the gear plan, as the tooltips do.

### 🗺️ New Dungeon Loot (WoW Forever)
- **Four new dungeons on the leaderboard:** The Drowned City (33 drops, level 35), Krol'dok Stronghold (9, level 40), Alcaz Prison (24, level 48) and Blackmaw Hold (23, level 55), from the drops players have seen so far on Wowhead. Their quest rewards sit in the same rows.
- Only Forever's own items are listed, not the Classic world drops that also show up there. Krol'dok Stronghold has trash drops only so far, and The Shaper's Terrace has no known loot yet (its quests have a row of their own).
- Some older dungeon drops got small required-level fixes from the latest game data.

### 📜 Quest Rewards Updated (WoW Forever)
- **243 new quest rewards**, most at levels 30-60: Mount Hyjal (43) and Riverglades (43) are new, plus Stranglethorn Vale, Azshara, The Hinterlands, Feralas, Shen'dralas and others.
- **Quests for the five new dungeons** are included: The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and The Shaper's Terrace.
- New quest rewards for the City of Dalaran, Zul'Farrak, Uldaman, Maraudon, Dire Maul, Blackrock Depths, the Sunken Temple and Razorfen Downs.
- Ground to Keep (Arathi Highlands) no longer gives the chest piece.

## 🚀 v3.3.0

### 🧩 QuestieDB Companion (WoW Forever)
- With the free **QuestieDB** addon installed, the quest list shows which reward quests need earlier quests first ("After 3 quests") and which need reputation, and the tooltip names the quest to start with.
- Quests locked out by one you already did (choose-one sets like the care packages) are hidden.
- Quest givers missing from Roadmap's own data come from QuestieDB.
- Without QuestieDB everything works as before; the quest list says what installing it adds.

## 🚀 v3.2.5

### 🐛 Fixes
- Scrolling the mouse wheel over the character model no longer causes an error. The model zooms by camera distance where the game has no portrait zoom.

## 🚀 v3.2.4

### 🐛 Fixes
- Small upgrades are suggested now: the cutoff matches Gear Judge's tooltip (0.01 instead of 0.1).

## 🚀 v3.2.3

### 🗺️ Dungeon Loot Updated (WoW Forever)
- **4 new Uldaman drops** from the Obsidian Sentinel (level 39): Rock Sentinel Slicer, Axe of Lingering Dread, Dark Golem Breastplate and White Obsidian Wand.

### 📜 Quest Rewards Updated (WoW Forever)
- **7 new thrown weapons** as quest rewards, levels 6-24: Footman's Pocketknife (Elwynn Forest), Rezlak's Spare Knife (Durotar), Darnassian Knife (Darkshore), Cheese Knife (Loch Modan), Dragonmaw Skinflayer (Wetlands), Beastculler's Knife (The Barrens) and Wizlo's Tuning Wrench (Thousand Needles).
- Meddlesome Mages (Zephras Isle) now gives only the Idol of Shifting Tides.

## 🚀 v3.2.2

### 🎨 New Look
- Matches Gear Judge's new window: colored section titles, slimmer bars and your class color as the accent.

## 🚀 v3.2.1

### 🗺️ Dungeon Loot Updated to the Latest Beta Build (WoW Forever)
- **9 new trash drops:** 7 in the City of Dalaran (Violet Sorcerer's Sandals, Leggings and Wraps, Roused Nature Footwraps, Construct's Grips, Tattered Kirin Tor Cloak, Guardian's Emblem) and 2 in the Excavation Site (Ancient Cleaver, Excavated Dagger).
- **27 drops now show WoW Forever's required level** instead of Classic's (Gnomeregan, Scarlet Monastery, Razorfen Downs, Uldaman, Wailing Caverns), so they're suggested at the right level.
- Blindwatcher's Sight (Shadowfang Keep) is listed as cloth armor.

### 📜 Quest Rewards Updated (WoW Forever)
- **94 more quest rewards** from the latest quest data (2,025, was 1,931), across about 30 zones: Wetlands, Desolace, Stranglethorn Vale and Arathi Highlands gain the most, plus new Shaman, Druid, Paladin and Rogue class quest rewards and new dungeon quest rewards in Uldaman, the City of Dalaran, Scarlet Monastery, Razorfen Downs and Kraul and the Stockade.
- A new quest zone, **Shen'dralas**.
- Five rewards are now marked as choose-one, two as Alliance-only, and Razorfen Kraul's "Mage-Eye" Blunderbuss is no longer a quest reward there.

### 📍 Bigger "You're Here" Marker
- The arrow on the quest zone you're standing in is half as large again, so it reads as the map's "you're here" arrow.

## 🚀 v3.2.0

### 📜 A Quest View
- **Dungeons | Quests tabs** at the top of the leaderboard. Dungeons and quest zones are ranked apart, so a zone's quest rewards no longer compete with a dungeon run. Your tab is remembered, and after a scan an empty tab gives way to the other one.
- **Quest zones show their quests.** On the Quests tab each row is named by its zone, with how many of its quests give you an upgrade, how many are in your quest log, and "You're here" for the zone you're in.
- **Click a quest zone for its quests.** The character model makes way for a list of the zone's quests, best first. Each line shows the reward and its gain, "best of 3" for a choose-one quest, the quest's name, level and step in its chain ("step 2/4"), and whether it's **In your log**, **Available**, or available **At level N**. Hover a quest for the reward's tooltip, who starts the quest and where (with map coordinates), its chain, and which reward to pick. Shift-click links the reward. A **Character** button above the list switches to your character with the upgrades tried on, and **Quests** switches back. A line under the list says how many quests are hidden because you've done them or they're for another faction, class or race.
- **Chain Mode keeps the zone you just added.** Clicking a quest zone with Chain Mode on puts its best rewards in your chain set and recalculates; the list now keeps showing that zone's quests, with the rewards that went into the set marked **In your chain set**, instead of going blank.
- **Quest zones are scored by what doing them adds:** the best upgrade for each slot, each item and each choose-one quest counted once. A zone used to be ranked by its single best reward. Dungeons are still ranked by their best drop.
- WoW Forever quest details (giver, coordinates, level, chain) come from foreverchanges.pro; Classic Era and TBC quest rows show the quest list without them.

### ✅ Completed Quests Hidden
- **Rewards from quests you've already turned in no longer show.** The Roadmap now asks the game which quests this character has completed and leaves their rewards out of the zone "Quests" rows and the dungeon quest rewards, so it only suggests upgrades you can still get. All of a choose-one quest's rewards go once you've turned it in. The next scan after you turn a quest in picks it up. Works on WoW Forever, Classic Era and TBC Anniversary.

### 🎉 Holiday Quests Only During the Event
- **Darkmoon Faire, Lunar Festival, Midsummer and Scourge Invasion quest rows only show while the event is running**, read from the in-game calendar. Their rewards can't be earned the rest of the year. On a client without a calendar they always show.

### ⚔️ New "PvP Quests" Checkbox
- **Alterac Valley quest rewards have their own checkbox, PvP Quests, under World Quests.** It's off by default: most of these rewards need many battleground games, so they no longer crowd the world quest list. Turn it on to plan PvP gear.

### 🔗 Quest Chains Marked
- **The Epic Quests and Legendary Quests rows say "(quest chains)"**, and their tooltip explains the rewards come at the end of long chains.

### 🎣 Profession Quests Only With the Profession
- **Profession quest rows (Fishing Quests, Cooking Quests, Blacksmithing Quests and the others) only show for characters who have that profession.** Their rewards come from profession quests most characters never do, so a Fishing hat no longer tops the list for a character who doesn't fish.

### 🪶 Fixed: Skyborne Quests Shown to Other Races (WoW Forever)
- **Skyborne-only quests outside Zephras Isle** no longer show for other races. The Skyborne starting chain carries on after the isle, and its rewards were listed for everyone of that faction: Cloak of the Honored Guest (Exploring the Alliance, Stormwind City), Honorbound Cloak (Exploring the Horde, Orgrimmar) and Windbough Wand (Boughs in the Wind, the Skyborne Mage quest). The Roadmap now hides them unless you're Skyborne, as it already did for Zephras Isle itself.

### 🔢 Fixed: Quest Rewards Listed Below the Quest's Level (WoW Forever)
- A quest reward now counts from the level its quest can be taken, not the lower level printed on the item. 47 rewards move up: Tarnished Locket (Remember That I Love You) from 1 to 15, the City of Dalaran quest rewards from 1 to 24, and others in The Barrens and Undercity. Riverglades Quests now starts at 15, The Barrens Quests at 9 and Undercity Quests at 10.

## 🚀 v3.1.2

### 🏰 Forever Dungeons
- **Dungeon Loot Updated**: The Forever dungeon lists are rebuilt from foreverchanges.pro/dungeons for beta build 1.60.1.70338 (before: 1.60.1.70009). 1,226 equippable drops in 23 dungeons, 63 of them new.
	- **City of Dalaran** (28-33) is now a dungeon row with its 24 boss drops (required levels 25-30). Its quest rewards, which had a "City of Dalaran Quests" row of their own, now sit in the same row as its other dungeon quests.
	- **New drops** in Blackfathom Deeps, The Stockade, Razorfen Kraul and the Scarlet Monastery Graveyard: six level 25 leather helms (Defender's, Totemic, Brawler's, Trapper's, Stormrider's and Wisdom's Leather Helm). The Graveyard and Library also get Painwalker Buckler, Polished Skullcap, Houndmaster Boomerang, Spellsever Crossbow, Library Walkers and Dog Whistle.
	- Also new: Skullduggery Belt and Irradiated Shield (Grubbis, Gnomeregan); Thornweaver Drape and Thorncursed Grips (Razorfen Kraul); Demolition Girdle, Graverobber's Shovel and Boneslicer (The Stockade); and Rotmender's Garb, Gloves and Sash (Ruins of Lordaeron trash).
	- Required levels now come from the Forever client for eight Razorfen Downs and Uldaman items, which changed by 1-2 levels. Nightskulker Ring now drops from Dextren Ward, not Targorr the Dread.
	- The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and Shaper's Terrace still have no loot listed and are not added.

## 🚀 v3.1.1

### ⚔️ PvP
- **Gear for PvP in the Roadmap**: A profile picked in the Roadmap's own menu now gets the same scoring as Gear Judge's (including the PvP weights when Gear for PvP is on or the profile is a PvP one); before, it skipped the PvP part.

---

## 🚀 v3.1.0

### 📜 Forever Quest Rewards
- **Quest Rewards for Every Zone**: The Roadmap now carries Forever's quest rewards, taken from foreverchanges.pro/quests: 1,931 rewards you can equip. Before, the Forever quest list started empty and only filled from the dataminer.
	- **World quests** get a row per zone, for example "Elwynn Forest Quests" or "Stranglethorn Vale Quests" (68 rows, including the class, profession and event quests).
	- **Dungeon quests** join their dungeon's row next to its boss loot, marked "Quest:" (24 dungeons, for example 30 quest rewards in Blackrock Depths). Raids and dungeons without a loot list get a row of their own: Ahn'Qiraj, Blackwing Lair, Naxxramas, Onyxia's Lair and City of Dalaran.
	- Each world quest row's level for the level range bar is the lowest required level among its rewards, and each reward keeps its own required level.
	- Rewards from one faction's quests only show for that faction, and class quest rewards only for that class. Zephras Isle, the Skyborne starting island, only shows for Skyborne, since other races can't get there.
	- **One Reward per Choice Quest**: When a quest lets you choose one of several rewards, the Roadmap suggests at most one of them. If two slots want rewards from the same quest, the bigger gain wins and the other slot shows its next-best item. The leaderboard's top items list one choice per quest too. Rewards a quest always gives still count in every slot.

### ✨ Improvements
- **Source Checkboxes**: Three new checkboxes under Chain Mode choose what a scan includes: **Dungeon Loot**, **Dungeon Quests** and **World Quests**. All start on and are remembered between sessions. The dungeon count under the level bar follows them.
- **No Two-Handers for Shield Tanks**: With a Protection Warrior or Paladin profile, or a Shaman tank profile, the Roadmap no longer suggests two-handers; the tooltips already worked this way. These profiles value weapon damage highly, so a two-hander's damage always outscored a one-hander and shield, even though Shield Block, Shield Slam and Holy Shield need the shield. If you're wearing a two-hander, the Roadmap now builds the best one-hander and shield set instead of measuring them against it. Gear Judge's new "Shield Tanks: No Two-Handers" option (on by default) turns this off.
- **Dataminer Removed**: The Roadmap no longer reads drops and quest rewards recorded by the dataminer, which Gear Judge 3.2.1 removes. The dungeon loot and quest rewards now come only from the built-in lists.

### 🐛 Bug Fixes
- **Fixed: Duplicate Leaderboard Rows**: Starting a scan while one was running (pressing Calculate twice, a Chain Mode click, or changing Mode or Profile) ran both scans at once, doubling the work and listing dungeons twice. The old scan now stops.
- **Fixed: Items Skipped on First Scan**: Items the game hadn't loaded yet were silently left out of the leaderboard. The Roadmap now asks for them before scanning and rescans dungeons that still had missing items once they arrive.
- **Fixed: Wands, Guns and Crossbows**: The Roadmap never suggested them for the Ranged slot. They are now scanned and suggested like any other item.
- **Fixed: Forever Hit Cap**: On WoW Forever, any item with less Hit Rating than yours was marked down by 100 points, so hit upgrades almost never showed. Hit is now valued on the same curve the tooltips use: hit past your cap counts for less, and dropping back under a cap costs the real amount.
- **Fixed: Defense Floor for Tanks**: The "don't drop below the defense you need" check never did anything on Classic Era and Forever. Tank profiles now get the same defense floor the tooltips use.
- **Fixed: Alliance Quest Rewards for Horde**: Horde characters were offered rewards from Elwynn Forest, Dun Morogh, Teldrassil and Bloodmyst Isle quests on Classic Era and TBC. Those zones are now Alliance only.
- **Fixed: Two Rewards From One Quest**: On Classic Era and TBC the Roadmap could suggest two rewards from the same "choose one" quest. It now suggests at most one per quest, like on Forever.
- **Fixed: Bloodmyst Isle on Classic Era**: A Burning Crusade zone was checked on Classic Era, where its items don't exist, which slowed every scan. It is now only checked on TBC.
- **Fixed: Open Dungeon after Calculate**: When Calculate reached the dungeon you had open, its slots showed unsorted results and could point at the wrong item. They are now sorted and checked again as soon as that dungeon is scanned.
- **Fixed: Old Gear after Equipping or Levelling**: After you equipped an item or levelled up, clicking a dungeon still compared against your old gear and weights. The Roadmap now notices gear changes (when Chain Mode is off) and level-ups and uses your current gear and level.
- **Fixed: Ignoring Ring 2 or Trinket 2**: Right-clicking Ring 2 or Trinket 2 did nothing, and ignoring Ring 1 or Trinket 1 blocked both. Each slot is now ignored on its own, ignored slots stay grayed out, and they no longer count toward the upgrade total or Chain Mode.
- **Fixed: Two-Hander Counted When Dual Wielding Wins**: When two one-handers beat the best two-hander, the two-hander was still counted in the total and Chain Mode could equip it. It is now left out.
- **Fixed: Character Model Controls**: On some clients the model setup stopped early, so rotating, zooming and right-click reset didn't work. The model now always gets its controls.
- **Fixed: Hunters Dual Wielding Before 20**: Hunters were always treated as able to dual wield. The Roadmap now checks whether your character actually knows Dual Wield.
- **Fixed: Changing Settings Mid-Scan**: Changing Dungeon Loot, Dungeon Quests, World Quests, Heroic Only or Include Badges during a scan let the old scan finish with the old settings. The scan now stops, and you click Calculate to start again.
- **Fixed: Same Item Twice in the Leaderboard Tooltip**: A ring, trinket or one-hander could be listed twice under Top Upgrades. Each item is now listed once, with its best gain.
- **Fixed: Export Window**: "Select All" removed the selection instead of selecting the text. It now selects everything, ready for Ctrl+C. Escape leaves the text box, and a second Escape closes the window.
- **Fixed: Upgrade List Left on Screen**: The list that opens when you click a slot could stay on screen after closing Gear Judge. It now closes with the window, when results refresh, and with Escape.
- **Fixed: "Quest:" Label Not Translated**: Dungeon quest rewards on Forever always showed "Quest: <name>" in English. The label is now translated.
- **Fixed: Rare Error on Forever**: Checking whether an item is Unique could cause a Lua error on Forever. That check now skips the text Forever hides from addons.

### ⚡ Performance
- **Smoother Scans**: Calculate Roadmap now spreads its work evenly over frames (about 6 ms per frame), so big dungeons no longer cause a stutter. Safety-cap values (hit, defense) are worked out once per scan instead of for every item. The level range bar only refreshes when the level under the cursor changes.

### 🌍 Translations
- **Translated**: The Roadmap is now translated into every language WoW Forever launches with (German, Spanish for Spain and Latin America, French, Brazilian Portuguese, Russian, Korean and Traditional Chinese). Dungeon and zone names use the game's own names. Boss and quest names in item sources stay in English.

-------------------------------------------------------------------------

## 🚀 v3.0.3

### 🖼️ Window Redesign
- **Three Columns**: The Roadmap window is now laid out as scan settings on the left, your character and gear slots in the middle, and the dungeon leaderboard on the right. Nothing sits on top of the character model any more, and the help text no longer runs into the title.
- **Scan Settings Column**: Mode, Profile, Focus (and Phase on TBC), the level range, and the Chain Mode, Heroic, Badges and Efficiency toggles are stacked in the order you use them. Calculate Roadmap, Reset (was "R") and Export sit at the bottom of the column.
- **Balanced Gear Slots**: Seven slots on each side of the model (Hands moved to the left column), with the weapon slots in a centred row under the feet.
- **Relic Slot Visible**: Paladins, Shamans and Druids now see their empty relic slot next to the weapons. It used a Libram or Totem texture that Classic clients don't have, so the slot drew as nothing.
- **Uses the Bigger Window**: With the main window now wider (Gear Judge 3.2.0), the settings and leaderboard columns are wider too, so dropdown text and long dungeon names are no longer cut short.
- **Upgrade Summary**: A line under the title shows the dungeon you're viewing, how many upgrades it has and their total score gain.
- **Leaderboard**: Rows show the dungeon name on one line and the score under it, so long names are no longer cut short. The dungeon you're viewing is highlighted. Before your first scan it tells you to press Calculate Roadmap, and it says so when a scan finds no upgrades. The progress bar now shows at the top of the leaderboard.

### 🎚️ Dungeon Level Range
- **Level Range Bar**: A bar under "Filter by Level" sets the lowest and highest dungeon level to check. Drag either gold handle, or click the bar to move the nearer one. Right-click resets it to 1 through your level. Under the bar, a live count shows how many dungeons the next Calculate will check. For example, a level 70 player can set the low end to 60 to see Outland dungeons only.
- **Plan Ahead**: The high end starts at your level and follows you as you level. Raise it to include dungeons and items above your level. Items that need a higher level than the high end are still skipped.
- The low end is saved between sessions. The Calculate Roadmap tooltip shows the active range.

-------------------------------------------------------------------------

## 🚀 v3.0.2

### 🗺️ Forever Dungeon Loot
- **Excavation Site: Wetlands**: The new 26-31 dungeon from the 2 October beta patch is a Roadmap zone, with its 9 equippable boss drops (Saltspine, Shadetooth, Relic Guardian; required levels 26-28).
- **Razorfen Downs and Uldaman Loot**: Both dungeons, which the 2 October patch opened, now list their drops: 29 for Razorfen Downs and 48 for Uldaman, with boss or trash sources. Their loot is unchanged from Classic. Required levels come from Wowhead's Forever database where the item has been seen in the beta.
- **Every Other Forever Dungeon**: The Roadmap now carries loot for every dungeon with a loot table on foreverchanges.pro, 965 more equippable drops. Each drop lists its boss, or Zone Drop for trash. Scarlet Monastery, Dire Maul, Stratholme and Blackrock Spire combine their wings into one Roadmap zone, with the wing named after the boss, for example "Herod (Armory)". The new dungeons are:
	- Shadowfang Keep, Blackfathom Deeps, The Stockade, Gnomeregan and Razorfen Kraul
	- Scarlet Monastery, Zul'Farrak, Maraudon and Sunken Temple
	- Blackrock Depths, Dire Maul, Blackrock Spire, Scholomance and Stratholme

	Each list is the full loot table, Classic and Forever items alike. Recipes, profession parts, shirts and tabards are left out, but librams, idols and totems are kept. Most Classic dungeon items aren't revealed in Forever yet, so their levels are the Classic ones. Items without a required level use the dungeon's minimum level. Forever's six new dungeons (City of Dalaran, The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold, Shaper's Terrace) have no loot listed yet and are not added.
- **No Duplicate Datamined Zones**: Datamined drops now go into the matching dungeon row when the in-game zone name matches its display name. Before, a Deadmines drop recorded as "The Deadmines" created a second row next to the "Deadmines" entry.


-------------------------------------------------------------------------

## 🚀 v3.0.1

### 🗺️ Forever Dungeon Loot
- **Starter Dungeons Seeded**: The Forever database (`D1_Items_Forever.lua`) is no longer blank. It now carries the beta loot tables for Hall of Thanes, Ragefire Chasm, Ruins of Lordaeron, Wailing Caverns and The Deadmines. That's 112 equippable drops with boss sources and required levels. Quest items, keys, bags, pets and recipes are left out. Hall of Thanes (13+) and Ruins of Lordaeron (15+) are new Roadmap zones.

-------------------------------------------------------------------------

## 🚀 v3.0.0

### 🧪 Dynamic Dataminer Integration
- **Live Injection Hook**: The Roadmap scanner now dynamically injects items discovered by the core `SharpiesGearJudge` Dataminer engine.
- **Auto-Zone Generation**: Quest rewards and unknown boss drops will now instantly generate custom Roadmap categories on the fly, accurately labeling the source of the drop.
- **Modern Engine Crash Fix**: Removed legacy API dependencies (`UnitDefense`, etc.) that were triggering fatal UI crashes on the WoW: Forever hybrid client.

### 🛠️ Modern API Support
- **MouseIsOver Crash**: Fixed a fatal engine error on the interactive UI popup caused by the removal of the global `MouseIsOver()` API in WoW 11.0+. Converted all logic to the native `frame:IsMouseOver()` method.

### 🗺️ Pure Dynamic Exploration
- **Legacy Database Wipe**: The hardcoded Vanilla/TBC fallback databases (`D1_Items_Forever.lua`, `D5_Quests_Forever.lua`) have been completely wiped. 
- **100% Organic Injection**: The Roadmap will now load as a completely blank slate. The only items that will populate the UI are those genuinely discovered by testers in the wild via the Dataminer hook.

-------------------------------------------------------------------------

## [v2.3.3]

### ✨ Classic Era Native Support & Dual TOC
* **Dedicated Multi-Client Architecture**: Added `SharpiesGearJudge_Roadmap_Vanilla.toc` (`Interface: 11508`) and `SharpiesGearJudge_Roadmap_TBC.toc` (`Interface: 20505`) matching the core addon. The Era client now loads Roadmap without out-of-date warnings or missing data dependencies.
* **Era Endgame Raids Added**: Integrated **Zul'Gurub** and **Ruins of Ahn'Qiraj (AQ20)** into the Era progression database (`D1_Items.lua` & `ZONE_META`) with full drop tables across all bosses.
* **Context-Aware UI**:
  * On Classic Era: automatically hides TBC-specific UI elements (**Heroic Only**, **Include Badges**, **Badge Efficiency**, and **Content Phase** dropdown).
  * Focus Stat dropdown dynamically serves Era stats (**Weapon Skill**, **Spirit**, **HP5**) while removing TBC-only ratings (**Resilience**, **Expertise**, **Spell Penetration**).
* **Item ID Audit & Cache Safety**:
  * Guarded seasonal TBC Coren Direbrew items (`37127`–`38290`) and TBC pre-patch items (`24101`) in Vanilla tables, preventing permanent `GetItemInfo` cache stalls on Era clients.
  * Added a 3-attempt safety limit on missing item queries in `FinalizeScan` to eliminate infinite retry loops.
  * Fixed `Shadowfang Keep` key discrepancy between `ZONE_META` and `D1_Items.lua`.

-------------------------------------------------------------------------

## [v2.3.2]

### 🐛 Bug Fixes & Improvements
* **Hit Cap Engine Synchronization**: Evaluates hit caps using `SGJ.BuffEngine:GetEffectiveHitRatingBase` to ensure full alignment with core addon talent modifiers (e.g. Shaman `Totem of Wrath`, `Elemental Precision`, `Nature's Guidance`) and raid buff assumptions during upgrade simulations.
* **Dungeon Loot Table Audits & Corrections**: Audited and corrected dungeon drop item IDs in:
  * **The Mechanar (`D2_Items.lua` & `D3_Items.lua`)**: Fixed full loot list alignments including `Helm of the Righteous (ID 28285)`, `Telescopic Sharprifle (ID 28286)`, `Abacus of Violent Odds (ID 28288)`, `Totem of the Void (ID 28248)`, `Capacitus' Cloak of Calibration (ID 28249)`, `Tunic of Assassination (ID 28204)`, `Moonglade Robe (ID 28202)`, and `Vestia's Pauldrons of Inner Grace (ID 28250)`.
  * **The Steamvault (`D2_Items.lua` & `D3_Items.lua`)**: Set `Breastplate of the Righteous (ID 28203)`.
  * **Scholomance (`D1_Items.lua`)**: Corrected `Totem of Sustaining (ID 23200)` and `Lord Blackwood's Blade (ID 23132)`.

-------------------------------------------------------------------------

## [v2.3.1]

### dY?> Bug Fixes
* Fixed an issue where the Roadmap would display Badge of Justice rewards from future patches (e.g. Zul'Aman or Sunwell) when a lower Content Phase was selected.

-------------------------------------------------------------------------

## [v2.3.0]

### ✨ New Features
* **Content Phase Filter (TBC):** New **Content Phase** dropdown (P1–P5) filters which dungeons appear in the leaderboard scan.
  * **Phase 1** (default): Kara / Gruul era — all TBC launch dungeons, **excluding Magister's Terrace**.
  * **Phase 5:** Sunwell patch — includes **Magister's Terrace** (normal and heroic).
  * Setting persists in `SGJ_Settings.ContentPhase` (shared with core SGJ).

### 🔧 Improvements
* **Scoring Profile Fix:** Manual profile overrides in the Roadmap dropdown now correctly run through `ApplyScalers` and the core addon's **Buff Assumptions** engine (hit caps, raid buff credits, stat synergy).
* **Auto-detect profiles** continue to use `GetCurrentWeights()` without double-scaling.

### 🐛 Bug Fixes
* Fixed Roadmap bypassing hit-cap logic when a manual scoring profile was selected, causing inflated hit-item scores (e.g. Magister's Terrace ranking highly for casters who are raid hit-capped).

-------------------------------------------------------------------------

## [v2.2.1]

* Maintenance release (version bump).

-------------------------------------------------------------------------

## [v2.2.0]

* **Fix several simulation and scan issues: allocate a fresh simGear table to avoid reference-caching bugs when computing scores; introduce safer virtual-slot deployment logic for paired slots (rings/weapons) including unique-item checks and proper 2H/oh handling; trigger an automatic recalculation when ChainMode updates virtual gear.**  
* **Add a Hunter-specific filter to avoid simulating thrown weapons.**  
* **Simplify final sorting, then call ResolveConflicts, SaveHistory and RefreshUI after scans, and add an auto-retry when server item data is missing.**  

* **Add a new virtual dungeon DB (D4_Badges.lua) for the G'eras badge vendor and register it in ZONE_META.** 
* **Introduced UI and feature updates in Roadmap.lua: new ShowBadges and SortByEfficiency flags, a FocusStat dropdown to target specific stats, repositioned/stacked controls, refreshed button/tooltips, and stacked checkboxes.** 
* **Modify scanning and scoring logic to return base stats (GetAdjustedScore), pass baseStats into simulation (GetSimulationGains), and enforce a strict focus-stat filter when evaluating upgrades.** 
* **Update coroutine scanning to honor the badge zone toggle, save baseStats during scans, and apply several small cleanup/bugfixes and refactors (conflict resolution, forced pairs, progress bar handling, and UI refresh timing).**

-------------------------------------------------------------------------

## [v2.1.1]

* **Performance and UX overhaul for the Roadmap: localize globals and add recyclable scratch tables and unique-cache for faster scans; cache tooltip scanner.** 
* **Introduces profile override support with a dropdown (OverrideSpec) and RefreshProfileDisplay, plus UpdateRealGearCache to compute real-gear stats for safety-cap adjustments.** 
* **Adds a progress bar, refactors Calculate button placement and tooltip, and improves slot tooltips and model TryOn behavior.** 
* **Simulation engine: reuse Scratch_SimGear, stricter uniqueness handling, adjusted score computation that applies class safety caps/penalties, and GetAdjustedScore wrapper.** 
* **Scan engine reworked to run as a coroutine ticker (StartCoroutineScan) with batched zone scans, candidate prefiltering, gap-filler logic, and leaderboard/top-items collection.** 
* **Misc: InitView/InitSidebar UI reorganizations, InitializeVirtualGear now updates real gear cache, many small cleanups (tostring for pretty names, minor anchor changes, standardized dropdown init).**
* **Overall: faster, non-blocking scans, improved profile handling and more robust simulation logic.**

-------------------------------------------------------------------------

## [v2.1.0]

* **Introduce IgnoredSlots support so users can right-click slots to toggle them out of scans.**
* **Adds Roadmap.IgnoredSlots state, right-click handler to dim/restore slot icons and print status, and skips ignored slots during scanning.**
* **Also adds a small help text under the title and re-anchors the "Calculate Roadmap" button beneath it.** 

-------------------------------------------------------------------------

## [v2.0.2]

### Performance
* **Snapshot Optimization:** Completely rewrote the scanning engine to calculate character stats once per zone instead of per item.
    * *Impact:* Reduces CPU load during "Calculate Roadmap" by ~95%, making scans nearly instant after the initial cache build.

### Improvements
* **Smart Tooltips:** The "Calculate Roadmap" button tooltip now dynamically displays your active settings (Chain Mode status, Level Filter status) and includes a "First Run" notice for new users.
* **Auto-Retry Logic:** The scanner now automatically detects if item data is missing (server lag) and queues a silent retry after 1 second, reducing the need for manual re-clicking.
* **UI Polish:** Added a descriptive tooltip to the "Filter Level" checkbox to explain its functionality clearly.
* **Fixed Exporting: Made the Export window much more user-friendly with a working "Select All" button.

-------------------------------------------------------------------------

## [v2.0.1]

### Features
* **Chain Mode:** Introduced a persistent "Virtual Gear" system.
    * Users can now simulate progression by "equipping" dungeon drops virtually.
    * Subsequent scans compare loot against the virtual set, allowing for accurate "step-by-step" gearing plans.
* **Export to Lab:** Added an **Export** button that generates a string compatible with *The Lab* plugin.
    * Supports exporting both real gear and virtual "Chain Mode" gear.
* **Hover Summaries:** The dungeon leaderboard now displays a tooltip listing the top 3 upgrades and their score gains when hovering over a dungeon name.
* **Dungeon Icons:** Added boss/item icons to the sidebar leaderboard for better visual clarity.

### Improvements
* **Math Engine:** * Upgraded the simulation engine to use `SGJ:GetTotalCharacterScore` directly from the core addon.
    * Added logic to handle "Simple Slots" (Wrists, Back, etc.) correctly in Chain Mode, defaulting to the highest score item when no conflicts exist.
* **UI Layout:**
    * Moved "Filter Level" and "Heroic Only" checkboxes to prevent overlap.
    * Moved "Chain Mode" checkbox to a safe location to fix click-through issues.
    * Increased the Frame Level of the **Reset (R)** button so it is always clickable, even over the 3D model.
* **Visual Feedback:**
    * Added a chat message confirmation when Chain Mode updates your virtual gear (`SGJ Chain: Equipped [Item]...`).
    * Items in the roadmap view now stay "lit up" (saturated) if they are part of your virtual set, even if the current dungeon offers no upgrades for that slot.

### Bug Fixes
* **Dual Wield Display:** Fixed an issue where the 3D model would not display off-hand weapons correctly by forcing an ordered refresh (Main Hand first, then Off-Hand).
* **Persistence Bug:** Fixed a bug where clicking a new dungeon would accidentally revert non-conflicting slots (like Bracers) back to the player's real gear.
* **Global Access:** Fixed an issue where the plugin could not find the main addon's scoring function if loaded separately.

-------------------------------------------------------------------------

## [v2.0.0]
* ** Split from main addon after testing and building, now set as a plugin.