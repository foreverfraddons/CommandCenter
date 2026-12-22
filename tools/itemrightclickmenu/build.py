"""HISTORY: made the first version (rev 4) of the folder. ItemMenu.lua has been edited by hand since - do not re-run over it."""
"""Builds ItemRightClickMenu/ from Command Center's ItemMenu.lua, ItemDB.lua, UI.lua (LF). Every replacement must match exactly."""
import sys,shutil,pathlib,hashlib
cc,out=pathlib.Path(sys.argv[1]),pathlib.Path(sys.argv[2]); here=pathlib.Path(__file__).parent
A='ItemRightClickMenu'
if out.exists(): shutil.rmtree(out)
(out/'Media/UI').mkdir(parents=True)
def rd(n,md5):
    b=(cc/n).read_bytes(); assert b'\r' not in b; assert hashlib.md5(b).hexdigest()==md5,n; return b.decode()
def rep(s,a,b,n=1):
    assert s.count(a)==n,(a,s.count(a)); return s.replace(a,b)
# UI
u=rd('UI.lua','a3a828a3f4fc1fef12d18f75c20777ba')
u=rep(u,'local _, S = ...\n',f'''-- ({A} on its own: a copy of Command Center's UI kit. Copy it again from CommandCenter\\UI.lua
-- with the same replacements instead of editing by hand: first lines, MEDIA, and the
-- CC_ in front of the font, scroll, Confirm, Prompt and Copy names -> {A}_ + titles.)
local _, own = ...
if own.withCC or not own.S then return end      -- inside Command Center its own UI is used
local S = own.S
''')
u=rep(u,'AddOns\\\\CommandCenter\\\\Media',f'AddOns\\\\{A}\\\\Media')
u=rep(u,'"CC_Font',f'"{A}_Font',8)
for w in('Scroll','CopyScroll','Copy"'): u=rep(u,f'"CC_{w}',f'"{A}_{w}')
for w in('Confirm','Prompt'): u=rep(u,f'"CC_{w}", "Command Center"',f'"{A}_{w}", "{A}"')
# ItemDB
d=rd('ItemDB.lua','ef7cdaed68fdcf7ced5a0fd93df7bc29')
d=rep(d,'''local _, S = ...
if S.ModuleRev then S:ModuleRev("ItemDB", 2) end
''',f'''-- ({A} on its own: a copy of Command Center's ItemDB.lua rev 2, first lines changed. Inside
-- Command Center its own ItemDB is used. Copy it again when that one changes. Without Command
-- Center there is no Collector.lua, so layer 2 is empty and everything comes from ForeverDB.)
local _, own = ...
local S = own.S
if not S or S.IDB then return end
''')
# ItemMenu
m=rd('ItemMenu.lua','d770a9d6b1601b83dbd20e4d462cde14')
m=rep(m,'''local _, S = ...
if S.ModuleRev then S:ModuleRev("ItemMenu", 3) end
''',f'''-- Runs inside Command Center's S when it is installed, on Host.lua's own S otherwise.
local _, own = ...
local S = own.S
if not S then return end      -- a Command Center that still has ItemMenu built in: stay off
if S.ModuleRev then S:ModuleRev("ItemMenu", 4) end
local NAME = S.standalone and "{A}" or "ItemMenu"
''')
m=rep(m,"Undo it in ItemMenu's settings.|r\"","Undo it in \" .. NAME .. \"'s settings.|r\"")
m=rep(m,'(BugGrabber blames Command Center)','(BugGrabber blames this addon)')
m=rep(m,'''local IDB = S.IDB
''','''local IDB = S.IDB
-- only Command Center's recorder (Collector.lua) learns from what you do
local function learns(text) return S.CollectEnabled and text or "" end
''')
m=rep(m,'"|cff888888Not known yet - it fills in as you (and others) loot it.|r"','"|cff888888Not known yet" .. learns(" - it fills in as you (and others) loot it") .. ".|r"')
m=rep(m,'''"|cff888888No map spots known yet (it may be inside a dungeon) - they fill in as you play.|r" or ""''','''("|cff888888No map spots known yet (it may be inside a dungeon)" .. learns(" - they fill in as you play") .. ".|r") or ""''')
m=rep(m,'''hasDB and "|cff888888Nothing known yet about where this comes from - it fills in as you loot, shop and quest.\\nThe''','''hasDB and "|cff888888Nothing known yet about where this comes from" .. learns(" - it fills in as you loot, shop and quest") .. ".\\nThe''')
m=rep(m,'''"|cff888888The Forever database isn't installed (ForeverDB addon) and nothing is recorded yet.\\nThe''','''"|cff888888The Forever database isn't installed (get the free ForeverDB addon)" .. learns(" and nothing is recorded yet") .. ".\\nThe''')
m=rep(m,'''    win.recInfo:SetText(string.format("|cffaaaaaaRecorded''','''    win.recInfo:SetText(string.format("|cffaaaaaaRecorded''')
m=rep(m,''' or "not installed yet"))
  end
''',''' or "not installed yet"))
  elseif win.recInfo then
    local meta = S.IDB and S.IDB.Meta and S.IDB.Meta()
    win.recInfo:SetText("|cffaaaaaa" .. ((meta and meta.build ~= "empty") and ("\\"Where it comes from\\" uses ForeverDB, build " .. tostring(meta.build or "?") .. ".")
      or "\\"Where it comes from\\" needs the free ForeverDB addon - it isn't installed.") .. "|r")
  end
''')
m=rep(m,'UI:Window("CC_ItemMenu", "ItemMenu", W, H)','UI:Window("CC_ItemMenu", NAME, W, H)')
m=rep(m,'''  win.rec = UI:Check(win, "Record''','''  if S.SetCollectEnabled then      -- Command Center's recorder
  win.rec = UI:Check(win, "Record''')
m=rep(m,'''  win.rec:SetPoint("TOPLEFT", 16, y); y = y - 24
''','''  win.rec:SetPoint("TOPLEFT", 16, y); y = y - 24
  end
''')
m=rep(m,'UI:Check(win, "ItemMenu on"','UI:Check(win, NAME .. " on"')
m=rep(m,'''  if combat() then openBtn:Hide() return end            -- secure buttons can't change in a fight
''','''  if combat() then return end            -- secure buttons can't change in a fight (it was hidden when the fight began)
''')
a=m.index('''  if S.MsgInsertLink and S.MsgInsertLink(link'''); b=m.index('local function showMenu(')
m=m[:a]+'''  if S.MsgInsertLink and S.MsgInsertLink(link, not activeChatBox()) then return end
  local box = activeChatBox()
  if box then insertChatLink(link, box) return end
  local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
  if open then open("") end
  C_Timer.After(0, function()
    local b = activeChatBox()
    if b then b:Insert(link) else insertChatLink(link) end
  end)
end
'''+m[b:]
m=rep(m,'''-- put a real (clickable) item link into the chat box''','''-- the game's chat functions, under their old names or the newer ChatFrameUtil ones
local function activeChatBox()
  local get = ChatEdit_GetActiveWindow or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow)
  return get and get() or nil
end
local function insertChatLink(link, box)
  local ins = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
  if ins then ins(link) elseif box then box:Insert(link) end
end
-- put a real (clickable) item link into the chat box''')
toc=(here/'src/toc').read_text(); host=(here/'src/Host.lua').read_text()
for n,s in((A+'.toc',toc),('Host.lua',host),('UI.lua',u),('ItemDB.lua',d),('ItemMenu.lua',m)): (out/n).write_bytes(s.encode())
for t in 'disc glow noise pill redge1 redge2 rfill ring i_check i_close i_down i_up i_itemmenu'.split(): shutil.copyfile(cc/f'Media/UI/{t}.tga',out/f'Media/UI/{t}.tga')
if (here/'icon.tga').exists(): shutil.copyfile(here/'icon.tga',out/'icon.tga')
print({p.name:p.stat().st_size for p in out.iterdir() if p.is_file()})
