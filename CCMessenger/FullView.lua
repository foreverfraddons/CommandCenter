-- CC Messenger full view (Design B): the Messages tab turns the chat box into Messenger.
-- Chats on the left (search, "Online now", your chats), the open chat on the right.
-- Click the name: the profile column (Idea 3's side menu) drops down on the right of the chat;
-- Full profile / History slide the whole profile in over the chat (Back to chat | Profile | History).
-- The gear drops this chat's settings under the title bar. A chat box narrower than 560
-- shows one side at a time (the list, or the chat with a back arrow).
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerFullView", 5) end
local UI, K, A, P = own.UI, own.K, own.A, own.P
local FV = {}
own.FV = FV

local LIST_W = 240
local COL_W = 200
local function short(n) return S.DisplayName and S.DisplayName(n) or (S.Short and S.Short(n)) or n end
local function ME() return S.MsgName and S.MsgName(S.me) or "?" end

local f    -- the view
local function build()
  local C = K.C()
  f = K.Panel(own.ROOT, "CCMsgr_FullView", false)
  f:SetFrameStrata("HIGH")
  f:EnableMouse(true)
  f:Hide()
  -- left: chats -------------------------------------------------------------
  local list = CreateFrame("Frame", nil, f)
  list:SetPoint("TOPLEFT", 1, -1); list:SetPoint("BOTTOMLEFT", 1, 1); list:SetWidth(LIST_W)
  local ll = list:CreateTexture(nil, "BORDER"); ll:SetWidth(1); ll:SetPoint("TOPRIGHT"); ll:SetPoint("BOTTOMRIGHT"); ll:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
  f.list = list
  local search = K.Edit(list, LIST_W - 52, 26, "Search or start a chat")
  search:SetPoint("TOPLEFT", 8, -8)
  search.edit:SetScript("OnEnterPressed", function(self)
    local q = S.Trim and S.Trim(self:GetText() or "") or ""
    if q == "" then return end
    local name   -- (nil: not a player, ignored, or you - MsgPickName already said so)
    if S.MsgPickName then name = S.MsgPickName(q, false) else name = q end
    self:SetText(""); self:ClearFocus()
    if name then FV.Pick(name) end
  end)
  search.onChange = function() if f:IsShown() then FV.RenderList() end end
  f.search = search
  local close = K.IconButton(list, "i_close", 26, function() FV.Close() end, "Back to your chat")
  close:SetPoint("LEFT", search, "RIGHT", 6, 0)
  f.onlineL = K.Text(list, 11, C.muted); f.onlineL:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8); f.onlineL:SetText("Online now")
  f.online = CreateFrame("Frame", nil, list)
  f.online:SetPoint("TOPLEFT", f.onlineL, "BOTTOMLEFT", 0, -5); f.online:SetSize(LIST_W - 16, 34)
  f.onlineBtns = {}
  local ol = K.Line(list, C.line); ol:SetPoint("TOPLEFT", f.online, "BOTTOMLEFT", -8, -7); ol:SetPoint("RIGHT", list, "RIGHT", -1, 0)
  f.rowsBox = K.Scroll(list)
  f.rowsBox:SetPoint("TOPLEFT", f.online, "BOTTOMLEFT", -8, -8); f.rowsBox:SetPoint("BOTTOMRIGHT", -1, 0)
  f.rows = {}
  -- right: the chat ---------------------------------------------------------
  local right = K.Clip(f)
  right:SetPoint("TOPLEFT", list, "TOPRIGHT", 0, 0); right:SetPoint("BOTTOMRIGHT", -1, 1)
  f.right = right
  local head = CreateFrame("Frame", nil, right)
  head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(46)
  head:SetFrameLevel(right:GetFrameLevel() + 30)
  head.bg = K.RFill(head, C.head, 7, "top")
  local hl = K.Line(head, C.line); hl:SetPoint("BOTTOMLEFT"); hl:SetPoint("BOTTOMRIGHT")
  K.Skin(head, function(self, c) self.bg:SetColorTexture(c.head[1], c.head[2], c.head[3], 1) end)
  f.back = K.GlyphButton(head, "back", 26, function() FV.ShowList() end, "Your chats")
  f.back:SetPoint("LEFT", 6, 0); f.back:Hide()
  f.av = K.Avatar(head, 32); f.av:SetPoint("LEFT", 10, 0)
  f.gear = K.IconButton(head, "i_settings", 26, function() FV.Toggle("settings") end, "Settings for this chat")
  f.gear:SetPoint("RIGHT", -8, 0)
  f.invite = K.Button(head, "Invite", 56, 24, function() if f.who then if S.PartyInvite then S:PartyInvite(f.who) elseif InviteUnit then InviteUnit(f.who) end end end)
  f.invite:SetPoint("RIGHT", f.gear, "LEFT", -6, 0)
  local nameBtn = CreateFrame("Button", nil, head)
  nameBtn:SetPoint("LEFT", f.av, "RIGHT", 10, 0); nameBtn:SetPoint("RIGHT", f.invite, "LEFT", -8, 0); nameBtn:SetHeight(36)
  f.name = K.Text(nameBtn, 14, C.accent); f.name:SetPoint("TOPLEFT", 0, -2); f.name:SetPoint("RIGHT")
  f.info = K.Text(nameBtn, 11, C.muted); f.info:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3); f.info:SetPoint("RIGHT")
  nameBtn:SetScript("OnClick", function() FV.Toggle("card") end)
  nameBtn:SetScript("OnEnter", function() local c = K.C().gold; f.name:SetTextColor(c[1], c[2], c[3]) end)
  nameBtn:SetScript("OnLeave", function() local c = K.C().accent; f.name:SetTextColor(c[1], c[2], c[3]) end)
  f.head = head
  local body = CreateFrame("Frame", nil, right)
  body:SetPoint("TOPLEFT", head, "BOTTOMLEFT"); body:SetPoint("BOTTOMRIGHT")
  f.thread = P.Thread(body, { maxW = 300, barH = 40, keepFocus = true })
  f.empty = K.Text(body, 13, C.muted); f.empty:SetPoint("CENTER"); f.empty:SetText("Pick a chat on the left, or search a name.")
  -- profile column: drops down on the right of the chat
  f.card = P.ProfileCard(right, {
    onFull = function() FV.Full(true, "profile") end,
    onHistory = function() FV.Full(true, "history") end,
    onHide = function() FV.Toggle("card", false) end,
    onSearch = function() UI:Prompt("Search in your chat with " .. short(f.who) .. ":", f.thread.filter or "", function(q) f.thread:SetFilter(q); FV.Toggle("card", false) end) end,
  })
  f.card:SetFrameLevel(right:GetFrameLevel() + 20)
  f.card:SetWidth(COL_W)
  f.card:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, 0)
  f.card.edgeL = f.card:CreateTexture(nil, "BORDER"); f.card.edgeL:SetWidth(1); f.card.edgeL:SetPoint("TOPLEFT"); f.card.edgeL:SetPoint("BOTTOMLEFT")
  f.card.edgeL:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
  f.card:Hide()
  -- settings: under the title bar, two columns
  f.sett = P.ChatSettings(right, { cols = 2, onAll = function() if own.D then own.D.ShowAllSettings() end end,
    onRemoved = function() FV.Forget() end })
  f.sett:SetFrameLevel(right:GetFrameLevel() + 22)
  f.sett:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0); f.sett:SetPoint("RIGHT", right, "RIGHT", 0, 0)
  f.sett:Hide()
  -- full profile: slides in over the chat from the right
  local full = CreateFrame("Frame", nil, right)
  full:SetFrameLevel(right:GetFrameLevel() + 40)
  full:SetPoint("TOPLEFT"); full:SetPoint("BOTTOMRIGHT")
  full.bg = K.RFill(full, C.panel, 7)
  K.Skin(full, function(self, c) self.bg:SetColorTexture(c.panel[1], c.panel[2], c.panel[3], 1) end)
  full:EnableMouse(true)
  full:Hide()
  f.full = full
  f.tabs = P.ProfileTabs(full, false, 46, function(h)
    local b = K.Button(h, "Back to chat", 92, 26, function() FV.Full(false) end)
    b:SetPoint("LEFT", 10, 0)
    return 112
  end)
  K.Skin(f, function() if f:IsShown() then FV.Render() end end)
  return f
end

-- layout: two sides, or one at a time when the box is narrow
local function narrow() return (f:GetWidth() or 800) < 560 end
function FV.Layout()
  if not f then return end
  local n = narrow()
  f.list:ClearAllPoints(); f.right:ClearAllPoints()
  if n then
    f.list:SetPoint("TOPLEFT", 1, -1); f.list:SetPoint("BOTTOMRIGHT", -1, 1)
    f.right:SetPoint("TOPLEFT", 1, -1); f.right:SetPoint("BOTTOMRIGHT", -1, 1)
    f.list:SetShown(not f.who or f.showList); f.right:SetShown(f.who ~= nil and not f.showList)
    f.back:SetShown(true); f.av:ClearAllPoints(); f.av:SetPoint("LEFT", f.back, "RIGHT", 6, 0)
  else
    f.list:SetPoint("TOPLEFT", 1, -1); f.list:SetPoint("BOTTOMLEFT", 1, 1); f.list:SetWidth(LIST_W)
    f.right:SetPoint("TOPLEFT", f.list, "TOPRIGHT", 0, 0); f.right:SetPoint("BOTTOMRIGHT", -1, 1)
    f.list:Show(); f.right:Show()
    f.back:Hide(); f.av:ClearAllPoints(); f.av:SetPoint("LEFT", 10, 0)
  end
  f.search:SetWidth((n and (f:GetWidth() or 300) or LIST_W) - 52)
end
function FV.ShowList() f.showList = true; FV.Layout(); FV.RenderList() end

-- the list ----------------------------------------------------------------
local function row(i)
  local r = f.rows[i]
  if r then return r end
  local C = K.C()
  r = CreateFrame("Button", nil, f.rowsBox.child)
  r:SetHeight(52)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = K.RFill(r, { 1, 1, 1, 0 }, 5)
  r.sel = r:CreateTexture(nil, "ARTWORK"); r.sel:SetWidth(2); r.sel:SetPoint("TOPLEFT"); r.sel:SetPoint("BOTTOMLEFT")
  r.av = K.Avatar(r, 34); r.av:SetPoint("LEFT", 10, 0)
  r.name = K.Text(r, 12); r.name:SetPoint("TOPLEFT", r.av, "TOPRIGHT", 9, -1); r.name:SetPoint("RIGHT", -44, 0)
  r.time = K.Text(r, 10, C.dim); r.time:SetPoint("TOPRIGHT", -10, -10)
  r.last = K.Text(r, 11, C.muted); r.last:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4); r.last:SetPoint("RIGHT", -24, 0)
  r.dot = r:CreateTexture(nil, "OVERLAY"); r.dot:SetSize(10, 10); r.dot:SetPoint("RIGHT", -10, -7); K.Tex(r.dot, UI.MEDIA .. "UI\\disc")
  r.pin = r:CreateTexture(nil, "OVERLAY"); r.pin:SetSize(10, 10); r.pin:SetPoint("RIGHT", r.time, "LEFT", -4, 0); K.Tex(r.pin, UI.MEDIA .. "UI\\i_up")
  r:SetScript("OnEnter", function(self) if self.who ~= f.who then local c = K.C().sel; self.bg:SetColorTexture(c[1], c[2], c[3], 0.6) end end)
  r:SetScript("OnLeave", function(self) if self.who ~= f.who then self.bg:SetColorTexture(1, 1, 1, 0) end end)
  r:SetScript("OnClick", function(self, btn)
    if not self.who then return end
    if btn == "RightButton" then
      local who = self.who
      UI:Menu(nil, {
        { text = short(who), title = true },
        { text = "Open as a pop-up", func = function() if own.PU then own.PU.Open(who, { focus = true }) end end },
        { text = "Profile", func = function() FV.Pick(who); FV.Full(true, "profile") end },
        { text = "History", func = function() FV.Pick(who); FV.Full(true, "history") end },
        { text = "Remove from inbox", func = function() if S.DeleteConversation then S:DeleteConversation(who) end; if f.who == who then FV.Forget() else FV.Render() end end },
      })
    else FV.Pick(self.who) end
  end)
  f.rows[i] = r
  return r
end
function FV.RenderList()
  if not f then return end
  local C = K.C()
  for _, r in ipairs(f.rows) do r:Hide() end
  local q = (f.search.edit:GetText() or ""):lower()
  local list = S.Conversations and S:Conversations() or {}
  local n = 0
  for _, c in ipairs(list) do
    local nm = short(c.with) or ""
    if q == "" or nm:lower():find(q, 1, true) then
      n = n + 1
      local r = row(n)
      r.who = c.with
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(n - 1) * 52); r:SetPoint("RIGHT", f.rowsBox.child, "RIGHT", 0, 0)
      r.av:SetPerson(c.with)
      r.name:SetText(nm)
      local last = c.last
      local body = last and ((S.MailBody and S:MailBody(last)) or last.plain) or ""
      if P.Net.Typing(c.with) then body = "typing..." elseif last and last.who == ME() then body = "You: " .. body end
      r.last:SetText(body)
      r.time:SetText(last and K.Ago(last.time) or "")
      local unread = (c.unread or 0) > 0
      K.Color(r.name, unread and C.text or C.gold); K.Color(r.last, unread and C.text or C.muted)
      r.dot:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1); r.dot:SetShown(unread)
      local p = S.MsgPerson and S:MsgPerson(c.with)
      r.pin:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1); r.pin:SetShown(p and p.pinned and true or false)
      local selected = c.with == f.who
      r.bg:SetColorTexture(C.sel[1], C.sel[2], C.sel[3], selected and 1 or 0)
      r.sel:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], selected and 1 or 0)
      r:Show()
    end
  end
  f.rowsBox.child:SetHeight(math.max(n * 52, 10))
  -- online now: contacts and people you chat with who are on
  for _, b in ipairs(f.onlineBtns) do b:Hide() end
  local seen, on = {}, {}
  local function consider(name)
    if not name or seen[name] then return end
    seen[name] = true
    if S.PersonOnline and S.PersonOnline(name) == true then on[#on + 1] = name end
  end
  -- your contacts first (online ones first), then anyone you chat with who's on
  local cts = {}
  for _, nm in ipairs(S.Contacts and S.Contacts() or {}) do
    local m = P.Main(nm)
    if m and not seen[m] then seen[m] = true; cts[#cts + 1] = m end
  end
  table.sort(cts, function(a2, b2) local oa, ob = S.PersonOnline and S.PersonOnline(a2) == true, S.PersonOnline and S.PersonOnline(b2) == true; if oa ~= ob then return oa end; return short(a2) < short(b2) end)
  for _, m in ipairs(cts) do on[#on + 1] = m end
  for _, c in ipairs(list) do consider(c.with) end
  local maxN = math.floor(((f.online:GetWidth() or 220) + 8) / 40)
  for i, name in ipairs(on) do
    if i > maxN then break end
    local b = f.onlineBtns[i]
    if not b then
      b = CreateFrame("Button", nil, f.online); b:SetSize(32, 32)
      b.av = K.Avatar(b, 32); b.av:SetAllPoints()
      b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      b:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
          local who = self.who
          UI:Menu(nil, { { text = short(who), title = true }, { text = "Message", func = function() FV.Pick(who) end },
            { text = (S.IsContact and S.IsContact(who)) and "Remove from contacts" or "Add to contacts", func = function() if S.ToggleContact then S.ToggleContact(who) end; FV.RenderList() end },
            { text = "Services...", func = function() if S.ShowServices then S:ShowServices(who) end end } })
        else FV.Pick(self.who) end
      end)
      b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(short(self.who), 1, 0.82, 0); GameTooltip:Show() end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      f.onlineBtns[i] = b
    end
    b.who = name
    b:ClearAllPoints(); b:SetPoint("LEFT", (i - 1) * 40, 0)
    b.av:SetPerson(name)
    b:Show()
  end
  if #on == 0 then f.onlineL:SetText("Contacts - none yet (right-click someone to add)") else f.onlineL:SetText("Contacts and online now") end
end

-- the chat ----------------------------------------------------------------
function FV.Render()
  if not f then return end
  FV.Layout()
  FV.RenderList()
  local who = f.who
  f.empty:SetShown(not who)
  f.thread.frame:SetShown(who ~= nil)
  f.head:SetShown(who ~= nil)
  if not who then return end
  f.av:SetPerson(who)
  f.name:SetText(short(who) .. "  |cff8a8a8a" .. (f.open == "card" and "^" or "v") .. "|r")
  local line = K.InfoLine(who)
  local rt = S.MsgReplyTarget and S.MsgReplyTarget(who)
  if rt and S.MsgName and S.MsgName(rt) ~= who then line = "on " .. (S.Short and S.Short(rt) or rt) .. (line ~= "" and (" - " .. line) or "") end
  f.info:SetText(line)
  f.thread:Render(false)
  if f.open == "card" then f.card:Refresh() elseif f.open == "settings" then f.sett:Refresh() end
end
function FV.Pick(who)
  if not f then build() end
  who = P.Main(S.MsgName and S.MsgName(who) or who)
  if S.UnhideConversation then S:UnhideConversation(who) end
  if f.who ~= who then
    if f.open then FV.Toggle(f.open, false) end
    if f.fullOpen then FV.Full(false) end
  end
  f.who = who
  f.showList = false
  f.thread:SetPerson(who)
  FV.Render()
  f.thread:Render(true)
  if S.AutoLookup then S:AutoLookup(who) end
end
-- profile column / settings drop down (one at a time)
function FV.Toggle(which, want)
  if not f then return end
  if not f.who and want ~= false then return end
  local panels = { card = f.card, settings = f.sett }
  local isOpen = f.open == which
  if want == nil then want = not isOpen end
  if want then
    for k, p in pairs(panels) do if k ~= which and p:IsShown() then A.Slide(p, false, "down") end end
    f.open = which
    local p = panels[which]
    p:SetPerson(f.who)
    p:ClearAllPoints()
    if which == "card" then
      p:SetPoint("TOPRIGHT", f.head, "BOTTOMRIGHT", 0, 0); p:SetWidth(COL_W)
      p:SetHeight(math.min(p:Needed(), (f.right:GetHeight() or 400) - 46))
    else
      p:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, 0); p:SetWidth(f.right:GetWidth() or 500); p:SetHeight(p:Needed())
    end
    A.Rebase(p)
    A.Slide(p, true, "down")
  else
    if isOpen then f.open = nil end
    A.Slide(panels[which], false, "down")
  end
  f.gear:SetActive(f.open == "settings")
  FV.Render()
end
-- the whole profile, sliding in over the chat
function FV.Full(want, tab)
  if not f then return end
  if not f.who and want then return end
  if want then
    f.tabs:SetPerson(f.who, tab or "profile")
    if not f.fullOpen then
      f.full:ClearAllPoints(); f.full:SetPoint("TOPLEFT", f.right, "TOPLEFT", 0, 0)
      f.full:SetSize(f.right:GetWidth() or 500, f.right:GetHeight() or 400)
      A.Rebase(f.full); A.Slide(f.full, true, "left")
    end
    f.fullOpen = true
  elseif f.fullOpen then
    f.fullOpen = false
    A.Slide(f.full, false, "left")
  end
end

-- the chat on the right went away (removed / wiped): close what belongs to it
function FV.Forget()
  if not f then return end
  if f.open then FV.Toggle(f.open, false) end
  if f.fullOpen then FV.Full(false) end
  f.who = nil
  FV.Render()
end

-- open / close ------------------------------------------------------------
function FV.IsOpen() return f and f:IsShown() and not f.closing and true or false end
function FV.IsViewing(who) return not (own.D and own.D.MatchAlpha and own.D.MatchAlpha() < 0.5) and FV.IsOpen() and f.who ~= nil and f.who == P.Main(S.MsgName and S.MsgName(who) or who) and f.right:IsVisible() end
function FV.Open(who, opts)
  if not f then build() end
  local a = own.D and own.D.Anchor and own.D.Anchor()
  f:ClearAllPoints()
  if a then f:SetAllPoints(a) else f:SetSize(820, 460); f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 40, 40) end
  local wasShown = f:IsShown() and not f.closing
  if who then FV.Pick(who)
  elseif not f.who then local c = S.Conversations and S:Conversations()[1]; if c then FV.Pick(c.with) end end
  FV.Render()
  if not wasShown then
    -- (also when it was still fading out: this replaces the fade, so it doesn't hide at the end)
    f.closing = nil
    local from = f:IsShown() and (f:GetAlpha() or 0) or 0
    f:SetAlpha(from); f:Show()
    A.Tween(f, "cross", A.Dur(0.18), function(p) f:SetAlpha(from + (1 - from) * p) end)
  end
  if own.D and own.D.SetTab then own.D.SetTab(true) end
  if opts and opts.focus and f.who then f.thread:Focus() end
end
function FV.Close()
  if not f or not f:IsShown() or f.closing then return end
  f.closing = true
  if f.open then FV.Toggle(f.open, false) end
  if f.fullOpen then FV.Full(false) end
  A.Tween(f, "cross", A.Dur(0.14), function(p) f:SetAlpha(1 - p) end, function() f.closing = nil; f:Hide(); f:SetAlpha(1) end)
  if own.D and own.D.SetTab then own.D.SetTab(false) end
end
function FV.Toggle_()
  if FV.IsOpen() then FV.Close() else FV.Open() end
end

local pending
local function refresh()
  if pending or not f or not f:IsShown() then return end
  pending = true
  C_Timer.After(0.05, function() pending = false; if f:IsShown() then FV.Render() end end)
end
S:Listen("MSGR_DATA", refresh)
S:Listen("PLAYER_INFO", refresh)
S:Listen("MSGR_LIVE", function() refresh() end)
