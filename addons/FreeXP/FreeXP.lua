-- FreeXP v0.3.0 - free leveling route helper (WoW Forever, interface 16001)
local ADDON = ...

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local function ClassName(token)
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]) or token
end

local function ClassColor(token)
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
  if c and c.WrapTextInColorCode then return c:WrapTextInColorCode(ClassName(token)) end
  return ClassName(token)
end

local F = CreateFrame("Frame", "FreeXPFrame", UIParent, "BackdropTemplate")
F:Hide()

local stepsCache = {}
local session = { start = 0, gained = 0, lastXP = 0, lastMax = 0 }

-- route helpers ------------------------------------------------------------
local function ActiveRoute()
  local key = FreeXPCharDB.route
  if not key or not FreeXP_Routes[key] then
    -- never fall back to the demo route; prefer a real route for this faction
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local fallback
    for k, r in pairs(FreeXP_Routes) do
      if not r.demo and (not r.faction or r.faction == faction) then
        if not fallback or k < fallback then fallback = k end
      end
    end
    key = fallback or next(FreeXP_Routes)
    FreeXPCharDB.route = key
  end
  return key and FreeXP_Routes[key]
end

local function PlayerRace()
  local _, file, id = UnitRace("player")
  if id == 96 then return "Skyborne" end -- WoW Forever's new race
  file = file or ""
  if file == "Undead" then return "Scourge" end
  if file:lower():find("sky", 1, true) then return "Skyborne" end
  return file
end

local function InList(list, value)
  for _, v in ipairs(list) do if v == value then return true end end
  return false
end

local StepVisible -- defined after the quest helpers

local function StepMatches(step, class, race)
  if step.class and not InList(step.class, class) then return false end
  if step.notClass and InList(step.notClass, class) then return false end
  if step.race and race and not InList(step.race, race) then return false end
  return true
end

local function RebuildSteps()
  local prev = stepsCache[FreeXPCharDB.step]
  wipe(stepsCache)
  local route = ActiveRoute()
  if not route then return end
  local race = PlayerRace()
  local level = UnitLevel("player") or 1
  for _, step in ipairs(route.steps) do
    if StepMatches(step, FreeXPCharDB.class, race) and (not StepVisible or StepVisible(step, level)) then
      table.insert(stepsCache, step)
    end
  end
  -- keep showing the same step if the visible list changed (quest conditions)
  if prev then
    for i, step in ipairs(stepsCache) do
      if step == prev then FreeXPCharDB.step = i break end
    end
  end
  if FreeXPCharDB.step > #stepsCache then FreeXPCharDB.step = math.max(#stepsCache, 1) end
  if FreeXPCharDB.step < 1 then FreeXPCharDB.step = 1 end
end

local function CurrentStep() return stepsCache[FreeXPCharDB.step] end

local function SetWaypoint(step)
  if not (step and step.map and step.x and step.y) then return end
  if not (C_Map and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(step.map)) then return end
  local point = UiMapPoint.CreateFromCoordinates(step.map, step.x / 100, step.y / 100)
  C_Map.SetUserWaypoint(point)
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
  end
end

-- catch-up: read level + completed quests and start where the character is ------
local function QuestDone(id)
  if not id then return false end
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then return C_QuestLog.IsQuestFlaggedCompleted(id) and true or false end
  if IsQuestFlaggedCompleted then return IsQuestFlaggedCompleted(id) and true or false end
  return false
end

local function QuestInLog(id)
  if not id then return false end
  if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then return (C_QuestLog.GetLogIndexForQuestID(id) or 0) > 0 end
  if C_QuestLog and C_QuestLog.IsOnQuest then return C_QuestLog.IsOnQuest(id) and true or false end
  return false
end

local function QuestObjectivesDone(id)
  if not (id and C_QuestLog and C_QuestLog.IsComplete) then return false end
  return C_QuestLog.IsComplete(id) and true or false
end

local function CompletedQuestCount()
  if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
    local ids = C_QuestLog.GetAllCompletedQuestIDs()
    return ids and #ids or 0
  end
  if GetQuestsCompleted then
    local n = 0
    for _ in pairs(GetQuestsCompleted() or {}) do n = n + 1 end
    return n
  end
  return 0
end

-- true = done, false = not done, nil = plain note step we can't check
local function StepDone(step, level)
  if step.turnin then return QuestDone(step.turnin) end
  if step.complete then return QuestDone(step.complete) or QuestObjectivesDone(step.complete) end
  if step.accept then return QuestDone(step.accept) or QuestInLog(step.accept) end
  if step.level then return level >= step.level end
  if step.maxLevel then return level > step.maxLevel end
  return nil
end

-- conditional steps from the source guide: only shown while their condition holds
function StepVisible(step, level)
  if step.minLevel and level < step.minLevel then return false end
  if step.turnedIn then
    for _, q in ipairs(step.turnedIn) do if not QuestDone(q) then return false end end
  end
  if step.notTurnedIn then
    for _, q in ipairs(step.notTurnedIn) do if QuestDone(q) then return false end end
  end
  if step.notOnQuest then
    for _, q in ipairs(step.notOnQuest) do if QuestInLog(q) then return false end end
  end
  if step.onQuest then
    for _, q in ipairs(step.onQuest) do if QuestInLog(q) then return true end end
    return false
  end
  return true
end

local function RouteFits(r, level, faction, race)
  if r.demo then return false end
  if r.faction and r.faction ~= faction then return false end
  if r.races and race and not InList(r.races, race) then return false end
  if r.minLevel and level < r.minLevel then return false end
  if r.maxLevel and level >= r.maxLevel then return false end
  return true
end

-- if the current route doesn't fit this level/faction/race, switch to the most specific one that does.
-- A race's starting-zone route wins while the character is still in its level range.
local function PickRouteForLevel(level)
  local faction = UnitFactionGroup("player")
  local race = PlayerRace()
  local cur = FreeXP_Routes[FreeXPCharDB.route or ""]
  if cur and RouteFits(cur, level, faction, race) then return false end
  local best, bestScore
  for key, r in pairs(FreeXP_Routes) do
    if RouteFits(r, level, faction, race) then
      local score = (r.minLevel or 0) + (r.start and 1000 or 0)
      if not best or score > bestScore or (score == bestScore and key < best) then
        best, bestScore = key, score
      end
    end
  end
  if best and best ~= FreeXPCharDB.route then FreeXPCharDB.route = best ; return true end
  return false
end

-- true if this is a quest step we can check and the character has NOT done it
local function QuestStepOpen(step)
  local d = StepDone(step, 0)
  if not (step.turnin or step.complete or step.accept) then return false end
  return d == false
end

-- Catch-up: start at the first required quest step this character hasn't finished yet.
-- (Looking for the *furthest* finished step fails on this guide, because some quests repeat
-- later in a route, e.g. the Orgrimmar cooking quests, which would jump you to the end.)
-- Optional and group quests never hold you back. A "Reach level N" step stops you only while
-- you're below level N and no earlier required quest is still open.
local function SyncProgress(level)
  local target
  for i, step in ipairs(stepsCache) do
    if QuestStepOpen(step) and not step.optional then
      target = i
      break
    end
    if step.level and level < step.level then
      target = i
      break
    end
  end
  if not target then
    -- everything checkable is done: go to the end, unless a trailing level step is still ahead
    target = math.max(#stepsCache, 1)
  end
  -- back up over travel/note steps right before the target so the directions aren't skipped
  while target > 1 do
    local prev = stepsCache[target - 1]
    if (prev.turnin or prev.complete or prev.accept or prev.level) then break end
    if StepDone(prev, level) then break end
    target = target - 1
  end
  FreeXPCharDB.step = math.min(target, math.max(#stepsCache, 1))
  return math.max(target - 1, 0)
end

local function FullSync(quiet, level)
  level = level or UnitLevel("player")
  PickRouteForLevel(level)
  RebuildSteps()
  local skipped = SyncProgress(level)
  F:Refresh()
  if not quiet then
    local route = ActiveRoute()
    print(string.format("|cff33ff99FreeXP|r: level %d, %d quests done. %s, starting at step %d/%d%s.",
      level, CompletedQuestCount(), route and route.name or "no route", FreeXPCharDB.step, #stepsCache,
      skipped > 0 and string.format(" (skipped %d done)", skipped) or ""))
  end
end

-- UI ---------------------------------------------------------------------------
F:SetSize(360, 150)
F:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 14,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
F:SetBackdropColor(0, 0, 0, 0.8)
F:SetMovable(true)
F:EnableMouse(true)
F:RegisterForDrag("LeftButton")
F:SetClampedToScreen(true)
F:SetScript("OnDragStart", F.StartMoving)
F:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local p, _, rp, x, y = self:GetPoint()
  FreeXPDB.pos = { p, rp, x, y }
end)

local title = F:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 10, -10)
title:SetText("FreeXP")

local close = CreateFrame("Button", nil, F, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", 2, 2)
close:SetScript("OnClick", function() F:Hide() ; FreeXPDB.shown = false end)

-- class dropdown
local dd = CreateFrame("DropdownButton", nil, F, "WowStyle1DropdownTemplate")
dd:SetPoint("TOPRIGHT", -28, -6)
dd:SetWidth(130)

local function IsClassSelected(token) return FreeXPCharDB.class == token end
local function SelectClass(token)
  FreeXPCharDB.class = token
  FullSync(true)
end

dd:SetupMenu(function(_, root)
  root:CreateTitle("Class")
  for _, token in ipairs(CLASSES) do
    root:CreateRadio(ClassColor(token), IsClassSelected, SelectClass, token)
  end
  root:CreateDivider()
  root:CreateButton("Reset to my class", function()
    local _, mine = UnitClass("player")
    SelectClass(mine)
  end)
end)

local stepLabel = F:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
stepLabel:SetPoint("TOPLEFT", 10, -34)

local stepText = F:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
stepText:SetPoint("TOPLEFT", 10, -50)
stepText:SetPoint("RIGHT", -10, 0)
stepText:SetJustifyH("LEFT")
stepText:SetJustifyV("TOP")
stepText:SetHeight(46)

local xpText = F:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
xpText:SetPoint("BOTTOMLEFT", 10, 34)

local function MakeButton(label, w)
  local b = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
  b:SetSize(w, 20)
  b:SetText(label)
  return b
end

local back = MakeButton("< Back", 70)
back:SetPoint("BOTTOMLEFT", 8, 8)
back:SetScript("OnClick", function()
  FreeXPCharDB.step = math.max(1, FreeXPCharDB.step - 1)
  F:Refresh()
end)

local nextB = MakeButton("Next >", 70)
nextB:SetPoint("LEFT", back, "RIGHT", 4, 0)
nextB:SetScript("OnClick", function() F:Advance() end)

local syncB = MakeButton("Sync", 56)
syncB:SetPoint("LEFT", nextB, "RIGHT", 4, 0)
syncB:SetScript("OnClick", function() FullSync() end)
syncB:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText("Sync to this character")
  GameTooltip:AddLine("Reads your level and completed quests and jumps to where you actually are.", 1, 1, 1, true)
  GameTooltip:Show()
end)
syncB:SetScript("OnLeave", GameTooltip_Hide)

local auto = CreateFrame("CheckButton", nil, F, "UICheckButtonTemplate")
auto:SetSize(22, 22)
auto:SetPoint("BOTTOMRIGHT", -90, 7)
local autoLabel = F:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
autoLabel:SetPoint("LEFT", auto, "RIGHT", 0, 0)
autoLabel:SetText("Auto quests")
auto:SetScript("OnClick", function(self) FreeXPDB.autoQuest = self:GetChecked() and true or false end)

function F:Advance()
  if FreeXPCharDB.step < #stepsCache then
    FreeXPCharDB.step = FreeXPCharDB.step + 1
  end
  self:Refresh()
end

local function FormatTime(sec)
  if not sec or sec <= 0 or sec == math.huge then return "--" end
  local h = math.floor(sec / 3600)
  local m = math.floor((sec % 3600) / 60)
  if h > 0 then return string.format("%dh %dm", h, m) end
  return string.format("%dm", m)
end

function F:UpdateXP()
  local cur, max = UnitXP("player"), UnitXPMax("player")
  local elapsed = GetTime() - session.start
  local perHour = elapsed > 60 and (session.gained / elapsed * 3600) or 0
  local toLevel = perHour > 0 and ((max - cur) / perHour * 3600) or nil
  xpText:SetText(string.format("XP/hr: %s   Level in: %s",
    perHour > 0 and BreakUpLargeNumbers(math.floor(perHour)) or "--", FormatTime(toLevel)))
end

function F:Refresh()
  local step = CurrentStep()
  local route = ActiveRoute()
  title:SetText("FreeXP - " .. ClassColor(FreeXPCharDB.class))
  dd:GenerateMenu()
  if step then
    local zone = step.zone and ("  |  " .. step.zone) or ""
    stepLabel:SetText(string.format("%s  |  Step %d / %d%s", route and route.name or "", FreeXPCharDB.step, #stepsCache, zone))
    stepText:SetText(step.text)
    SetWaypoint(step)
  else
    stepLabel:SetText("No steps for this class yet")
    stepText:SetText("")
  end
  auto:SetChecked(FreeXPDB.autoQuest)
  self:UpdateXP()
end

-- auto quest accept / turn-in (hold Shift to skip) ------------------------------
local function AutoOK() return FreeXPDB.autoQuest and not IsShiftKeyDown() end

local function HandleGossip()
  if not AutoOK() or not C_GossipInfo then return end
  for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
    if q.isComplete then C_GossipInfo.SelectActiveQuest(q.questID) return end
  end
  for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
    C_GossipInfo.SelectAvailableQuest(q.questID) return
  end
end

local function HandleGreeting()
  if not AutoOK() then return end
  for i = 1, (GetNumActiveQuests() or 0) do
    local _, complete = GetActiveTitle(i)
    if complete then SelectActiveQuest(i) return end
  end
  if (GetNumAvailableQuests() or 0) > 0 then SelectAvailableQuest(1) end
end

-- conditional steps (onQuest etc.) appear/disappear as the quest log changes
local refreshingConditions = false
local RefreshConditions
RefreshConditions = function(frame)
  if refreshingConditions then return end
  refreshingConditions = true
  local before = #stepsCache
  RebuildSteps()
  frame:Refresh()
  refreshingConditions = false
end

-- events -----------------------------------------------------------------------
F:RegisterEvent("ADDON_LOADED")
F:RegisterEvent("PLAYER_LOGIN")
F:SetScript("OnEvent", function(self, event, ...)
  if event == "ADDON_LOADED" then
    if ... ~= ADDON then return end
    FreeXPDB = FreeXPDB or {}
    if FreeXPDB.autoQuest == nil then FreeXPDB.autoQuest = true end
    if FreeXPDB.shown == nil then FreeXPDB.shown = true end
    FreeXPCharDB = FreeXPCharDB or {}
    FreeXPCharDB.step = FreeXPCharDB.step or 1
    if not FreeXPCharDB.class then
      local _, mine = UnitClass("player")
      FreeXPCharDB.class = mine
    end
  elseif event == "PLAYER_LOGIN" then
    local pos = FreeXPDB.pos
    self:ClearAllPoints()
    if pos then self:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else self:SetPoint("RIGHT", UIParent, "RIGHT", -60, 80) end
    session.start = GetTime()
    session.lastXP, session.lastMax = UnitXP("player"), UnitXPMax("player")
    RebuildSteps()
    if FreeXPDB.shown then self:Show() end
    self:Refresh()
    -- quest-completion data can lag a moment after login, so catch up shortly after
    C_Timer.After(2, function() FullSync() end)
    for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "QUEST_ACCEPTED", "QUEST_TURNED_IN",
      "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "GOSSIP_SHOW", "QUEST_GREETING" }) do
      self:RegisterEvent(e)
    end
    self:RegisterEvent("QUEST_LOG_UPDATE")
  elseif event == "PLAYER_XP_UPDATE" then
    local cur, max = UnitXP("player"), UnitXPMax("player")
    if cur >= session.lastXP then
      session.gained = session.gained + (cur - session.lastXP)
    else -- dinged: rest of old level + new progress
      session.gained = session.gained + (session.lastMax - session.lastXP) + cur
    end
    session.lastXP, session.lastMax = cur, max
    self:UpdateXP()
  elseif event == "PLAYER_LEVEL_UP" then
    local level = ...
    if PickRouteForLevel(level) then
      FullSync(false, level) -- outleveled this route, hop to the next one
    else
      local step = CurrentStep()
      if step and step.level and level >= step.level then self:Advance() end
    end
  elseif event == "QUEST_ACCEPTED" then
    local questID = select(select("#", ...), ...)
    local step = CurrentStep()
    if step and step.accept == questID then self:Advance() end
    RefreshConditions(self)
  elseif event == "QUEST_TURNED_IN" then
    local questID = ...
    local step = CurrentStep()
    if step and step.turnin == questID then self:Advance() end
    RefreshConditions(self)
  elseif event == "QUEST_LOG_UPDATE" then
    RefreshConditions(self)
  elseif event == "QUEST_DETAIL" then
    if AutoOK() then AcceptQuest() end
  elseif event == "QUEST_PROGRESS" then
    if AutoOK() and IsQuestCompletable() then CompleteQuest() end
  elseif event == "QUEST_COMPLETE" then
    if AutoOK() and (GetNumQuestChoices() or 0) <= 1 then GetQuestReward(1) end
  elseif event == "GOSSIP_SHOW" then
    HandleGossip()
  elseif event == "QUEST_GREETING" then
    HandleGreeting()
  end
end)

-- slash command --------------------------------------------------------------------
SLASH_FREEXP1 = "/freexp"
SLASH_FREEXP2 = "/fxp"
SlashCmdList["FREEXP"] = function(msg)
  msg = (msg or ""):lower()
  if msg == "reset" then
    FreeXPCharDB.step = 1
    F:Refresh()
  elseif msg == "sync" then
    FullSync()
  elseif F:IsShown() then
    F:Hide() ; FreeXPDB.shown = false
  else
    F:Show() ; FreeXPDB.shown = true ; F:Refresh()
  end
end
