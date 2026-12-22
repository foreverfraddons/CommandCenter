-- ItemRightClickMenu host: runs the menu inside Command Center when it is installed,
-- on its own otherwise (the Command Center module standard, claude/standalone-module-standard.md).
--
-- With Command Center: ItemMenu.lua runs inside Command Center's S exactly as it did when it
-- lived in its folder (settings stay in CommandCenterDB.global.itemMenu; the ItemMenu tile,
-- Tools row, dock icon, Guide chapter and /ccenter itemmenu keep working).
-- On its own: this file builds the small part of Command Center it needs (events, messages,
-- saved settings in ItemRightClickMenuDB, chat output, /itemmenu, a minimap button).
local ADDON, own = ...
own.ADDON = ADDON
own.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local CC = _G.CommandCenter
if type(CC) == "table" and CC.RegisterTool and CC.On and CC.Listen then
  own.withCC = true
  if CC.ShowItemMenu then
    -- A Command Center that still has ItemMenu built in (its toc lists ItemMenu.lua, e.g. an
    -- older release reinstalled by the CurseForge app): step aside so only one copy runs.
    -- own.S stays nil, so the other files return at once.
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
      if CC.Print then CC:Print("ItemRightClickMenu: this Command Center still has ItemMenu built in, so the ItemRightClickMenu folder stays off.") end
    end)
    return
  end
  -- Command Center loaded first (OptionalDeps): run inside it
  own.S = CC
  return
end

-- On its own -----------------------------------------------------------------------------
local S = {}
own.S = S
_G.ItemRightClickMenu = S
S.name, S.standalone = "ItemRightClickMenu", true
S.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
  or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "?"
S.ACCENT_HEX = "4fd1c5"

local ev, handlers, bus = CreateFrame("Frame"), {}, {}
S.eventFrame = ev
local function report(err) local h = geterrorhandler and geterrorhandler(); if h then h(err) else print(err) end end
S.report = report
function S:On(event, fn)
  if not handlers[event] then handlers[event] = {}; pcall(ev.RegisterEvent, ev, event) end
  table.insert(handlers[event], fn)
end
ev:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do local ok, err = pcall(list[i], event, ...); if not ok then report(err) end end
end)
function S:Listen(msg, fn) bus[msg] = bus[msg] or {}; table.insert(bus[msg], fn) end
function S:Fire(msg, ...) for _, fn in ipairs(bus[msg] or {}) do local ok, err = pcall(fn, ...); if not ok then report(err) end end end
function S.PerfWrap(_, fn) return fn end
function S:ModuleRev() end
function S:RegisterTool() return false end
function S:Print(msg)
  local f = DEFAULT_CHAT_FRAME or ChatFrame1
  if f then f:AddMessage("|cff" .. (S.ACCENT_HEX or "4fd1c5") .. "ItemRightClickMenu|r: " .. tostring(msg)) end
end
function S:Debug(...) if S.db and S.db.global.debug then S:Print("|cff888888" .. table.concat({ tostringall(...) }, " ") .. "|r") end end
function S.Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
function S.Copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = S.Copy(v) end
  return o
end

---------------------------------------------------------------------------
-- Our other addons, when they run on their own too. Inside Command Center they all share its
-- S; on their own each has its own global, so the few calls the menu makes are passed on.
-- Looked up when used: those addons may load after this one.
---------------------------------------------------------------------------
-- Messenger open on a chat: "Link it in chat" goes in its message box
function S.MsgInsertLink(link, force)
  local m = _G.CCMessenger
  if type(m) == "table" and m.MsgInsertLink then return m.MsgInsertLink(link, force) end
end
function S.MuteBlockedReports()
  local m = _G.CCMessenger
  if type(m) == "table" and m.MuteBlockedReports then return m.MuteBlockedReports() end
end
-- B.O.A.B.'s "Track in B.O.A.B.'s bank" line. Any other addon can add its own lines too:
--   ItemRightClickMenu.ItemMenuExtras[#ItemRightClickMenu.ItemMenuExtras + 1] =
--     function(add, itemID, link, bag, slot) add({ text = "...", func = function() end }) end
S.ItemMenuExtras = {
  function(...)
    local b = _G.CCBOAB
    if type(b) ~= "table" then return end
    for _, fn in ipairs(b.ItemMenuExtras or {}) do pcall(fn, ...) end
  end,
}

---------------------------------------------------------------------------
-- Saved settings: ItemRightClickMenuDB.global (same key as inside Command Center: itemMenu)
---------------------------------------------------------------------------
S.defaults = {
  font = "Friz Quadrata", fontSize = 12, scale = 1.0, theme = "horde", anim = "smooth", debug = false,
  minimap = { angle = 200, hide = false },
}
function S:InitDB()
  ItemRightClickMenuDB = type(ItemRightClickMenuDB) == "table" and ItemRightClickMenuDB or {}
  local db = ItemRightClickMenuDB
  db.global = type(db.global) == "table" and db.global or {}
  for k, v in pairs(S.defaults) do if type(db.global[k]) ~= type(v) then db.global[k] = S.Copy(v) end end
  S.db = db
end

local function toggleWindow()
  local w = _G.CC_ItemMenu
  if w and w:IsShown() then S:HideItemMenu() elseif S.ShowItemMenu then S:ShowItemMenu() end
end
local function setOn(v)
  S.ItemMenuCfg().on = v and true or false
  if S.RefreshItemMenu then S:RefreshItemMenu() end
  S.ItemMenuSweep(true)
  S:Print(v and "The item menu is on." or "The item menu is off - type /itemmenu on to bring it back.")
end
local function toggleMinimap()
  local m = S.db.global.minimap
  m.hide = not m.hide
  if S.MinimapButton then S.MinimapButton:SetShown(not m.hide) end
  S:Print("Minimap button " .. (m.hide and "hidden - type /itemmenu minimap to bring it back." or "shown."))
end
-- "Alt + right-click", in the words of your own settings
local KEYS = { alt = "Alt", ctrl = "Ctrl", shift = "Shift", altctrl = "Alt + Ctrl", altshift = "Alt + Shift", ctrlshift = "Ctrl + Shift" }
local CLICKS = { right = "right-click", left = "left-click", either = "left- or right-click" }
local function howTo()
  local c = S.ItemMenuCfg()
  if c.mod == "none" then       -- without a key only the right button in your bags opens it (and plain clicks on chat links, if allowed)
    if c.button == "left" then return "Pick a key or the right mouse button in the settings (/itemmenu) to open the item menu from your bags." end
    return "Right-click an item in your bags" .. (c.chatMod and "" or " or an item link in chat") .. " to open the menu."
  end
  return (KEYS[c.mod] or "Alt") .. " + " .. (CLICKS[c.button] or "right-click") .. " an item in your bags or an item link in chat to open the menu."
end

---------------------------------------------------------------------------
-- Slash commands: /itemmenu
---------------------------------------------------------------------------
S.commands = {}
function S:AddCommand(cmd, args, desc, fn) table.insert(S.commands, { cmd = cmd, args = args, desc = desc, fn = fn }) end
SLASH_ITEMRIGHTCLICKMENU1 = "/itemmenu"
SLASH_ITEMRIGHTCLICKMENU2 = "/itemrightclickmenu"
SlashCmdList.ITEMRIGHTCLICKMENU = function(input)
  local cmd, rest = S.Trim(input):match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  if not S.db then return end
  if cmd == "" or cmd == "options" or cmd == "settings" then toggleWindow() return end
  if cmd == "on" then setOn(true) return end
  if cmd == "off" then setOn(false) return end
  if cmd == "minimap" then toggleMinimap() return end
  if cmd == "theme" then
    local t = (rest or ""):lower()
    if S.UI and type(S.UI.THEMES) == "table" and rawget(S.UI.THEMES, t) and t ~= "custom" then
      S.db.global.theme = t
      if S.UI.ApplyTheme then pcall(S.UI.ApplyTheme, S.UI) end
      S:Print("Theme: " .. S.UI.THEMES[t].name .. ".")
    else
      S:Print("Themes: horde, classic, fel.")
    end
    return
  end
  S:Print(howTo() .. " Commands:")
  print("  |cffffff00/itemmenu|r - settings: mouse button, key, unwanted items")
  print("  |cffffff00/itemmenu on|r / |cffffff00off|r - turn the menu on or off")
  print("  |cffffff00/itemmenu minimap|r - show / hide the minimap button")
  print("  |cffffff00/itemmenu theme|r horde / classic / fel - window colours")
end

---------------------------------------------------------------------------
-- Minimap button (its own coloured icon - inside Command Center the dock shows the gold glyph)
---------------------------------------------------------------------------
local function makeMinimapButton()
  if not Minimap or S.MinimapButton then return end
  local m = S.db.global.minimap
  local b = CreateFrame("Button", "ItemRightClickMenu_MinimapButton", Minimap)
  b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  local bg = b:CreateTexture(nil, "BACKGROUND", nil, -1)
  bg:SetSize(22, 22); bg:SetPoint("CENTER", 0, 1)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20); icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\icon")
  icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetSize(53, 53); ring:SetPoint("TOPLEFT")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local function place()
    local a = math.rad(tonumber(m.angle) or 200)
    local r = (Minimap:GetWidth() / 2) + 10
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
  end
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local sc = Minimap:GetEffectiveScale()
      m.angle = math.deg(math.atan2(cy / sc - my, cx / sc - mx))
      place()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" then
      local on = S:ItemMenuIsOn()
      S.UI:Menu(self, {
        { text = "ItemRightClickMenu", title = true },
        { text = "Item menu on", checked = on, func = function() setOn(not on) end },
        { text = "Settings", func = function() S:ShowItemMenu() end },
        { text = "Hide this button", func = toggleMinimap },
      })
    else
      toggleWindow()
    end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("ItemRightClickMenu", 0.88, 0.69, 0.29)
    GameTooltip:AddLine(howTo(), 1, 1, 1, true)
    GameTooltip:AddLine("Left-click: settings", 1, 1, 1)
    GameTooltip:AddLine("Right-click: on / off, hide this button", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place()
  b:SetShown(not m.hide)
  S.MinimapButton = b
end

---------------------------------------------------------------------------
-- Lifecycle (the same messages Command Center fires)
---------------------------------------------------------------------------
S:On("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  S:InitDB()
  if S.UI and S.UI.ApplyTheme then pcall(S.UI.ApplyTheme, S.UI) end
  S:Fire("DB_READY")
end)
S:On("PLAYER_LOGIN", function()
  if not S.db then S:InitDB() end
  S:Fire("LOGIN")
  local ok, err = pcall(makeMinimapButton)
  if not ok then report(err) end
  -- the menu has no window of its own to find: say once how to open it
  local g = S.db.global
  if not g.greeted then
    g.greeted = true
    S:Print(howTo() .. " /itemmenu for settings.")
  end
end)
