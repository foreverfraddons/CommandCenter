-- CC Messenger in the chat box: finds your chat box (EllesmereUI's chat panel, or the game's
-- own ChatFrame1), puts a Messages tab and a Messenger button above it, and keeps the pop-up
-- chats and the full view lined up with it as it moves or resizes.
-- EllesmereUI's chat has no add-on hooks: we only READ where its panel is (its own per-frame
-- table, EllesmereUI._chatCFD) and follow it with a frame of our own, placed by numbers.
-- Nothing of ours is anchored to the game's chat frames and nothing calls their dock or tab
-- functions (EllesmereUI's notes: that breaks whisper tabs in combat).
-- Also routes every "open the Messenger" (whisper from chat, /r, the bell, pop-ups, slash
-- commands, Command Center's tile) to the new windows.
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerDock", 4) end
local UI, K, A, P = own.UI, own.K, own.A, own.P
local D = {}
own.D = D

local function G() return S.db and S.db.global or {} end
local function PU() return own.PU end
local function FV() return own.FV end

---------------------------------------------------------------------------
-- where the chat box is
---------------------------------------------------------------------------
local proxy = CreateFrame("Frame", "CCMsgr_ChatAnchor", UIParent)
proxy:SetSize(430, 190)
proxy:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 32, 40)
D.proxy = proxy
local function chatPanel()
  local cf = _G.ChatFrame1
  if not cf then return nil end
  local E = rawget(_G, "EllesmereUI")
  if E and not rawget(_G, "EUI_CLIENT_BLOCKED") and type(E._chatCFD) == "function" then
    local ok, d = pcall(E._chatCFD, cf)
    if ok and type(d) == "table" and d.bg and d.bg.GetRect then return d.bg, "ellesmere", d.sidebar end
  end
  return cf, "game"
end
D.ChatPanel = chatPanel
local last = {}
local function follow()
  local t, kind = chatPanel()
  if not t then return end
  D.panel, D.kind = t, kind
  local l, b, w, h = t:GetRect()
  if not l or not w or w <= 0 then return end
  local s = (t:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  l, b, w, h = math.floor(l * s + 0.5), math.floor(b * s + 0.5), math.floor(w * s + 0.5), math.floor(h * s + 0.5)
  if kind == "game" then
    -- the game's chat box: take its edit box in too when it sits right under the frame
    local eb = _G.ChatFrame1EditBox
    local el, eb_b, ew, eh
    if eb and eb.GetRect then el, eb_b, ew, eh = eb:GetRect() end
    if el and eb_b and eb_b < b and b - (eb_b + (eh or 0)) < 12 then
      local es = (eb:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
      local nb = math.floor(eb_b * es + 0.5)
      h = h + (b - nb); b = nb
    end
  end
  if last.l == l and last.b == b and last.w == w and last.h == h and last.kind == kind then return end
  last.l, last.b, last.w, last.h, last.kind = l, b, w, h, kind
  proxy:ClearAllPoints()
  proxy:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
  proxy:SetSize(w, h)
  D.kind = kind
  if PU() then PU().Layout() end
  D.PlaceTab()
  if D.RememberRects and own.ROOT and not own.ROOT:IsShown() then D.RememberRects() end   -- moved while faded out
end
D.Follow = follow
local acc = 0
proxy:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 0.25 then return end
  acc = 0
  follow()
end)
function D.Anchor() return proxy end

---------------------------------------------------------------------------
-- the Messages tab and the Messenger button, above the chat box's right end
---------------------------------------------------------------------------
local bar = CreateFrame("Frame", "CCMsgr_ChatBar", own.ROOT)
bar:SetSize(150, 22)
bar:SetFrameStrata("HIGH")
D.bar = bar
local tab = CreateFrame("Button", "CCMsgr_MessagesTab", bar)
tab:SetHeight(22)
tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
tab.bg = K.RFill(tab, K.C().head, 5, "top")
tab.line = tab:CreateTexture(nil, "OVERLAY"); tab.line:SetHeight(2); tab.line:SetPoint("TOPLEFT"); tab.line:SetPoint("TOPRIGHT")
tab.fs = K.Text(tab, 12); tab.fs:SetPoint("LEFT", 10, 0); tab.fs:SetText("Messages")
tab.badge = CreateFrame("Frame", nil, tab); tab.badge:SetSize(16, 16); tab.badge:SetPoint("LEFT", tab.fs, "RIGHT", 6, 0)
tab.badge.bg = tab.badge:CreateTexture(nil, "ARTWORK"); tab.badge.bg:SetAllPoints(); K.Tex(tab.badge.bg, UI.MEDIA .. "UI\\disc")
tab.badge.fs = K.Text(tab.badge, 10); tab.badge.fs:SetPoint("CENTER", 0, 0)
tab.badge:Hide()
D.tab = tab
local inboxBtn = K.IconButton(bar, "i_messages", 22, function(self) if PU() then PU().ToggleInbox(nil, bar) end end, "Messenger: your chats (pop-up windows)")
inboxBtn:SetPoint("RIGHT", tab, "LEFT", -3, 0)
D.inboxBtn = inboxBtn
inboxBtn.badge = CreateFrame("Frame", nil, inboxBtn); inboxBtn.badge:SetSize(14, 14); inboxBtn.badge:SetPoint("TOPRIGHT", 5, 5)
inboxBtn.badge:SetFrameLevel(inboxBtn:GetFrameLevel() + 3)
inboxBtn.badge.bg = inboxBtn.badge:CreateTexture(nil, "ARTWORK"); inboxBtn.badge.bg:SetAllPoints(); K.Tex(inboxBtn.badge.bg, UI.MEDIA .. "UI\\disc")
inboxBtn.badge.fs = K.Text(inboxBtn.badge, 9); inboxBtn.badge.fs:SetPoint("CENTER", 0, 0)
inboxBtn.badge:Hide()

local function paintTab()
  local C = K.C()
  local on = tab.active
  tab.bg:SetColorTexture(on and C.sel[1] or C.head[1], on and C.sel[2] or C.head[2], on and C.sel[3] or C.head[3], 0.92)
  tab.line:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], on and 1 or 0)
  K.Color(tab.fs, (on or tab:IsMouseOver()) and C.text or C.muted)
  local n = (S.db and S.UnreadWhispers) and S:UnreadWhispers() or 0
  for _, b in ipairs({ tab.badge, inboxBtn.badge }) do
    b.bg:SetVertexColor(C.red[1], C.red[2], C.red[3], 1)
    b.fs:SetText(n > 99 and "99" or tostring(n))
    b:SetShown(n > 0)
  end
  local w = math.ceil(tab.fs:GetStringWidth() or 60) + 20 + (n > 0 and 22 or 0)
  tab:SetWidth(w)
  bar:SetWidth(w + 25)
end
D.PaintTab = paintTab
tab:SetScript("OnEnter", function(self)
  paintTab()
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Messages", 1, 0.82, 0)
  GameTooltip:AddLine("Click: your chats in the chat box. Right-click: the pop-up inbox.", 1, 1, 1, true)
  GameTooltip:Show()
end)
tab:SetScript("OnLeave", function() paintTab(); GameTooltip:Hide() end)
tab:SetScript("OnClick", function(_, btn)
  if btn == "RightButton" then if PU() then PU().ToggleInbox(nil, bar) end return end
  if FV() then FV().Toggle_() end
end)
function D.SetTab(on) tab.active = on and true or false; paintTab() end
function D.PlaceTab()
  bar:ClearAllPoints()
  bar:SetPoint("BOTTOMRIGHT", proxy, "TOPRIGHT", 0, 2)
  tab:ClearAllPoints(); tab:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
end
function D.Apply()
  local on = G().msgTab ~= false
  tab:SetShown(on)
  inboxBtn:ClearAllPoints()
  if on then inboxBtn:SetPoint("RIGHT", tab, "LEFT", -3, 0) else inboxBtn:SetPoint("RIGHT", bar, "RIGHT", 0, 0) end
  if not on and FV() and FV().IsOpen() then FV().Close() end
  paintTab()
end
K.Skin(tab, function() paintTab() end)

---------------------------------------------------------------------------
-- all settings
---------------------------------------------------------------------------
function D.ShowAllSettings()
  if S.ShowMessengerSettings then S:ShowMessengerSettings() end
end

---------------------------------------------------------------------------
-- routing: every way of opening the Messenger lands in the new windows
---------------------------------------------------------------------------
S.MsgClassicShow = S.ShowMessenger          -- the old big window (kept for the guided tour)
local function wantFull() return G().msgView == "full" and G().msgTab ~= false end
function S:ShowMessenger(who, about)
  D.Wake()
  if S.demoConvos and S.MsgClassicShow then return S.MsgClassicShow(S, who, about) end
  if who and S.MsgName then
    if S.MsgResolve and not (S.HasWhisperThread and S:HasWhisperThread(who)) then who = S.MsgResolve(who) end
    if S.MsgName(who) == (S.MsgName and S.MsgName(S.me)) then S:Print("You can't whisper yourself.") return end
  end
  -- with a name: open that chat. Without one (Command Center's tile, /ccmsg, the Messages tool): open or close
  if wantFull() then
    if not FV() then return end
    if who then FV().Open(who, { focus = true }) else FV().Toggle_() end
  elseif who then
    if PU() then PU().Open(who, { focus = true }) end
  else
    if PU() then PU().ToggleInbox(nil, bar) end
  end
end
function S:ComposeMail(to) S:ShowMessenger(to) end
function S:ShowMailbox() S:ShowMessenger() end
-- you whispered someone from game chat: show the chat without taking the keyboard away
function S.MsgOpenQuiet(who)
  if not who then return end
  if wantFull() then if FV() then FV().Open(who, {}) end
  elseif PU() then PU().Open(who, {}) end
end
-- Mail.lua asks these when a whisper comes in
function S.MsgIsViewing(who)
  return (PU() and PU().IsViewing(who)) or (FV() and FV().IsViewing(who)) or false
end
-- returns true when the new windows showed it (so the old pop-up box stays away)
function S.MsgOnWhisper(who)
  if S.MsgMuted and S.MsgMuted(who) then return true end
  paintTab()
  if wantFull() then return false end
  if not PU() then return false end
  local w = PU().wins[P.Main(who)]
  local keepHead = w and w.shown and w.mini          -- you minimised it: it stays a head with the count
  if keepHead then PU().Pulse(who); return G().msgHeads ~= false end
  if S.MsgAutoWin and S.MsgAutoWin(who) then
    -- straight into the message box, unless you're typing somewhere else or fighting
    -- (not while fighting, moving, in a dungeon / battleground, or typing somewhere else: your keys stay yours)
    local busy = (InCombatLockdown and InCombatLockdown()) or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
      or (GetUnitSpeed and (GetUnitSpeed("player") or 0) > 0) or (IsInInstance and select(2, IsInInstance()) ~= "none" and select(2, IsInInstance()) ~= nil)
    PU().Open(who, { focus = not busy })
    return true
  end
  PU().Open(who, { minimized = true })
  return G().msgHeads ~= false      -- no heads: the pop-up box still tells you
end

---------------------------------------------------------------------------
-- whispering from the game's chat box (/r, /w name, Tab through recent names, clicking a
-- name -> Whisper): as soon as the box switches to whispering someone, their chat opens
-- here with the cursor in it, and the game's box closes. Not in combat (leave the game's
-- box alone there). Setting: msgCatchWhispers.
---------------------------------------------------------------------------
local catching
local function grab(eb)
  if catching or G().msgCatchWhispers == false or S.demoConvos then return end
  if InCombatLockdown and InCombatLockdown() then return end
  catching = true
  C_Timer.After(0, function()
    catching = false
    if (InCombatLockdown and InCombatLockdown()) or not eb:IsShown() then return end
    local ok, ct = pcall(eb.GetAttribute, eb, "chatType")
    if not ok or ct ~= "WHISPER" then return end
    local ok2, who = pcall(eb.GetAttribute, eb, "tellTarget")
    if not ok2 or type(who) ~= "string" or who == "" or (issecretvalue and issecretvalue(who)) then return end
    -- (nothing is written to the game's box: its chat type stays Blizzard's own. Our box simply
    -- takes the keyboard and the game's box closes the way it always does when it loses focus.)
    local text = eb:GetText() or ""
    if issecretvalue and issecretvalue(text) then text = "" end
    S:ShowMessenger(who)
    if text ~= "" and GetCurrentKeyBoardFocus then
      local box = GetCurrentKeyBoardFocus()
      if box and box ~= eb and box.Insert then box:Insert(text) end
    end
  end)
end
D.GrabWhisper = grab   -- (tests)
local hooked = {}
local function hookBoxes()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local eb = _G["ChatFrame" .. i .. "EditBox"]
    if eb and not hooked[eb] and eb.HookScript then
      hooked[eb] = true
      eb:HookScript("OnAttributeChanged", function(self, name)
        if type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
          local n = name:lower()
          if n == "chattype" or n == "telltarget" then grab(self) end
        end
      end)
      -- typing in the game's box (party, guild...) while the Messages view covers it: step aside
      eb:HookScript("OnEditFocusGained", function()
        if FV() and FV().IsOpen() and G().msgCatchWhispers ~= false then FV().Close() end
      end)
    end
  end
end
D.HookBoxes = hookBoxes
-- whisper pop-out windows (and EllesmereUI boxes) are made later: hook those as they come
if hooksecurefunc and _G.FCF_OpenTemporaryWindow then hooksecurefunc("FCF_OpenTemporaryWindow", function() C_Timer.After(0, hookBoxes) end) end

---------------------------------------------------------------------------
-- fade and hide with EllesmereUI's chat (setting msgMatchChat): the Messenger reads what the
-- chat box is doing - its idle fade (how faint, how fast) and its show/hide rules (hidden in
-- combat, only in groups...) - and does the same. It stays fully there while you use it:
-- the mouse over a Messenger window, typing in one, or a whisper in the last few seconds
-- (EllesmereUI's own fade delay). Without EllesmereUI's chat nothing changes.
---------------------------------------------------------------------------
local ROOT = own.ROOT
local lastActive = GetTime and GetTime() or 0
function D.Wake() lastActive = GetTime() end
local function euiCfg()
  local db = rawget(_G, "_ECHAT_DB")
  return type(db) == "table" and type(db.profile) == "table" and type(db.profile.chat) == "table" and db.profile.chat or nil
end
D.EuiCfg = euiCfg
local function ours(fr)
  local n = 0
  while fr and n < 30 do if fr == ROOT then return true end; fr = fr.GetParent and fr:GetParent(); n = n + 1 end
  return false
end
local function overOurs()
  if bar:IsVisible() and bar:IsMouseOver() then return true end
  local PUm = PU()
  if PUm then
    if PUm.headsBox and PUm.headsBox:IsVisible() and PUm.headsBox:IsMouseOver() then return true end
    for _, w in pairs(PUm.wins) do
      if w.frame:IsVisible() and w.frame:IsMouseOver() then return true end
      if w.sideOpen and w.sideClip:IsVisible() and w.sideClip:IsMouseOver() then return true end
    end
    if PUm.inbox and PUm.inbox:IsVisible() and PUm.inbox:IsMouseOver() then return true end
  end
  for _, n in ipairs({ "CCMsgr_FullView", "CCMsgr_Find" }) do
    local fr = _G[n]
    if fr and fr:IsVisible() and fr:IsMouseOver() then return true end
  end
  return false
end
-- faded all the way out (hidden): remember where our things were, and a mouse over that spot
-- brings them back - like hovering EllesmereUI's faded chat
local rects = {}
local function rememberRects()
  wipe(rects)
  local function add(fr)
    if fr and fr:IsShown() then          -- (its own shown flag: works while ROOT is hidden too)
      local l, b, w, h = fr:GetRect()
      if l and w then
        local sc = (fr:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        rects[#rects + 1] = { l * sc, b * sc, w * sc, h * sc }
      end
    end
  end
  if not D.tab:IsShown() and not D.inboxBtn:IsShown() then else add(bar) end
  local PUm = PU()
  if PUm then
    add(PUm.headsBox)
    for _, w in pairs(PUm.wins) do if w.shown and not w.mini then add(w.frame); if w.sideOpen then add(w.sideClip) end end end
  end
  if FV() and FV().IsOpen() then add(_G.CCMsgr_FullView) end
end
D.RememberRects = rememberRects
function D.OverHidden()
  if ROOT:IsShown() or #rects == 0 or not GetCursorPosition then return false end
  local x, y = GetCursorPosition()
  local s = UIParent:GetEffectiveScale() or 1
  x, y = x / s, y / s
  for _, r in ipairs(rects) do
    if x >= r[1] and x <= r[1] + r[3] and y >= r[2] and y <= r[2] + r[4] then return true end
  end
  return false
end
-- what the Messenger should be right now: alpha 0..1, and how fast to get there
function D.MatchTarget()
  if D.kind ~= "ellesmere" or G().msgMatchChat == false or not D.panel then return 1 end
  local t = D.panel
  local cfg = euiCfg()
  local vis = true
  local E = rawget(_G, "EllesmereUI")
  if cfg and E and type(E.EvalVisibility) == "function" then
    local ok, v = pcall(E.EvalVisibility, cfg)
    if ok then vis = v end
  end
  if vis == false then return 0, 1.0 end                     -- the chat's rules hide it (combat, groups...)
  local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if (focus and ours(focus)) or overOurs() or D.OverHidden() then lastActive = GetTime(); return 1, 0.35 end
  local delay = tonumber(cfg and cfg.idleFadeDelay) or 15
  if GetTime() - lastActive < delay then return 1, 0.35 end
  local a = t:IsShown() and (t:GetAlpha() or 1) or 0           -- the chat box's own fade, as it is now
  if issecretvalue and issecretvalue(a) then a = 1 end
  return a, 2.0
end
local cur, acc2 = 1, 0
local syncF = CreateFrame("Frame")
syncF:SetScript("OnUpdate", function(_, e)
  acc2 = acc2 + e
  if acc2 < 0.1 then return end
  local dt = acc2; acc2 = 0
  local target, dur = D.MatchTarget()
  if cur ~= target then
    local step = dt / ((target > cur) and 0.35 or (dur or 1))
    if target > cur then cur = math.min(target, cur + step) else cur = math.max(target, cur - step) end
    ROOT:SetAlpha(cur)
  end
  local show = cur > 0.01 or target > 0
  if show and cur > 0.05 and cur < 0.999 then rememberRects() end   -- (only while fading: cheap)
  if not show and ROOT:IsShown() and cur <= 0.01 then rememberRects() end
  if ROOT:IsShown() ~= show then ROOT:SetShown(show) end
end)
D.MatchAlpha = function() return cur end

---------------------------------------------------------------------------
-- keep things current
---------------------------------------------------------------------------
S:Listen("MSGR_DATA", function() paintTab(); D.Wake() end)
S:Listen("MSGR_STYLE", function() D.Apply() end)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_ENTERING_WORLD" then C_Timer.After(1, hookBoxes) return end
  C_Timer.After(1, function() follow(); D.PlaceTab(); D.Apply(); hookBoxes() end)
  C_Timer.After(4, function() last = {}; follow() end)   -- EllesmereUI places its panel a moment later
end)
D.PlaceTab()
