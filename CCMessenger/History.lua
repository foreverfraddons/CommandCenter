-- CC Messenger player history: everything you did with each player, recorded from what
-- your own game sees (from the day this version is installed):
--   trades (every item and the gold both ways), quests turned in while grouped together,
--   dungeon and raid runs together (with bosses killed), portals you took from a mage in
--   your group, summons you accepted from a warlock, enchants put on your items in the
--   trade window. Saved per account (g.msgHist), by character name; a person's alts are
--   merged when it is shown (S.MainOf), so a later "alt of" still counts.
-- The History tab (own.H.View) shows it in the pop-up chat's side panel and in the full profile.
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerHistory", 3) end
local K = own.K
local H = {}
own.H = H
S.MsgHistory = H

local CAP = { trades = 200, quests = 300, runs = 300, portals = 300, summons = 200, enchants = 200 }
local function sec(v) return issecretvalue and issecretvalue(v) end
local function now() return S.now and S.now() or time() end
local function nameOf(n)
  if type(n) ~= "string" or n == "" or sec(n) then return nil end
  return S.MsgName and S.MsgName(n) or n
end
local function me() return S.MsgName and S.MsgName(S.me) or UnitName("player") end
local function store()
  local g = S.db and S.db.global
  if not g then return nil end
  g.msgHist = type(g.msgHist) == "table" and g.msgHist or {}
  return g.msgHist
end
local function on() local g = S.db and S.db.global; return g and g.msgHistory ~= false end
local function bucket(name, kind)
  local st = store()
  name = nameOf(name)
  if not st or not name or name == me() then return nil end
  local p = st[name]
  if type(p) ~= "table" then p = { first = now() }; st[name] = p end
  p[kind] = type(p[kind]) == "table" and p[kind] or {}
  return p[kind], p
end
local function add(name, kind, entry)
  if not on() then return end
  local list = bucket(name, kind)
  if not list then return end
  entry.t = entry.t or now()
  list[#list + 1] = entry
  local _, p = bucket(name, kind)
  if p then p.last = now() end
  while #list > (CAP[kind] or 200) do table.remove(list, 1) end
  if S.Fire then
    S:Fire("MSGR_HISTORY", nameOf(name))
    S:Fire("MSGR_HISTORY_ADD", nameOf(name), kind, entry)     -- (Find.lua: services you used mark the person)
  end
end
H.Add = add   -- (tests)

-- keep the saved list from growing forever: past MAXP people, the ones you only grouped with
-- (no trade / portal / summon / enchant, no chat, not a friend or contact) go first, oldest first
local MAXP, KEEP = 1500, 1200
local function direct(p)
  return (p.trades and #p.trades > 0) or (p.portals and #p.portals > 0) or (p.summons and #p.summons > 0) or (p.enchants and #p.enchants > 0)
end
local function known(char)
  local function q(fn, ...) if not fn then return false end; local ok, v = pcall(fn, ...); return ok and v and true or false end
  return q(S.HasWhisperThread, S, char) or q(S.IsFriend, S, char) or q(S.IsContact, char)
end
function H.Prune()
  local st = store()
  if not st then return end
  local n, cand = 0, {}
  for char, p in pairs(st) do
    n = n + 1
    if type(p) ~= "table" then st[char] = nil
    elseif not direct(p) and not known(char) then cand[#cand + 1] = { char, p.last or p.first or 0 } end
  end
  if n <= MAXP then return end
  table.sort(cand, function(a, b) return a[2] < b[2] end)
  for i = 1, math.min(#cand, n - KEEP) do st[cand[i][1]] = nil end
end

-- your group right now, by name (no secret names, nobody else's realm label)
local function groupNames()
  local out = {}
  local n, prefix = 0, nil
  if IsInRaid and IsInRaid() then n, prefix = (GetNumGroupMembers and GetNumGroupMembers() or 0), "raid"
  elseif (IsInGroup and IsInGroup()) or (GetNumPartyMembers and GetNumPartyMembers() > 0) then
    n, prefix = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or (GetNumPartyMembers and GetNumPartyMembers()) or 0, "party"
  end
  for i = 1, n do
    local ok, nm = pcall(UnitName, prefix .. i)
    local name = ok and nameOf(nm)
    if name and name ~= me() then out[name] = prefix .. i end
  end
  return out
end
H.GroupNames = groupNames

-- money ------------------------------------------------------------------
local function money(c)
  c = tonumber(c) or 0
  if c <= 0 then return "0g" end
  local gd, sv, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local t = {}
  if gd > 0 then t[#t + 1] = gd .. "g" end
  if sv > 0 then t[#t + 1] = sv .. "s" end
  if cp > 0 and gd == 0 then t[#t + 1] = cp .. "c" end
  return table.concat(t, " ")
end
H.Money = money

---------------------------------------------------------------------------
-- Trades (and enchants put on your item in the "will not be traded" slot)
---------------------------------------------------------------------------
local trade      -- the trade window as last seen: { who, gave, got, gaveMoney, gotMoney, ench, at }
-- enchPos: where the enchant comes in the info's returns (yours: 5th, theirs: 6th)
local function slot(fnInfo, fnLink, i, enchPos)
  local r = { pcall(fnInfo, i) }
  if not r[1] then return nil end
  local name, n, q = r[2], r[4], r[5]
  local ench = r[(enchPos or 6) + 1]
  local link
  if fnLink then local okL, l = pcall(fnLink, i); if okL then link = l end end
  if sec(name) or sec(link) then return nil end
  if (not name or name == "") and not link then return nil, ench end
  return { name = name, link = type(link) == "string" and link or nil, n = tonumber(n) or 1, q = q }, ench
end
local function snapshot()
  if not trade or trade.frozen then return end   -- both sides accepted: what's in the window now is the trade
  local gave, got = {}, {}
  local maxSlots = MAX_TRADABLE_ITEMS or 6
  for i = 1, maxSlots do
    local a = GetTradePlayerItemInfo and slot(GetTradePlayerItemInfo, GetTradePlayerItemLink, i, 5)
    if a then gave[#gave + 1] = a end
    local b = GetTradeTargetItemInfo and slot(GetTradeTargetItemInfo, GetTradeTargetItemLink, i, 6)
    if b then got[#got + 1] = b end
  end
  -- slot 7: your item they enchant (it stays yours); the enchant's name comes with it
  local ench, item
  if GetTradePlayerItemInfo then
    local it, e = slot(GetTradePlayerItemInfo, GetTradePlayerItemLink, (MAX_TRADABLE_ITEMS or 6) + 1, 5)
    if type(e) == "string" and e ~= "" and not sec(e) then ench = e; item = it and (it.link or it.name) end
  end
  local okA, pm = pcall(GetPlayerTradeMoney or function() return 0 end)
  local okB, tm = pcall(GetTargetTradeMoney or function() return 0 end)
  trade.gave, trade.got = gave, got
  trade.gaveMoney = okA and not sec(pm) and tonumber(pm) or 0
  trade.gotMoney = okB and not sec(tm) and tonumber(tm) or 0
  trade.ench, trade.enchItem = ench, item
  trade.at = GetTime()
end
local function commitTrade()
  if not trade or not trade.who then trade = nil return end
  local t = trade
  trade = nil
  if #t.gave > 0 or #t.got > 0 or (t.gaveMoney or 0) > 0 or (t.gotMoney or 0) > 0 then
    add(t.who, "trades", { gave = t.gave, got = t.got, gaveMoney = t.gaveMoney, gotMoney = t.gotMoney })
  end
  if t.ench then add(t.who, "enchants", { ench = t.ench, item = t.enchItem }) end
end
H.CommitTrade = commitTrade
local function tradeEvent(ev, a1, a2)
  if ev == "TRADE_SHOW" then
    local ok, nm = pcall(UnitName, "NPC")
    trade = { who = ok and nameOf(nm) or nil, gave = {}, got = {}, gaveMoney = 0, gotMoney = 0 }
    snapshot()
  elseif ev == "TRADE_CLOSED" then
    -- "Trade complete" may come just before or after the window closes
    local t = trade
    C_Timer.After(1.5, function() if trade == t then trade = nil end end)
  elseif ev == "TRADE_ACCEPT_UPDATE" then
    if trade then
      if a1 == 1 and a2 == 1 then snapshot(); trade.frozen = true else trade.frozen = nil; snapshot() end
    end
  elseif ev == "UI_INFO_MESSAGE" then
    local msg = type(a2) == "string" and a2 or a1
    if trade and type(msg) == "string" and not sec(msg) and ERR_TRADE_COMPLETE and msg == ERR_TRADE_COMPLETE then commitTrade() end
  else
    snapshot()
  end
end

---------------------------------------------------------------------------
-- Quests turned in while grouped
---------------------------------------------------------------------------
local lastTitle
local function questTitle(id)
  if id and C_QuestLog and C_QuestLog.GetTitleForQuestID then
    local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
    if ok and type(t) == "string" and t ~= "" and not sec(t) then return t end
  end
  return lastTitle
end
local function questEvent(ev, id)
  if ev == "QUEST_COMPLETE" then
    local ok, t = pcall(GetTitleText or function() end)
    lastTitle = ok and type(t) == "string" and not sec(t) and t or lastTitle
    return
  end
  local title = questTitle(tonumber(id))
  if not title then return end
  local zone = GetRealZoneText and GetRealZoneText() or nil
  if sec(zone) then zone = nil end
  for name in pairs(groupNames()) do add(name, "quests", { id = tonumber(id), name = title, zone = zone }) end
  lastTitle = nil
end

---------------------------------------------------------------------------
-- Dungeon and raid runs together
---------------------------------------------------------------------------
local function runState()
  local g = S.db and S.db.global
  return g and g.msgHistRun
end
local function setRun(r) if S.db then S.db.global.msgHistRun = r end end
local function closeRun()
  local r = runState()
  if not r then return end
  setRun(nil)
  local dur = math.max(0, (r.last or now()) - (r.start or now()))
  for name in pairs(r.members or {}) do
    add(name, "runs", { t = r.start, name = r.name, kind = r.kind, dur = dur, killed = r.killed or {} })
  end
  H.Prune()
end
H.CloseRun = closeRun
local function noteMembers()
  local r = runState()
  if not r then return end
  r.members = r.members or {}
  for name in pairs(groupNames()) do r.members[name] = true end
  r.last = now()
end
local function where()
  local okI, inInst, kind = pcall(IsInInstance or function() return false end)
  if not okI or not inInst or (kind ~= "party" and kind ~= "raid") then return nil end
  local okN, name = pcall(GetInstanceInfo or function() end)
  if not okN or type(name) ~= "string" or sec(name) then return nil end
  return name, kind
end
local function placeEvent()
  local name, kind = where()
  local r = runState()
  if r and (not name or name ~= r.name) then
    -- left (or went to another instance): a short trip out and back in stays the same run
    if not name and r.last and now() - r.last < 1800 and not r.away then r.away = now(); return end
    if not name and r.away and now() - r.away < 1800 then return end
    closeRun(); r = nil
  end
  if name then
    if r and r.name == name then r.away = nil
    else setRun({ name = name, kind = kind, start = now(), last = now(), members = {}, killed = {} }) end
    noteMembers()
  end
end
local function bossEvent(ev, a1, a2, a3, a4, a5)
  local r = runState()
  if not r then return end
  local name, ok = nil, true
  if ev == "BOSS_KILL" then name = a2 else name = a2; ok = a5 == 1 or a5 == true end
  if not ok or type(name) ~= "string" or sec(name) then return end
  r.killed = r.killed or {}
  for _, k in ipairs(r.killed) do if k == name then return end end
  r.killed[#r.killed + 1] = name
  noteMembers()
end
-- an old run left open (logged out in an instance and came back much later)
local function checkStale()
  local r = runState()
  if r and r.last and now() - r.last > 3600 and not where() then closeRun() end
end

---------------------------------------------------------------------------
-- Portals (a mage in your group opens one and you go through) and summons
---------------------------------------------------------------------------
local PORTALS = { [10059] = true, [11416] = true, [11417] = true, [11418] = true, [11419] = true, [11420] = true,
  [32266] = true, [32267] = true, [33691] = true, [35717] = true, [49360] = true, [49361] = true }
H.PORTALS = PORTALS
local portal        -- { who, dest, at }
local summon        -- { who, area, at }
local lastZone
local function zoneNow()
  local z = GetRealZoneText and GetRealZoneText() or nil
  if sec(z) then return nil end
  return z
end
local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then local ok, n = pcall(C_Spell.GetSpellName, id); if ok and n then return n end end
  if GetSpellInfo then local ok, n = pcall(GetSpellInfo, id); if ok and n then return n end end
end
local function castEvent(unit, _, spellID)
  if type(unit) ~= "string" or sec(spellID) or not PORTALS[spellID] then return end
  if not (unit:match("^party%d") or unit:match("^raid%d")) then return end
  local ok, nm = pcall(UnitName, unit)
  local who = ok and nameOf(nm)
  if not who then return end
  local sn = spellName(spellID) or ""
  local dest = sn:match(":%s*(.+)$") or sn
  portal = { who = who, dest = dest, at = GetTime(), from = zoneNow() }
end
local function teleported()
  local z = zoneNow()
  local moved = z and z ~= lastZone
  if portal and GetTime() - portal.at < 90 and moved and (portal.dest == "" or not z or z:find(portal.dest, 1, true) or portal.dest:find(z, 1, true)) then
    add(portal.who, "portals", { dest = portal.dest ~= "" and portal.dest or z })
    portal = nil
  end
  if summon and GetTime() - summon.at < 130 and moved then
    add(summon.who, "summons", { area = summon.area or z })
    summon = nil
  end
  lastZone = z or lastZone
end
local function summonEvent()
  local who, area
  if C_SummonInfo then
    local ok, w = pcall(C_SummonInfo.GetSummonConfirmSummoner); if ok then who = w end
    local ok2, a = pcall(C_SummonInfo.GetSummonConfirmAreaName); if ok2 then area = a end
  else
    local ok, w = pcall(GetSummonConfirmSummoner or function() end); if ok then who = w end
    local ok2, a = pcall(GetSummonConfirmAreaName or function() end); if ok2 then area = a end
  end
  who = nameOf(who)
  if who then summon = { who = who, area = (not sec(area)) and area or nil, at = GetTime() } end
end
-- accepting the summon is the sure sign; the zone change is the fallback
local function accepted()
  if summon and GetTime() - summon.at < 130 then add(summon.who, "summons", { area = summon.area or zoneNow() }); summon = nil end
end
if C_SummonInfo and C_SummonInfo.ConfirmSummon and hooksecurefunc then hooksecurefunc(C_SummonInfo, "ConfirmSummon", accepted)
elseif ConfirmSummon and hooksecurefunc then hooksecurefunc("ConfirmSummon", accepted) end

---------------------------------------------------------------------------
-- events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SHOW", "TRADE_CLOSED", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED", "TRADE_MONEY_CHANGED",
  "TRADE_ACCEPT_UPDATE", "PLAYER_TRADE_MONEY", "UI_INFO_MESSAGE", "QUEST_COMPLETE", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD",
  "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE", "BOSS_KILL", "ENCOUNTER_END", "UNIT_SPELLCAST_SUCCEEDED", "CONFIRM_SUMMON" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, ...)
  if not S.db then return end
  if e == "UNIT_SPELLCAST_SUCCEEDED" then
    -- fires for every unit all the time: only portal spells go further
    local id = select(3, ...)
    if sec(id) or not PORTALS[id] then return end
  end
  local ok, err = pcall(function(...)
    if e:find("^TRADE") or e == "PLAYER_TRADE_MONEY" or e == "UI_INFO_MESSAGE" then tradeEvent(e, ...)
    elseif e == "QUEST_COMPLETE" or e == "QUEST_TURNED_IN" then questEvent(e, ...)
    elseif e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED_NEW_AREA" then
      if e == "PLAYER_ENTERING_WORLD" then checkStale(); if not H.pruned then H.pruned = true; H.Prune() end end
      placeEvent(); teleported()
    elseif e == "GROUP_ROSTER_UPDATE" then if runState() and where() then noteMembers() end
    elseif e == "BOSS_KILL" or e == "ENCOUNTER_END" then bossEvent(e, ...)
    elseif e == "UNIT_SPELLCAST_SUCCEEDED" then castEvent(...)
    elseif e == "CONFIRM_SUMMON" then summonEvent() end
  end, ...)
  if not ok and S.debugMsgr then print("CC Messenger history:", err) end
end)

---------------------------------------------------------------------------
-- Reading: a person with all their characters
---------------------------------------------------------------------------
function H.For(name)
  local st = store() or {}
  local main = S.MainOf and S.MainOf(name) or name
  local out = { trades = {}, quests = {}, runs = {}, portals = {}, summons = {}, enchants = {}, chars = {}, first = nil }
  for char, p in pairs(st) do
    local m = S.MainOf and S.MainOf(char) or char
    if (S.MsgName and S.MsgName(m) or m) == (S.MsgName and S.MsgName(main) or main) and type(p) == "table" then
      out.chars[#out.chars + 1] = char
      for k in pairs(CAP) do for _, e in ipairs(p[k] or {}) do out[k][#out[k] + 1] = e end end
      if p.first and (not out.first or p.first < out.first) then out.first = p.first end
    end
  end
  for k in pairs(CAP) do table.sort(out[k], function(a, b) return (a.t or 0) > (b.t or 0) end) end
  table.sort(out.chars)
  return out
end
function H.Forget(name)
  local st = store()
  if not st then return end
  local main = S.MainOf and S.MainOf(name) or name
  for char in pairs(st) do
    local m = S.MainOf and S.MainOf(char) or char
    if m == main or char == name then st[char] = nil end
  end
  if S.Fire then S:Fire("MSGR_HISTORY", name) end
end

---------------------------------------------------------------------------
-- The History view
---------------------------------------------------------------------------
local function itemsText(list, moneyC)
  local parts = {}
  for _, it in ipairs(list or {}) do
    local t = it.link or it.name or "?"
    if (it.n or 1) > 1 then t = it.n .. "x " .. t end
    parts[#parts + 1] = t
  end
  if (moneyC or 0) > 0 then parts[#parts + 1] = "|cffffd700" .. money(moneyC) .. "|r" end
  if #parts == 0 then return "|cff8a8a8anothing|r" end
  return table.concat(parts, ", ")
end
local function dstr(t) return date("%d %b", t or 0) end
local function mins(s) s = tonumber(s) or 0; if s < 60 then return "under a minute" end; return math.floor(s / 60 + 0.5) .. " min" end
local KIND = {
  trade = { "Trade", { 1, 0.84, 0 } }, quest = { "Quest", { 0.25, 1, 0.35 } }, dungeon = { "Dungeon", { 0.88, 0.66, 0.5 } },
  raid = { "Raid", { 1, 0.5, 0.25 } }, portal = { "Portal", { 0.56, 0.83, 1 } }, summon = { "Summon", { 0.73, 0.5, 1 } },
  enchant = { "Enchant", { 0.64, 0.21, 0.93 } }, whisper = { "Whisper", { 1, 0.5, 1 } },
}

-- totals shown in the tiles, and the lines for each tab
function H.Summary(name)
  local d = H.For(name)
  local dun, raid = 0, 0
  for _, r in ipairs(d.runs) do if r.kind == "raid" then raid = raid + 1 else dun = dun + 1 end end
  return d, { { #d.trades, "Trades" }, { #d.quests, "Quests together" }, { dun, "Dungeons" }, { raid, "Raids" }, { #d.portals, "Portals taken" }, { #d.enchants, "Enchants" } }, dun, raid
end
function H.Timeline(name, d)
  d = d or H.For(name)
  local ev = {}
  for _, e in ipairs(d.trades) do
    local text
    if #(e.got or {}) > 0 or (e.gotMoney or 0) > 0 then text = "You got " .. itemsText(e.got, e.gotMoney) .. " - you gave " .. itemsText(e.gave, e.gaveMoney)
    else text = "You gave " .. itemsText(e.gave, e.gaveMoney) end
    ev[#ev + 1] = { t = e.t, k = "trade", text = text }
  end
  for _, e in ipairs(d.quests) do ev[#ev + 1] = { t = e.t, k = "quest", text = e.name .. (e.zone and ("  |cff8a8a8a" .. e.zone .. "|r") or "") } end
  for _, e in ipairs(d.runs) do
    local nb = #(e.killed or {})
    ev[#ev + 1] = { t = e.t, k = e.kind == "raid" and "raid" or "dungeon", text = e.name .. " - " .. (nb > 0 and (nb .. (nb == 1 and " boss" or " bosses") .. ", ") or "") .. mins(e.dur) }
  end
  for _, e in ipairs(d.portals) do ev[#ev + 1] = { t = e.t, k = "portal", text = "Portal to " .. (e.dest or "?") .. " (you were in their group)" } end
  for _, e in ipairs(d.summons) do ev[#ev + 1] = { t = e.t, k = "summon", text = "Summoned you" .. (e.area and (" to " .. e.area) or "") } end
  for _, e in ipairs(d.enchants) do ev[#ev + 1] = { t = e.t, k = "enchant", text = e.ench .. (e.item and (" on your " .. e.item) or "") } end
  -- the first whisper you have with them
  local c = S.Conversation and S:Conversation(name)
  local first = c and c.msgs and c.msgs[1]
  if first and first.time then
    local body = first.plain or (S.MailBody and S:MailBody(first)) or ""
    if #body > 50 then body = body:sub(1, 48) .. "..." end
    ev[#ev + 1] = { t = first.time, k = "whisper", text = "First chat: \"" .. body .. "\"" }
  end
  table.sort(ev, function(a, b) return (a.t or 0) > (b.t or 0) end)
  return ev
end

-- build the view into `parent` (it fills it). compact = narrow side panel (3 tiles a row, short tab names)
function H.View(parent, compact)
  local v = CreateFrame("Frame", nil, parent)
  v:SetAllPoints()
  local C = K.C()
  local pad = compact and 8 or 12
  -- tiles
  v.tiles = {}
  local cols = compact and 3 or 6
  local tileH = compact and 34 or 44
  local tileBox = CreateFrame("Frame", nil, v)
  tileBox:SetPoint("TOPLEFT", pad, -pad); tileBox:SetPoint("TOPRIGHT", -pad, -pad)
  tileBox:SetHeight(tileH * math.ceil(6 / cols) + 6 * (math.ceil(6 / cols) - 1))
  for i = 1, 6 do
    local t = CreateFrame("Frame", nil, tileBox)
    t.bg = K.RFill(t, C.card, 6); t.edge = K.REdge(t, C.line, 6)
    t.n = K.Text(t, compact and 14 or 17, C.gold); t.n:SetPoint("TOPLEFT", 7, compact and -4 or -6)
    t.l = K.Text(t, 10, C.muted); t.l:SetPoint("BOTTOMLEFT", 7, compact and 4 or 6); t.l:SetPoint("RIGHT", -4, 0)
    v.tiles[i] = t
  end
  tileBox:SetScript("OnSizeChanged", function(self, w)
    local tw = (w - 6 * (cols - 1)) / cols
    for i, t in ipairs(v.tiles) do
      local r, c = math.floor((i - 1) / cols), (i - 1) % cols
      t:ClearAllPoints(); t:SetSize(tw, tileH); t:SetPoint("TOPLEFT", c * (tw + 6), -r * (tileH + 6))
    end
  end)
  -- tabs
  local list = compact and { { key = "over", label = "Overview" }, { key = "trades", label = "Trades" }, { key = "quests", label = "Quests" }, { key = "runs", label = "Dungeons, raids" }, { key = "svc", label = "Services" } }
    or { { key = "over", label = "Overview" }, { key = "trades", label = "Trades" }, { key = "quests", label = "Quests" }, { key = "runs", label = "Dungeons and raids" }, { key = "svc", label = "Portals, summons, enchants" } }
  v.panes = {}
  local tabs = K.Tabs(v, list, function(k) v:Show_(k) end, 28)
  tabs:SetPoint("TOPLEFT", tileBox, "BOTTOMLEFT", -2, -6)
  local tl = K.Line(v, C.line); tl:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", -pad + 2, 0); tl:SetPoint("RIGHT", v, "RIGHT", 0, 0)
  v.tabs = tabs
  local area = CreateFrame("Frame", nil, v)
  area:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 2, -1); area:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0)
  for _, it in ipairs(list) do
    local sc = K.Scroll(area)
    sc:SetPoint("TOPLEFT", 0, -6); sc:SetPoint("BOTTOMRIGHT", -pad, 4)
    sc:Hide()
    sc.rows = {}
    v.panes[it.key] = sc
  end
  function v:Show_(k)
    self.cur = k
    local panes = {}
    for _, p in pairs(self.panes) do panes[#panes + 1] = p end
    if own.A then own.A.Cross(self.panes[k], panes) else for kk, p in pairs(self.panes) do p:SetShown(kk == k) end end
    self:Fill(k)
  end
  -- text rows: cells = { {text, width share, colour}, ... }; returns the row height
  local function row(sc, i, y, cells, h)
    local r = sc.rows[i]
    if not r then
      r = CreateFrame("Frame", nil, sc.child)
      r.cells = {}
      r.line = K.Line(r, K.C().line); r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT")
      if r.SetHyperlinksEnabled then
        r:SetHyperlinksEnabled(true)
        r:SetScript("OnHyperlinkEnter", function(self, link) GameTooltip:SetOwner(self, "ANCHOR_CURSOR"); pcall(GameTooltip.SetHyperlink, GameTooltip, link); GameTooltip:Show() end)
        r:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
        r:SetScript("OnHyperlinkClick", function(_, link, txt, button) if SetItemRef then pcall(SetItemRef, link, txt, button) end end)
      end
      sc.rows[i] = r
    end
    for _, c in ipairs(r.cells) do c:Hide() end
    local W = sc.child:GetWidth() or 300
    local x, maxH = 0, h or 26
    for j, cell in ipairs(cells) do
      local fs = r.cells[j]
      if not fs then fs = K.Text(r, 11); fs:SetWordWrap(true); fs:SetJustifyV("TOP"); r.cells[j] = fs end
      local w = math.floor(W * cell[2]) - 6
      fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", x, -6); fs:SetWidth(w)
      fs:SetText(cell[1] or "")
      local c = cell[3] or K.C().text
      fs:SetTextColor(c[1], c[2], c[3], 1)
      fs:Show()
      local hh = (fs:GetStringHeight() or 12) + 12
      if hh > maxH then maxH = hh end
      x = x + math.floor(W * cell[2])
    end
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", sc.child, "RIGHT", 0, 0); r:SetHeight(maxH)
    r:Show()
    return maxH
  end
  local function head(sc, i, y, text, col) return row(sc, i, y, { { text, 1, col or K.C().accent } }, 24) end
  function v:Fill(k)
    local sc = self.panes[k]
    if not sc or not self.who then return end
    for _, r in ipairs(sc.rows) do r:Hide() end
    local C = K.C()
    local d, tiles, dun, raid = H.Summary(self.who)
    local y, i = 0, 0
    local function nx(cells, h) i = i + 1; y = y + row(sc, i, y, cells, h) end
    if k == "over" then
      local ev = H.Timeline(self.who, d)
      for n, e in ipairs(ev) do
        if n > 150 then break end
        local kd = KIND[e.k] or { e.k, C.muted }
        nx({ { dstr(e.t), 0.16, C.muted }, { "|c" .. K.Hex(kd[2]) .. kd[1] .. "|r", 0.16 }, { e.text, 0.68 } })
      end
      if #ev == 0 then nx({ { "Nothing yet. Trades, quests, dungeons, raids, portals, summons and enchants with " .. (S.DisplayName and S.DisplayName(self.who) or self.who) .. " show here from now on.", 1, C.muted } }) end
    elseif k == "trades" then
      local gg, gt, ig, it = 0, 0, 0, 0
      for _, e in ipairs(d.trades) do
        gg = gg + (e.gaveMoney or 0); gt = gt + (e.gotMoney or 0)
        for _, x in ipairs(e.gave or {}) do ig = ig + (x.n or 1) end
        for _, x in ipairs(e.got or {}) do it = it + (x.n or 1) end
      end
      i = i + 1; y = y + head(sc, i, y, "Gold you gave |cffffd700" .. money(gg) .. "|r   -   gold you got |cffffd700" .. money(gt) .. "|r   -   items: " .. ig .. " given, " .. it .. " got", C.text)
      nx({ { "Date", 0.16, C.muted }, { "You gave", 0.42, C.muted }, { "You got", 0.42, C.muted } }, 24)
      for _, e in ipairs(d.trades) do nx({ { dstr(e.t), 0.16, C.muted }, { itemsText(e.gave, e.gaveMoney), 0.42 }, { itemsText(e.got, e.gotMoney), 0.42 } }) end
      if #d.trades == 0 then nx({ { "No trades yet.", 1, C.muted } }) end
    elseif k == "quests" then
      i = i + 1; y = y + head(sc, i, y, #d.quests .. (#d.quests == 1 and " quest" or " quests") .. " turned in while grouped together", C.text)
      nx({ { "Quest", 0.48, C.muted }, { "Zone", 0.34, C.muted }, { "Done", 0.18, C.muted } }, 24)
      for _, e in ipairs(d.quests) do nx({ { e.name or "?", 0.48, C.gold }, { e.zone or "", 0.34 }, { dstr(e.t), 0.18, C.muted } }) end
    elseif k == "runs" then
      local function block(kind, title, total)
        i = i + 1; y = y + head(sc, i, y, title .. " - " .. total .. (total == 1 and " run" or " runs") .. " together")
        local by, order = {}, {}
        for _, r in ipairs(d.runs) do
          if (r.kind == "raid") == (kind == "raid") then
            local b = by[r.name]
            if not b then b = { n = 0, last = r }; by[r.name] = b; order[#order + 1] = r.name end
            b.n = b.n + 1
          end
        end
        if #order == 0 then nx({ { "None yet.", 1, C.muted } }) return end
        nx({ { kind == "raid" and "Raid" or "Dungeon", 0.46, C.muted }, { "Runs", 0.16, C.muted }, { "Last run", 0.38, C.muted } }, 24)
        for _, nm in ipairs(order) do
          local b = by[nm]
          local nk = #(b.last.killed or {})
          nx({ { nm, 0.46 }, { tostring(b.n), 0.16, C.gold }, { dstr(b.last.t) .. (nk > 0 and (" - " .. nk .. (nk == 1 and " boss" or " bosses")) or ""), 0.38, C.muted } })
        end
      end
      block("party", "Dungeons", dun)
      y = y + 8
      block("raid", "Raids", raid)
    elseif k == "svc" then
      local pi = S.PlayerInfo and S.PlayerInfo(self.who) or {}
      local cls = pi.classFile
      local by, order = {}, {}
      for _, e in ipairs(d.portals) do local k2 = e.dest or "?"; if not by[k2] then by[k2] = 0; order[#order + 1] = k2 end; by[k2] = by[k2] + 1 end
      table.sort(order, function(a, b) return by[a] > by[b] end)
      i = i + 1; y = y + head(sc, i, y, "Portals taken - " .. #d.portals)
      for _, k2 in ipairs(order) do nx({ { k2, 0.7 }, { tostring(by[k2]), 0.3, C.gold } }) end
      if #d.portals == 0 then nx({ { (cls and cls ~= "MAGE") and "Only mages open portals." or "None yet.", 1, C.muted } }) end
      y = y + 8
      i = i + 1; y = y + head(sc, i, y, "Summons - " .. #d.summons)
      for _, e in ipairs(d.summons) do nx({ { e.area or "?", 0.7 }, { dstr(e.t), 0.3, C.muted } }) end
      if #d.summons == 0 then nx({ { (cls and cls ~= "WARLOCK") and "Only warlocks summon." or "None yet.", 1, C.muted } }) end
      y = y + 8
      i = i + 1; y = y + head(sc, i, y, "Enchants - " .. #d.enchants)
      for _, e in ipairs(d.enchants) do nx({ { e.ench .. (e.item and ("  |cff8a8a8aon " .. e.item .. "|r") or ""), 0.7 }, { dstr(e.t), 0.3, C.muted } }) end
      if #d.enchants == 0 then nx({ { "None yet.", 1, C.muted } }) end
      y = y + 10
      i = i + 1; y = y + row(sc, i, y, { { "Counted from what your game sees: a portal when you were in their group and went through the one they opened, a summon when you accepted theirs, an enchant when they put it on your item in the trade window.", 1, C.dim } })
    end
    sc.child:SetHeight(math.max(y + 6, sc:GetHeight() or 10))
  end
  function v:SetPerson(name)
    self.who = name
    local _, tiles = H.Summary(name)
    for i2, t in ipairs(self.tiles) do t.n:SetText(tostring(tiles[i2][1])); t.l:SetText(tiles[i2][2]) end
    if not self.cur then self.tabs:Select("over"); self:Show_("over") else self:Fill(self.cur) end
  end
  function v:Refresh() if self.who and self:IsVisible() then self:SetPerson(self.who) end end
  S:Listen("MSGR_HISTORY", function() v:Refresh() end)
  return v
end
