-- strict-ish WoW mock: unknown globals read as nil; frames accept known-method-style calls and record state
FRAMES, TIMERS, CHAT, ERR, HOOKS = {}, {}, {}, {}, {}
NOW, COMBAT, ALT, CTRL, SHIFT, BTN = 100, false, false, false, false, nil
local function noop() end
local M = {}
local FM = { __index = function(t, k)
  if M[k] then return M[k] end
  if type(k)=="string" and k:match("^%u") and (k:match("^Set") or k:match("^Register") or k:match("^Enable") or k:match("^Clear") or k:match("^Start") or k:match("^Stop") or k:match("^Create") or k:match("^Raise") or k:match("^Add") or k:match("^Update") or k:match("^Play") or k:match("^Highlight") or k:match("^Lock") or k:match("^Unlock") or k:match("^Unregister")) then return noop end
end }
function newFrame(kind, name, parent, tmpl)
  local f = setmetatable({ kind=kind, name=name, parent=parent, tmpl=tmpl, shown=true, scripts={}, events={}, w=100, h=20, kids={}, attrs={} }, FM)
  if name then _G[name] = f end
  FRAMES[#FRAMES+1] = f
  if parent and parent.kids then parent.kids[#parent.kids+1]=f end
  return f
end
function CreateFrame(k,n,p,t) assert(k) return newFrame(k,n,p,t) end
function M:SetScript(e,fn) self.scripts[e]=fn end
function M:GetScript(e) return self.scripts[e] end
function M:HookScript(e,fn) local o=self.scripts[e]; self.scripts[e]=function(...) if o then o(...) end fn(...) end end
function M:RegisterEvent(e) self.events[e]=true end
function M:RegisterUnitEvent(e) self.events[e]=true end
function M:UnregisterEvent(e) self.events[e]=nil end
local function sec(f) if COMBAT and f.tmpl and f.tmpl:find("Secure") and not LOCKOK then ERR[#ERR+1]="protected call in combat "..tostring(f.name) end end
function M:SetPoint() sec(self) end function M:ClearAllPoints() sec(self) end
function M:Show() sec(self) local was=self.shown; self.shown=true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function M:Hide() sec(self) local was=self.shown; self.shown=false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function M:SetShown(v) if v then self:Show() else self:Hide() end end
function M:IsShown() return self.shown end
function M:IsVisible() return self.shown end
function M:SetText(t) assert(t==nil or type(t)=="string" or type(t)=="number"); self.text_=t end
function M:GetText() return self.text_ end
function M:SetChecked(v) self.checked_=v end
function M:GetChecked() return self.checked_ end
function M:SetSize(w,h) self.w,self.h=w,h end
function M:SetWidth(w) self.w=w end function M:SetHeight(h) self.h=h end
function M:GetWidth() return self.w end function M:GetHeight() return self.h end
function M:GetSize() return self.w,self.h end
function M:GetStringWidth() return 50 end function M:GetStringHeight() return 14 end
function M:GetLeft() return 10 end function M:GetRight() return 500 end function M:GetTop() return 600 end function M:GetBottom() return 100 end
function M:GetCenter() return 400,300 end function M:GetEffectiveScale() return 1 end function M:GetScale() return 1 end
function M:GetFrameLevel() return 1 end function M:GetParent() return self.parent end function M:GetName() return self.name end
function M:GetNumPoints() return 1 end function M:GetPoint() return "CENTER",nil,"CENTER",0,0 end
function M:GetFont() return "Fonts\\FRIZQT__.TTF",12,"" end
function M:GetObjectType() return self.kind end function M:GetChildren() return unpack(self.kids) end function M:GetRegions() end
function M:GetVerticalScroll() return 0 end function M:GetVerticalScrollRange() return 0 end function M:GetMinMaxValues() return 0,1 end function M:GetValue() return 0 end
function M:HasFocus() return false end function M:IsMouseOver() return false end function M:IsEnabled() return true end function M:GetAlpha() return 1 end
function M:RegisterForClicks(...) self.clicks=table.concat({...}," ") end
function M:SetAttribute(k,v) assert(not COMBAT,"secure in combat"); self.attrs[k]=v end
function M:CreateTexture() return newFrame("Texture",nil,nil) end
function M:SetTexture(t) self.tex=t; if type(t)=="string" and t:find("AddOns") then TEX=TEX or {}; TEX[t]=true end return true end
function M:CreateFontString() return newFrame("FontString",nil,nil) end
function M:CreateAnimationGroup() return newFrame("AG",nil,nil) end function M:CreateAnimation() return newFrame("Anim",nil,nil) end
function M:GetThumbTexture() self.thumb=self.thumb or newFrame("Texture"); return self.thumb end
function M:GetNormalTexture() return nil end
function M:IsPlaying() return false end function M:GetNumChildren() return #self.kids end
function M:Insert(t) self.inserted=t end
function CreateFont(n) return newFrame("Font",n) end
UIParent=newFrame("Frame","UIParent"); UIParent.w,UIParent.h=1920,1080
Minimap=newFrame("Frame","Minimap"); Minimap.w=140
GameTooltip=newFrame("GameTooltip","GameTooltip"); ItemRefTooltip=newFrame("GameTooltip","ItemRefTooltip"); ItemRefTooltip.shown=false
DEFAULT_CHAT_FRAME={AddMessage=function(_,m) CHAT[#CHAT+1]=m end}
print=function(...) CHAT[#CHAT+1]=table.concat({tostringall and "" or "",tostring((...))}) end
function tostringall(...) local t={...} for i=1,select("#",...) do t[i]=tostring(t[i]) end return unpack(t) end
UISpecialFrames, SlashCmdList, StaticPopupDialogs = {}, {}, {}
BackdropTemplateMixin={} STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF"
wipe=function(t) for k in pairs(t) do t[k]=nil end return t end tinsert=table.insert
function geterrorhandler() return function(e) ERR[#ERR+1]=tostring(e) end end
function InCombatLockdown() return COMBAT end function GetTime() return NOW end function time() return 1 end
function IsAltKeyDown() return ALT end function IsControlKeyDown() return CTRL end function IsShiftKeyDown() return SHIFT end
function IsModifiedClick() return ALT or CTRL or SHIFT end function GetMouseButtonClicked() return BTN end
function GetCursorPosition() return 500,400 end
C_Timer={After=function(_,f) assert(type(f)=="function"); TIMERS[#TIMERS+1]=f end}
C_Timer.NewTicker=function() return {Cancel=noop} end C_Timer.NewTimer=C_Timer.NewTicker
function flush() for _=1,10 do local t=TIMERS; TIMERS={}; if #t==0 then break end for _,f in ipairs(t) do local ok,e=pcall(f); if not ok then ERR[#ERR+1]=e end end end NOW=NOW+1 end
function fire(e,...) for i=1,#FRAMES do local f=FRAMES[i]; if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e,...) end end end
function hooksecurefunc(a,b,c) local t,k,f; if type(a)=="table" then t,k,f=a,b,c else t,k,f=_G,a,b end
  local o=assert(t[k],"hook of missing "..tostring(k)); HOOKS[k]=(HOOKS[k] or 0)+1; t[k]=function(...) local r=o(...); f(...); return r end end
function HandleModifiedItemClick() end function SetItemRef() end
ITEMS={ [100]={"Clam",1,"",""}, [200]={"Epic Sword",4,"INVTYPE_WEAPON"} , [300]={"Rag",0,""} }
function LINK(id) return "|cffffffff|Hitem:"..id.."::::|h["..ITEMS[id][1].."]|h|r" end
C_Item={GetItemInfo=function(x) local id=tonumber(x) or tonumber(tostring(x):match("item:(%d+)")); local i=ITEMS[id]; if i and i[1] then return i[1],LINK(id),i[2],10,5,"T","Sub",20,i[3],1234,77 end end}
BAGS={[0]={ {itemID=100,stackCount=2,hasLoot=true}, {itemID=200,stackCount=1}, {itemID=300,stackCount=3}, {itemID=300,stackCount=1} }}
CURSOR=nil
C_Container={GetContainerNumSlots=function(b) return BAGS[b] and 4 or 0 end,
 GetContainerItemInfo=function(b,s) local i=BAGS[b] and BAGS[b][s]; if i then return {itemID=i.itemID,stackCount=i.stackCount,hasLoot=i.hasLoot,hyperlink=LINK(i.itemID)} end end,
 PickupContainerItem=function(b,s) CURSOR={b,s} end, UseContainerItem=function() end}
function CursorHasItem() return CURSOR~=nil end function ClearCursor() CURSOR=nil end
function DeleteCursorItem() BAGS[CURSOR[1]][CURSOR[2]]=nil; CURSOR=nil end
C_Map={GetMapInfo=function(m) return {name="Zone"..m,mapID=m} end,GetBestMapForUnit=function() return 1411 end,GetPlayerMapPosition=function() return {GetXY=function() return .5,.5 end} end,
 SetUserWaypoint=function(p) PIN=p end,CanSetUserWaypointOnMap=function() return true end}
UiMapPoint={CreateFromCoordinates=function(m,x,y) return {m,x,y} end} C_SuperTrack={SetSuperTrackedUserWaypoint=noop}
function OpenWorldMap(m) MAP=m end function DressUpItemLink(l) DRESS=l end
function GetCoinTextureString(c) return c.."c" end
CHATBOX=newFrame("EditBox","CHATBOX") function ChatEdit_GetActiveWindow() return CHATBOX end function ChatEdit_InsertLink(l) CHATBOX.inserted=l end
FDB={ meta={build="2026-12-22"}, npc={[7]={"Boar",nil,5,6}}, obj={[9]={"Chest"}}, quest={[3]={"A Quest",5,3}}, qg={[3]={"c7"}}, item={[100]={"Clam",1}},
 drop={[100]={7,2500}}, odrop={[100]={9,0}}, idrop={[100]={300,100}}, vend={[100]={7}}, rew={[100]={3}}, start={[100]=3}, world={[100]=5}, skin={[100]={7,5000}}, gold={[7]={10,1,20,99}},
 spm={c7={[1411]={500,510,600,610}},o9={[1411]={100,100}}}, vp={[7]={[100]={5,1,2,"tok"}}} }
HAVEFDB=true
C_AddOns={GetAddOnMetadata=function() return "1.0.0" end,LoadAddOn=function(n) LOADED=n; if n=="ForeverDB" and HAVEFDB then ForeverDB=FDB end end}
-- helpers
function click(id,bag,slot,b) BTN=b or "RightButton"; NOW=NOW+1; HandleModifiedItemClick(LINK(id), bag and {IsBagAndSlot=function() return true end,GetBagAndSlot=function() return bag,slot end}); flush() end

LOCKED="Locked" ITEM_DISENCHANT_NOT_DISENCHANTABLE="Cannot be disenchanted" KNOWN={} PROF=nil
CLASSOF={[200]={4,"INVTYPE_CHEST"},[500]={2,"INVTYPE_WEAPON"},[501]={4,"INVTYPE_TABARD"},[502]={4,"INVTYPE_CHEST"},[503]={4,"INVTYPE_CHEST"}}
ITEMS[400]={"Lockbox",1,""} ITEMS[500]={"Green Axe",2,"INVTYPE_WEAPON"} ITEMS[501]={"Tabard",2,"INVTYPE_TABARD"} ITEMS[502]={"No DE",3,"INVTYPE_CHEST"} ITEMS[503]={"White Vest",1,"INVTYPE_CHEST"}
C_Item.GetItemInfoInstant=function(id) local c=CLASSOF[id] or {15,""}; return id,"","",c[2],77,c[1],0 end
C_SpellBook={IsSpellKnown=function(s) return KNOWN[s] or false end}
function GetProfessions() return PROF end function GetProfessionInfo(p) return "Enchanting",1,1,75,1,0,p end
C_TooltipInfo={GetBagItem=function(b,s) local i=BAGS[b] and BAGS[b][s]; return i and {lines={{leftText="x"},{leftText=i.locked and "Locked" or "y"},{leftText=i.itemID==502 and ITEM_DISENCHANT_NOT_DISENCHANTABLE or "z"}}} end}
ItemLocation={CreateFromBagAndSlot=function(_,b,s) return {b,s} end}
C_Item.GetItemGUID=function(l) return "G"..tostring(BAGS[l[1]][l[2]]) end
-- a real click on a secure button: PreClick, then the game's own cast on target-bag/slot (once, on release)
function secureClick(b,quick)
  if not quick then NOW=NOW+1 end
  local cast
  for _,down in ipairs({true,false}) do
    if b.scripts.PreClick then b.scripts.PreClick(b,"LeftButton",down) end
    if not down and b.clicks:find("LeftButtonUp") and b.attrs.useOnKeyDown==false and b.attrs.type=="spell" then cast={b.attrs.spell,BAGS[b.attrs["target-bag"]][b.attrs["target-slot"]]}; cast.bag,cast.slot=b.attrs["target-bag"],b.attrs["target-slot"] end
  end
  return cast
end
CLASSOF[600]={2,"INVTYPE_WEAPON"} CLASSOF[601]={2,"INVTYPE_WEAPON"} ITEMS[600]={"Worn Epic",4,"INVTYPE_WEAPON"} ITEMS[601]={"Legendary",5,"INVTYPE_WEAPON"}
