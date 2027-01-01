FreeXP 0.3.0

Install: put the FreeXP folder in Interface/AddOns, then /fxp to show or hide the window.
/fxp sync re-reads your level and completed quests. /fxp reset goes back to step 1 of the route.

Routes
- Horde 1-60 and Alliance 1-60, from the free GPL-3.0 Hearthbound WoW Forever route (see CREDITS.txt).
- Race starting zones are separate routes: Horde Orc/Troll (Durotar), Tauren (Mulgore),
  Undead (Tirisfal), Skyborne (Zephras Isle); Alliance Human (Elwynn), Dwarf/Gnome (Dun Morogh),
  Night Elf (Teldrassil + Darkshore 12-15), Skyborne (Zephras Isle).
- After the starting zone, routes are level brackets, e.g. "Horde 27-29: Ashenvale & Thousand Needles".
- FreeXP picks the route for your faction, race and level on login, on level up, and on Sync.
  The old "Example" route is a demo only and is never picked automatically.
- Steps for other races or classes are hidden. Steps that only apply while a quest is in your
  log (or after/before another quest) show only while that is true.

Catch-up
On login (2 seconds after), Sync, or /fxp sync, FreeXP picks your route, then starts you on the
first required quest step you haven't finished (accepted quests in your log count as picked up).
Optional and group quests don't hold you back. A "Reach level N" step stops you only while you
are below that level.

Waypoints use the built-in map pin. Steps with no coordinates (some flights, training, notes)
leave the pin alone.
