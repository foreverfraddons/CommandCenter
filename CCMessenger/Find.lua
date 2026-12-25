-- CC Messenger: Find someone (the magnifying-glass bubble), contacts, and services.
--   * Find: type a name to message someone new (Enter), or pick a service (portals, summons,
--     enchanting, professions...) to see everyone you've marked with it - online people first,
--     then your contacts. Click someone to open their chat.
--   * Contacts strip (used in the pop-up inbox): your contacts as round pictures, online first.
--   * Services you use are added to the person by themselves (History.lua tells us): a portal
--     you took -> Portals, a summon you accepted -> Summons, an enchant put on your item ->
--     Enchanting, conjured food / water a mage traded you -> Food & water. Setting msgAutoServices.
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerFind", 3) end
local UI, K, A, P = own.UI, own.K, own.A, own.P
local F = {}
own.F = F

local function G() return S.db and S.db.global or {} end
local function short(n) return S.DisplayName and S.DisplayName(n) or (S.Short and S.Short(n)) or n end
local function main(n) return P.Main(S.MsgName and S.MsgName(n) or n) end
local function online(n) local v = S.PersonOnline and S.PersonOnline(n); if v == nil and S.OnlineState then v = S.OnlineState(n) end; return v == true end

---------------------------------------------------------------------------
-- services added by themselves
---------------------------------------------------------------------------
local AUTO = { portals = "port", summons = "summ", enchants = "ench" }
function F.AutoService(name, kind, entry)
  if G().msgAutoServices == false or not name or not S.SetService or not S.ServicesOf then return end
  local id = AUTO[kind]
  if kind == "trades" and type(entry) == "table" then
    for _, it in ipairs(entry.got or {}) do
      local nm = type(it.name) == "string" and it.name or ""
      if nm:find("^Conjured") then id = "food" break end
    end
  end
  if not id then return end
  if S.ServicesOf(name)[id] then return end
  -- only from the class that can do it (a meeting stone summon isn't a warlock's); unknown class: trust it
  local need = ({ summ = "WARLOCK", port = "MAGE", food = "MAGE" })[id]
  local pi = need and S.PlayerInfo and S.PlayerInfo(name) or nil
  if need and pi and pi.classFile and pi.classFile ~= need then return end
  S.SetService(name, id, true)
  if S.Print then
    local svc
    for _, sv in ipairs(S.SERVICES or {}) do if sv.id == id then svc = sv.name end end
    S:Print("|cffffd100" .. short(name) .. "|r now shows |cffffd100" .. (svc or id) .. "|r in their services (you used it).")
  end
end
S:Listen("MSGR_HISTORY_ADD", function(name, kind, entry) F.AutoService(name, kind, entry) end)

---------------------------------------------------------------------------
-- people we know: contacts, anyone with services, anyone you chat with
---------------------------------------------------------------------------
local function known()
  local out, seen = {}, {}
  local function add(n)
    if type(n) ~= "string" or n == "" then return end
    local m = main(n)
    if m and not seen[m] then seen[m] = true; out[#out + 1] = m end
  end
  for _, n in ipairs(S.Contacts and S.Contacts() or {}) do add(n) end
  for _, p in ipairs(S.ServiceProviders and S.ServiceProviders() or {}) do add(p.name) end
  for _, c in ipairs(S.Conversations and S:Conversations() or {}) do add(c.with) end
  return out
end
F.Known = known
-- online first, then contacts, then by name
local function sortPeople(list)
  local rank = {}
  for _, n in ipairs(list) do rank[n] = (online(n) and 0 or 2) + ((S.IsContact and S.IsContact(n)) and 0 or 1) end
  table.sort(list, function(a, b)
    if rank[a] ~= rank[b] then return rank[a] < rank[b] end
    return short(a):lower() < short(b):lower()
  end)
  return list
end
function F.Search(q, svc)
  q = (q or ""):lower()
  local out = {}
  for _, n in ipairs(known()) do
    local ok = true
    if svc then ok = S.ServicesOf and S.ServicesOf(n)[svc] and true or false end
    if ok and q ~= "" then
      local a, b = short(n):lower(), (S.MsgName and S.MsgName(n) or n):lower()
      ok = a:find(q, 1, true) or b:find(q, 1, true)
    end
    if ok and q == "" and not svc then ok = S.IsContact and S.IsContact(n) end   -- nothing typed: your contacts
    if ok then out[#out + 1] = n end
  end
  return sortPeople(out)
end

---------------------------------------------------------------------------
-- a strip of round pictures (contacts), online first
---------------------------------------------------------------------------
function F.ContactStrip(parent, size, onPick)
  local strip = CreateFrame("Frame", nil, parent)
  strip:SetHeight(size + 16)
  strip.btns = {}
  local add = K.IconButton(strip, nil, size, function() if S.AskAddContact then S:AskAddContact() end end, "Add a contact")
  add.icon:SetTexture(nil)
  add.plus = K.Text(add, math.floor(size * 0.6), K.C().btn); add.plus:SetPoint("CENTER", 0, 1); add.plus:SetText("+"); add.plus:SetJustifyH("CENTER")
  add.ring = add:CreateTexture(nil, "BORDER"); add.ring:SetAllPoints(); K.Tex(add.ring, UI.MEDIA .. "UI\\ring")
  add.hl:Hide()
  strip.add = add
  function strip:Render()
    local C = K.C()
    add.ring:SetVertexColor(C.line[1], C.line[2], C.line[3], 1)
    for _, b in ipairs(self.btns) do b:Hide() end
    local list = sortPeople(S.Contacts and S.Contacts() or {})
    local step = size + 8
    local maxN = math.max(1, math.floor(((self:GetWidth() or 280) - step) / step))
    local i = 0
    for _, name in ipairs(list) do
      if i >= maxN then break end
      i = i + 1
      local b = self.btns[i]
      if not b then
        b = CreateFrame("Button", nil, self); b:SetSize(size, size + 14)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.av = K.Avatar(b, size); b.av:SetPoint("TOP")
        b.fs = K.Text(b, 9, K.C().muted); b.fs:SetPoint("TOP", b.av, "BOTTOM", 0, -2); b.fs:SetWidth(size + 6); b.fs:SetJustifyH("CENTER")
        b:SetScript("OnClick", function(me, btn)
          if btn == "RightButton" then
            UI:Menu(nil, { { text = short(me.who), title = true },
              { text = "Message", func = function() onPick(me.who) end },
              { text = "Services...", func = function() if S.ShowServices then S:ShowServices(me.who) end end },
              { text = "Remove from contacts", func = function() if S.RemoveContact then S.RemoveContact(me.who) end end } })
          else onPick(me.who) end
        end)
        b:SetScript("OnEnter", function(me)
          GameTooltip:SetOwner(me, "ANCHOR_TOP"); GameTooltip:AddLine(short(me.who) .. ((S.ServiceIcons and S.ServiceIcons(me.who, 14)) or ""), 1, 0.82, 0)
          local sv = S.ServiceNames and S.ServiceNames(me.who); if type(sv) == "string" and sv ~= "" then GameTooltip:AddLine(sv, 1, 1, 1, true) end
          GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self.btns[i] = b
      end
      b.who = name
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", (i - 1) * step, 0)
      b.av:SetPerson(name)
      local nm = short(name):match("^(%S+)") or short(name)
      b.fs:SetText(nm)
      b:Show()
    end
    add:ClearAllPoints(); add:SetPoint("TOPLEFT", i * step, 0)
    self.count = i
  end
  return strip
end

---------------------------------------------------------------------------
-- the Find panel
---------------------------------------------------------------------------
local win
local ROW = 36
local function build()
  local C = K.C()
  local f = K.Panel(own.ROOT, "CCMsgr_Find", true)
  f:SetSize(300, 420)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  f:EnableMouse(true); f:SetClampedToScreen(true)
  f:Hide()
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT", 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(32)
  head.bg = K.RFill(head, C.head, 7, "top")
  local hl = K.Line(head, C.line); hl:SetPoint("BOTTOMLEFT"); hl:SetPoint("BOTTOMRIGHT")
  local t = K.Text(head, 13, C.accent); t:SetPoint("LEFT", 10, 0); t:SetText("Find someone")
  local x = K.IconButton(head, "i_close", 24, function() F.Toggle(false) end, "Close")
  x:SetPoint("RIGHT", -6, 0)
  K.Skin(head, function(self, c) self.bg:SetColorTexture(c.head[1], c.head[2], c.head[3], 1) end)
  -- name
  local search = K.Edit(f, 280, 26, "Name or nickname - Enter to message")
  search:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 9, -8); search:SetPoint("RIGHT", f, "RIGHT", -10, 0)
  search.edit:SetScript("OnEnterPressed", function(self)
    local q = S.Trim and S.Trim(self:GetText() or "") or ""
    if q == "" then return end
    local name
    if S.MsgPickName then name = S.MsgPickName(q, false) else name = q end
    if name then self:SetText(""); self:ClearFocus(); F.Toggle(false); S:ShowMessenger(name) end
  end)
  search.onChange = function() F.Render() end
  f.search = search
  -- services
  f.svcL = K.Text(f, 11, C.muted); f.svcL:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -10); f.svcL:SetText("Who offers...")
  f.svcBtns = {}
  local per, sz = 9, 28
  for i, sv in ipairs(S.SERVICES or {}) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(sz, sz)
    local col, row = (i - 1) % per, math.floor((i - 1) / per)
    b:SetPoint("TOPLEFT", f.svcL, "BOTTOMLEFT", col * (sz + 3), -6 - row * (sz + 3))
    b.bg = K.RFill(b, C.card, 5)
    b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetPoint("TOPLEFT", 3, -3); b.ic:SetPoint("BOTTOMRIGHT", -3, 3)
    b.ic:SetTexture("Interface\\Icons\\" .. sv.icon); b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = K.REdge(b, C.line, 5)
    b.id, b.name = sv.id, sv.name
    b:SetScript("OnClick", function(self) f.svc = (f.svc ~= self.id) and self.id or nil; F.Render() end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.name, 1, 0.82, 0); GameTooltip:AddLine("Click: everyone you've marked with it.", 1, 1, 1, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.svcBtns[i] = b
  end
  local rowsN = math.ceil(#f.svcBtns / per)
  -- results
  f.resL = K.Text(f, 11, C.muted)
  f.resL:SetPoint("TOPLEFT", f.svcL, "BOTTOMLEFT", 0, -6 - rowsN * (sz + 3) - 8)
  f.resL:SetPoint("RIGHT", f, "RIGHT", -10, 0)
  f.list = K.Scroll(f)
  f.list:SetPoint("TOPLEFT", f.resL, "BOTTOMLEFT", -9, -6); f.list:SetPoint("BOTTOMRIGHT", -1, 8)
  f.rows = {}
  f.empty = K.Text(f.list.child, 11, C.dim); f.empty:SetPoint("TOP", 0, -14); f.empty:SetWidth(260); f.empty:SetWordWrap(true); f.empty:SetJustifyH("CENTER")
  return f
end
local function row(i)
  local r = win.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, win.list.child)
  r:SetHeight(ROW)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.hl = K.RFill(r, { 1, 1, 1, 0 }, 5)
  r.av = K.Avatar(r, 26); r.av:SetPoint("LEFT", 9, 0)
  r.name = K.Text(r, 12, K.C().gold); r.name:SetPoint("TOPLEFT", r.av, "TOPRIGHT", 8, -1); r.name:SetPoint("RIGHT", -28, 0)
  r.sub = K.Text(r, 10, K.C().muted); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetPoint("RIGHT", -10, 0)
  r.star = K.Text(r, 12, K.C().accent); r.star:SetPoint("TOPRIGHT", -10, -5)
  r:SetScript("OnEnter", function(self) local c = K.C().sel; self.hl:SetColorTexture(c[1], c[2], c[3], 1) end)
  r:SetScript("OnLeave", function(self) self.hl:SetColorTexture(1, 1, 1, 0) end)
  r:SetScript("OnClick", function(self, btn)
    if not self.who then return end
    if btn == "RightButton" then
      local who = self.who
      UI:Menu(nil, { { text = short(who), title = true },
        { text = "Message", func = function() F.Toggle(false); S:ShowMessenger(who) end },
        { text = (S.IsContact and S.IsContact(who)) and "Remove from contacts" or "Add to contacts", func = function() if S.ToggleContact then S.ToggleContact(who) end; F.Render() end },
        { text = "Services...", func = function() if S.ShowServices then S:ShowServices(who) end end } })
    else F.Toggle(false); S:ShowMessenger(self.who) end
  end)
  win.rows[i] = r
  return r
end
function F.Render()
  if not win or not win:IsShown() then return end
  local C = K.C()
  for _, b in ipairs(win.svcBtns) do
    local on = win.svc == b.id
    b.edge:Color(on and C.accent or C.line)
    b.bg:SetColorTexture((on and C.sel or C.card)[1], (on and C.sel or C.card)[2], (on and C.sel or C.card)[3], 1)
    local dim = win.svc ~= nil and not on          -- (dimmed by colour, not desaturated)
    b.ic:SetVertexColor(dim and 0.4 or 1, dim and 0.4 or 1, dim and 0.4 or 1, 1)
  end
  local q = S.Trim and S.Trim(win.search.edit:GetText() or "") or (win.search.edit:GetText() or "")
  local list = F.Search(q, win.svc)
  local svcName
  for _, b in ipairs(win.svcBtns) do if b.id == win.svc then svcName = b.name end end
  if svcName then win.resL:SetText(svcName .. " - " .. #list .. (#list == 1 and " person" or " people"))
  elseif q ~= "" then win.resL:SetText("People you know - Enter messages \"" .. q .. "\"")
  else win.resL:SetText("Your contacts") end
  for _, r in ipairs(win.rows) do r:Hide() end
  for i, n in ipairs(list) do
    if i > 60 then break end
    local r = row(i)
    r.who = n
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW); r:SetPoint("RIGHT", win.list.child, "RIGHT", 0, 0)
    r.av:SetPerson(n)
    r.name:SetText(short(n) .. ((S.ServiceIcons and S.ServiceIcons(n, 13)) or ""))
    local on = online(n)
    local pi = S.PlayerInfo and S.PlayerInfo(n) or {}
    local bits = {}
    if on then bits[#bits + 1] = "|cff40ff59Online|r" .. (pi.area and (" - " .. pi.area) or "") end
    if pi.level and pi.level ~= 0 then bits[#bits + 1] = pi.level .. (pi.class and (" " .. pi.class) or "") end
    r.sub:SetText(#bits > 0 and table.concat(bits, " - ") or "|cff8a8a8aNot seen online lately|r")
    r.star:SetText((S.IsContact and S.IsContact(n)) and "*" or "")
    r:Show()
  end
  local n = math.min(#list, 60)
  win.list.child:SetHeight(math.max(10, n * ROW))
  if n == 0 then
    if svcName then win.empty:SetText("Nobody marked with " .. svcName .. " yet. Use the Services button in someone's profile - and portals, summons and enchants you get mark people by themselves.")
    elseif q ~= "" then win.empty:SetText("Nobody you know by that name. Press Enter to message \"" .. q .. "\".")
    else win.empty:SetText("No contacts yet. Pick a service above, type a name, or add contacts from someone's profile.") end
  end
  win.empty:SetShown(n == 0)
end
function F.Toggle(want)
  if not win then win = build() end
  if want == nil then want = not win:IsShown() or win.closing end
  if want then
    win.closing = nil
    if own.PU and own.PU.ToggleInbox and own.PU.inbox and own.PU.inbox:IsShown() then own.PU.ToggleInbox(false) end
    local b = own.PU and own.PU.findBubble
    win:ClearAllPoints()
    local l, bt, bw, bh
    if b and b:IsVisible() then l, bt, bw, bh = b:GetRect() end
    if l and bw then
      -- placed by screen position beside the bubble (not anchored to it)
      local sc = (b:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
      l, bt, bw, bh = l * sc, bt * sc, bw * sc, bh * sc
      local right = l + bw / 2 > (UIParent:GetWidth() or 1920) / 2
      local up = bt + bh / 2 <= (UIParent:GetHeight() or 1080) / 2       -- top half: open downward
      local x = right and (l + bw) or l
      local y = up and (bt + bh + 8) or (bt - 8)
      win:SetPoint((up and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT"), UIParent, "BOTTOMLEFT", x, y)
    else win:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    A.Rebase(win)
    win:Show(); F.Render(); win:Hide()
    A.Pop(win, true, -12)
    if own.PU and own.PU.SetFindActive then own.PU.SetFindActive(true) end
    win.search.edit:SetFocus()
  elseif win:IsShown() and not win.closing then
    win.closing = true
    win.search.edit:ClearFocus()
    A.Pop(win, false, -12, function() win.closing = nil end)
    if own.PU and own.PU.SetFindActive then own.PU.SetFindActive(false) end
  end
end
function F.IsOpen() return win and win:IsShown() and not win.closing or false end
S:Listen("MSGR_STYLE", function() F.Render() end)
S:Listen("PLAYER_INFO", function() F.Render() end)
