-- CC Messenger pop-up chats (Design A): small chat windows beside the chat box, like the
-- chat windows along the bottom of facebook.com. Click the name: the profile drops down over
-- the chat; Full profile / History slide a panel out beside the window (Profile | History tabs).
-- The gear drops this chat's settings. Minimise shrinks a window into a round chat head;
-- a click on the head brings it back. The inbox drops up from the chat box's Messenger button.
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerPopups", 6) end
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
  local f = K.Panel(own.ROOT, nil, true)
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
  head:EnableMouse(true)
  PU.DragOn(head); PU.DragOn(nameBtn)
  nameBtn:SetScript("OnClick", function() if PU.draggedAt and GetTime() - PU.draggedAt < 0.25 then return end; w:Toggle("card") end)
  w.head = head
  K.Skin(head, function(self, c) self.bg:SetColorTexture(c.head[1], c.head[2], c.head[3], 1) end)
  -- body: the chat, and the drop-downs inside a clip box so they slide in from the title bar
  local body = K.Clip(f)
  body:SetPoint("TOPLEFT", head, "BOTTOMLEFT"); body:SetPoint("BOTTOMRIGHT", -1, 1)
  w.body = body
  w.thread = P.Thread(body, { maxW = 220, keepFocus = true, onEscape = function() PU.Minimize(w.who) end,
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
  local sideClip = K.Clip(own.ROOT)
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
-- chat heads: their size can be changed (Ctrl + mouse wheel on a head or the search bubble, or settings)
local function headSize() local n = tonumber(G().msgHeadSize) or HEAD; return math.max(28, math.min(72, n)) end
PU.HeadSize = headSize
local function uiCenter(fr)
  local x, y = fr:GetCenter()
  if not x then return nil end
  local s = (fr:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  return x * s, y * s
end
local headsBox = CreateFrame("Frame", "CCMsgr_ChatHeads", own.ROOT)
headsBox:SetSize(HEAD, HEAD)
headsBox:SetFrameStrata("HIGH")
headsBox:SetMovable(true); headsBox:SetClampedToScreen(true)
if headsBox.SetDontSavePosition then pcall(headsBox.SetDontSavePosition, headsBox, true) end
PU.headsBox = headsBox

-- the whole dock (windows + heads + the search bubble) can be dragged anywhere: by a head, the
-- bubble or a window's title bar. Saved as the heads column's bottom-left (g.msgDockPos);
-- right-click the bubble -> "Put back beside the chat box".
local function dockPos() local p = G().msgDockPos; if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) then return p end end
PU.DockPos = dockPos
local function uiBottomLeft(fr)
  local l, b = fr:GetLeft(), fr:GetBottom()
  if not l then return nil end
  local s = (fr:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  return l * s, b * s
end
local dragging
function PU.StartDrag()
  if dragging or (InCombatLockdown and InCombatLockdown() and false) then return end
  if not dockPos() then
    local x, y = uiBottomLeft(headsBox)
    if not x then return end
    -- keep the windows on the side they're on now (beside the chat box they sit before the heads)
    G().msgDockPos = { math.floor(x + 0.5), math.floor(y + 0.5), not goesLeft() }
    PU.Layout()
  end
  dragging = true
  headsBox:StartMoving()
  -- let go anywhere (or the handle hid): stop
  headsBox:SetScript("OnUpdate", function() if not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then PU.StopDrag() end end)
end
function PU.StopDrag()
  if not dragging then return end
  dragging = false
  headsBox:SetScript("OnUpdate", nil)
  headsBox:StopMovingOrSizing()
  if headsBox.SetUserPlaced then pcall(headsBox.SetUserPlaced, headsBox, false) end
  local x, y = uiBottomLeft(headsBox)
  if x then
    local old = dockPos()
    local side = old and old[3]
    if side == nil then side = x + headSize() / 2 > (UIParent:GetWidth() or 1920) / 2 end
    -- no room for the windows on that side: the other side
    if side and x < W + 20 then side = false
    elseif not side and x + headSize() + W + 20 > (UIParent:GetWidth() or 1920) then side = true end
    G().msgDockPos = { math.floor(x + 0.5), math.floor(y + 0.5), side }
  end
  PU.draggedAt = GetTime()
  PU.Layout()
end
function PU.ResetDock() G().msgDockPos = nil; PU.Layout() end
local function justDragged() return PU.draggedAt and GetTime() - PU.draggedAt < 0.25 end
local function dragOn(fr)
  if fr.RegisterForDrag then fr:RegisterForDrag("LeftButton") end
  fr:SetScript("OnDragStart", function() PU.StartDrag() end)
  fr:SetScript("OnDragStop", function() PU.StopDrag() end)
  if fr.HookScript then fr:HookScript("OnHide", function() PU.StopDrag() end) end
end
PU.DragOn = dragOn
local function wheelOn(fr)
  fr:EnableMouseWheel(true)
  fr:SetScript("OnMouseWheel", function(_, d)
    if not (IsControlKeyDown and IsControlKeyDown()) then return end
    G().msgHeadSize = math.max(28, math.min(72, headSize() + (d > 0 and 4 or -4)))
    PU.Layout()
  end)
end

-- the search bubble: always there (setting msgFindBubble), a magnifying glass to message someone
-- new or find who offers a service (Find.lua)
local find = CreateFrame("Button", "CCMsgr_FindBubble", headsBox)
find:SetSize(HEAD, HEAD)
find:RegisterForClicks("LeftButtonUp", "RightButtonUp")
find.bg = find:CreateTexture(nil, "BACKGROUND"); find.bg:SetAllPoints(); K.Tex(find.bg, UI.MEDIA .. "UI\\disc")
find.ring = find:CreateTexture(nil, "BORDER"); find.ring:SetAllPoints(); K.Tex(find.ring, UI.MEDIA .. "UI\\ring")
find.icon = find:CreateTexture(nil, "ARTWORK"); find.icon:SetPoint("CENTER"); K.Tex(find.icon, "Interface\\Common\\UI-Searchbox-Icon")
local function paintFind()
  local C = K.C()
  local over = find:IsMouseOver() or find.active
  find.bg:SetVertexColor(over and C.sel[1] or C.head[1], over and C.sel[2] or C.head[2], over and C.sel[3] or C.head[3], 0.96)
  find.ring:SetVertexColor((over and C.accent or C.line)[1], (over and C.accent or C.line)[2], (over and C.accent or C.line)[3], 1)
  find.icon:SetVertexColor(C.btn[1], C.btn[2], C.btn[3], 1)
end
PU.findBubble = find
function PU.SetFindActive(on) find.active = on and true or false; paintFind() end
find:SetScript("OnEnter", function(self)
  paintFind()
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Find someone", 1, 0.82, 0)
  GameTooltip:AddLine("Message someone new, or find who offers a service (portals, summons, enchanting...).", 1, 1, 1, true)
  GameTooltip:AddLine("Drag to move the chats. Ctrl + mouse wheel: bigger / smaller.", 0.65, 0.65, 0.65, true)
  GameTooltip:Show()
end)
find:SetScript("OnLeave", function() paintFind(); GameTooltip:Hide() end)
find:SetScript("OnClick", function(self, btn)
  if justDragged() then return end
  if btn == "RightButton" then
    UI:Menu(nil, {
      { text = "Messenger", title = true },
      { text = "Find someone", func = function() if own.F then own.F.Toggle(true) end end },
      { text = "Your chats", func = function() PU.ToggleInbox(true, find) end },
      { text = "Put back beside the chat box", disabled = not dockPos(), func = function() PU.ResetDock() end },
      { text = "Bigger", func = function() G().msgHeadSize = math.min(72, headSize() + 6); PU.Layout() end },
      { text = "Smaller", func = function() G().msgHeadSize = math.max(28, headSize() - 6); PU.Layout() end },
    })
  elseif own.F then own.F.Toggle() end
end)
dragOn(find); wheelOn(find)
K.Skin(find, function() paintFind() end)

local function sizeHead(hd, hs)
  if hd.size == hs then return end
  hd.size = hs
  hd.holder:SetSize(hs, hs); hd.btn:SetSize(hs, hs); hd.btn.av:Resize(hs)
end
function PU.Layout()
  local a = anchor()
  local hs = headSize()
  local dp = dockPos()
  local left
  if dp then
    if dp[3] ~= nil then left = dp[3] and true or false else left = dp[1] + hs / 2 > (UIParent:GetWidth() or 1920) / 2 end
  else left = goesLeft() end
  -- heads column first (its size), so windows can sit beside it when it was moved
  local heads = {}
  for _, who in ipairs(PU.order) do
    local hd, w = PU.heads[who], PU.wins[who]
    if hd and w and w.mini and w.shown and G().msgHeads ~= false then heads[#heads + 1] = hd
    elseif hd then hd.holder:Hide() end
  end
  local showFind = G().msgFindBubble ~= false
  local slots = #heads + (showFind and 1 or 0)
  headsBox:SetSize(hs, math.max(hs, slots * (hs + 8) - 8))
  if dp and not dragging then headsBox:ClearAllPoints(); headsBox:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", dp[1], dp[2]) end
  local ref = dp and headsBox or a
  local x = 8
  for _, who in ipairs(PU.order) do
    local w = PU.wins[who]
    if w and w.shown and not w.mini then
      local f = w.frame
      local offset = x
      if w.sideOpen and ((w.sideDir == "left") == (not left)) then
        -- the side panel opens toward the chat box / the heads: push this window out past it
        offset = x + SIDE_W + 8
      end
      f:ClearAllPoints()
      if ref then
        if left then f:SetPoint("BOTTOMRIGHT", ref, "BOTTOMLEFT", -offset, 0) else f:SetPoint("BOTTOMLEFT", ref, "BOTTOMRIGHT", offset, 0) end
      else
        f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 380 + offset, 40)
      end
      A.Rebase(f)
      x = offset + W + 8 + ((w.sideOpen and w.sideDir == (left and "left" or "right")) and (SIDE_W + 8) or 0)
    end
  end
  if not dp then
    headsBox:ClearAllPoints()
    if a then
      if left then headsBox:SetPoint("BOTTOMRIGHT", a, "BOTTOMLEFT", -x, 0) else headsBox:SetPoint("BOTTOMLEFT", a, "BOTTOMRIGHT", x, 0) end
    else headsBox:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 380 + x, 40) end
  end
  -- the search bubble at the bottom, heads stacked above it
  local n = 0
  if find.size ~= hs then
    find.size = hs
    find:SetSize(hs, hs); find.icon:SetSize(math.floor(hs * 0.42), math.floor(hs * 0.42))
  end
  find:SetShown(showFind)
  if showFind then find:ClearAllPoints(); find:SetPoint("BOTTOM", headsBox, "BOTTOM", 0, 0); n = 1 end
  for _, hd in ipairs(heads) do
    sizeHead(hd, hs)
    hd.holder:ClearAllPoints(); hd.holder:SetPoint("BOTTOM", headsBox, "BOTTOM", 0, n * (hs + 8)); hd.holder:Show()
    n = n + 1
  end
end

local function head(who)
  local hd = PU.heads[who]
  if hd then return hd end
  local hs = headSize()
  local holder = CreateFrame("Frame", nil, headsBox)
  holder:SetSize(hs, hs)
  local b = CreateFrame("Button", nil, holder)
  b:SetSize(hs, hs); b:SetPoint("CENTER")
  b.av = K.Avatar(b, hs); b.av:SetAllPoints()
  b:Hide()
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(_, btn)
    if justDragged() then return end
    if btn == "RightButton" then
      UI:Menu(nil, { { text = short(who), title = true }, { text = "Open", func = function() PU.Restore(who) end }, { text = "Close", func = function() PU.Close(who) end },
        { text = "Put back beside the chat box", disabled = not dockPos(), func = function() PU.ResetDock() end } })
    else PU.Restore(who) end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(short(who), 1, 0.82, 0)
    local c = S.Conversation and S:Conversation(who)
    local last = c and c.last
    if last then GameTooltip:AddLine((S.MailBody and S:MailBody(last)) or last.plain or "", 1, 1, 1, true) end
    GameTooltip:AddLine("Drag to move the chats. Ctrl + mouse wheel: bigger / smaller.", 0.65, 0.65, 0.65, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  dragOn(b); wheelOn(b)
  holder.btn = b
  hd = { holder = holder, btn = b, size = hs }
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
  -- coming back from its head: the window grows out of it
  local hdx, hdy
  local hd0 = PU.heads[who]
  if wasMini and hd0 and hd0.holder:IsShown() and hd0.btn:IsShown() then hdx, hdy = uiCenter(hd0.holder) end
  w.mini = false
  if PU.heads[who] then PU.heads[who].holder:Hide() end
  w.thread:SetPerson(who)
  w:Paint()
  trim()
  PU.Layout()
  if not wasShown then
    if hdx then A.Zoom(w.frame, true, hdx, hdy, headSize() / W, function() PU.Layout() end) else A.Pop(w.frame, true, -16) end
  end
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
  -- the window shrinks into its round head
  local hx, hy = uiCenter(hd.holder)
  hd.btn:Hide()
  local useHead = G().msgHeads ~= false
  A.Zoom(w.frame, false, useHead and hx or nil, useHead and hy or nil, headSize() / W, function()
    PU.Layout()
    if useHead and w.mini then A.PopScale(hd.btn, true) end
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
  -- (faded away with the chat box: not "seen" - the whisper still alerts)
  if own.D and own.D.MatchAlpha and own.D.MatchAlpha() < 0.5 then return false end
  return w and w.shown and not w.mini and w.frame:IsVisible() and true or false
end
function PU.CloseAll() for who in pairs(PU.wins) do PU.Close(who) end end

---------------------------------------------------------------------------
-- inbox (drops up from the chat box's Messenger button)
---------------------------------------------------------------------------
local function buildInbox()
  local C = K.C()
  local f = K.Panel(own.ROOT, "CCMsgr_Inbox", true)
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
  -- your contacts, round pictures (online first); + adds one
  f.ctL = K.Text(f, 11, C.muted); f.ctL:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8); f.ctL:SetText("Contacts")
  f.find = K.Button(f, "Find someone", 96, 20, function() PU.ToggleInbox(false); if own.F then own.F.Toggle(true) end end, "ghost")
  f.find:SetPoint("RIGHT", f, "RIGHT", -8, 0); f.find:SetPoint("TOP", search, "BOTTOM", 0, -5)
  f.strip = own.F and own.F.ContactStrip(f, 32, function(who) PU.Open(who, { focus = true }) end)
  if f.strip then f.strip:SetPoint("TOPLEFT", f.ctL, "BOTTOMLEFT", 0, -5); f.strip:SetPoint("RIGHT", f, "RIGHT", -10, 0) end
  f.rows = {}
  f.list = CreateFrame("Frame", nil, f)
  f.list:SetPoint("TOPLEFT", f.strip or search, "BOTTOMLEFT", f.strip and -9 or -9, -6); f.list:SetPoint("BOTTOMRIGHT", -1, 1)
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
  if f.strip then f.strip:Render() end
  local q = (f.search.edit:GetText() or ""):lower()
  local list = S.Conversations and S:Conversations() or {}
  local n, C = 0, K.C()
  for _, c in ipairs(list) do
    local nm = short(c.with) or ""
    if q == "" or nm:lower():find(q, 1, true) then
      n = n + 1
      if n > 7 then break end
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
  f:SetHeight(32 + 8 + 24 + (f.strip and (8 + 13 + 5 + 48 + 6) or 8) + math.max(1, n) * 48 + (n == 0 and 60 or 0) + 2)
end
function PU.ToggleInbox(want, anchorTo)
  if not PU.inbox then PU.inbox = buildInbox() end
  local f = PU.inbox
  if want == nil then want = not f:IsShown() or f.closing end
  if want then
    f.closing = nil
    local a = anchorTo or (own.D and own.D.tab) or anchor()
    f:ClearAllPoints()
    if a then
      -- up from it, or down when it sits in the top half of the screen
      local ay = select(2, a:GetCenter())
      if ay and ay > (UIParent:GetHeight() or 1080) / 2 then f:SetPoint("TOPRIGHT", a, "BOTTOMRIGHT", 0, -4)
      else f:SetPoint("BOTTOMRIGHT", a, "TOPRIGHT", 0, 4) end
    else f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 40, 260) end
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
