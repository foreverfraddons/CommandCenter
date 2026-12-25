-- CC Messenger pop-up chats (Design A): small chat windows beside the chat box, like the
-- chat windows along the bottom of facebook.com. Click the name: the profile drops down over
-- the chat; Full profile / History slide a panel out beside the window (Profile | History tabs).
-- The gear drops this chat's settings. Minimise shrinks a window into a round chat head;
-- a click on the head brings it back. The inbox drops up from the chat box's Messenger button.
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerPopups", 3) end
local UI, K, A, P = own.UI, own.K, own.A, own.P
local PU = { wins = {}, order = {}, heads = {} }
own.PU = PU

local W, H = 324, 446
local SIDE_W = 440
local HEAD = 46
local function G() return S.db and S.db.global or {} end
local function short(n) return S.DisplayName and S.DisplayName(n) or (S.Short and S.Short(n)) or n end
local function maxWins() local n = tonumber(G().msgMaxWin) or 3; return math.max(1, math.min(5, n)) end
local function main(who) return P.Main(S.MsgName and S.MsgName(who) or who) end

---------------------------------------------------------------------------
-- one window
---------------------------------------------------------------------------
local function build(who)
  local C = K.C()
  local w = { who = who }
  local f = K.Panel(UIParent, nil, true)
  f:SetSize(W, H)
  f:SetFrameStrata("HIGH"); f:SetToplevel(true)        -- above action bars and other addons
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:Hide()
  w.frame = f
  -- title bar
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT", 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(44)
  head:SetFrameLevel(f:GetFrameLevel() + 20)
  head.bg = K.RFill(head, C.head, 7, "top")
  local hl = K.Line(head, C.line); hl:SetPoint("BOTTOMLEFT"); hl:SetPoint("BOTTOMRIGHT")
  w.av = K.Avatar(head, 30); w.av:SetPoint("LEFT", 8, 0)
  local close = K.IconButton(head, "i_close", 24, function() PU.Close(w.who) end, "Close")
  close:SetPoint("RIGHT", -6, 0)
  local mini = K.GlyphButton(head, "minus", 24, function() PU.Minimize(w.who) end, "Minimise")
  mini:SetPoint("RIGHT", close, "LEFT", -2, 0)
  w.gear = K.IconButton(head, "i_settings", 24, function() w:Toggle("settings") end, "Settings for this chat")
  w.gear:SetPoint("RIGHT", mini, "LEFT", -2, 0)
  local nameBtn = CreateFrame("Button", nil, head)
  nameBtn:SetPoint("LEFT", w.av, "RIGHT", 8, 0); nameBtn:SetPoint("RIGHT", w.gear, "LEFT", -6, 0); nameBtn:SetHeight(34)
  w.name = K.Text(nameBtn, 13, C.accent); w.name:SetPoint("TOPLEFT", 0, -3); w.name:SetPoint("RIGHT", 0, 0)
  w.info = K.Text(nameBtn, 10, C.muted); w.info:SetPoint("TOPLEFT", w.name, "BOTTOMLEFT", 0, -2); w.info:SetPoint("RIGHT", 0, 0)
  nameBtn:SetScript("OnClick", function() w:Toggle("card") end)
  nameBtn:SetScript("OnEnter", function() local c = K.C().gold; w.name:SetTextColor(c[1], c[2], c[3]) end)
  nameBtn:SetScript("OnLeave", function() local c = K.C().accent; w.name:SetTextColor(c[1], c[2], c[3]) end)
  head:EnableMouse(true); head:RegisterForDrag("LeftButton")
  w.head = head
  K.Skin(head, function(self, c) self.bg:SetColorTexture(c.head[1], c.head[2], c.head[3], 1) end)
  -- body: the chat, and the drop-downs inside a clip box so they slide in from the title bar
  local body = K.Clip(f)
  body:SetPoint("TOPLEFT", head, "BOTTOMLEFT"); body:SetPoint("BOTTOMRIGHT", -1, 1)
  w.body = body
  w.thread = P.Thread(body, { maxW = 220, onEscape = function() PU.Minimize(w.who) end,
    onTab = function(back) PU.Cycle(w, back) end,
    onUserType = function() w.cycled = nil end })
  w.card = P.ProfileCard(body, {
    onFull = function() w:Side(true, "profile") end,
    onHistory = function() w:Side(true, "history") end,
    onHide = function() w:Toggle("card", false) end,
    onSearch = function()
      UI:Prompt("Search in your chat with " .. short(w.who) .. ":", w.thread.filter or "", function(q) w.thread:SetFilter(q); w:Toggle("card", false) end)
    end,
  })
  w.card:SetFrameLevel(body:GetFrameLevel() + 10)
  w.card:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0); w.card:SetPoint("RIGHT", body, "RIGHT", 0, 0)
  w.card:Hide()
  w.sett = P.ChatSettings(body, { onAll = function() if own.D and own.D.ShowAllSettings then own.D.ShowAllSettings() end end,
    onRemoved = function(who) PU.Close(who) end })
  w.sett:SetFrameLevel(body:GetFrameLevel() + 12)
  w.sett:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0); w.sett:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
  w.sett:Hide()
  -- the side panel (Profile | History), sliding out from behind the window
  local sideClip = K.Clip(UIParent)
  sideClip:SetSize(SIDE_W + 8, H)
  sideClip:SetFrameStrata("HIGH")
  sideClip:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  sideClip:Hide()
  local side = K.Panel(sideClip, nil, false)
  side:SetSize(SIDE_W, H)
  side:EnableMouse(true)
  side:Hide()
  w.sideClip, w.side = sideClip, side
  w.tabs = P.ProfileTabs(side, true, 40, function(h)
    local x = K.IconButton(h, "i_close", 24, function() w:Side(false) end, "Close")
    x:SetPoint("RIGHT", -6, 0)
    return 4
  end)

  function w:Paint()
    local who = self.who
    self.av:SetPerson(who)
    self.name:SetText(short(who) .. "  |cff8a8a8a" .. (self.open == "card" and "^" or "v") .. "|r")
    local line = K.InfoLine(who)
    local rt = S.MsgReplyTarget and S.MsgReplyTarget(who)
    if rt and S.MsgName and S.MsgName(rt) ~= who then line = "on " .. (S.Short and S.Short(rt) or rt) .. (line ~= "" and (" - " .. line) or "") end
    self.info:SetText(line)
  end
  -- card / settings drop down from the title bar (one at a time)
  function w:Toggle(which, want)
    local isOpen = self.open == which
    if want == nil then want = not isOpen end
    local panels = { card = self.card, settings = self.sett }
    if want then
      for k, p in pairs(panels) do if k ~= which and p:IsShown() then A.Slide(p, false, "down") end end
      self.open = which
      local p = panels[which]
      p:SetPerson(self.who)
      p:ClearAllPoints(); p:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, 0)
      p:SetWidth(self.body:GetWidth() or (W - 2))
      if which == "card" then p:SetHeight(math.min(p:Needed(), (self.body:GetHeight() or 400))) else p:SetHeight(self.body:GetHeight() or (H - 46)) end
      A.Rebase(p)
      A.Slide(p, true, "down")
    else
      if isOpen then self.open = nil end
      A.Slide(panels[which], false, "down")
    end
    self.gear:SetActive(self.open == "settings")
    self:Paint()
  end
  -- the side panel: right of the window, or left when there's no room on the right
  function w:Side(want, tab)
    if want then
      local l, b, ww = self.frame:GetRect()
      local scale = self.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
      local roomRight = l and ((UIParent:GetWidth() or 1920) - (l + ww) * scale) > SIDE_W + 20
      self.sideDir = roomRight and "right" or "left"
      self.sideClip:ClearAllPoints()
      if roomRight then self.sideClip:SetPoint("TOPLEFT", self.frame, "TOPRIGHT", 0, 0)
      else self.sideClip:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", 0, 0) end
      self.side:ClearAllPoints()
      self.side:SetPoint(roomRight and "TOPLEFT" or "TOPRIGHT", self.sideClip, roomRight and "TOPLEFT" or "TOPRIGHT", roomRight and 8 or -8, 0)
      A.Rebase(self.side)
      self.sideClip:Show()
      self.tabs:SetPerson(self.who, tab or "profile")
      if not self.sideOpen then A.Slide(self.side, true, roomRight and "right" or "left") end
      self.sideOpen = true
    elseif self.sideOpen then
      self.sideOpen = false
      A.Slide(self.side, false, self.sideDir == "left" and "left" or "right", function() self.sideClip:Hide() end)
    end
    PU.Layout()
  end
  function w:Refresh(toBottom)
    self:Paint()
    self.thread:Render(toBottom)
    if self.open == "card" then self.card:Refresh() elseif self.open == "settings" then self.sett:Refresh() end
  end
  f:SetScript("OnHide", function() if w.sideOpen then w.sideOpen = false; w.side:Hide(); w.sideClip:Hide() end end)
  return w
end

---------------------------------------------------------------------------
-- placing windows and heads beside the chat box
---------------------------------------------------------------------------
local function anchor() return own.D and own.D.Anchor and own.D.Anchor() end
local function goesLeft()
  local a = anchor()
  if not a then return false end
  local cx = select(1, a:GetCenter())
  return cx and cx > (UIParent:GetWidth() or 1920) / 2
end
local headsBox = CreateFrame("Frame", "CCMsgr_ChatHeads", UIParent)
headsBox:SetSize(HEAD, HEAD)
headsBox:SetFrameStrata("HIGH")
function PU.Layout()
  local a = anchor()
  local left = goesLeft()
  local x = 8
  for _, who in ipairs(PU.order) do
    local w = PU.wins[who]
    if w and w.shown and not w.mini then
      local f = w.frame
      local offset = x
      if w.sideOpen and ((w.sideDir == "left") == (not left)) then
        -- the side panel opens toward the chat box: push this window out past it
        offset = x + SIDE_W + 8
      end
      f:ClearAllPoints()
      if a then
        if left then f:SetPoint("BOTTOMRIGHT", a, "BOTTOMLEFT", -offset, 0) else f:SetPoint("BOTTOMLEFT", a, "BOTTOMRIGHT", offset, 0) end
      else
        f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 380 + offset, 40)
      end
      A.Rebase(f)
      x = offset + W + 8 + ((w.sideOpen and w.sideDir == (left and "left" or "right")) and (SIDE_W + 8) or 0)
    end
  end
  headsBox:ClearAllPoints()
  if a then
    if left then headsBox:SetPoint("BOTTOMRIGHT", a, "BOTTOMLEFT", -x, 0) else headsBox:SetPoint("BOTTOMLEFT", a, "BOTTOMRIGHT", x, 0) end
  else headsBox:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 380 + x, 40) end
  local n = 0
  for _, who in ipairs(PU.order) do
    local hd = PU.heads[who]
    local w = PU.wins[who]
    if hd and w and w.mini and G().msgHeads ~= false then
      hd.holder:ClearAllPoints(); hd.holder:SetPoint("BOTTOM", headsBox, "BOTTOM", 0, n * (HEAD + 8)); hd.holder:Show()
      n = n + 1
    elseif hd then hd.holder:Hide() end
  end
end

local function head(who)
  local hd = PU.heads[who]
  if hd then return hd end
  local holder = CreateFrame("Frame", nil, headsBox)
  holder:SetSize(HEAD, HEAD)
  local b = CreateFrame("Button", nil, holder)
  b:SetSize(HEAD, HEAD); b:SetPoint("CENTER")
  b.av = K.Avatar(b, HEAD); b.av:SetAllPoints()
  b:Hide()
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(_, btn)
    if btn == "RightButton" then
      UI:Menu(nil, { { text = short(who), title = true }, { text = "Open", func = function() PU.Restore(who) end }, { text = "Close", func = function() PU.Close(who) end } })
    else PU.Restore(who) end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(short(who), 1, 0.82, 0)
    local c = S.Conversation and S:Conversation(who)
    local last = c and c.last
    if last then GameTooltip:AddLine((S.MailBody and S:MailBody(last)) or last.plain or "", 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  holder.btn = b
  hd = { holder = holder, btn = b }
  PU.heads[who] = hd
  return hd
end
local function paintHead(who)
  local hd = PU.heads[who]
  if not hd then return end
  local c = S.Conversation and S:Conversation(who)
  hd.btn.av:SetPerson(who)
  hd.btn.av:SetCount(c and c.unread or 0)
end

---------------------------------------------------------------------------
-- open / close / minimise
---------------------------------------------------------------------------
local function touch(who)
  for i, n in ipairs(PU.order) do if n == who then table.remove(PU.order, i) break end end
  table.insert(PU.order, 1, who)
end
-- too many open: the oldest open one becomes a head
local function trim()
  local open = {}
  for _, who in ipairs(PU.order) do local w = PU.wins[who]; if w and w.shown and not w.mini then open[#open + 1] = who end end
  for i = maxWins() + 1, #open do PU.Minimize(open[i], true) end
end

function PU.Open(who, opts)
  opts = opts or {}
  who = main(who)
  if not who or (S.MsgName and who == S.MsgName(S.me)) then return end
  if S.UnhideConversation then S:UnhideConversation(who) end
  local w = PU.wins[who]
  if not w then w = build(who); PU.wins[who] = w end
  local wasShown = w.shown and not w.mini
  w.shown = true
  touch(who)
  if opts.minimized then
    w.mini = true
    if w.frame:IsShown() then w.frame:Hide() end   -- (open but not on screen, e.g. the UI hidden)
    head(who); paintHead(who)
    PU.Layout()
    local hd = PU.heads[who]
    if hd and G().msgHeads ~= false and not hd.btn:IsShown() then A.PopScale(hd.btn, true) end
    return w
  end
  local wasMini = w.mini
  w.mini = false
  if PU.heads[who] then PU.heads[who].holder:Hide() end
  w.thread:SetPerson(who)
  w:Paint()
  trim()
  PU.Layout()
  if not wasShown then A.Pop(w.frame, true, -16) end
  w.frame:Raise()
  w.thread:Render(true)
  if opts.focus then w.thread:Focus() end
  if S.AutoLookup then S:AutoLookup(who) end
  if PU.inbox and PU.inbox:IsShown() then PU.ToggleInbox(false) end
  return w
end
function PU.Close(who)
  who = main(who)
  local w = PU.wins[who]
  if not w then return end
  w.shown, w.mini = false, false
  if w.open then w:Toggle(w.open, false) end
  if w.sideOpen then w:Side(false) end
  for i, n in ipairs(PU.order) do if n == who then table.remove(PU.order, i) break end end
  local hd = PU.heads[who]
  if hd and hd.holder:IsShown() then A.PopScale(hd.btn, false, function() hd.holder:Hide(); PU.Layout() end) end
  A.Pop(w.frame, false, -16, function() PU.Layout() end)
end
function PU.Minimize(who, quiet)
  who = main(who)
  local w = PU.wins[who]
  if not w or not w.shown or w.mini then return end
  if w.open then w:Toggle(w.open, false) end
  if w.sideOpen then w:Side(false) end
  w.mini = true
  local hd = head(who)
  paintHead(who)
  PU.Layout()
  local hx, hy = hd.holder:GetCenter()
  hd.btn:Hide()
  A.ShrinkTo(w.frame, hx, hy, function()
    PU.Layout()
    if G().msgHeads ~= false then A.PopScale(hd.btn, true) end
  end)
end
function PU.Restore(who) return PU.Open(who, { focus = true }) end
-- Tab in an empty box: on to the next person who whispered you (newest first). A chat that
-- Tab itself opened closes again when you tab past it, so cycling leaves no trail of windows.
local function recent()
  local out, seen = {}, {}
  local me = S.MsgName and S.MsgName(S.me)
  for _, c in ipairs(S.Conversations and S:Conversations() or {}) do
    local n = main(c.with)
    local heard = false
    for i = #(c.msgs or {}), math.max(1, #(c.msgs or {}) - 30), -1 do local m = c.msgs[i]; if m and m.who ~= S.me and (S.MsgName and S.MsgName(m.who or "") or m.who) ~= me then heard = true break end end
    if n and heard and not seen[n] and not (S.MsgMuted and S.MsgMuted(n)) then
      seen[n] = true
      local lastIn = 0
      for i = #(c.msgs or {}), 1, -1 do local m = c.msgs[i]; if m and (S.MsgName and S.MsgName(m.who or "") or m.who) ~= me then lastIn = m.time or 0 break end end
      out[#out + 1] = { n, lastIn }
    end
  end
  -- newest whisper to you first (pinned chats don't jump the queue)
  table.sort(out, function(a, b) return a[2] > b[2] end)
  local names = {}
  for i = 1, math.min(12, #out) do names[i] = out[i][1] end
  return names
end
PU.Recent = recent
function PU.Cycle(w, back)
  local list = recent()
  if #list == 0 then return end
  local idx = 0
  for i, n in ipairs(list) do if n == w.who then idx = i break end end
  local nxt
  if idx == 0 then nxt = back and list[#list] or list[1]
  else nxt = list[((idx - 1 + (back and -1 or 1)) % #list) + 1] end
  if not nxt or nxt == w.who then return end
  local was = PU.wins[nxt]
  local wasOpen = was and was.shown and not was.mini
  local wasHead = was and was.shown and was.mini
  -- leaving a chat Tab opened: back to how it was (closed, or a head if it was one)
  if w.cycled == "head" then PU.Minimize(w.who) elseif w.cycled then PU.Close(w.who) end
  local nw = PU.Open(nxt, { focus = true })
  if nw and not wasOpen then nw.cycled = wasHead and "head" or true end
end
-- a new message for a minimised chat: its head bounces
function PU.Pulse(who)
  local hd = PU.heads[main(who) or ""]
  if hd and hd.holder:IsShown() and G().msgHeads ~= false then paintHead(main(who)); A.PopScale(hd.btn, true) end
end
function PU.IsViewing(who)
  local w = PU.wins[main(who)]
  return w and w.shown and not w.mini and w.frame:IsVisible() and true or false
end
function PU.CloseAll() for who in pairs(PU.wins) do PU.Close(who) end end

---------------------------------------------------------------------------
-- inbox (drops up from the chat box's Messenger button)
---------------------------------------------------------------------------
local function buildInbox()
  local C = K.C()
  local f = K.Panel(UIParent, "CCMsgr_Inbox", true)
  f:SetSize(300, 360)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  f:EnableMouse(true)
  f:Hide()
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT", 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(32)
  head.bg = K.RFill(head, C.head, 7, "top")
  local hl = K.Line(head, C.line); hl:SetPoint("BOTTOMLEFT"); hl:SetPoint("BOTTOMRIGHT")
  local t = K.Text(head, 13, C.accent); t:SetPoint("LEFT", 10, 0); t:SetText("Messenger")
  local full = K.Button(head, "Full view", 70, 22, function() PU.ToggleInbox(false); if own.FV then own.FV.Open() end end, "ghost")
  full:SetPoint("RIGHT", -34, 0)
  local gear = K.IconButton(head, "i_settings", 24, function() PU.ToggleInbox(false); if own.D then own.D.ShowAllSettings() end end, "All Messenger settings")
  gear:SetPoint("RIGHT", -6, 0)
  local search = K.Edit(f, 280, 24, "Search or start a chat")
  search:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 9, -8); search:SetPoint("RIGHT", f, "RIGHT", -10, 0)
  search.edit:SetScript("OnEnterPressed", function(self)
    local q = S.Trim and S.Trim(self:GetText() or "") or ""
    if q == "" then return end
    local name   -- (nil: not a player, ignored, or you - MsgPickName already said so)
    if S.MsgPickName then name = S.MsgPickName(q, false) else name = q end
    self:SetText(""); self:ClearFocus()
    if name then PU.Open(name, { focus = true }) end
  end)
  search.onChange = function() if f:IsShown() then PU.RenderInbox() end end
  f.search = search
  f.rows = {}
  f.list = CreateFrame("Frame", nil, f)
  f.list:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -9, -8); f.list:SetPoint("BOTTOMRIGHT", -1, 1)
  f.empty = K.Text(f.list, 12, C.muted); f.empty:SetPoint("TOP", 0, -30); f.empty:SetText("No chats yet. Search a name to start one.")
  return f
end
local function inboxRow(i)
  local f = PU.inbox
  local r = f.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, f.list)
  r:SetHeight(48)
  r.hl = K.RFill(r, { 1, 1, 1, 0 }, 5)
  r.line = K.Line(r, K.C().line); r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT")
  r.av = K.Avatar(r, 32); r.av:SetPoint("LEFT", 9, 0)
  r.name = K.Text(r, 12); r.name:SetPoint("TOPLEFT", r.av, "TOPRIGHT", 9, -1); r.name:SetPoint("RIGHT", -40, 0)
  r.last = K.Text(r, 11, K.C().muted); r.last:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.last:SetPoint("RIGHT", -24, 0)
  r.time = K.Text(r, 10, K.C().dim); r.time:SetPoint("TOPRIGHT", -9, -9)
  r.dot = r:CreateTexture(nil, "OVERLAY"); r.dot:SetSize(10, 10); r.dot:SetPoint("RIGHT", -10, -6); K.Tex(r.dot, UI.MEDIA .. "UI\\disc")
  r:SetScript("OnEnter", function(self) local c = K.C().sel; self.hl:SetColorTexture(c[1], c[2], c[3], 1) end)
  r:SetScript("OnLeave", function(self) self.hl:SetColorTexture(1, 1, 1, 0) end)
  r:SetScript("OnClick", function(self) if self.who then PU.Open(self.who, { focus = true }) end end)
  f.rows[i] = r
  return r
end
function PU.RenderInbox()
  local f = PU.inbox
  if not f then return end
  for _, r in ipairs(f.rows) do r:Hide() end
  local q = (f.search.edit:GetText() or ""):lower()
  local list = S.Conversations and S:Conversations() or {}
  local n, C = 0, K.C()
  for _, c in ipairs(list) do
    local nm = short(c.with) or ""
    if q == "" or nm:lower():find(q, 1, true) then
      n = n + 1
      if n > 6 then break end
      local r = inboxRow(n)
      r.who = c.with
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(n - 1) * 48); r:SetPoint("RIGHT", f.list, "RIGHT", 0, 0)
      r.av:SetPerson(c.with)
      r.name:SetText(nm)
      local last = c.last
      local body = last and ((S.MailBody and S:MailBody(last)) or last.plain) or ""
      if last and last.who == (S.MsgName and S.MsgName(S.me)) then body = "You: " .. body end
      r.last:SetText(body)
      r.time:SetText(last and K.Ago(last.time) or "")
      local unread = (c.unread or 0) > 0
      K.Color(r.name, unread and C.text or C.gold)
      K.Color(r.last, unread and C.text or C.muted)
      r.dot:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1); r.dot:SetShown(unread)
      r:Show()
    end
  end
  f.empty:SetShown(n == 0)
  f:SetHeight(32 + 8 + 24 + 8 + math.max(1, n) * 48 + (n == 0 and 60 or 0) + 2)
end
function PU.ToggleInbox(want, anchorTo)
  if not PU.inbox then PU.inbox = buildInbox() end
  local f = PU.inbox
  if want == nil then want = not f:IsShown() or f.closing end
  if want then
    f.closing = nil
    local a = anchorTo or (own.D and own.D.tab) or anchor()
    f:ClearAllPoints()
    if a then f:SetPoint("BOTTOMRIGHT", a, "TOPRIGHT", 0, 4) else f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 40, 260) end
    A.Rebase(f)
    PU.RenderInbox()
    A.Pop(f, true, -12)
  elseif f:IsShown() and not f.closing then
    f.closing = true
    A.Pop(f, false, -12, function() f.closing = nil end)
  end
end

---------------------------------------------------------------------------
-- keeping everything current
---------------------------------------------------------------------------
local pending
local function refresh()
  if pending then return end
  pending = true
  C_Timer.After(0.05, function()
    pending = false
    for who, w in pairs(PU.wins) do
      if w.shown and not w.mini and w.frame:IsShown() then w:Refresh(false) end
      paintHead(who)
    end
    if PU.inbox and PU.inbox:IsShown() then PU.RenderInbox() end
  end)
end
PU.RefreshSoon = refresh
S:Listen("MSGR_DATA", refresh)
S:Listen("MSGR_STYLE", refresh)
S:Listen("PLAYER_INFO", refresh)
S:Listen("MSGR_LIVE", function(who)
  local w = PU.wins[main(who) or ""]
  if w and w.shown and not w.mini then w.thread:Render(false) end
end)
