-- SpellKit: small spell helpers that other Command Center tools share.
-- (Left over from Rotational, which was scrapped on 2026-12-25 - only the parts other tools use are kept.)
--   S.RotKit       spell names / icons / known, your buffs, weapon enchants, which action buttons hold a spell,
--                  a spell box (type a name or ID, or drag a spell in), list up / down / remove buttons
--   S:RotSpecs()   your talent specializations (Forever: one trait tree split into its three columns)
--   S.CurrentSpec() the one you play                    /ccenter specs prints what the game reports
--   S.RotAnimAlpha glow brightness over time (pulse / breathe / flash / heartbeat / steady)
--   your casts are passed to BuffWatcher (S.BuffWatchCast)
-- The S.Rot* names stay so BuffWatcher and HealAssist keep working unchanged.
local _, S = ...
local UI = S.UI
if S.ModuleRev then S:ModuleRev("SpellKit", 1) end

local function G() return S.db.global end
local function combat() return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) end
-- a table we may read (in combat the game hands out secret tables: type() says "table" but ipairs / pairs / # fail)
local function readable(t) return type(t) == "table" and not secret(t) end
local function now() return GetTime() end

local function spellInfo(x)
  if x == nil or x == "" then return nil end
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, t = pcall(C_Spell.GetSpellInfo, tonumber(x) or x)
    if ok and readable(t) and t.spellID then return t.spellID, t.name, t.iconID end
  end
  if GetSpellInfo then
    local ok, name, _, icon, _, _, _, id = pcall(GetSpellInfo, tonumber(x) or x)
    if ok and name then return id or tonumber(x), name, icon end
  end
end
S.RotSpellInfo = spellInfo
local nameCache = {}
local function spellName(id)
  if id == nil then return "?" end
  local c = nameCache[id]; if c then return c end
  local _, n = spellInfo(id)
  if n then nameCache[id] = n end
  return n or ("#" .. tostring(id))
end
local function spellIcon(id) local _, _, i = spellInfo(id); return i or "Interface\\Icons\\INV_Misc_QuestionMark" end
local function known(id)
  if not id then return false end
  if IsPlayerSpell then local ok, k = pcall(IsPlayerSpell, id); if ok and k then return true end end
  if IsSpellKnown then local ok, k = pcall(IsSpellKnown, id); if ok and k then return true end end
  return not (IsPlayerSpell or IsSpellKnown)
end

-- your class's specializations: { { name=, points= } }
-- WoW: Forever has no talent tabs: the whole class is ONE trait tree (C_Traits) with the
-- three classic specializations side by side, and the specialization API only knows the
-- class itself. So: talent tabs if the game has them, else named sub trees, else the one
-- tree split into its three columns by where the talents sit. Points = talents bought.
local CLASS_TREES = {
  WARRIOR = { "Arms", "Fury", "Protection" }, PALADIN = { "Holy", "Protection", "Retribution" },
  HUNTER = { "Beast Mastery", "Marksmanship", "Survival" }, ROGUE = { "Assassination", "Combat", "Subtlety" },
  PRIEST = { "Discipline", "Holy", "Shadow" }, SHAMAN = { "Elemental", "Enhancement", "Restoration" },
  MAGE = { "Arcane", "Fire", "Frost" }, WARLOCK = { "Affliction", "Demonology", "Destruction" },
  DRUID = { "Balance", "Feral Combat", "Restoration" },
}
S.ROT_CLASS_TREES = CLASS_TREES
local function isClassName(name)
  if type(name) ~= "string" then return true end
  local loc, cls = UnitClass("player")
  local n = name:lower()
  return n == "" or n == tostring(loc or ""):lower() or n == tostring(cls or ""):lower()
end
local specLog                -- lines for /ccenter specs
local function slog(...)
  if not specLog then return end
  local t = {}
  for i = 1, select("#", ...) do local v = select(i, ...); t[#t + 1] = secret(v) and "SECRET" or tostring(v) end
  specLog[#specLog + 1] = table.concat(t, " ")
end
local function pc(fn, ...) if type(fn) ~= "function" then return nil end local r = { pcall(fn, ...) } if r[1] then return unpack(r, 2) end end

-- 1) old talent tabs (GetTalentTabInfo)
local function talentTabs()
  local out = {}
  local tabs = pc(GetNumTalentTabs) or 0
  for i = 1, tabs do
    local r = { pcall(GetTalentTabInfo, i) }
    if r[1] then
      local name, pts
      for j = 2, #r do
        local v = r[j]
        if type(v) == "string" and not name and not v:find("[\\/]") and v ~= "" and not tonumber(v) then name = v end
        if type(v) == "number" and v <= 100 and not pts and j > 3 then pts = v end
      end
      if not pts and GetNumTalents and GetTalentInfo then
        pts = 0
        for k = 1, (pc(GetNumTalents, i) or 0) do
          local rr = { pcall(GetTalentInfo, i, k) }
          if rr[1] and type(rr[6]) == "number" then pts = pts + rr[6] end
        end
      end
      if name and not isClassName(name) then out[#out + 1] = { name = name, points = pts or 0 } end
    end
  end
  slog("talent tabs:", tabs, "named:", #out)
  return out
end

-- 2) the specialization API (dual-spec style); only counts if it names real specs
local function specAPI()
  local out = {}
  local SI = C_SpecializationInfo
  local n = pc(GetNumSpecializations) or (SI and pc(SI.GetNumSpecializationsForClassID, select(3, UnitClass("player")))) or 0
  local cur = pc(GetSpecialization) or (SI and pc(SI.GetSpecialization))
  local info = GetSpecializationInfo or (SI and SI.GetSpecializationInfo)
  local raw = {}
  for i = 1, (tonumber(n) or 0) do
    local _, name = pc(info, i)
    raw[#raw + 1] = tostring(name)
    if type(name) == "string" and not isClassName(name) then out[#out + 1] = { name = name, points = (cur == i) and 100 or 0 } end
  end
  slog("spec API: count", n, "current", cur, "names", table.concat(raw, ", "))
  return out
end

-- 3) the trait tree
local function nodeList(configID, treeID)
  local nodes = {}
  local ids = pc(C_Traits.GetTreeNodes, treeID) or {}
  for _, nodeID in ipairs(ids) do
    local ni = pc(C_Traits.GetNodeInfo, configID, nodeID)
    if type(ni) == "table" and not secret(ni) then
      local pts = tonumber(ni.ranksPurchased) or tonumber(ni.currentRank) or 0
      local entry = ni.activeEntry and ni.activeEntry.entryID or (type(ni.entryIDs) == "table" and ni.entryIDs[1])
      nodes[#nodes + 1] = { id = nodeID, x = tonumber(ni.posX), y = tonumber(ni.posY), pts = pts, sub = ni.subTreeID, entry = entry }
    end
  end
  return nodes
end
local function talentName(configID, entryID)
  if not entryID then return "?" end
  local e = pc(C_Traits.GetEntryInfo, configID, entryID)
  local def = type(e) == "table" and e.definitionID and pc(C_Traits.GetDefinitionInfo, e.definitionID)
  if type(def) ~= "table" then return "?" end
  if type(def.overrideName) == "string" and def.overrideName ~= "" then return def.overrideName end
  if def.spellID then return spellName(def.spellID) end
  return "?"
end
-- split talents into 3 groups at the two widest gaps along x (or y if that balances better)
local function splitTree(nodes)
  local best
  for _, axis in ipairs({ "x", "y" }) do
    local list = {}
    for _, n in ipairs(nodes) do if n[axis] then list[#list + 1] = n end end
    if #list >= 6 then
      table.sort(list, function(a, b) return a[axis] < b[axis] end)
      local gaps = {}
      for i = 1, #list - 1 do
        local g = list[i + 1][axis] - list[i][axis]
        if g > 0 then gaps[#gaps + 1] = { i = i, g = g } end
      end
      table.sort(gaps, function(a, b) return a.g > b.g end)
      local minSize = math.max(1, math.floor(#list * 0.15))
      -- widest pair of gaps that leaves every group at least 15% of the talents
      for a = 1, #gaps do
        for b = a + 1, #gaps do
          local c1, c2 = math.min(gaps[a].i, gaps[b].i), math.max(gaps[a].i, gaps[b].i)
          local s1, s2, s3 = c1, c2 - c1, #list - c2
          if s1 >= minSize and s2 >= minSize and s3 >= minSize then
            local score = (gaps[a].g + gaps[b].g) * (math.min(s1, s2, s3) / math.max(s1, s2, s3))
            if not best or score > best.score then best = { score = score, axis = axis, list = list, c1 = c1, c2 = c2 } end
          end
        end
        if best and best.axis == axis then break end
      end
    end
  end
  if not best then return nil end
  local groups = { {}, {}, {} }
  for i, n in ipairs(best.list) do
    local g = groups[(i <= best.c1) and 1 or (i <= best.c2) and 2 or 3]
    g[#g + 1] = n
  end
  return groups, best.axis
end
local function traitTrees()
  local out = {}
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then
    slog("trait API: missing (C_ClassTalents", C_ClassTalents ~= nil, "C_Traits", C_Traits ~= nil, ")")
    return out
  end
  local configID = pc(C_ClassTalents.GetActiveConfigID)
  slog("trait config:", configID)
  if not configID then return out end
  local ci = pc(C_Traits.GetConfigInfo, configID)
  local trees = type(ci) == "table" and ci.treeIDs or {}
  local _, cls = UnitClass("player")
  for _, treeID in ipairs(trees) do
    local nodes = nodeList(configID, treeID)
    local total = 0
    for _, n in ipairs(nodes) do total = total + n.pts end
    -- named sub trees (hero talents style)
    local subs, subOrder = {}, {}
    for _, n in ipairs(nodes) do
      if n.sub then
        if not subs[n.sub] then subs[n.sub] = { pts = 0 }; subOrder[#subOrder + 1] = n.sub end
        subs[n.sub].pts = subs[n.sub].pts + n.pts
      end
    end
    slog("tree", treeID, "talents", #nodes, "points", total, "sub trees", #subOrder)
    for _, sid in ipairs(subOrder) do
      local si = pc(C_Traits.GetSubTreeInfo, configID, sid)
      local name = type(si) == "table" and si.name
      slog("  sub tree", sid, tostring(name), "points", subs[sid].pts)
      if type(name) == "string" and not isClassName(name) then out[#out + 1] = { name = name, points = subs[sid].pts } end
    end
    if #out == 0 and #nodes >= 6 then
      local groups, axis = splitTree(nodes)
      local names = CLASS_TREES[cls] or { "Tree 1", "Tree 2", "Tree 3" }
      if groups then
        for gi, grp in ipairs(groups) do
          local pts, sample = 0, {}
          for _, n in ipairs(grp) do
            pts = pts + n.pts
            if specLog and #sample < 4 then sample[#sample + 1] = talentName(configID, n.entry) end
          end
          slog("  group", gi, "(" .. axis .. ")", names[gi], "talents", #grp, "points", pts, "e.g.", table.concat(sample, ", "))
          out[#out + 1] = { name = names[gi], points = pts }
        end
      else
        slog("  could not split the tree into 3")
      end
    end
  end
  return out
end

-- Reading the talent tree builds a lot of tables (5.7 KB a time), and the talent events below come
-- often on Forever, so they only mark the copy out of date: it's read again at most twice a second
-- (a spec switch shows within half a second), and every 30 s at the latest.
local specCache, specCacheAt, specDirty = nil, -99, false
function S:RotSpecs(fresh)
  if specCache then
    local age = now() - specCacheAt
    if age < 0.5 or (not fresh and not specDirty and age < 30) then return specCache end
  end
  local out = talentTabs()
  if #out == 0 then out = specAPI() end
  if #out == 0 then out = traitTrees() end
  specCache, specCacheAt, specDirty = out, now(), false
  return out
end
-- the specialization you play: most points (or the one the game says is active)
function S.CurrentSpec()
  local best
  for _, sp in ipairs(S:RotSpecs()) do if (sp.points or 0) > 0 and (not best or sp.points > best.points) then best = sp end end
  return best and best.name
end
for _, ev in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "CHARACTER_POINTS_CHANGED",
  "PLAYER_TALENT_UPDATE", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED" }) do
  pcall(S.On, S, ev, function() specDirty = true end)
end
function S:RotSpecsReport()
  specLog = {}
  local _, cls = UnitClass("player")
  slog("class", cls, "| APIs: GetNumTalentTabs", GetNumTalentTabs ~= nil, "GetSpecializationInfo", GetSpecializationInfo ~= nil,
    "C_SpecializationInfo", C_SpecializationInfo ~= nil, "C_ClassTalents", C_ClassTalents ~= nil, "C_Traits", C_Traits ~= nil)
  local ok, err = pcall(function()
    local a = talentTabs(); local b = specAPI(); local c = traitTrees()
    local use = (#a > 0 and a) or (#b > 0 and b) or c
    local parts = {}
    for _, sp in ipairs(use) do parts[#parts + 1] = sp.name .. " " .. tostring(sp.points) end
    slog("=> specs:", #parts > 0 and table.concat(parts, ", ") or "none", "| you're:", tostring(S.CurrentSpec()))
  end)
  if not ok then slog("error:", tostring(err)) end
  specCache = nil
  local lines = specLog
  specLog = nil
  if S.db then G().specsDiag = lines end
  for _, l in ipairs(lines) do print("|cff4fd1c5Command Center|r specs: " .. l) end
end
S:AddCommand("specs", "", "Show which talent specializations the game reports", function() S:RotSpecsReport() end)

local seen = { aura = "unknown" }       -- (what the game let us read last)
local function myAura(nameOrId)
  local a
  local id = tonumber(nameOrId)
  pcall(function()
    if id and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then a = C_UnitAuras.GetPlayerAuraBySpellID(id) end
    if not a then
      local name = id and spellName(id) or nameOrId
      if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then a = C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL")
      elseif AuraUtil and AuraUtil.FindAuraByName then
        local n, _, count = AuraUtil.FindAuraByName(name, "player", "HELPFUL")
        if n then a = { name = n, applications = count } end
      end
    end
  end)
  if a then
    local st = a.applications
    if secret(st) then seen.aura = "partly hidden (stack counts)"; return a, nil end
    seen.aura = "readable"
    return a, tonumber(st) or 0
  end
  return nil
end

-- weapon enchant on main / off hand
local function hasEnchant(hand)
  if not GetWeaponEnchantInfo then return true end
  local ok, hasMain, _, _, _, hasOff = pcall(GetWeaponEnchantInfo)
  if not ok then return true end
  if hand == "off" then
    if not (GetInventoryItemLink and GetInventoryItemLink("player", 17)) then return true end   -- nothing in the off hand
    return hasOff and true or false
  end
  return hasMain and true or false
end

local buttons = {}            -- list of action buttons found
local bfCache, bfAt = {}, 0   -- spell -> its visible buttons (buttonsFor; cleared on bar changes, kept 0.5 s)
local function slotOf(btn)
  local a = btn.action
  if type(a) ~= "number" and btn.GetAttribute then local ok, v = pcall(btn.GetAttribute, btn, "action"); if ok then a = tonumber(v) end end
  if type(a) == "number" and not secret(a) then return a end
end
-- (one plain function for every frame - no new function per frame, the UI has thousands)
local function isActionButton(f)
  return f.IsObjectType and (f:IsObjectType("CheckButton") or f:IsObjectType("Button")) and slotOf(f) and f:GetName() and true or false
end
local function scanButtons()
  if combat() then return end
  local out = {}
  local f = EnumerateFrames and EnumerateFrames()
  while f do
    local ok, yes = pcall(isActionButton, f)
    if ok and yes then out[#out + 1] = f end
    f = EnumerateFrames(f)
  end
  if #out == 0 then
    for _, bar in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton",
      "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }) do
      for i = 1, 12 do local b = _G[bar .. i]; if b and slotOf(b) then out[#out + 1] = b end end
    end
  end
  buttons = out
  wipe(bfCache)
end
S.RotScanButtons = scanButtons

-- the spell an action slot casts (spells and macros)
local function slotSpell(slot)
  if not GetActionInfo then return nil end
  local ok, kind, id = pcall(GetActionInfo, slot)
  if not ok or secret(kind) or secret(id) then return nil end
  if kind == "spell" then return id end
  if kind == "macro" and GetMacroSpell then local ok2, sid = pcall(GetMacroSpell, id); if ok2 and not secret(sid) then return sid end end
end
-- (20 times a second: the answer is kept per spell for half a second, and dropped at once when a
-- bar or a spell changes - it used to check every button's slot and spell on each call)
local function buttonsFor(spellID)
  local t = GetTime()
  if t - bfAt > 0.5 then wipe(bfCache); bfAt = t end
  local hit = spellID and bfCache[spellID]
  if hit then return hit end
  local out = {}
  if spellID then bfCache[spellID] = out end
  local nm = spellName(spellID)
  for _, b in ipairs(buttons) do
    local ok, vis = pcall(b.IsVisible, b)
    if ok and vis then
      local slot = slotOf(b)
      local sid = slot and slotSpell(slot)
      if sid and (sid == spellID or spellName(sid) == nm) then out[#out + 1] = b end
    end
  end
  return out
end

-- how bright the glow is at time t: pulse / breathe / flash / steady / heartbeat
local function animAlpha(anim, t, speed)
  speed = speed or 6
  if anim == "steady" then return 1 end
  if anim == "flash" then return (math.sin(t * speed) > 0) and 1 or 0.12 end
  if anim == "breathe" then return 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * speed * 0.45)) end
  if anim == "heartbeat" then
    local ph = (t * speed / 6) % 1
    if ph < 0.12 then return 1 elseif ph < 0.22 then return 0.45 elseif ph < 0.34 then return 1 end
    return 0.35
  end
  return 0.55 + 0.45 * math.sin(t * speed)              -- pulse
end
S.RotAnimAlpha = animAlpha

-- your casts: the spell ID, or - when the game hides it - the one inside the cast
-- code ("Cast-3-...-<spellID>-..."); other ranks of a spell count by name
local function castSpellID(guid, id)
  if id ~= nil and not secret(id) then return id end
  if guid ~= nil and not secret(guid) and type(guid) == "string" then
    local sid = guid:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if sid then return tonumber(sid) end
  end
end
-- your casts go to BuffWatcher (it tracks the buffs you put up yourself)
S:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, guid, id)
  if unit ~= "player" then return end
  S.__lastPlayerCast = now()
  local sid = castSpellID(guid, id)
  if sid and S.BuffWatchCast then pcall(S.BuffWatchCast, sid, spellName(sid)) end
end)

-- Switching specs fires ACTIONBAR_SLOT_CHANGED for every slot (~120 times at once): each one used to
-- start its own full scan of every frame in the game half a second later = a 7 s freeze. Now all of
-- them share one scan.
local scanPending
local timedScan = S.PerfWrap and S.PerfWrap("SpellKit  scan action buttons", scanButtons) or scanButtons
local function scanSoon()
  wipe(bfCache)                    -- (a bar / spell changed: which button holds what is looked at again)
  if scanPending then return end
  scanPending = true
  C_Timer.After(0.5, function() scanPending = nil; timedScan() end)
end
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_PAGE_CHANGED", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED" }) do
  S:On(ev, scanSoon)
end

-- names of buffs you've had (passives like Maelstrom Weapon can't be looked up by name, only by ID) -
-- learned out of combat, when the game shows them; the spell box uses them
function S:RotLearnAuraNames()
  if combat() or not S.db then return end
  local g = G()
  g.auraNames = type(g.auraNames) == "table" and g.auraNames or {}
  for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
    pcall(function()
      for i = 1, 40 do
        local a = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and C_UnitAuras.GetAuraDataByIndex("player", i, filter)
        if not a or secret(a) then break end
        local nm, id = a.name, a.spellId
        if nm ~= nil and id ~= nil and not secret(nm) and not secret(id) then g.auraNames[nm:lower()] = id end
      end
    end)
  end
end

local function spellBox(parent, w, placeholder, fn)
  local e = UI:Edit(parent, w, 24, placeholder)
  local function take(text)
    local id = spellInfo(text)
    if not id and tonumber(text) then id = spellInfo(tonumber(text)) or tonumber(text) end     -- a spell ID
    if not id and text and text ~= "" then
      pcall(S.RotLearnAuraNames, S)
      local known = G().auraNames
      id = type(known) == "table" and known[text:lower()] or nil                              -- a buff you've had
    end
    if not id then
      UI:Alert("Couldn't find \"" .. tostring(text) .. "\".\n\nSpells: check the spelling, or drag it in from your spellbook.\nBuffs and passives (e.g. Maelstrom Weapon): get the buff on you once out of combat and try again, or type its spell ID.")
      return
    end
    fn(id); e:SetText(""); e:ClearFocus()
  end
  e:SetScript("OnEnterPressed", function(self) take(S.Trim and S.Trim(self:GetText() or "") or self:GetText()) end)
  local function fromCursor()
    if not GetCursorInfo then return end
    local kind, a, b, c = GetCursorInfo()
    local id
    if kind == "spell" then id = c or (C_SpellBook and C_SpellBook.GetSpellBookItemInfo and select(2, pcall(function() return C_SpellBook.GetSpellBookItemInfo(a, b).spellID end))) end
    if kind == "action" and a then id = slotSpell(a) end
    if type(id) == "number" then ClearCursor(); fn(id); e:SetText("") end
  end
  e:SetScript("OnReceiveDrag", fromCursor)
  e:HookScript("OnMouseDown", fromCursor)
  return e
end

local function spellCell(id) return "|T" .. spellIcon(id) .. ":16:16:0:0:64:64:5:59:5:59|t  " .. spellName(id) end

-- a list with up / down / remove for the selected row
local function listControls(parent, tbl, list, y, onChange)
  local function sel() return tbl.selected end
  local function idx() local s = sel(); for i, v in ipairs(list()) do if v == (s and s.ref) then return i end end end
  local up = UI:Button(parent, "Move up", 80, 22, function() local i = idx(); local l = list(); if i and i > 1 then l[i], l[i - 1] = l[i - 1], l[i]; onChange() end end)
  up:SetPoint("TOPLEFT", 14, y)
  local down = UI:Button(parent, "Move down", 90, 22, function() local i = idx(); local l = list(); if i and i < #l then l[i], l[i + 1] = l[i + 1], l[i]; onChange() end end)
  down:SetPoint("LEFT", up, "RIGHT", 4, 0)
  local rm = UI:Button(parent, "|cffff7777Remove|r", 80, 22, function() local i = idx(); if i then table.remove(list(), i); tbl.selected = nil; onChange() end end)
  rm:SetPoint("LEFT", down, "RIGHT", 4, 0)
  return up, down, rm
end

-- shared with BuffWatcher
S.RotKit = {
  spellInfo = spellInfo, spellName = spellName, spellIcon = spellIcon, known = known, myAura = myAura,
  hasEnchant = hasEnchant, buttonsFor = buttonsFor, scanButtons = function() scanButtons() end, combat = combat,
  secret = secret, spellBox = spellBox, spellCell = spellCell, listControls = listControls, slotSpell = slotSpell,
}

-- Rotational was scrapped (user, 2026-12-25): its saved setups and its places on the bars go.
-- (A copy of the setups was kept outside the game.) Runs at every login; does nothing once clean.
local ROT_KEYS = { "rotClass", "rotChar", "rotation", "rotDiag", "rotSpy", "rotationalOff", "rotationalOn" }
local ROT_NAMES = { Rotational = true, ["tool:Rotational"] = true }
local function isRot(v) return ROT_NAMES[v] or (type(v) == "table" and ROT_NAMES[v.label]) end   -- (shortcuts are { label = })
local function dropNames(t)
  if type(t) ~= "table" then return end
  for k in pairs(ROT_NAMES) do t[k] = nil end
  for i = #t, 1, -1 do if isRot(t[i]) then table.remove(t, i) end end
end
local function scrubRotational()
  if not S.db then return end
  local g = G()
  for _, k in ipairs(ROT_KEYS) do g[k] = nil end
  if type(g.rotAuraNames) == "table" then                     -- learned buff names: keep them under the new name
    g.auraNames = type(g.auraNames) == "table" and g.auraNames or {}
    for nm, id in pairs(g.rotAuraNames) do if g.auraNames[nm] == nil then g.auraNames[nm] = id end end
  end
  g.rotAuraNames = nil
  if type(g.moduleRevs) == "table" then g.moduleRevs.Rotational = nil end
  for _, k in ipairs({ "homeSlots", "homeOrder", "barOrder", "barHidden", "dockTools", "toolsOrder", "toolsAdded", "toolsHidden", "toolShortcuts" }) do
    dropNames(g[k])
  end
  if type(g.box) == "table" then
    dropNames(g.box.keys)
    if type(g.box.groups) == "table" then for _, grp in pairs(g.box.groups) do if type(grp) == "table" then dropNames(grp.keys) end end end
  end
end
S.SpellKitScrubRotational = scrubRotational
S:Listen("DB_READY", function() pcall(scrubRotational) end)
if S.db then pcall(scrubRotational) end
