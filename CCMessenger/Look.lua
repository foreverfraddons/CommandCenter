-- CC Messenger look: the Questicus EllesmereUI theme for the new chat windows (pop-up chats,
-- the Messages tab, profiles, history). Near-black panels, black title bars, grey lines,
-- the accent for titles and selections, gold names, slightly rounded corners (like Questicus). With EllesmereUI
-- installed (and its look on for us, Ellesmere.lua) its accent, panel colour and font are used.
-- A small widget kit (own.K) the new windows are built from.
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerLook", 5) end
local UI = own.UI
local K = {}
own.K = K
-- every Messenger window hangs off one root, so it can fade / hide as one with the chat box (Dock.lua)
local ROOT = CreateFrame("Frame", "CCMsgr_Root", UIParent)
ROOT:SetAllPoints(UIParent)
own.ROOT = ROOT

local WHITE = "Interface\\Buttons\\WHITE8X8"
local MASK = UI.MEDIA .. "UI\\disc"                 -- 128 px circle, smooth when filtered

-- smooth scaling: mipmapped filtering and no pixel snapping (round pictures, dots, icons, switches)
function K.Smooth(t)
  if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
  if t.SetTexelSnappingBias then pcall(t.SetTexelSnappingBias, t, 0) end
  return t
end
-- (the smooth filter only on the Messenger's own images: game textures (icons, Interface\Common)
-- are set plainly - a client crash came from the Find panel's filtered + desaturated game icons)
function K.Tex(t, file)
  local own = type(file) == "string" and file:sub(1, #UI.MEDIA) == UI.MEDIA
  if not own or not pcall(t.SetTexture, t, file, nil, nil, "TRILINEAR") then t:SetTexture(file) end
  if own then K.Smooth(t) end
  return t
end

-- rounded shapes: a 9-slice of Media\UI\rfill (fill) / redge1 (1 px outline), 24 px corner art in 64 px.
-- corners: "all" (default), "top", "bottom", "none"; a square corner uses a solid piece instead.
K.R = 6                                                    -- Questicus' corner size
local RC = 24 / 64
local SL = {
  TL = { 0, RC, 0, RC }, T = { RC, 1 - RC, 0, RC }, TR = { 1 - RC, 1, 0, RC },
  L = { 0, RC, RC, 1 - RC }, C = { RC, 1 - RC, RC, 1 - RC }, R = { 1 - RC, 1, RC, 1 - RC },
  BL = { 0, RC, 1 - RC, 1 }, B = { RC, 1 - RC, 1 - RC, 1 }, BR = { 1 - RC, 1, 1 - RC, 1 },
}
local ROUNDED = { all = { TL = 1, TR = 1, BL = 1, BR = 1 }, top = { TL = 1, TR = 1 }, bottom = { BL = 1, BR = 1 }, none = {} }
local function slices(f, file, layer, sub, r, corners, inset, isEdge)
  local o = { f = f, r = r or K.R, inset = inset or 0, t = {} }
  local round = ROUNDED[corners or "all"] or ROUNDED.all
  for k, tc in pairs(SL) do
    if not (isEdge and k == "C") then
      local t = f:CreateTexture(nil, layer, nil, sub)
      if k:len() == 2 and not round[k] then
        if isEdge then t:SetTexture(nil) else t:SetTexture(WHITE) end   -- square corner
      else
        K.Tex(t, file); t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
      end
      o.t[k] = t
    end
  end
  -- square corners of an outline: plain lines along the two sides
  if isEdge then
    for k in pairs(ROUNDED.all) do
      if not round[k] then
        local a = f:CreateTexture(nil, layer, nil, sub); a:SetTexture(WHITE)
        local b = f:CreateTexture(nil, layer, nil, sub); b:SetTexture(WHITE)
        o.sq = o.sq or {}; o.sq[#o.sq + 1] = { k, a, b }
      end
    end
  end
  function o:Layout()
    local w, h = self.f:GetWidth() or 0, self.f:GetHeight() or 0
    local rr = self.r
    if w > 0 and h > 0 then rr = math.max(1, math.min(rr, math.floor(math.min(w, h) / 2))) end
    local T, i = self.t, self.inset
    local function P(t, ...) if t then t:ClearAllPoints(); t:SetPoint(...) end end
    P(T.TL, "TOPLEFT", self.f, "TOPLEFT", i, -i); T.TL:SetSize(rr, rr)
    P(T.TR, "TOPRIGHT", self.f, "TOPRIGHT", -i, -i); T.TR:SetSize(rr, rr)
    P(T.BL, "BOTTOMLEFT", self.f, "BOTTOMLEFT", i, i); T.BL:SetSize(rr, rr)
    P(T.BR, "BOTTOMRIGHT", self.f, "BOTTOMRIGHT", -i, i); T.BR:SetSize(rr, rr)
    for _, k in ipairs({ "T", "B", "L", "R", "C" }) do if T[k] then T[k]:ClearAllPoints() end end
    T.T:SetPoint("TOPLEFT", T.TL, "TOPRIGHT"); T.T:SetPoint("BOTTOMRIGHT", T.TR, "BOTTOMLEFT")
    T.B:SetPoint("TOPLEFT", T.BL, "TOPRIGHT"); T.B:SetPoint("BOTTOMRIGHT", T.BR, "BOTTOMLEFT")
    T.L:SetPoint("TOPLEFT", T.TL, "BOTTOMLEFT"); T.L:SetPoint("BOTTOMRIGHT", T.BL, "TOPRIGHT")
    T.R:SetPoint("TOPLEFT", T.TR, "BOTTOMLEFT"); T.R:SetPoint("BOTTOMRIGHT", T.BR, "TOPRIGHT")
    if T.C then T.C:SetPoint("TOPLEFT", T.TL, "BOTTOMRIGHT"); T.C:SetPoint("BOTTOMRIGHT", T.BR, "TOPLEFT") end
    for _, q in ipairs(self.sq or {}) do
      local k, a, b = q[1], q[2], q[3]
      local c = T[k]
      local top, left = k:sub(1, 1) == "T", k:sub(2, 2) == "L"
      a:ClearAllPoints(); b:ClearAllPoints()
      a:SetPoint(top and "TOP" or "BOTTOM", c, top and "TOP" or "BOTTOM"); a:SetPoint(left and "LEFT" or "RIGHT", c, left and "LEFT" or "RIGHT"); a:SetSize(rr, 1)
      b:SetPoint(top and "TOP" or "BOTTOM", c, top and "TOP" or "BOTTOM"); b:SetPoint(left and "LEFT" or "RIGHT", c, left and "LEFT" or "RIGHT"); b:SetSize(1, rr)
    end
  end
  -- the same calls a plain texture takes, so skins don't care which it is
  function o:SetColorTexture(r1, g1, b1, a1)
    for _, t in pairs(self.t) do t:SetVertexColor(r1, g1, b1, a1 or 1) end
    for _, q in ipairs(self.sq or {}) do q[2]:SetVertexColor(r1, g1, b1, a1 or 1); q[3]:SetVertexColor(r1, g1, b1, a1 or 1) end
  end
  o.SetVertexColor = o.SetColorTexture
  function o:Color(c) self:SetColorTexture(c[1], c[2], c[3], c[4] or 1) end
  function o:SetShown(v) for _, t in pairs(self.t) do t:SetShown(v) end; for _, q in ipairs(self.sq or {}) do q[2]:SetShown(v); q[3]:SetShown(v) end end
  function o:Show() self:SetShown(true) end
  function o:Hide() self:SetShown(false) end
  function o:SetRadius(r2) self.r = r2; self:Layout() end
  o:Layout()
  if f.HookScript then f:HookScript("OnSizeChanged", function() o:Layout() end) end
  return o
end
-- rounded fill (answers SetColorTexture like a texture)
function K.RFill(f, col, r, corners, layer, sub, inset)
  local o = slices(f, UI.MEDIA .. "UI\\rfill", layer or "BACKGROUND", sub or 0, r, corners, inset)
  o:SetColorTexture(col[1], col[2], col[3], col[4] or 1)
  return o
end
-- rounded 1 px outline (answers :Color(c) like K.Border)
function K.REdge(f, col, r, corners, inset)
  local o = slices(f, UI.MEDIA .. "UI\\redge1", "BORDER", 0, r, corners, inset, true)
  o:Color(col)
  return o
end

-- colours -----------------------------------------------------------------
local function c3(r, g, b, a) return { r, g, b, a or 1 } end
local cache
function K.C()
  if cache then return cache end
  local EM = own.EM
  local ar, ag, ab = 224 / 255, 168 / 255, 127 / 255         -- Questicus' copper
  local pr, pg, pb = 19 / 255, 18 / 255, 16 / 255
  if EM and EM.Look() then
    ar, ag, ab = EM.Accent()
    local ec = EM.Colors()
    if ec and ec.bg then pr, pg, pb = ec.bg[1], ec.bg[2], ec.bg[3] end
  end
  cache = {
    panel = c3(pr, pg, pb, 0.97), head = c3(7 / 255, 7 / 255, 7 / 255), line = c3(0.2, 0.2, 0.2), edge = c3(0, 0, 0),
    accent = c3(ar, ag, ab), gold = c3(240 / 255, 181 / 255, 69 / 255), btn = c3(1, 236 / 255, 120 / 255),
    text = c3(1, 1, 1), muted = c3(166 / 255, 166 / 255, 166 / 255), dim = c3(0.54, 0.54, 0.54),
    card = c3(27 / 255, 29 / 255, 32 / 255), sel = c3(43 / 255, 36 / 255, 31 / 255), field = c3(13 / 255, 13 / 255, 13 / 255),
    btnBg = c3(25 / 255, 25 / 255, 25 / 255), mine = c3(58 / 255, 44 / 255, 34 / 255), mineEdge = c3(115 / 255, 92 / 255, 75 / 255),
    online = c3(64 / 255, 1, 89 / 255), red = c3(217 / 255, 59 / 255, 59 / 255), warn = c3(1, 138 / 255, 122 / 255),
  }
  return cache
end
function K.Hex(c) return string.format("ff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
-- chat colours you can pick per chat (your own bubbles)
K.CHAT_COLOURS = {
  { name = "Copper", bg = c3(58 / 255, 44 / 255, 34 / 255), edge = c3(115 / 255, 92 / 255, 75 / 255) },
  { name = "Blue", bg = c3(31 / 255, 44 / 255, 58 / 255), edge = c3(70 / 255, 104 / 255, 140 / 255) },
  { name = "Green", bg = c3(38 / 255, 58 / 255, 34 / 255), edge = c3(84 / 255, 128 / 255, 74 / 255) },
  { name = "Purple", bg = c3(58 / 255, 34 / 255, 54 / 255), edge = c3(128 / 255, 80 / 255, 120 / 255) },
  { name = "Red", bg = c3(64 / 255, 28 / 255, 26 / 255), edge = c3(140 / 255, 64 / 255, 58 / 255) },
  { name = "Grey", bg = c3(46 / 255, 46 / 255, 46 / 255), edge = c3(96 / 255, 96 / 255, 96 / 255) },
}

-- fonts -------------------------------------------------------------------
local function fontPath()
  local EM = own.EM
  local p = EM and EM.Look() and EM.Font()
  if p then return p end
  local g = S.db and S.db.global or {}
  local f = UI and UI.fonts and UI.fonts[g.font or "Friz Quadrata"]
  return f or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end
local fonts = {}       -- font objects by size, for edit boxes and font strings
function K.FontObj(size)
  size = size or 12
  local f = fonts[size]
  if not f then
    f = CreateFont("CCMsgr_K" .. size); fonts[size] = f
    f:SetFont(fontPath(), size, ""); f:SetShadowColor(0, 0, 0, 0.85); f:SetShadowOffset(1, -1)
  end
  return f
end
local function applyFonts()
  local p = fontPath()
  for size, f in pairs(fonts) do f:SetFont(p, size, ""); f:SetShadowColor(0, 0, 0, 0.85); f:SetShadowOffset(1, -1) end
end

-- skins: things that repaint when the look changes ------------------------
local skins = {}
function K.Skin(obj, fn) skins[#skins + 1] = { obj, fn }; fn(obj, K.C()) end
function K.Repaint()
  cache = nil
  applyFonts()
  local C = K.C()
  for _, s in ipairs(skins) do pcall(s[2], s[1], C) end
end

-- pieces ------------------------------------------------------------------
function K.Fill(f, col, layer, sub)
  local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
  t:SetAllPoints()
  t:SetColorTexture(col[1], col[2], col[3], col[4] or 1)
  return t
end
-- 1px border (four lines); returns the table of lines so it can be recoloured
function K.Border(f, col, inset)
  local b = {}
  local o = inset or 0
  for i = 1, 4 do b[i] = f:CreateTexture(nil, "BORDER"); b[i]:SetColorTexture(col[1], col[2], col[3], col[4] or 1) end
  b[1]:SetPoint("TOPLEFT", o, -o); b[1]:SetPoint("TOPRIGHT", -o, -o); b[1]:SetHeight(1)
  b[2]:SetPoint("BOTTOMLEFT", o, o); b[2]:SetPoint("BOTTOMRIGHT", -o, o); b[2]:SetHeight(1)
  b[3]:SetPoint("TOPLEFT", o, -o); b[3]:SetPoint("BOTTOMLEFT", o, o); b[3]:SetWidth(1)
  b[4]:SetPoint("TOPRIGHT", -o, -o); b[4]:SetPoint("BOTTOMRIGHT", -o, o); b[4]:SetWidth(1)
  function b:Color(c) for i = 1, 4 do self[i]:SetColorTexture(c[1], c[2], c[3], c[4] or 1) end end
  return b
end
function K.Line(f, col)
  local t = f:CreateTexture(nil, "BORDER")
  t:SetColorTexture(col[1], col[2], col[3], col[4] or 1)
  t:SetHeight(1)
  return t
end

-- a panel: fill + black edge (+ a soft shadow when `shadow`)
function K.Panel(parent, name, shadow)
  local f = CreateFrame("Frame", name, parent)
  f.bg = K.RFill(f, K.C().panel, 8)
  f.edge = K.REdge(f, K.C().edge, 8)
  if shadow then
    -- a soft rounded shadow just outside the panel
    f.shadow = slices(f, UI.MEDIA .. "UI\\rfill", "BACKGROUND", -8, 14, "all", -6)
    f.shadow:SetColorTexture(0, 0, 0, 0.4)
  end
  K.Skin(f, function(self, C) self.bg:SetColorTexture(C.panel[1], C.panel[2], C.panel[3], C.panel[4]) end)
  return f
end

-- text
function K.Text(parent, size, col, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFontObject(K.FontObj(size or 12))
  local c = col or K.C().text
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  fs:SetJustifyH("LEFT"); fs:SetJustifyV("MIDDLE")
  fs:SetWordWrap(false)
  return fs
end
function K.Color(fs, c) fs:SetTextColor(c[1], c[2], c[3], c[4] or 1) end

-- button: "normal" (dark, yellow text), "primary" (selected fill, accent edge), "ghost" (no fill)
function K.Button(parent, text, w, h, onClick, style)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w or 80, h or 22)
  b.style = style or "normal"
  b.bg = K.RFill(b, K.C().btnBg, 5)
  b.edge = K.REdge(b, K.C().line, 5)
  b.fs = K.Text(b, 12)
  b.fs:SetPoint("CENTER", 0, 0); b.fs:SetJustifyH("CENTER")
  b.fs:SetText(text or "")
  function b:SetText(t) self.fs:SetText(t or "") end
  function b:GetText() return self.fs:GetText() end
  local function paint(self)
    local C = K.C()
    local over = self:IsMouseOver() and self:IsEnabled()
    if self.style == "primary" then
      self.bg:SetColorTexture(C.sel[1], C.sel[2], C.sel[3], 1)
      self.edge:Color(over and C.gold or C.accent)
    elseif self.style == "ghost" then
      self.bg:SetColorTexture(1, 1, 1, over and 0.06 or 0)
      self.edge:Color({ 0, 0, 0, 0 })
    else
      self.bg:SetColorTexture(over and C.sel[1] or C.btnBg[1], over and C.sel[2] or C.btnBg[2], over and C.sel[3] or C.btnBg[3], 1)
      self.edge:Color(over and C.accent or C.line)
    end
    local tc = self:IsEnabled() and (self.style == "ghost" and C.muted or C.btn) or C.dim
    if self.textColor then tc = self.textColor end
    self.fs:SetTextColor(tc[1], tc[2], tc[3], 1)
  end
  b.Paint = paint
  b:SetScript("OnEnter", function(self) paint(self); if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show() end end)
  b:SetScript("OnLeave", function(self) paint(self); if self.tip then GameTooltip:Hide() end end)
  b:SetScript("OnEnable", paint); b:SetScript("OnDisable", paint)
  b:SetScript("OnClick", function(self, button) if onClick then onClick(self, button) end end)
  K.Skin(b, paint)
  return b
end

-- icon button from the Messenger's media (i_close, i_settings, i_up, i_down, i_messages...)
function K.IconButton(parent, icon, size, onClick, tip)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size or 22, size or 22)
  b.hl = K.RFill(b, { 1, 1, 1, 0 }, 5)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("CENTER"); b.icon:SetSize((size or 22) - 8, (size or 22) - 8)
  if icon then K.Tex(b.icon, UI.MEDIA .. "UI\\" .. icon) end
  b.tip = tip
  local function paint(self)
    local C = K.C()
    local c = self.active and C.accent or C.btn
    if self.iconColor then c = self.iconColor end
    self.icon:SetVertexColor(c[1], c[2], c[3], self:IsEnabled() and 1 or 0.4)
    self.hl:SetColorTexture(C.sel[1], C.sel[2], C.sel[3], (self.active or self:IsMouseOver()) and 1 or 0)
  end
  b.Paint = paint
  function b:SetActive(on) self.active = on and true or false; paint(self) end
  b:SetScript("OnEnter", function(self) paint(self); if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show() end end)
  b:SetScript("OnLeave", function(self) paint(self); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, button) if onClick then onClick(self, button) end end)
  K.Skin(b, paint)
  return b
end
-- a "-" (minimise) or "x" made from lines, for buttons whose media we don't ship
function K.GlyphButton(parent, glyph, size, onClick, tip)
  local b = K.IconButton(parent, nil, size, onClick, tip)
  local C = K.C()
  if glyph == "minus" then
    local t = b:CreateTexture(nil, "ARTWORK"); t:SetSize(9, 2); t:SetPoint("CENTER", 0, -1); t:SetColorTexture(1, 1, 1, 1)
    b.icon = t
  elseif glyph == "back" then
    K.Tex(b.icon, UI.MEDIA .. "UI\\i_down"); b.icon:SetRotation(math.pi / 2)
  end
  b:Paint()
  return b
end

-- round picture with an online dot
function K.Avatar(parent, size)
  local a = CreateFrame("Frame", nil, parent)
  a:SetSize(size, size)
  a.tex = a:CreateTexture(nil, "ARTWORK")
  a.tex:SetAllPoints()
  K.Smooth(a.tex)
  if a.CreateMaskTexture then
    local m = a:CreateMaskTexture()
    if not pcall(m.SetTexture, m, MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "TRILINEAR") then
      m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    end
    m:SetAllPoints(a.tex)
    a.tex:AddMaskTexture(m)
    a.mask = m
  end
  -- online dot: even sizes keep the circle centred on whole pixels
  local d = math.max(8, math.floor(size * 0.3))
  if d % 2 == 1 then d = d + 1 end
  a.dotBg = a:CreateTexture(nil, "OVERLAY", nil, 6); a.dotBg:SetSize(d + 4, d + 4); a.dotBg:SetPoint("BOTTOMRIGHT", 1, -1)
  K.Tex(a.dotBg, UI.MEDIA .. "UI\\disc"); a.dotBg:SetVertexColor(0.07, 0.07, 0.06, 1)
  a.dot = a:CreateTexture(nil, "OVERLAY", nil, 7); a.dot:SetSize(d, d); a.dot:SetPoint("CENTER", a.dotBg, "CENTER")
  K.Tex(a.dot, UI.MEDIA .. "UI\\disc")
  a.badge = CreateFrame("Frame", nil, a); a.badge:SetSize(16, 16); a.badge:SetPoint("TOPRIGHT", 4, 4); a.badge:SetFrameLevel(a:GetFrameLevel() + 3)
  a.badge.bg = a.badge:CreateTexture(nil, "ARTWORK"); a.badge.bg:SetAllPoints(); K.Tex(a.badge.bg, UI.MEDIA .. "UI\\disc")
  a.badge.fs = K.Text(a.badge, 10); a.badge.fs:SetPoint("CENTER", 0, 0); a.badge.fs:SetJustifyH("CENTER")
  a.badge:Hide()
  function a:SetPerson(name, showDot)
    self.who = name
    if name and S.AvatarFor then
      self.tex:SetTexture(S.AvatarFor(name)); self.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    else
      self.tex:SetTexture("Interface\\Icons\\INV_Misc_GroupNeedMore"); self.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local on = showDot ~= false and name and S.PersonOnline and S.PersonOnline(name)
    if on == nil and showDot ~= false and name and S.OnlineState then on = S.OnlineState(name) end
    local C = K.C()
    self.dot:SetVertexColor(C.online[1], C.online[2], C.online[3], 1)
    self.dot:SetShown(on == true); self.dotBg:SetShown(on == true)
  end
  -- a new size (chat heads can be resized): the online dot and count follow
  function a:Resize(sz)
    self:SetSize(sz, sz)
    local d2 = math.max(8, math.floor(sz * 0.3)); if d2 % 2 == 1 then d2 = d2 + 1 end
    self.dotBg:SetSize(d2 + 4, d2 + 4); self.dot:SetSize(d2, d2)
    local bs = math.max(14, math.floor(sz * 0.34)); self.badge:SetSize(bs, bs)
  end
  function a:SetCount(n)
    if n and n > 0 then
      local C = K.C()
      self.badge.bg:SetVertexColor(C.red[1], C.red[2], C.red[3], 1)
      self.badge.fs:SetText(n > 99 and "99" or tostring(n))
      self.badge:Show()
    else self.badge:Hide() end
  end
  return a
end

-- a little on/off switch
function K.Switch(parent, get, set)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(32, 18)
  b.track = K.RFill(b, { 0.2, 0.2, 0.2, 1 }, 9, "all", "ARTWORK")      -- a smooth pill: rounded ends of half its height
  b.knob = b:CreateTexture(nil, "OVERLAY"); b.knob:SetSize(14, 14); K.Tex(b.knob, UI.MEDIA .. "UI\\disc")
  function b:Refresh()
    local C = K.C()
    local on = get() and true or false
    if on then b.track:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1); b.knob:SetVertexColor(0.07, 0.07, 0.06, 1)
    else b.track:SetVertexColor(0.2, 0.2, 0.2, 1); b.knob:SetVertexColor(0.53, 0.53, 0.53, 1) end
    b.knob:ClearAllPoints(); b.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
  end
  b:SetScript("OnClick", function(self) set(not get()); self:Refresh() end)
  b:Refresh()
  K.Skin(b, function(self) self:Refresh() end)
  return b
end

-- one-line edit box with a dark field
function K.Edit(parent, w, h, hint)
  local box = CreateFrame("Frame", nil, parent)
  box:SetSize(w or 120, h or 24)
  box.bg = K.RFill(box, K.C().field, 5)
  box.edge = K.REdge(box, K.C().line, 5)
  local e = CreateFrame("EditBox", nil, box)
  e:SetPoint("TOPLEFT", 8, 0); e:SetPoint("BOTTOMRIGHT", -8, 0)
  e:SetFontObject(K.FontObj(12)); e:SetAutoFocus(false); e:SetTextColor(1, 1, 1, 1)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEditFocusGained", function() box.edge:Color(K.C().accent) end)
  e:SetScript("OnEditFocusLost", function() box.edge:Color(K.C().line) end)
  box.hint = K.Text(box, 12, K.C().dim); box.hint:SetPoint("LEFT", 8, 0); box.hint:SetText(hint or "")
  e:SetScript("OnTextChanged", function(self) box.hint:SetShown(self:GetText() == "") ; if box.onChange then box.onChange(self:GetText()) end end)
  box.edit = e
  K.Skin(box, function(self, C) self.bg:SetColorTexture(C.field[1], C.field[2], C.field[3], 1); self.edge:Color(e:HasFocus() and C.accent or C.line) end)
  return box
end

-- vertical scroll area (wheel scrolls); content goes on sc.child, set its height
function K.Scroll(parent)
  local sc = CreateFrame("ScrollFrame", nil, parent)
  local child = CreateFrame("Frame", nil, sc)
  child:SetSize(10, 10)
  sc:SetScrollChild(child)
  sc.child = child
  sc:EnableMouseWheel(true)
  sc:SetScript("OnMouseWheel", function(self, d)
    local max = math.max(0, (child:GetHeight() or 0) - (self:GetHeight() or 0))
    self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - d * 40)))
  end)
  sc:SetScript("OnSizeChanged", function(self, w) child:SetWidth(w or 10) end)
  function sc:ToBottom()
    local function go() self:SetVerticalScroll(math.max(0, (child:GetHeight() or 0) - (self:GetHeight() or 0))) end
    go(); C_Timer.After(0, go)
  end
  return sc
end

-- a clip box: children that slide in from outside it are cut at its edges
function K.Clip(parent)
  local f = CreateFrame("Frame", nil, parent)
  if f.SetClipsChildren then f:SetClipsChildren(true) end
  return f
end

-- a row of tab buttons with an accent underline under the picked one
function K.Tabs(parent, list, onPick, h)
  local row = CreateFrame("Frame", nil, parent)
  row:SetHeight(h or 30)
  row.btns = {}
  local x = 0
  for i, it in ipairs(list) do
    local b = CreateFrame("Button", nil, row)
    b.key = it.key
    b.fs = K.Text(b, 12); b.fs:SetPoint("CENTER", 0, 1); b.fs:SetText(it.label)
    local w = math.max(40, math.ceil((b.fs:GetStringWidth() or (#it.label * 6))) + 18)
    b:SetSize(w, h or 30)
    b:SetPoint("BOTTOMLEFT", x, 0)
    x = x + w + 2
    b.line = b:CreateTexture(nil, "OVERLAY"); b.line:SetHeight(2); b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT")
    b:SetScript("OnClick", function(self) row:Select(self.key, true) end)
    row.btns[i] = b
  end
  row:SetWidth(x)
  function row:Select(key, user)
    self.cur = key
    local C = K.C()
    for _, b in ipairs(self.btns) do
      local on = b.key == key
      b.line:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], on and 1 or 0)
      K.Color(b.fs, on and C.accent or C.muted)
    end
    if user and onPick then onPick(key) end
  end
  K.Skin(row, function(self) if self.cur then self:Select(self.cur) end end)
  return row
end

-- "name - level class" style info line for a person
function K.InfoLine(name)
  local pi = S.PlayerInfo and S.PlayerInfo(name) or {}
  local bits = {}
  local on = S.PersonOnline and S.PersonOnline(name)
  if on == nil and S.OnlineState then on = S.OnlineState(name) end
  if on == true then bits[#bits + 1] = "|cff40ff59Online|r" elseif on == false then bits[#bits + 1] = "Offline" end
  if pi.level and pi.level ~= 0 then bits[#bits + 1] = pi.level .. (pi.class and (" " .. pi.class) or "") end
  if on and pi.area then bits[#bits + 1] = pi.area end
  if pi.guild then bits[#bits + 1] = pi.guild end
  return table.concat(bits, " - "), pi
end

-- relative time like "4m", "2h", "Tue"
function K.Ago(t)
  local d = (S.now and S.now() or time()) - (t or 0)
  if d < 60 then return "now" end
  if d < 3600 then return math.floor(d / 60) .. "m" end
  if d < 86400 then return math.floor(d / 3600) .. "h" end
  if d < 7 * 86400 then return date("%a", t) end
  return date("%d %b", t)
end

-- repaint when the look or font changes
S:Listen("MSGR_STYLE", function() K.Repaint() end)
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() applyFonts(); C_Timer.After(2, K.Repaint) end)
if own.UI and own.UI.ApplyTheme and hooksecurefunc then hooksecurefunc(own.UI, "ApplyTheme", function() K.Repaint() end) end
applyFonts()
