-- FreeXP route data
-- Each step: { text = "...", class = {"MAGE"} (optional filter), minLevel/maxLevel (optional),
--   map = uiMapID, x = 0-100, y = 0-100 (optional waypoint),
--   accept = questID / turnin = questID (auto-advance), level = N (advance when you hit level N) }
-- complete = questID (step is done once the quest's objectives are finished)
-- Route fields: minLevel / maxLevel / faction ("Alliance"/"Horde") let FreeXP auto-pick the right
--   route for a character's level, so an lvl 20 alt starts on the 20+ route, not 1-10.
-- Catch-up (on login, Sync button, /fxp sync): FreeXP checks your level, completed quests and quest log,
--   finds the furthest step you've already done, and starts you on the step after it.
-- Steps with no class filter show for every class. Steps with a class filter only show
-- when that class is picked in the dropdown.
--
-- NOTE: the "Example" route below is only a format demo (demo = true). FreeXP never picks it
-- automatically; real Horde/Alliance 1-60 routes are in Routes_Horde.lua and Routes_Alliance.lua.
-- Added in 0.3.0: step.race = {"Orc", ...} (UnitRace file name, Undead = "Scourge"), step.notClass,
--   step.onQuest / turnedIn / notTurnedIn / notOnQuest (quest conditions), step.zone, step.forever.
--   route.races, route.start = true (race starting zone, preferred while it fits the level).

FreeXP_Routes = FreeXP_Routes or {}

FreeXP_Routes["Example"] = {
  name = "Example route (format demo)",
  demo = true,
  steps = {
    { text = "Welcome to FreeXP! Pick your class in the dropdown, then hit Next." },
    { text = "Grab every quest in your starting area before you leave town." },
    { text = "Warrior: stay topped up on Rage, pull two mobs at a time once you're comfortable.", class = {"WARRIOR"} },
    { text = "Mage: conjure food and water before heading out, drink between pulls.", class = {"MAGE"} },
    { text = "Hunter: tame a pet as soon as your class quest allows it.", class = {"HUNTER"} },
    { text = "Warlock: keep your pet out and Life Tap/drink between fights.", class = {"WARLOCK"} },
    { text = "Priest: shield and wand, save mana where you can.", class = {"PRIEST"} },
    { text = "Rogue: buy poisons when they unlock, keep your weapon skill up.", class = {"ROGUE"} },
    { text = "Paladin: keep your Blessing and Seal up on every pull.", class = {"PALADIN"} },
    { text = "Druid: grab your form quests as soon as you hit the level.", class = {"DRUID"} },
    { text = "Shaman: pick up your totem quests as soon as they unlock.", class = {"SHAMAN"} },
    { text = "Reach level 2.", level = 2 },
    { text = "Visit your class trainer for new spells." },
  },
}
