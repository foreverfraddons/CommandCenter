-- CC Messenger shared pieces for the pop-up chats and the Messages tab:
--   P.Thread        the chat: bubbles, day breaks, "Seen", "typing...", the message box
--   P.ProfileCard   what clicking a name drops down (Idea 3's side menu)
--   P.FullProfile   the whole profile (with Profile | History tabs around it, see P.ProfileTabs)
--   P.ChatSettings  the gear: settings for one person / chat, and the way to all settings
--   P.Net           "Seen" and "typing..." between two players who both have CC Messenger
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerPanels", 5) end
local UI, K, A = own.UI, own.K, own.A
local P = {}
own.P = P

local function ME() return S.MsgName and S.MsgName(S.me) or "?" end
local function G() return S.db and S.db.global or {} end
local function short(n) return S.DisplayName and S.DisplayName(n) or (S.Short and S.Short(n)) or n end
local function first(n) local s = short(n) or ""; return s:match("^(%S+)") or s end
local function person(who) return S.MsgPerson and S:MsgPerson(who) or nil end
local function setPerson(who, k, v) if S.SetMsgPerson then S:SetMsgPerson(who, k, v) end end
function P.Main(who) return (who and S.MainOf) and S.MainOf(who) or who end

-- muted: no pop-up, no sound, no window (the count still shows)
function S.MsgMuted(who)
  local p = person(P.Main(who))
  local m = p and p.mute
  if not m then return false end
  if m == -1 then return true end
  return (tonumber(m) or 0) > (S.now and S.now() or time())
end
-- open a chat window when they write (per person, default on)
function S.MsgAutoWin(who)
  local p = person(P.Main(who))
  if p and p.win ~= nil then return p.win and true or false end
  return G().msgAutoWin ~= false
end

---------------------------------------------------------------------------
-- "Seen" and "typing..." (addon messages; only to people who are online)
---------------------------------------------------------------------------
local PREFIX = "CCMSG"
local Net = { seen = {}, typing = {} }
P.Net = Net
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
elseif RegisterAddonMessagePrefix then pcall(RegisterAddonMessagePrefix, PREFIX) end
local function online(who) local v = S.PersonOnline and S.PersonOnline(who); if v == nil and S.OnlineState then v = S.OnlineState(who) end; return v == true end
local function sendTo(who, msg)
  if not who or not online(who) then return end
  local target = (S.MsgReplyTarget and S.MsgReplyTarget(who)) or who
  target = (S.MsgSendTarget and S.MsgSendTarget(target)) or target
  local f = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if f then pcall(f, PREFIX, msg, "WHISPER", target) end
end
local lastSeenSent, lastTypeSent, seenLater = {}, {}, {}
function Net.SendSeen(who)
  if G().msgSendSeen == false then return end
  local p = person(P.Main(who))
  if p and p.noSeen then return end
  local t = GetTime()
  if lastSeenSent[who] and t - lastSeenSent[who] < 3 then
    -- a quick run of messages: one more "seen" after the run, so the last one shows as seen too
    if not seenLater[who] then
      seenLater[who] = true
      C_Timer.After(3, function()
        seenLater[who] = nil
        if G().msgSendSeen == false then return end
        local p2 = person(P.Main(who))
        if p2 and p2.noSeen then return end
        lastSeenSent[who] = GetTime(); sendTo(who, "seen")
      end)
    end
    return
  end
  lastSeenSent[who] = t
  sendTo(who, "seen")
end
function Net.SendTyping(who)
  if G().msgSendTyping == false then return end
  local t = GetTime()
  if lastTypeSent[who] and t - lastTypeSent[who] < 4 then return end
  lastTypeSent[who] = t
  sendTo(who, "typing")
end
function Net.Typing(who)
  local t = Net.typing[P.Main(who)]
  return t and GetTime() - t < 6
end
function Net.SeenAt(who) return Net.seen[P.Main(who)] end
-- Mail.lua: a whisper from them just came in (their typing dots go), and one you read on screen
function S.MsgHeard(who) if who then Net.typing[P.Main(who)] = nil end end
function S.MsgSendSeen(who) if who then Net.SendSeen(who) end end
S:On("CHAT_MSG_ADDON", function(_, prefix, msg, _, sender)
  if prefix ~= PREFIX or type(msg) ~= "string" or type(sender) ~= "string" then return end
  if issecretvalue and (issecretvalue(msg) or issecretvalue(sender)) then return end
  local who = P.Main(S.MsgName and S.MsgName(sender) or sender)
  if who == ME() then return end
  if msg == "seen" then Net.seen[who] = S.now and S.now() or time(); Net.typing[who] = nil
  elseif msg == "typing" then Net.typing[who] = GetTime(); C_Timer.After(6.2, function() if S.Fire then S:Fire("MSGR_LIVE", who) end end)
  else return end
  if S.Fire then S:Fire("MSGR_LIVE", who) end
end)

---------------------------------------------------------------------------
-- The thread
---------------------------------------------------------------------------
local function dayLabel(t)
  local n = S.now and S.now() or time()
  if date("%Y%m%d", t) == date("%Y%m%d", n) then return "Today " .. date("%H:%M", t) end
  if date("%Y%m%d", t) == date("%Y%m%d", n - 86400) then return "Yesterday " .. date("%H:%M", t) end
  if n - t < 6 * 86400 then return date("%A %H:%M", t) end
  return date("%d %b, %H:%M", t)
end
function P.ChatColour(who)
  local p = person(P.Main(who))
  return K.CHAT_COLOURS[(p and tonumber(p.ccol)) or 1] or K.CHAT_COLOURS[1]
end
-- shift-click links go into the message box you're typing in (Mail.lua's S.MsgInsertLink asks this)
P.boxes = {}
-- Not focused: only the box you left in the last few seconds (so a shift-click to split a stack,
-- or in the auction house, doesn't land in a chat that just happens to be open)
function S.MsgLinkTarget(force)
  for _, t in ipairs(P.boxes) do
    if t.input:HasFocus() and t:IsLive() then return t.input end
  end
  if force then
    local best, at = nil, (GetTime() or 0) - 8
    for _, t in ipairs(P.boxes) do if t:IsLive() and (t.leftAt or 0) > at then best, at = t, t.leftAt end end
    return best and best.input or nil
  end
end

function P.Thread(parent, opts)
  opts = opts or {}
  local T = { parent = parent, bubbles = {}, seps = {}, maxW = opts.maxW or 220 }
  local C = K.C()
  local box = CreateFrame("Frame", nil, parent)
  box:SetAllPoints()
  T.frame = box
  -- message box along the bottom
  local bar = CreateFrame("Frame", nil, box)
  bar:SetPoint("BOTTOMLEFT"); bar:SetPoint("BOTTOMRIGHT"); bar:SetHeight(opts.barH or 38)
  bar.bg = K.RFill(bar, C.field, 7, opts.barCorners or "bottom")
  local bl = K.Line(bar, C.line); bl:SetPoint("TOPLEFT"); bl:SetPoint("TOPRIGHT")
  K.Skin(bar, function(self, c) self.bg:SetColorTexture(c.field[1], c.field[2], c.field[3], 1) end)
  T.bar = bar
  local plus = K.Button(bar, "+", 24, 24, function(self) T:PlusMenu(self) end)
  plus:SetPoint("LEFT", 7, 0); plus.tip = "Invite, ask for a service, remind me"
  local send = K.Button(bar, "Send", 46, 24, function() T:Send(); T.input:SetFocus() end, "primary")
  send:SetPoint("RIGHT", -7, 0)
  local input = CreateFrame("EditBox", nil, bar)
  input:SetPoint("LEFT", plus, "RIGHT", 8, 0); input:SetPoint("RIGHT", send, "LEFT", -8, 0); input:SetHeight(24)
  input:SetFontObject(K.FontObj(12)); input:SetAutoFocus(false); input:SetTextColor(1, 1, 1, 1)
  input:SetMaxLetters(255); if input.SetMaxBytes then input:SetMaxBytes(256) end
  local hint = K.Text(bar, 12, C.dim); hint:SetPoint("LEFT", input, "LEFT", 0, 0)
  -- Enter sends and leaves the box, so your keys go back to the game
  -- (left with Enter / Esc: done typing, so a shift-click after that is not for this box)
  -- Enter sends and the cursor stays (keepFocus: the Messenger's chats), so Esc still works after it;
  -- Enter in an empty box leaves it, so your keys go back to the game
  input:SetScript("OnEnterPressed", function(self)
    local empty = (self:GetText() or ""):gsub("%s", "") == ""
    if opts.keepFocus and not empty then T:Send(); return end
    T:Send(); T.doneTyping = true; self:ClearFocus()
  end)
  -- Esc: leave the box; a pop-up chat also shrinks to its chat head (only the X closes it)
  input:SetScript("OnEscapePressed", function(self)
    T.doneTyping = true; self:ClearFocus()
    if opts.onEscape then opts.onEscape() end
  end)
  -- Tab in an empty box: the next person who whispered you (Shift-Tab: back), like the game's /r
  input:SetScript("OnTabPressed", function(self)
    if opts.onTab and (self:GetText() or "") == "" then opts.onTab(IsShiftKeyDown and IsShiftKeyDown()) end
  end)
  input:SetScript("OnEditFocusLost", function()
    if T.doneTyping then T.leftAt = nil else T.leftAt = GetTime() end
    T.doneTyping = nil
  end)
  input:SetScript("OnTextChanged", function(self, user)
    if user and opts.onUserType then opts.onUserType() end
    hint:SetShown(self:GetText() == "")
    if user and T.who and self:GetText() ~= "" then Net.SendTyping(T.who) end
  end)
  T.input, T.hint, T.sendBtn = input, hint, send
  P.boxes[#P.boxes + 1] = T
  -- the chat itself
  local sc = K.Scroll(box)
  sc:SetPoint("TOPLEFT", 0, 0); sc:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 0)
  T.scroll = sc
  T.status = K.Text(sc.child, 10, C.dim)
  T.typing = CreateFrame("Frame", nil, sc.child)
  T.typing:SetSize(44, 22)
  T.typing.bg = K.RFill(T.typing, C.card, 9); K.REdge(T.typing, C.line, 9)
  T.typing.dots = {}
  for i = 1, 3 do
    local d = T.typing:CreateTexture(nil, "ARTWORK"); d:SetSize(6, 6); K.Tex(d, UI.MEDIA .. "UI\\disc"); d:SetVertexColor(0.65, 0.65, 0.65, 1)
    d:SetPoint("LEFT", 8 + (i - 1) * 10, 0); T.typing.dots[i] = d
  end
  T.typing:SetScript("OnUpdate", function(self, e)
    self.t = (self.t or 0) + e
    for i, d in ipairs(self.dots) do d:SetAlpha(0.35 + 0.65 * math.max(0, math.sin(self.t * 6 - i * 0.9))) end
  end)
  T.typing:Hide()

  function T:IsLive() return self.who and self.frame:IsVisible() end
  function T:SetPerson(who)
    if self.who ~= who then self.input:SetText(""); self.filter = nil end
    self.who = who
    self.hint:SetText(who and ("Message " .. first(who) .. "...") or "")
    self:Render(true)
  end
  function T:SetFilter(q) self.filter = (q and q ~= "") and q:lower() or nil; self:Render(not self.filter) end
  local function bubble(i)
    local b = T.bubbles[i]
    if b then return b end
    b = CreateFrame("Frame", nil, sc.child)
    b.bg = K.RFill(b, C.card, 9); b.edge = K.REdge(b, C.line, 9)
    b.fs = K.Text(b, 12); b.fs:SetPoint("TOPLEFT", 10, -6); b.fs:SetWordWrap(true); b.fs:SetJustifyV("TOP")
    if b.fs.SetSpacing then b.fs:SetSpacing(2) end
    b.av = K.Avatar(sc.child, 22)
    b:EnableMouse(true)
    b:SetScript("OnEnter", function(self)
      if not self.msg then return end
      GameTooltip:SetOwner(self, self.mine and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
      GameTooltip:AddLine(date("%A %d %B, %H:%M", self.msg.time or 0), 1, 1, 1)
      if not self.mine and self.msg.who and T.who and P.Main(self.msg.who) == T.who and self.msg.who ~= T.who then GameTooltip:AddLine("From " .. (S.Short and S.Short(self.msg.who) or self.msg.who), 1, 0.82, 0) end
      GameTooltip:AddLine("Right-click: copy or delete", 0.55, 0.55, 0.55)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if b.SetHyperlinksEnabled then
      b:SetHyperlinksEnabled(true)
      b:SetScript("OnHyperlinkEnter", function(self, link) GameTooltip:SetOwner(self, "ANCHOR_CURSOR"); pcall(GameTooltip.SetHyperlink, GameTooltip, link); GameTooltip:Show() end)
      b:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
      b:SetScript("OnHyperlinkClick", function(self, link, txt, button)
        if type(link) == "string" and link:find("^censoredmessage") then if S.MsgReveal then S.MsgReveal(self.msg) end return end
        if SetItemRef then pcall(SetItemRef, link, txt, button) end
      end)
    end
    b:SetScript("OnMouseUp", function(self, button)
      if not self.msg then return end
      if button == "LeftButton" and self.msg.censored and S.MsgReveal then S.MsgReveal(self.msg) return end
      if button ~= "RightButton" then return end
      local m = self.msg
      UI:Menu(nil, {
        { text = "Message", title = true },
        { text = "Copy text", func = function() UI:CopyBox("Copy message", S.MailBody and S:MailBody(m) or m.plain or "") end },
        { text = "Delete for me", func = function() if S.MsgDeleteMessage then S.MsgDeleteMessage(m) end end },
      })
    end)
    T.bubbles[i] = b
    return b
  end
  local function sep(i)
    local t = T.seps[i]
    if not t then t = K.Text(sc.child, 10, K.C().dim); t:SetJustifyH("CENTER"); T.seps[i] = t end
    return t
  end
  function T:Render(toBottom)
    for _, b in ipairs(self.bubbles) do b:Hide(); b.av:Hide() end
    for _, s in ipairs(self.seps) do s:Hide() end
    self.status:Hide(); self.typing:Hide()
    if not self.who then return end
    local C2 = K.C()
    local c = S.Conversation and S:Conversation(self.who)
    local msgs = c and c.msgs or {}
    local W = sc:GetWidth() or 300
    local maxW = math.max(120, math.min(self.maxW, W - 70))
    local mineCol = P.ChatColour(self.who)
    local y, nb, ns, prevT = 8, 0, 0, nil
    local live = self.frame:IsVisible()
    local unreadSeen = false
    for i, m in ipairs(msgs) do
      local body = (S.MailBody and S:MailBody(m)) or m.plain or ""
      if m.censored then body = "|cff8a8a8a(potentially inappropriate - click to show)|r" end
      if not self.filter or body:lower():find(self.filter, 1, true) then
        if live and m.unread then unreadSeen = true end
        if not prevT or (m.time or 0) - prevT > 900 then
          ns = ns + 1
          local s = sep(ns); s:ClearAllPoints(); s:SetPoint("TOP", sc.child, "TOP", 0, -y); s:SetText(dayLabel(m.time or 0)); s:Show()
          y = y + 18
        end
        local mine = m.who == ME()
        nb = nb + 1
        local b = bubble(nb)
        b.msg, b.mine = m, mine
        b.fs:SetWidth(maxW); b.fs:SetText(body)
        local tw = math.max(16, math.min(maxW, math.ceil(b.fs:GetStringWidth() or 0) + 2))
        b.fs:SetWidth(tw)
        local th = math.max(12, b.fs:GetStringHeight() or 12)
        b:SetSize(tw + 20, th + 12)
        if mine then
          b.bg:SetColorTexture(mineCol.bg[1], mineCol.bg[2], mineCol.bg[3], 1); b.edge:Color(mineCol.edge)
        else
          b.bg:SetColorTexture(C2.card[1], C2.card[2], C2.card[3], 1); b.edge:Color(C2.line)
        end
        b:ClearAllPoints()
        local nxt = msgs[i + 1]
        local lastOfRun = not nxt or nxt.who ~= m.who or (nxt.time or 0) - (m.time or 0) > 900
        if mine then b:SetPoint("TOPRIGHT", sc.child, "TOPRIGHT", -10, -y)
        else
          b:SetPoint("TOPLEFT", sc.child, "TOPLEFT", 36, -y)
          if lastOfRun then b.av:ClearAllPoints(); b.av:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", -6, 0); b.av:SetPerson(m.who, false); b.av:Show() end
        end
        b:Show()
        y = y + th + 12 + (lastOfRun and 8 or 3)
        prevT = m.time or 0
      end
    end
    -- under my newest message: Seen (when they have CC Messenger)
    local last = msgs[#msgs]
    if last and last.who == ME() and not self.filter then
      local seen = Net.SeenAt(self.who)
      if seen and seen >= (last.time or 0) then
        self.status:ClearAllPoints(); self.status:SetPoint("TOPRIGHT", sc.child, "TOPRIGHT", -12, -(y - 4))
        self.status:SetText("Seen " .. date("%H:%M", seen)); self.status:Show()
        y = y + 14
      end
    end
    if Net.Typing(self.who) and not self.filter then
      self.typing:ClearAllPoints(); self.typing:SetPoint("TOPLEFT", sc.child, "TOPLEFT", 36, -y); self.typing:Show()
      y = y + 28
    end
    if #msgs == 0 then
      ns = ns + 1
      local s = sep(ns); s:ClearAllPoints(); s:SetPoint("TOP", sc.child, "TOP", 0, -30)
      s:SetText("Say hi to " .. first(self.who) .. "!\nThey need to be online to get a whisper."); s:Show()
    elseif self.filter and nb == 0 then
      ns = ns + 1
      local s = sep(ns); s:ClearAllPoints(); s:SetPoint("TOP", sc.child, "TOP", 0, -30)
      s:SetText("Nothing with \"" .. self.filter .. "\" in this chat."); s:Show()
    end
    sc.child:SetHeight(math.max(y + 6, sc:GetHeight() or 10))
    if toBottom then sc:ToBottom() end
    if unreadSeen and not self.filter then
      if S.MsgMarkRead then S.MsgMarkRead(self.who) end
      Net.SendSeen(self.who)
    end
  end
  function T:Send()
    local body = S.Trim and S.Trim(self.input:GetText() or "") or (self.input:GetText() or "")
    if body == "" or not self.who then return end
    local demo = S.demoConvos and S.demoConvos[self.who]
    if demo then
      demo.msgs[#demo.msgs + 1] = { who = ME(), to = self.who, time = S.now(), plain = body, _key = "demo" .. #demo.msgs + 1 }
      if S.MsgInvalidate then S.MsgInvalidate() end
    else
      if S.MsgServiceAsk then S.MsgServiceAsk(self.who, nil) end
      S:SendWhisper((S.MsgReplyTarget and S.MsgReplyTarget(self.who)) or self.who, body)
    end
    self.input:SetText("")
    self:Render(true)
  end
  function T:PlusMenu(anchor)
    local who = self.who
    if not who then return end
    local items = { { text = first(who), title = true } }
    items[#items + 1] = { text = "Invite to group", func = function() if S.PartyInvite then S:PartyInvite(who) elseif InviteUnit then InviteUnit(who) end end }
    local ask = S.ServiceAsk and S.ServiceAsk(who)
    if ask then items[#items + 1] = { text = "Ask: \"" .. ask .. "\"", func = function() self.input:SetText(ask); self.input:SetFocus() end } end
    items[#items + 1] = { text = "Link an item: shift-click it while typing here", disabled = true }
    UI:Menu(anchor, items)
  end
  function T:Focus() if self.who then self.input:SetFocus() end end
  return T
end

---------------------------------------------------------------------------
-- Profile card: picture, name, level / guild / zone, services, the two buttons,
-- nickname, search in chat, pin, mute, your note
---------------------------------------------------------------------------
local function rowButton(parent, icon, text, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(26)
  b.line = K.Line(b, K.C().line); b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT")
  b.hl = K.RFill(b, { 1, 1, 1, 0 }, 5)
  b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(12, 12); b.ic:SetPoint("LEFT", 2, 0)
  if icon then K.Tex(b.ic, UI.MEDIA .. "UI\\" .. icon) end
  b.fs = K.Text(b, 12); b.fs:SetPoint("LEFT", b.ic, "RIGHT", 8, 0); b.fs:SetText(text)
  b.val = K.Text(b, 11); b.val:SetPoint("RIGHT", -2, 0); b.val:SetJustifyH("RIGHT")
  b:SetScript("OnEnter", function(self) local c = K.C().sel; self.hl:SetColorTexture(c[1], c[2], c[3], 0.8) end)
  b:SetScript("OnLeave", function(self) self.hl:SetColorTexture(1, 1, 1, 0) end)
  b:SetScript("OnClick", function(self, btn) if onClick then onClick(self, btn) end end)
  K.Skin(b, function(self, C) self.ic:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1); self.val:SetTextColor(C.btn[1], C.btn[2], C.btn[3], 1) end)
  return b
end
P.RowButton = rowButton
local function chip(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(18)
  f.edge = K.REdge(f, K.C().line, 9)
  f.fs = K.Text(f, 11); f.fs:SetPoint("CENTER", 0, 0)
  function f:Set(t) self.fs:SetText(t); self:SetWidth(math.ceil(self.fs:GetStringWidth() or 30) + 14) end
  return f
end
local function muteText(who)
  local p = person(P.Main(who))
  local m = p and p.mute
  if not m then return "Off" end
  if m == -1 then return "Until I turn it on" end
  local left = (tonumber(m) or 0) - (S.now and S.now() or time())
  if left <= 0 then return "Off" end
  if left > 3600 then return math.ceil(left / 3600) .. " h left" end
  return math.ceil(left / 60) .. " min left"
end
P.MuteText = muteText
function P.MuteMenu(who, anchor, after)
  local main = P.Main(who)
  local function set(v) setPerson(main, "mute", v); if after then after() end end
  UI:Menu(anchor, {
    { text = "Mute " .. first(who), title = true },
    { text = "Off", func = function() set("default") end },
    { text = "1 hour", func = function() set((S.now and S.now() or time()) + 3600) end },
    { text = "8 hours", func = function() set((S.now and S.now() or time()) + 8 * 3600) end },
    { text = "Until I turn it on", func = function() set(-1) end },
  })
end

function P.ProfileCard(parent, opts)
  opts = opts or {}
  local f = CreateFrame("Frame", nil, parent)
  local C = K.C()
  f.bg = K.RFill(f, C.panel, 7, "bottom")
  f.bottom = K.Line(f, C.mineEdge); f.bottom:SetPoint("BOTTOMLEFT"); f.bottom:SetPoint("BOTTOMRIGHT")
  K.Skin(f, function(self, c) self.bg:SetColorTexture(c.panel[1], c.panel[2], c.panel[3], 1) end)
  f.av = K.Avatar(f, 58); f.av:SetPoint("TOP", 0, -14)
  -- contacts and services, in the top corners
  f.ct = K.Button(f, "+ Contact", 92, 22, function() if f.who and S.ToggleContact then S.ToggleContact(f.who); f:Refresh() end end)
  f.sv = K.Button(f, "Services", 72, 22, function() if f.who and S.ShowServices then S:ShowServices(f.who) end end)
  f.sv.tip = "What they offer: professions, portals, summons... (portals, summons and enchants you get from someone are added by themselves)"
  f.name = K.Text(f, 14, C.gold); f.name:SetPoint("TOP", f.av, "BOTTOM", 0, -6); f.name:SetJustifyH("CENTER")
  f.l1 = K.Text(f, 11, C.muted); f.l1:SetPoint("TOP", f.name, "BOTTOM", 0, -3); f.l1:SetJustifyH("CENTER")
  f.l2 = K.Text(f, 11, C.muted); f.l2:SetPoint("TOP", f.l1, "BOTTOM", 0, -2); f.l2:SetJustifyH("CENTER")
  f.chips = CreateFrame("Frame", nil, f); f.chips:SetHeight(18); f.chips:SetPoint("TOP", f.l2, "BOTTOM", 0, -6)
  f.chipList = {}
  f.btnFull = K.Button(f, "Full profile", 92, 24, function() if opts.onFull then opts.onFull() end end, "primary")
  f.btnHist = K.Button(f, "History", 72, 24, function() if opts.onHistory then opts.onHistory() end end, "primary")
  f.btnFull:SetPoint("TOPRIGHT", f.chips, "BOTTOM", -3, -8)
  f.btnHist:SetPoint("TOPLEFT", f.chips, "BOTTOM", 3, -8)
  f.ct:SetPoint("TOPRIGHT", f.btnFull, "BOTTOMRIGHT", 0, -4)
  f.sv:SetPoint("TOPLEFT", f.btnHist, "BOTTOMLEFT", 0, -4)
  local rows = {}
  rows[1] = rowButton(f, "i_roster", "Nickname", function() if f.who and S.AskNickname then S:AskNickname(f.who) end end)
  rows[2] = rowButton(f, nil, "Search in chat", function() if opts.onSearch then opts.onSearch() end end)
  rows[3] = rowButton(f, "i_up", "Pin this chat", function() if f.who then local p = person(f.who); setPerson(f.who, "pinned", not (p and p.pinned) or "default"); if S.MsgInvalidate then S.MsgInvalidate() end; f:Refresh() end end)
  rows[4] = rowButton(f, "i_bell", "Mute", function(self) if f.who then P.MuteMenu(f.who, self, function() f:Refresh() end) end end)
  K.Tex(rows[2].ic, UI.MEDIA .. "UI\\i_sweep")
  local prev = f.btnFull
  for i, r in ipairs(rows) do
    r:ClearAllPoints()
    r:SetPoint("LEFT", f, "LEFT", 10, 0); r:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    if i == 1 then r:SetPoint("TOP", f.ct, "BOTTOM", 0, -10); r:SetPoint("LEFT", f, "LEFT", 10, 0) else r:SetPoint("TOP", rows[i - 1], "BOTTOM", 0, 0) end
  end
  f.rows = rows
  -- your note (click to write / change it)
  local note = CreateFrame("Button", nil, f)
  note:SetPoint("TOPLEFT", rows[4], "BOTTOMLEFT", 0, -8); note:SetPoint("RIGHT", f, "RIGHT", -10, 0); note:SetHeight(44)
  note.bg = K.RFill(note, C.card, 5); note.edge = K.REdge(note, C.line, 5)
  note.t = K.Text(note, 10, C.accent); note.t:SetPoint("TOPLEFT", 8, -6); note.t:SetText("My note")
  note.fs = K.Text(note, 11); note.fs:SetPoint("TOPLEFT", 8, -20); note.fs:SetPoint("RIGHT", -8, 0); note.fs:SetWordWrap(true); note.fs:SetJustifyV("TOP")
  note:SetScript("OnClick", function() if f.who and S.AskNote then S:AskNote(f.who) end end)
  f.note = note
  -- (click the name again to hide the card)
  function f:Refresh()
    local who = self.who
    if not who then return end
    local C2 = K.C()
    self.av:SetPerson(who)
    self.name:SetText(short(who))
    local isC = S.IsContact and S.IsContact(who)
    self.ct:SetText(isC and "Contact *" or "+ Contact")
    self.ct.tip = isC and "In your contacts - click to remove" or "Add to your contacts"
    self.ct.textColor = isC and C2.accent or nil; self.ct:Paint()
    local pi = S.PlayerInfo and S.PlayerInfo(who) or {}
    local a = {}
    if pi.level and pi.level ~= 0 then a[#a + 1] = pi.level .. (pi.class and (" " .. pi.class) or "") end
    if pi.guild then a[#a + 1] = pi.guild end
    self.l1:SetText(table.concat(a, " - "))
    local on = S.PersonOnline and S.PersonOnline(who)
    self.l2:SetText((on and pi.area) and pi.area or (on == false and "Offline" or ""))
    for _, c in ipairs(self.chipList) do c:Hide() end
    local names = {}
    if S.ServiceNames then local s = S.ServiceNames(who); if type(s) == "table" then names = s elseif type(s) == "string" and s ~= "" then for w in s:gmatch("[^,]+") do names[#names + 1] = S.Trim and S.Trim(w) or w end end end
    local x = 0
    for i, n in ipairs(names) do
      if i > 3 then break end
      local c = self.chipList[i] or chip(self.chips); self.chipList[i] = c
      c:Set(n); c:ClearAllPoints(); c:SetPoint("LEFT", x, 0); c:Show()
      x = x + c:GetWidth() + 4
    end
    self.chips:SetWidth(math.max(1, x - 4)); self.chips:SetHeight(#names > 0 and 18 or 1)
    local p = person(who)
    self.rows[1].val:SetText(S.NicknameOf and S.NicknameOf(who) or "")
    self.rows[3].val:SetText(p and p.pinned and "Pinned" or "")
    self.rows[4].val:SetText(muteText(who) ~= "Off" and muteText(who) or "")
    local n = S.NoteOf and S.NoteOf(who)
    self.note.fs:SetText(n and n ~= "" and n or "|cff8a8a8aClick to add a note only you see|r")
    self:SetHeight(self:Needed())
  end
  function f:Needed()
    local h = 14 + 58 + 6 + 14 + 3 + 12 + 2 + 12 + 6 + (self.chips:GetHeight() or 1) + 8 + 24 + 4 + 22 + 10 + 26 * 4 + 8 + 44 + 10
    return h
  end
  function f:SetPerson(who) self.who = who; self:Refresh() end
  S:Listen("PLAYER_INFO", function() if f.who and f:IsVisible() then f:Refresh() end end)
  S:Listen("MSGR_STYLE", function() if f.who and f:IsVisible() then f:Refresh() end end)
  return f
end

---------------------------------------------------------------------------
-- Full profile
---------------------------------------------------------------------------
function P.FullProfile(parent, compact)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints()
  local C = K.C()
  f.av = K.Avatar(f, compact and 60 or 72); f.av:SetPoint("TOPLEFT", 14, -14)
  f.name = K.Text(f, compact and 15 or 17, C.gold); f.name:SetPoint("TOPLEFT", f.av, "TOPRIGHT", 12, -4)
  f.l1 = K.Text(f, 12); f.l1:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -4)
  f.l2 = K.Text(f, 12, C.muted); f.l2:SetPoint("TOPLEFT", f.l1, "BOTTOMLEFT", 0, -3)
  f.l3 = K.Text(f, 12); f.l3:SetPoint("TOPLEFT", f.l2, "BOTTOMLEFT", 0, -3)
  local sepL = K.Line(f, C.line); sepL:SetPoint("TOPLEFT", 0, -(compact and 92 or 104)); sepL:SetPoint("TOPRIGHT", 0, -(compact and 92 or 104))
  f.facts = {}
  local labels = { "Alts", "Services", "Chatting since", "Friend note" }
  local cols = compact and 2 or 3
  for i, l in ipairs(labels) do
    local cell = CreateFrame("Frame", nil, f)
    cell.l = K.Text(cell, 11, C.muted); cell.l:SetPoint("TOPLEFT"); cell.l:SetText(l)
    cell.v = K.Text(cell, 12); cell.v:SetPoint("TOPLEFT", 0, -15); cell.v:SetPoint("RIGHT"); cell.v:SetWordWrap(true); cell.v:SetJustifyV("TOP")
    f.facts[i] = cell
  end
  f:HookScript("OnSizeChanged", function(self, w)
    local cw = (w - 28 - 12 * (cols - 1)) / cols
    for i, cell in ipairs(self.facts) do
      local r, c = math.floor((i - 1) / cols), (i - 1) % cols
      cell:ClearAllPoints(); cell:SetSize(cw, 40); cell:SetPoint("TOPLEFT", 14 + c * (cw + 12), -((compact and 104 or 116) + r * 44))
    end
  end)
  f.note = CreateFrame("Button", nil, f)
  f.note:SetHeight(44)
  f.note.bg = K.RFill(f.note, C.card, 5); K.REdge(f.note, C.line, 5)
  f.note.t = K.Text(f.note, 10, C.accent); f.note.t:SetPoint("TOPLEFT", 8, -6); f.note.t:SetText("My note")
  f.note.fs = K.Text(f.note, 12); f.note.fs:SetPoint("TOPLEFT", 8, -20); f.note.fs:SetPoint("RIGHT", -8, 0)
  f.note:SetScript("OnClick", function() if f.who and S.AskNote then S:AskNote(f.who) end end)
  local rowsUsed = math.ceil(#labels / cols)
  f.note:SetPoint("TOPLEFT", 14, -((compact and 104 or 116) + rowsUsed * 44 + 6)); f.note:SetPoint("RIGHT", -14, 0)
  f.btns = {}
  local function btn(t, fn) local b = K.Button(f, t, 10, 24, fn); b:SetWidth(math.ceil(b.fs:GetStringWidth() or 40) + 22); f.btns[#f.btns + 1] = b; return b end
  btn("Invite", function() if f.who then if S.PartyInvite then S:PartyInvite(f.who) elseif InviteUnit then InviteUnit(f.who) end end end)
  btn("Add friend", function() if f.who and S.AddFriend then S:AddFriend(f.who) end end)
  btn("Picture", function() if f.who and S.PickAvatar then S:PickAvatar(f.who) end end)
  f.ctBtn = btn("Add contact", function() if f.who and S.ToggleContact then S.ToggleContact(f.who); f:SetPerson(f.who) end end)
  btn("Services", function() if f.who and S.ShowServices then S:ShowServices(f.who) end end).tip = "What they offer (portals, summons and enchants you get are added by themselves)"
  btn("Copy name", function() if f.who then UI:CopyBox("Copy name", S.Short and S.Short(f.who) or f.who) end end)
  btn("More", function() if f.who and S.ShowPlayer then S:ShowPlayer(f.who) end end).tip = "The old profile window: alts, services, armory link and more"
  local bx, by = 14, 14
  for _, b in ipairs(f.btns) do
    b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", bx, by)
    bx = bx + b:GetWidth() + 6
    if bx > (compact and 380 or 560) then bx, by = 14, by + 30 end
  end
  function f:SetPerson(who)
    self.who = who
    if not who then return end
    self.av:SetPerson(who)
    self.name:SetText(short(who))
    local pi = S.PlayerInfo and S.PlayerInfo(who) or {}
    local lvl = {}
    if pi.level and pi.level ~= 0 then lvl[#lvl + 1] = "Level " .. pi.level end
    if pi.race then lvl[#lvl + 1] = pi.race end
    if pi.class then lvl[#lvl + 1] = pi.class end
    self.l1:SetText(table.concat(lvl, " "))
    self.l2:SetText(pi.guild and ("<" .. pi.guild .. ">" .. (pi.guildRank and (" " .. pi.guildRank) or "")) or "No guild known")
    local on = S.PersonOnline and S.PersonOnline(who)
    self.l3:SetText(on and ("|cff40ff59Online|r" .. (pi.area and (" - " .. pi.area) or "")) or (on == false and "|cff8a8a8aOffline|r" or ""))
    local alts = S.AltsOf and S.AltsOf(who) or {}
    local an = {}
    for _, a in ipairs(type(alts) == "table" and alts or {}) do an[#an + 1] = S.Short and S.Short(a) or a end
    self.facts[1].v:SetText(#an > 0 and table.concat(an, ", ") or "None known")
    local sv = S.ServiceNames and S.ServiceNames(who)
    if type(sv) == "table" then sv = table.concat(sv, ", ") end
    self.facts[2].v:SetText((sv and sv ~= "") and sv or "None")
    local c = S.Conversation and S:Conversation(who)
    local m1 = c and c.msgs and c.msgs[1]
    self.facts[3].v:SetText(m1 and (date("%d %b", m1.time or 0) .. " - " .. #c.msgs .. " messages") or "Not yet")
    self.facts[4].v:SetText((pi.note and pi.note ~= "") and pi.note or "-")
    local n = S.NoteOf and S.NoteOf(who)
    self.note.fs:SetText(n and n ~= "" and n or "|cff8a8a8aClick to add a note only you see|r")
    if self.ctBtn then self.ctBtn:SetText((S.IsContact and S.IsContact(who)) and "Remove contact" or "Add contact") end
  end
  return f
end

-- Profile | History, in one panel (the pop-up's side panel and the Messages tab's slide-in)
function P.ProfileTabs(parent, compact, headH, extra)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints()
  local C = K.C()
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(headH or 40)
  head.bg = K.RFill(head, C.head, 7, "top")
  local hl = K.Line(head, C.line); hl:SetPoint("BOTTOMLEFT"); hl:SetPoint("BOTTOMRIGHT")
  f.head = head
  local x = 6
  if extra then x = extra(head) or x end
  local tabs = K.Tabs(head, { { key = "profile", label = "Profile" }, { key = "history", label = "History" } }, function(k) f:Show_(k) end, (headH or 40) - 2)
  tabs:SetPoint("BOTTOMLEFT", x, 1)
  f.tabs = tabs
  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", head, "BOTTOMLEFT"); body:SetPoint("BOTTOMRIGHT")
  f.profile = P.FullProfile(body, compact)
  f.history = own.H.View(body, compact)
  f.history:Hide()
  function f:Show_(k)
    self.cur = k
    self.tabs:Select(k)
    local show = k == "history" and self.history or self.profile
    if A then A.Cross(show, { self.profile, self.history }) else self.profile:SetShown(k ~= "history"); self.history:SetShown(k == "history") end
    if k == "history" then self.history:SetPerson(self.who) else self.profile:SetPerson(self.who) end
  end
  function f:SetPerson(who, tab)
    self.who = who
    self:Show_(tab or self.cur or "profile")
  end
  return f
end

---------------------------------------------------------------------------
-- Settings for this chat (the gear)
---------------------------------------------------------------------------
function P.ChatSettings(parent, opts)
  opts = opts or {}
  local f = CreateFrame("Frame", nil, parent)
  local C = K.C()
  f.bg = K.RFill(f, C.panel, 7, "bottom")
  f.bottom = K.Line(f, C.mineEdge); f.bottom:SetPoint("BOTTOMLEFT"); f.bottom:SetPoint("BOTTOMRIGHT")
  K.Skin(f, function(self, c) self.bg:SetColorTexture(c.panel[1], c.panel[2], c.panel[3], 1) end)
  f.title = K.Text(f, 13, C.accent); f.title:SetPoint("TOPLEFT", 12, -9)
  local tl = K.Line(f, C.line); tl:SetPoint("TOPLEFT", 0, -30); tl:SetPoint("TOPRIGHT", 0, -30)
  local cols = opts.cols or 1
  local items = {}
  local function swRow(label, get, set)
    local r = CreateFrame("Frame", nil, f); r:SetHeight(30)
    r.line = K.Line(r, K.C().line); r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT")
    r.fs = K.Text(r, 12); r.fs:SetPoint("LEFT", 0, 0)
    r.sw = K.Switch(r, function() return f.who and get(f.who) end, function(v) if f.who then set(f.who, v) end end)
    r.sw:SetPoint("RIGHT", 0, 0)
    r.label = label
    function r:Refresh() self.fs:SetText(type(self.label) == "function" and self.label(f.who) or self.label); self.sw:Refresh() end
    items[#items + 1] = r
    return r
  end
  local function btnRow(label, valueFn, onClick)
    local r = CreateFrame("Button", nil, f); r:SetHeight(30)
    r.line = K.Line(r, K.C().line); r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT")
    r.fs = K.Text(r, 12); r.fs:SetPoint("LEFT", 0, 0); r.fs:SetText(label)
    r.val = K.Text(r, 12, K.C().btn); r.val:SetPoint("RIGHT", 0, 0); r.val:SetJustifyH("RIGHT")
    r:SetScript("OnClick", function(self) if f.who then onClick(self) end end)
    function r:Refresh() self.val:SetText(valueFn(f.who) or "") end
    items[#items + 1] = r
    return r
  end
  swRow(function(w) return "Pop up when " .. first(w or "?") .. " writes" end, function(w) return S.MsgAutoWin(w) end, function(w, v) setPerson(P.Main(w), "win", v) end)
  swRow("Sound", function(w) local p = person(P.Main(w)); return not (p and p.sound == "none") end, function(w, v) setPerson(P.Main(w), "sound", v and "default" or "none") end)
  btnRow("Mute", function(w) return muteText(w) end, function(self) P.MuteMenu(f.who, self, function() f:Refresh() end) end)
  swRow(function(w) return "Let " .. first(w or "?") .. " see \"Seen\"" end, function(w) local p = person(P.Main(w)); return G().msgSendSeen ~= false and not (p and p.noSeen) end,
    function(w, v) setPerson(P.Main(w), "noSeen", (not v) and true or "default") end)
  -- chat colour swatches
  local cc = CreateFrame("Frame", nil, f); cc:SetHeight(30)
  cc.line = K.Line(cc, C.line); cc.line:SetPoint("BOTTOMLEFT"); cc.line:SetPoint("BOTTOMRIGHT")
  cc.fs = K.Text(cc, 12); cc.fs:SetPoint("LEFT"); cc.fs:SetText("Chat colour")
  cc.sw = {}
  for i = #K.CHAT_COLOURS, 1, -1 do
    local col = K.CHAT_COLOURS[i]
    local s = CreateFrame("Button", nil, cc); s:SetSize(14, 14)
    s.t = K.RFill(s, col.bg, 4, "all", "ARTWORK"); s.e = K.REdge(s, col.edge, 4)
    s:SetPoint("RIGHT", -((#K.CHAT_COLOURS - i) * 18), 0)
    s:SetScript("OnClick", function() if f.who then setPerson(P.Main(f.who), "ccol", i == 1 and "default" or i); f:Refresh() end end)
    s:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(col.name); GameTooltip:Show() end)
    s:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cc.sw[i] = s
  end
  function cc:Refresh()
    local p = f.who and person(P.Main(f.who))
    local cur = (p and tonumber(p.ccol)) or 1
    local acc = K.C().accent
    for i, s in ipairs(self.sw) do s.e:Color(i == cur and acc or K.CHAT_COLOURS[i].edge) end
  end
  items[#items + 1] = cc
  swRow("Pin this chat", function(w) local p = person(P.Main(w)); return p and p.pinned and true or false end,
    function(w, v) setPerson(P.Main(w), "pinned", v and true or "default"); if S.MsgInvalidate then S.MsgInvalidate() end end)
  -- actions
  local act = CreateFrame("Frame", nil, f); act:SetHeight(30)
  local function link(text, fn)
    local b = CreateFrame("Button", nil, act)
    b.fs = K.Text(b, 12, K.C().warn); b.fs:SetPoint("LEFT"); b.fs:SetText(text)
    b:SetSize(math.ceil(b.fs:GetStringWidth() or 60) + 4, 22)
    b:SetScript("OnClick", function() if f.who then fn(f.who) end end)
    b:SetScript("OnEnter", function(self) self.fs:SetTextColor(1, 1, 1) end)
    b:SetScript("OnLeave", function(self) local w = K.C().warn; self.fs:SetTextColor(w[1], w[2], w[3]) end)
    return b
  end
  local a1 = link("Remove from inbox", function(w) if S.DeleteConversation then S:DeleteConversation(w) end; if opts.onRemoved then opts.onRemoved(w) end end)
  local a2 = link("Wipe history", function(w) if S.AskClearConversation then S:AskClearConversation(w) end end)
  local a3 = link("Block", function(w)
    UI:Confirm("Block " .. short(w) .. "? The game ignores them: no whispers, no invites.", function()
      local nm = S.MsgSendTarget and S.MsgSendTarget(w) or w
      if C_FriendList and C_FriendList.AddIgnore then pcall(C_FriendList.AddIgnore, nm) elseif AddIgnore then pcall(AddIgnore, nm) end
    end, "Block")
  end)
  a1:SetPoint("LEFT", 0, 0); a2:SetPoint("LEFT", a1, "RIGHT", 14, 0); a3:SetPoint("LEFT", a2, "RIGHT", 14, 0)
  items[#items + 1] = act
  f.all = K.Button(f, "All Messenger settings", 180, 26, function() if opts.onAll then opts.onAll() elseif S.ShowMessengerSettings then S:ShowMessengerSettings() end end)
  f.items = items
  local nRows = #items - 1   -- (the actions row spans the width)
  local perCol = math.ceil(nRows / cols)
  function f:Layout()
    local w = self:GetWidth() or 300
    local cw = (w - 24 - 24 * (cols - 1)) / cols
    for i = 1, nRows do
      local it = items[i]
      local c, r = math.floor((i - 1) / perCol), (i - 1) % perCol
      it:ClearAllPoints(); it:SetWidth(cw); it:SetPoint("TOPLEFT", 12 + c * (cw + 24), -(34 + r * 30))
    end
    act:ClearAllPoints(); act:SetPoint("TOPLEFT", 12, -(34 + perCol * 30 + 2)); act:SetPoint("RIGHT", -12, 0)
    self.all:ClearAllPoints()
    if cols > 1 then self.all:SetPoint("RIGHT", act, "RIGHT", 0, 0) else self.all:SetPoint("TOP", act, "BOTTOM", 0, -6); self.all:SetPoint("LEFT", 12, 0); self.all:SetPoint("RIGHT", -12, 0) end
  end
  function f:Needed() return 34 + perCol * 30 + 2 + 30 + (cols > 1 and 8 or 38) end
  f:HookScript("OnSizeChanged", function(self) self:Layout() end)
  function f:Refresh()
    if not self.who then return end
    self.title:SetText("Settings for this chat" .. (cols > 1 and (" - " .. short(self.who)) or ""))
    for _, it in ipairs(items) do if it.Refresh then it:Refresh() end end
  end
  function f:SetPerson(who) self.who = who; self:Layout(); self:Refresh() end
  S:Listen("MSGR_STYLE", function() if f.who and f:IsVisible() then f:Refresh() end end)
  return f
end
