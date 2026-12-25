# Roadmap Plugin for Sharpie's Gear Judge (SGJ)

**Version 3.8.0** | Requires **Sharpie's Gear Judge** | Works on **WoW Forever**, **Classic Era** and **TBC Anniversary**

**Roadmap** is a progression planning tool for **Sharpie's Gear Judge**. It scans every dungeon, plus the quest rewards in every zone, to build a personalized "Upgrade Leaderboard" showing which dungeons and quest zones offer the biggest power gains for your character.

## Key Features

### 🧭 Four Views
* **By slot:** every gear slot with the item you wear and its best upgrades from everything scanned, with source, required level, score and gain. Click "Show all" for the rest of a slot; right-click a slot to ignore it.
* **Chain Upgrade:** the dungeon and quest zone ranking. Add single items or a whole dungeon to a planned set, and see what still beats it.
* **My Set:** your character wearing the planned set, the gain over your gear, and where to get each item.
* **Wish List:** the items you want, several per slot, with what each adds over your gear.
* **Details panel:** click any item for its score, what you wear now, every place it comes from and its quest. Add it to your set, try it on, start the guide, or ignore it so it isn't suggested again.

### 🗺️ Dungeon Leaderboard
* Scans every dungeon for your game version:
  * **WoW Forever:** every Forever dungeon with a known loot table, including the new ones such as Hall of Thanes, Ruins of Lordaeron, Excavation Site: Wetlands, City of Dalaran, The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and The Shaper's Terrace (their boss loot plus the rare and zone drops players have seen). Multi-wing dungeons (Scarlet Monastery, Dire Maul, Stratholme, Blackrock Spire) are one row each, with the wing shown next to the boss.
  * **Classic Era:** all Classic dungeons, plus Zul'Gurub and Ruins of Ahn'Qiraj.
  * **TBC Anniversary:** all Classic and TBC dungeons (Normal and Heroic), plus the G'eras badge vendor.
* Ranks them by **Total Upgrade Score**, so you know exactly where to go next.
* Hover a row to see its top 3 upgrades. The dungeon you're viewing is highlighted.

### 📜 Quest Rewards
* **Dungeons | Quests tabs:** the leaderboard ranks dungeons and quest zones separately. Quest zones are scored by the best upgrade per slot that their quests give, and each row shows how many quests give upgrades, how many are in your quest log, and whether you're in that zone.
* **Quest list:** click a quest zone in **Chain Upgrade** to see its quests: each quest's best reward and gain ("best of N" for a choose-one quest), its level and chain step, and whether it's in your log, available now, or at a later level. Hover for the quest giver and where to find them (WoW Forever).
* **World Quests:** each zone gets its own "Quests" row in the leaderboard (for example "Elwynn Forest Quests"), including class, profession and event quests.
* **Dungeon Quests:** rewards from a dungeon's quests sit in that dungeon's row next to its boss loot, marked "Quest:".
* On WoW Forever, about 2,270 equippable quest rewards are included, among them Mount Hyjal and the quests for the new Forever dungeons. Each counts from the level its quest can be picked up, not the lower level printed on the item.
* **Only quests you can get:** rewards from the other faction's quests, other classes' quests and other races' quests are hidden. For example, Zephras Isle and the rest of the Skyborne starting chain only show for Skyborne characters.
* **Holiday quests only during the event:** Darkmoon Faire, Lunar Festival, Midsummer and Scourge Invasion rows show while the event runs (from the in-game calendar).
* **PvP Quests:** Alterac Valley quest rewards have their own entry in the Sources menu, off by default.
* **QuestieDB companion (optional, WoW Forever):** with the free QuestieDB addon installed, the quest list shows which rewards need earlier quests or reputation first, names the quest to start with, and hides quests locked out by one you already did.
* **Guide me (WoW Forever, with Sharpie's Leveling Guide):** click a quest in the list, then **Guide me there**, and the guide walks you to the first quest of its chain, through each quest to the reward, and then back to your chapter.
* **Quest chains:** the Epic Quests and Legendary Quests rows are marked "(quest chains)".
* **Profession quests only with the profession:** rows like "Fishing Quests" show only for characters who have that profession.
* **Only quests you haven't done:** rewards from quests this character has already turned in are left out.
* **One reward per choice:** when a quest lets you pick one of several rewards, the Roadmap suggests at most one of them.

### 🛒 Random-Suffix Greens (WoW Forever)
* **Auction House row:** the random-suffix gear you can buy ("of the Bear", "of the Eagle" ...), about 1,600 bind-on-equip items, ranked like everything else. Every suffix that beats your gear gets its own row in By slot, Chain Upgrade and My Set.
* **Real stats:** each suffix is scored with the exact stats the game gives it at that item level.
* **Where to get it:** world drop, the boss or dungeon that drops it, or the profession that makes it; items that hardly ever sell on the Auction House are marked.
* Random-suffix drops in dungeon loot are scored per suffix too.
* **Other suffixes:** the details panel lists every suffix of the item that beats your gear.
* **Price (with TradeSkillMaster or Auctionator):** the details panel shows the Auction House price from TSM (lowest and market) or, without TSM, from your Auctionator scans.
* On by default; switch it off with **Random-Suffix Greens** in the Sources menu.

### 🏪 Vendors and Reputation (WoW Forever)
* **Vendors row:** gear sold by vendors and reputation quartermasters, ranked like everything else.
* **Where and how much:** a vendor of your faction, its zone (and map coordinates with QuestieDB) and the price.
* **Reputation and rank:** shows what you still need, for example "Requires Honored with The League of Arathor (you: Friendly)". **Only Gear I Can Buy Now** in the Sources menu hides what you can't buy yet.

### 🔨 Crafted Gear (WoW Forever)
* **Crafted row:** about 1,300 pieces of Blacksmithing, Leatherworking, Tailoring, Engineering and Enchanting gear, ranked like everything else.
* **Skill and recipe:** the skill it needs (and yours when you're short) and where to learn it: trainer and fee, the recipe's vendor, quest, the NPC that drops it, or world drop.
* Gear that binds when made only shows if you have the profession; **Only My Professions** in the Sources menu leaves out the rest too.
* Random-suffix crafted gear is one row with the average gain over the suffixes crafting can give.

### ⭐ Wish List
* **Add items** from the details panel, by right-clicking any item row, or by shift-clicking an item link while the Wish List is open. Saved per character.
* **Random-suffix items:** keep one suffix, any suffix of the item, or a loose entry such as "any Shoulder with 'of the Bear', level 27-32".
* **At the Auction House (WoW Forever):** a panel beside it searches for every entry and shows what's for sale, the cheapest upgrade and what it adds. Click an entry to open it in the Auction House; you do the buying. Right-click an entry (or click its **x**) to take it off the list, and **Open Wish List** opens the full list. It sits beside the game's Auction House window, DaylightUI's or ForeverForge Auction's, and floats on its own beside TSM's.
* **Auctionator:** copy the list as a shopping list to import.

### 📍 Zone Quests (WoW Forever, needs QuestieDB)
* **One small list:** type `/sgjq` or click **Zone Quests** in Roadmap to see every quest you can pick up in the zone you're in, for your class, race and level. An optional minimap button (off by default) can be turned on with the **Minimap button** checkbox in the window or `/sgjq minimap`; right-click it to hide it again.
* Done quests, quests that need earlier quests, reputation or a profession you lack, and holiday and repeatable quests are left out; the footer counts what was hidden.
* Quests in your log come first. Gray quests and quests that open within 2 levels are dimmed at the bottom.
* Each row shows the quest level and the giver with map coordinates. Hover for the objectives; click to set a waypoint to the giver (TomTom when installed, else the game's map pin, which DaylightUI's quest marker and arrow follow).
* Updates when you change zone, take or turn in a quest, or level up. Needs the free **QuestieDB** addon.

### 🧰 Scan Settings
* **Mode:** score with PvE or PvP stat weights.
* **Profile:** use your current profile (Auto) or pick another one to plan for a different spec or role.
* **Focus:** only suggest upgrades that carry a chosen stat.
* **Sources menu (Dungeon Loot / Dungeon Quests / World Quests / PvP Quests):** choose what a scan includes, and bring back ignored items. All but PvP Quests are on by default, and your choice is remembered between sessions.
* **Level Range Bar:** drag the two handles to choose which dungeon levels to check. Raise the high end to plan upgrades above your level; raise the low end to focus on endgame dungeons. Right-click resets it to 1 through your level. A live count shows how many dungeons the next scan will check.
* **TBC only:** **Heroic Only**, **Include Badges** and **Sort by Efficiency** (score per badge spent).
* **Shield tanks:** Protection Warriors and Paladins and Shaman tanks are never offered two-handers, since their key abilities need a shield. This can be turned off in Gear Judge with "Shield Tanks: No Two-Handers".

### 📅 Content Phase Filter (TBC)
* **Content Phase** dropdown limits scans to dungeons and badge items available in the current TBC Anniversary phase.
* **Phase 1** (default): Launch-era dungeons — **excludes Magister's Terrace** (patch 2.4 content).
* **Phase 5:** Sunwell patch — includes **Magister's Terrace** (normal and heroic).
* Change phase, then click **Calculate Roadmap** to refresh the leaderboard.

### 🏠 On the Gear Judge Home Page
* The Home page's **Roadmap** card shows the biggest upgrade per slot from your last scan and where it comes from.

### 🛡️ Same Scoring as Gear Judge
* Roadmap uses the core addon's scoring engine, so its numbers match your tooltips: your profile, leveling weights, hit and defense caps, and **Gear for PvP** when it's on.
* It also uses the **Buff Assumptions** from Gear Judge Settings. Enable **Assume Raid Buffed** in SGJ settings so Roadmap stops recommending hit-heavy loot when you already get hit from raid buffs.
* After you equip an item or level up, the next scan uses your new gear and level.

### 🔗 Plan a Set (Chain Upgrade)
* **Plan your path:** add items one at a time, or everything a dungeon offers in one click. Nothing is equipped.
* **Smart comparison:** every dungeon after that is compared with your planned set, not your old gear.
* **My Set** shows the total gain and where each item comes from. An item leaves the set once you equip it. Press **Save my set** to keep it for that character's next login; otherwise it lasts until you log out or reload.

### 🧪 Integration with "The Lab"
* **One-Click Export:** Once you have built your set, click **Export** in **My Set** to generate a data string.
* **Deep Analysis:** Paste this string into **The Lab** plugin to compare stats in detail, or use the Lab's **Roadmap Picks** button to load the Roadmap's picks directly.

### 👗 3D Preview & Visuals
* **Try On:** preview any upgrade, or your whole planned set, on your character model.
* **Slot Analysis:** Click any gear slot in My Set to see its candidate items in the details panel, sorted by score gain.
* **Smart Pairing:** Automatically handles Main Hand / Off-Hand logic, showing you valid weapon combinations.
* **Right-Click Slots:** Ignore slots you don't want to track (e.g. off-hand if you're 2H). Each ring and trinket slot can be ignored on its own.

### 🌍 Translations
* Roadmap is translated into English, German, Spanish (Spain and Latin America), French, Brazilian Portuguese, Russian, Korean and Traditional Chinese. Dungeon and zone names use the game's own names; boss and quest names stay in English.

## Installation

1.  Ensure you have the main addon **Sharpie's Gear Judge** installed.
2.  Place the `SharpiesGearJudge_Roadmap` folder into your `Interface/AddOns` directory.
3.  Reload your UI (`/reload`).
4.  Open Sharpie's Gear Judge and click the **Roadmap** tab.

## Usage

1.  **Pick what to scan:** Set Mode, Profile and Focus, the level range, and which sources (Dungeon Loot, Dungeon Quests, World Quests) to include.
2.  **Set Phase (TBC):** Choose your **Content Phase** from the dropdown (P1 for Kara launch, P5 for Sunwell/MgT).
3.  **Configure Buffs (optional):** In SGJ **Settings → Buff Assumptions**, enable **Assume Raid Buffed** if you run with a full raid comp.
4.  **Calculate:** Click "Calculate Roadmap" to scan eligible dungeons and quest zones.
5.  **View:** **By slot** lists the best upgrades for each gear slot. Switch to **Chain Upgrade** and click a row to see one dungeon or quest zone.
6.  **Plan a set:** press **Add to my set** on an item, or **Add all** for a whole dungeon. The ranking updates to what still beats your set. **My Set** lists it; **Clear my set** starts over.

## Recommended Setup (TBC Anniversary Phase 1)

1. Roadmap → **Content Phase: P1**
2. SGJ Settings → **Assume Raid Buffed: On** (25-Man Full)
3. Click **Calculate Roadmap**

This avoids Magister's Terrace suggestions and scores loot assuming your typical raid buff package.

## Feedback

Found a bug or a missing drop? Come say hi on the **[Discord](https://discord.gg/aYmhmtGxYs)**.
