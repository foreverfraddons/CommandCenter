-- CC Messenger animation: every window and panel opens and closes with motion.
-- Settings: Animations Full / Reduced (fades only, quicker) / Off, and a speed.
-- One driver frame steps all running tweens; a new tween on the same frame and key
-- replaces the running one (so quick clicks never fight).
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerAnim", 1) end
local A = {}
own.A = A

local function g() return S.db and S.db.global or {} end
function A.Mode()
  local m = g().msgAnim
  if m == "off" or m == "reduced" then return m end
  return "full"
end
function A.Dur(base)
  local sp = tonumber(g().msgAnimSpeed) or 1
  if sp < 0.25 then sp = 0.25 elseif sp > 3 then sp = 3 end
  local d = (base or 0.24) / sp
  if A.Mode() == "reduced" then d = math.min(d, 0.12) end
  return d
end
local function easeOut(t) local u = 1 - t; return 1 - u * u * u end
local function easeIn(t) return t * t end

local running = {}
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(_, elapsed)
  -- step a copy: a done() may start or replace tweens
  local list = {}
  for key, tw in pairs(running) do list[#list + 1] = { key, tw } end
  local finished = {}
  for _, kv in ipairs(list) do
    local key, tw = kv[1], kv[2]
    if running[key] == tw then
      tw.t = tw.t + elapsed
      local p = tw.dur > 0 and math.min(1, tw.t / tw.dur) or 1
      local ok = pcall(tw.step, (tw.ease or easeOut)(p))
      if p >= 1 or not ok then
        running[key] = nil
        finished[#finished + 1] = tw
      end
    end
  end
  for _, tw in ipairs(finished) do if tw.done then pcall(tw.done) end end
  if not next(running) then driver:Hide() end
end)
-- run step(0..1) over dur seconds; done() at the end. key: frame + name, replaces a running one
function A.Tween(frame, name, dur, step, done, ease)
  local key = tostring(frame) .. ":" .. name
  local old = running[key]
  running[key] = nil
  if old and old.cancel then pcall(old.cancel) end
  if not dur or dur <= 0 or A.Mode() == "off" then
    pcall(step, 1)
    if done then pcall(done) end
    return
  end
  running[key] = { t = 0, dur = dur, step = step, done = done, ease = ease }
  driver:Show()
end
function A.Stop(frame, name) running[tostring(frame) .. ":" .. name] = nil end

-- remember a frame's first anchor so offsets can be added to it
local function base(f)
  if not f.__animPt then
    local p, rel, rp, x, y = f:GetPoint(1)
    f.__animPt = { p or "CENTER", rel or f:GetParent(), rp or p or "CENTER", x or 0, y or 0 }
  end
  return f.__animPt
end
function A.Rebase(f) f.__animPt = nil end
-- (one anchor only: a frame held by two corners keeps the size it had)
local function place(f, dx, dy)
  local b = base(f)
  local w, h = f:GetSize()
  local two = f:GetNumPoints() > 1
  f:ClearAllPoints()
  f:SetPoint(b[1], b[2], b[3], b[4] + (dx or 0), b[5] + (dy or 0))
  if two and w and w > 0 then f:SetSize(w, h) end
end
A.Place = place

-- fade + small lift: windows, dropdowns, settings window
function A.Pop(f, show, dy, done)
  dy = dy or -14
  local full = A.Mode() == "full"
  if show then
    f:SetAlpha(0); f:Show()
    A.Tween(f, "pop", A.Dur(0.22), function(p) f:SetAlpha(p); if full then place(f, 0, dy * (1 - p)) end end, function() place(f, 0, 0); if done then done() end end)
  else
    if not f:IsShown() then if done then done() end return end
    A.Tween(f, "pop", A.Dur(0.16), function(p) f:SetAlpha(1 - p); if full then place(f, 0, dy * p) end end,
      function() f:Hide(); f:SetAlpha(1); place(f, 0, 0); if done then done() end end, easeIn)
  end
end

-- slide a panel inside its clip box: from the top ("down"), from the left ("right") or from the right ("left")
function A.Slide(panel, show, dir, done)
  local full = A.Mode() == "full"
  local function off(p)
    local w, h = panel:GetWidth() or 0, panel:GetHeight() or 0
    if dir == "right" then return -w * p, 0 elseif dir == "left" then return w * p, 0 end
    return 0, (h + 4) * p
  end
  if show then
    panel:Show()
    if not full then panel:SetAlpha(0); place(panel, 0, 0) end
    A.Tween(panel, "slide", A.Dur(0.24), function(p)
      if full then panel:SetAlpha(1); place(panel, off(1 - p)) else panel:SetAlpha(p) end
    end, function() place(panel, 0, 0); panel:SetAlpha(1); if done then done() end end)
  else
    if not panel:IsShown() then if done then done() end return end
    A.Tween(panel, "slide", A.Dur(0.18), function(p)
      if full then place(panel, off(p)) else panel:SetAlpha(1 - p) end
    end, function() panel:Hide(); panel:SetAlpha(1); place(panel, 0, 0); if done then done() end end, easeIn)
  end
end

-- crossfade: show one frame, hide the others
function A.Cross(show, hide)
  for _, h in ipairs(hide or {}) do
    if h ~= show and h:IsShown() then
      A.Tween(h, "cross", A.Dur(0.14), function(p) h:SetAlpha(1 - p) end, function() h:Hide(); h:SetAlpha(1) end)
    end
  end
  if show and not (show:IsShown() and show:GetAlpha() >= 1) then
    A.Stop(show, "cross")
    show:SetAlpha(0); show:Show()
    A.Tween(show, "cross", A.Dur(0.16), function(p) show:SetAlpha(p) end)
  end
end

-- shrink a window toward a point (a chat head) and hide it
function A.ShrinkTo(f, tx, ty, done)
  local full = A.Mode() == "full"
  local l, b, w, h = f:GetRect()
  local dx, dy = 0, 0
  if full and l and tx then
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    dx = tx / s - (l + w)
    dy = ty / s - (b + h / 2)
  end
  A.Tween(f, "pop", A.Dur(0.2), function(p) f:SetAlpha(1 - p); if full then place(f, dx * p, dy * p) end end,
    function() f:Hide(); f:SetAlpha(1); place(f, 0, 0); if done then done() end end, easeIn)
end

-- a round head popping in / out (scale around its centre)
function A.PopScale(f, show, done)
  local full = A.Mode() == "full"
  if show then
    f:SetAlpha(0); f:Show()
    A.Tween(f, "scale", A.Dur(0.2), function(p) f:SetAlpha(p); if full then f:SetScale(math.max(0.05, 0.4 + 0.6 * p)) end end,
      function() f:SetScale(1); f:SetAlpha(1); if done then done() end end)
  else
    if not f:IsShown() then if done then done() end return end
    A.Tween(f, "scale", A.Dur(0.14), function(p) f:SetAlpha(1 - p); if full then f:SetScale(math.max(0.05, 1 - 0.6 * p)) end end,
      function() f:Hide(); f:SetScale(1); f:SetAlpha(1); if done then done() end end, easeIn)
  end
end
