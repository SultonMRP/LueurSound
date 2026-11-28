--[[ Lueur Sound — do not edit Lueur.
     Play sound checkbox on LueurMenu. Kit = NodeSight sparkle (stock WoW). ]]

local ADDON = ...
local LUEUR = "Lueur"

local CATS = { "ore", "herb", "quest", "chest", "bobber", "other" }

-- Rising edge on softinteract only (not leftover nameplates).
-- Tiny gap so one tick cannot double-fire. No NodeSight 30s-per-name.
local SOUND_APART = 0.25
local heardAt = 0

local CURSOR_WORDS = {
	{ "gather", "herb" },
	{ "mine", "ore" },
	{ "quest", "quest" },
	{ "important", "quest" },
	{ "recurring", "quest" },
	{ "wrapper", "quest" },
	{ "lootall", "chest" },
	{ "pickup", "chest" },
	{ "picklock", "chest" },
	{ "fishing", "bobber" },
	{ "mail", "other" },
	{ "speak", "other" },
	{ "buy", "other" },
	{ "trainer", "other" },
	{ "taxi", "other" },
	{ "innkeeper", "other" },
	{ "repair", "other" },
	{ "stable", "other" },
	{ "interact", "other" },
	{ "inspect", "other" },
}

local HEAD_CAT = {
	ore = { "ore", "minerai", "erz", "ruda" },
	herb = { "herb", "plante", "kräuter", "krauter" },
	quest = { "quest" },
	chest = { "chest", "coffre", "truhe", "baú", "bau" },
	bobber = { "bobber", "fishing", "flotteur", "fisch", "float" },
	other = { "other", "autre", "andere", "misc" },
}

local cursorProbe
local check
local lastNode
local watch
local menuHooked
local HookLueurToggles

local function Plain(v)
	if v == nil then
		return nil
	end
	if issecretvalue and issecretvalue(v) then
		return nil
	end
	return v
end

-- Character SV (TOC SavedVariablesPerCharacter). Missing tick = off.
local function PlayBox(create)
	LueurSoundCharDB = LueurSoundCharDB or {}
	local db = LueurSoundCharDB
	if not db.play then
		if not create then
			return nil
		end
		db.play = {}
	end
	return db.play
end

local function EnsureDB()
	LueurSoundCharDB = LueurSoundCharDB or {}
	PlayBox(true)
	return LueurSoundCharDB
end

local CUSTOM_FILE = "Interface\\AddOns\\" .. ADDON .. "\\detection.ogg"
local CUSTOM_FILE_FWD = "Interface/AddOns/" .. ADDON .. "/detection.ogg"
-- nil = not probed, true = use ogg, false = internal kit (missing or invalid)
local customSound
local warnedInvalid

local function SparkleKit()
	local kit = SOUNDKIT
	if type(kit) == "table" then
		return kit.UI_MAP_WAYPOINT_SUPER_TRACK_ON or kit.MAP_PING
	end
end

local function PlayInternal()
	local id = SparkleKit()
	if not id or type(PlaySound) ~= "function" then
		return
	end
	local ok, played = pcall(PlaySound, id, "SFX")
	if not ok or played == false then
		pcall(PlaySound, id, "Dialog")
	end
end

-- BoomBoxer: only count a start if willPlay and a handle.
local function TryPlayCustom()
	if type(PlaySoundFile) ~= "function" then
		return nil, false
	end
	local function one(channel)
		local ok, willPlay, handle = pcall(PlaySoundFile, CUSTOM_FILE, channel)
		if not ok then
			return nil, true
		end
		if willPlay and handle then
			return handle, false
		end
		return nil, false
	end
	-- Forever: user .ogg on Dialog (SFX is kit lane). Master if Dialog is muted.
	local handle, hardFail = one("Dialog")
	if handle or hardFail then
		return handle, hardFail
	end
	return one("Master")
end

local function DiskSaysCustom()
	if GetFileIDFromPath then
		local id = GetFileIDFromPath(CUSTOM_FILE_FWD) or GetFileIDFromPath(CUSTOM_FILE)
		if type(id) == "number" and id > 0 then
			return true
		end
	end
	local fs = C_FileSystem
	if type(fs) == "table" then
		local fn = fs.FileExists or fs.DoesFileExist or fs.Exists
		if type(fn) == "function" then
			local ok, v = pcall(fn, CUSTOM_FILE)
			if ok and v then
				return true
			end
			ok, v = pcall(fn, CUSTOM_FILE_FWD)
			if ok and v then
				return true
			end
		end
	end
end

local function WarnInvalidOgg()
	if warnedInvalid then
		return
	end
	warnedInvalid = true
	print('detection.ogg invalid, check sound_format.txt for more information')
end

local function ProbeCustomAtLogin()
	if customSound ~= nil then
		return
	end
	local handle, hardFail = TryPlayCustom()
	if handle then
		customSound = true
		if StopSound then
			pcall(StopSound, handle)
		end
		return
	end
	customSound = false
	if hardFail or DiskSaysCustom() then
		WarnInvalidOgg()
	end
end

local function PlaySparkle()
	if customSound == true then
		local handle = TryPlayCustom()
		if handle then
			return
		end
		-- Dialog can refuse a second PlaySoundFile while the last handle
		-- is still dying. Keep using the ogg; kit this one shot.
		PlayInternal()
		return
	end
	if customSound == nil then
		local handle, hardFail = TryPlayCustom()
		if handle then
			customSound = true
			return
		end
		customSound = false
		if hardFail or DiskSaysCustom() then
			WarnInvalidOgg()
		end
	end
	PlayInternal()
end

-- OptionalDeps Lueur. Missing or disabled: idle, no errors.
local function LueurExists()
	if C_AddOns and C_AddOns.DoesAddOnExist then
		local ok, v = pcall(C_AddOns.DoesAddOnExist, LUEUR)
		if ok then
			return v and true or false
		end
	end
	local get = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
	if type(get) ~= "function" then
		return false
	end
	local pack = { pcall(get, LUEUR) }
	if not pack[1] then
		return false
	end
	for i = 2, #pack do
		if pack[i] == "MISSING" then
			return false
		end
	end
	return type(pack[2]) == "string" and pack[2] ~= ""
end

local function LueurLoaded()
	if not LueurExists() then
		return false
	end
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		local ok, v = pcall(C_AddOns.IsAddOnLoaded, LUEUR)
		return ok and v and true or false
	end
	if type(IsAddOnLoaded) == "function" then
		local ok, v = pcall(IsAddOnLoaded, LUEUR)
		return ok and v and true or false
	end
	return false
end

local function LueurOn()
	if not LueurLoaded() then
		return false
	end
	local db = _G.LueurDB
	return type(db) == "table" and db.enabled == true
end

local function CatOn(cat)
	if not cat then
		return false
	end
	local play = PlayBox(false)
	if not play then
		return false
	end
	return play[cat] == true
end

local function LueurCatOn(cat)
	if not cat or not LueurLoaded() then
		return false
	end
	local cdb = _G.LueurCharDB
	local box = type(cdb) == "table" and cdb.categories
	if type(box) ~= "table" or box[cat] == nil then
		return cat ~= "other"
	end
	return box[cat] and true or false
end

local function ScopeFromHeading(text)
	if type(text) ~= "string" then
		return "all"
	end
	local low = text:lower()
	if low:find("all object", 1, true) or low:find("tous les", 1, true) then
		return "all"
	end
	for cat, words in pairs(HEAD_CAT) do
		for i = 1, #words do
			if low:find(words[i], 1, true) then
				return cat
			end
		end
	end
	return "all"
end

local function HeadingOf(menu)
	if type(menu) ~= "table" or type(menu.GetRegions) ~= "function" then
		return nil
	end
	local ok, regs = pcall(function()
		return { menu:GetRegions() }
	end)
	if not ok or type(regs) ~= "table" then
		return nil
	end
	for i = 1, #regs do
		local r = regs[i]
		if type(r) == "table" and r.GetObjectType and r.GetText then
			local ot = Plain(select(2, pcall(r.GetObjectType, r)))
			if ot == "FontString" then
				local t = Plain(select(2, pcall(r.GetText, r)))
				if type(t) == "string" and t:find("Appearance", 1, true) then
					return t
				end
				if type(t) == "string" and t:find("Apparence", 1, true) then
					return t
				end
			end
		end
	end
	local n = menu:GetNumChildren()
	if type(n) == "number" and n > 0 then
		local ok2, kids = pcall(function()
			return { menu:GetChildren() }
		end)
		if ok2 and type(kids) == "table" then
			for i = 1, #kids do
				local kid = kids[i]
				if type(kid) == "table" and kid.GetObjectType then
					local ot = Plain(select(2, pcall(kid.GetObjectType, kid)))
					if ot == "FontString" then
						local t = Plain(select(2, pcall(kid.GetText, kid)))
						if type(t) == "string" and (t:find("Appearance", 1, true) or t:find("Apparence", 1, true)) then
							return t
						end
					end
				end
			end
		end
	end
end

local function LabelOf(cb)
	if type(cb) ~= "table" then
		return nil
	end
	local fs = cb.Text or cb.text
	if type(fs) == "table" and fs.GetText then
		local t = Plain(select(2, pcall(fs.GetText, fs)))
		if type(t) == "string" and t ~= "" then
			return t
		end
	end
	local ok, regs = pcall(function()
		return { cb:GetRegions() }
	end)
	if ok and type(regs) == "table" then
		for i = 1, #regs do
			local r = regs[i]
			if type(r) == "table" and r.GetText then
				local t = Plain(select(2, pcall(r.GetText, r)))
				if type(t) == "string" and t ~= "" and t ~= " " then
					return t
				end
			end
		end
	end
end

local function FindCheck(parent, match, depth)
	if type(parent) ~= "table" or depth > 8 then
		return nil
	end
	local ok, kids = pcall(function()
		return { parent:GetChildren() }
	end)
	if not ok or type(kids) ~= "table" then
		return nil
	end
	for i = 1, #kids do
		local kid = kids[i]
		if type(kid) == "table" then
			local ot = kid.GetObjectType and Plain(select(2, pcall(kid.GetObjectType, kid)))
			if ot == "CheckButton" then
				local lab = LabelOf(kid)
				if match(lab) then
					return kid
				end
			end
			local hit = FindCheck(kid, match, depth + 1)
			if hit then
				return hit
			end
		end
	end
end

local function FindFade(parent, depth)
	return FindCheck(parent, function(lab)
		if type(lab) ~= "string" then
			return false
		end
		if lab:find("Fade with the nameplate", 1, true) then
			return true
		end
		local low = lab:lower()
		return low:find("fade", 1, true) and low:find("nameplate", 1, true)
	end, depth)
end

local function FindEnable(parent)
	return FindCheck(parent, function(lab)
		if type(lab) ~= "string" then
			return false
		end
		local low = lab:lower()
		if low:find("enable lueur", 1, true) then
			return true
		end
		if low:find("activer lueur", 1, true) then
			return true
		end
		return false
	end, 0)
end

local function CurrentScope()
	local menu = _G.LueurMenu
	return ScopeFromHeading(HeadingOf(menu))
end

local function RefreshCheck()
	if type(check) ~= "table" then
		return
	end
	local play = PlayBox(false)
	local scope = CurrentScope()
	local on
	if scope == "all" then
		on = play and play.all == true
	else
		on = CatOn(scope)
	end
	check:SetChecked(on and true or false)
	local heading = HeadingOf(_G.LueurMenu)
	local look = type(heading) == "string" and (heading:find("Appearance", 1, true) or heading:find("Apparence", 1, true))
	if check.SetShown then
		check:SetShown(look and true or false)
	end
end

local function MakeCheck(fade)
	if check then
		RefreshCheck()
		return
	end
	local parent = fade:GetParent() or _G.LueurMenu
	check = CreateFrame("CheckButton", "LueurSoundPlaySound", parent, "MinimalCheckboxTemplate")
	if not check or not check.SetChecked then
		check = CreateFrame("CheckButton", "LueurSoundPlaySound", parent, "UICheckButtonTemplate")
	end
	local pw = parent.GetWidth and parent:GetWidth() or 400
	check:ClearAllPoints()
	check:SetPoint("TOP", fade, "TOP", 0, 0)
	check:SetPoint("LEFT", parent, "LEFT", pw / 2 - 3, 0)
	local fs = check.Text or check.text
	if not fs then
		fs = check:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		check.Text = fs
	end
	fs:ClearAllPoints()
	fs:SetPoint("LEFT", check, "RIGHT", 1, 0)
	fs:SetText("Play sound")
	check:SetHitRectInsets(0, -(fs:GetStringWidth() + 3), 0, 0)
	check:SetScript("OnClick", function(self)
		local on = self:GetChecked() and true or false
		if PlaySound and SOUNDKIT then
			pcall(PlaySound, on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		end
		local play = PlayBox(true)
		if not play then
			return
		end
		local scope = CurrentScope()
		if scope == "all" then
			play.all = on
		else
			play[scope] = on
		end
	end)
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Play sound", 1, 1, 1)
		GameTooltip:AddLine("Lueur Sound (sidecar). Same default WoW chime as NodeSight sparkle sound. Per category on this page. Does not edit Lueur.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	check:SetScript("OnLeave", GameTooltip_Hide)
	RefreshCheck()
end

local function Inject()
	if not LueurLoaded() then
		return
	end
	local menu = _G.LueurMenu
	if type(menu) ~= "table" then
		return
	end
	local fade = FindFade(menu, 0)
	if fade then
		MakeCheck(fade)
	end
	if HookLueurToggles then
		HookLueurToggles()
	end
end

local function HookMenu()
	if menuHooked or not LueurLoaded() then
		return
	end
	local menu = _G.LueurMenu
	if type(menu) ~= "table" or not menu.HookScript then
		return
	end
	menuHooked = true
	pcall(menu.HookScript, menu, "OnShow", Inject)
	if menu.IsShown and menu:IsShown() then
		Inject()
	end
end

local function CategoryFromNeedle(needle)
	if type(needle) ~= "string" or needle == "" then
		return nil
	end
	needle = needle:lower()
	for i = 1, #CURSOR_WORDS do
		if needle:find(CURSOR_WORDS[i][1], 1, true) then
			return CURSOR_WORDS[i][2]
		end
	end
end

local function CategoryOf(unit)
	if type(SetUnitCursorTexture) ~= "function" then
		return nil
	end
	if not cursorProbe then
		cursorProbe = UIParent:CreateTexture(nil, "BACKGROUND")
		cursorProbe:Hide()
	end
	if not pcall(SetUnitCursorTexture, cursorProbe, unit, nil, true) then
		return nil
	end
	local tex = cursorProbe.GetTexture and Plain(select(2, pcall(cursorProbe.GetTexture, cursorProbe)))
	local atlas = cursorProbe.GetAtlas and Plain(select(2, pcall(cursorProbe.GetAtlas, cursorProbe)))
	if type(tex) == "number" then
		tex = tostring(tex)
	end
	if type(atlas) == "number" then
		atlas = tostring(atlas)
	end
	return CategoryFromNeedle(tex) or CategoryFromNeedle(atlas)
end

local function UnitFlag(fn, unit)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, v = pcall(fn, unit)
	if not ok then
		return nil
	end
	return Plain(v)
end

local function IsObjectUnit(unit)
	local obj = UnitFlag(UnitIsGameObject, unit)
	if obj == true then
		return true
	end
	if obj == false then
		return false
	end
	return nil
end

local function PlateOf(unit)
	local api = C_NamePlate
	if type(api) ~= "table" or type(api.GetNamePlateForUnit) ~= "function" then
		return nil
	end
	local ok, plate = pcall(api.GetNamePlateForUnit, unit)
	if not ok or plate == nil then
		return nil
	end
	return plate
end

local function NameOf(unit)
	if UnitGUID then
		local g = Plain(select(2, pcall(UnitGUID, unit)))
		if type(g) == "string" and g ~= "" then
			return g
		end
	end
	if UnitName then
		local n = Plain(select(2, pcall(UnitName, unit)))
		if type(n) == "string" and n ~= "" then
			return n
		end
	end
	return unit
end

local function KeyIfWanted(unit, allowUnknown)
	if type(unit) ~= "string" then
		return nil
	end
	local flag = IsObjectUnit(unit)
	if flag == false then
		return nil
	end
	if flag ~= true and not allowUnknown then
		return nil
	end
	if not PlateOf(unit) then
		return nil
	end
	local cat = CategoryOf(unit)
	if not LueurCatOn(cat) then
		return nil
	end
	if not CatOn(cat) then
		return nil
	end
	return NameOf(unit), cat
end

local function OverlayKey()
	return KeyIfWanted("softinteract", true)
end

local function Fire()
	local now = GetTime()
	if now - heardAt < SOUND_APART then
		return
	end
	PlaySparkle()
	heardAt = now
end

local function Tick()
	if not LueurLoaded() then
		lastNode = nil
		return
	end
	if not LueurOn() then
		lastNode = nil
		return
	end
	HookMenu()
	HookLueurToggles()
	if check then
		RefreshCheck()
	end
	local ok, key = pcall(OverlayKey)
	if not ok or not key then
		lastNode = nil
		return
	end
	if key == lastNode then
		return
	end
	lastNode = key
	Fire()
end

-- Keep Lueur on after login (from SLH Modules\Lueur.lua).
-- Forever ignores SoftTargetInteract until a hardware stack.
-- hooksecurefunc CameraOrSelectOrMoveStart / TurnOrActionStart only.
-- Never HookScript WorldFrame / UIParent / GLOBAL_MOUSE_DOWN.
local keepPew
local hookedBlizz
local loginTried
local hardwareTries = 0
local MAX_HARDWARE = 3

local function LSPrint(msg)
	print("|cff88ff88Lueur Sound:|r " .. tostring(msg))
end

local function InLockdown()
	local ok, v = pcall(InCombatLockdown)
	if not ok then
		return true
	end
	if issecretvalue and issecretvalue(v) then
		return true
	end
	return v == true
end

local function GetSoftTargetInteract()
	local get = C_CVar and C_CVar.GetCVar or GetCVar
	if type(get) ~= "function" then
		return nil
	end
	local ok, v = pcall(get, "SoftTargetInteract")
	if not ok or (issecretvalue and issecretvalue(v)) then
		return nil
	end
	return tostring(v)
end

local function SoftTargetApplied()
	return GetSoftTargetInteract() == "3"
end

local function SlashOn()
	if not LueurLoaded() then
		return
	end
	local fn = SlashCmdList and SlashCmdList.LUEUR
	if type(fn) ~= "function" then
		return
	end
	pcall(fn, "on")
end

local function NeedKeep()
	if not LueurLoaded() then
		return false
	end
	if not LueurOn() then
		return false
	end
	if SoftTargetApplied() then
		return false
	end
	return true
end

local function Reassert(fromHardware)
	if not NeedKeep() then
		return
	end
	if InLockdown() then
		return
	end
	if fromHardware then
		if hardwareTries >= MAX_HARDWARE then
			return
		end
		hardwareTries = hardwareTries + 1
		SlashOn()
		return
	end
	if loginTried then
		return
	end
	loginTried = true
	SlashOn()
	if not SoftTargetApplied() then
		LSPrint("Lueur on, SoftTargetInteract still 1 — click the world once")
	end
end

local function HookBlizzardClicks()
	if hookedBlizz then
		return
	end
	hookedBlizz = true
	if type(hooksecurefunc) ~= "function" then
		return
	end
	local function OnWorldClick()
		Reassert(true)
	end
	local names = { "CameraOrSelectOrMoveStart", "TurnOrActionStart" }
	for i = 1, #names do
		local name = names[i]
		if type(_G[name]) == "function" then
			pcall(hooksecurefunc, name, OnWorldClick)
		end
	end
end

local function WatchKeep()
	if keepPew then
		return
	end
	keepPew = CreateFrame("Frame")
	pcall(keepPew.RegisterEvent, keepPew, "PLAYER_ENTERING_WORLD")
	keepPew:SetScript("OnEvent", function()
		Reassert(false)
	end)
	HookBlizzardClicks()
end

-- Enable Lueur / minimap right-click (hardware). SlashOn on this stack so
-- SoftTargetInteract can actually stick.
local function MakeLueurReallyOn()
	loginTried = false
	hardwareTries = 0
	WatchKeep()
	if InLockdown() then
		return
	end
	SlashOn()
	loginTried = true
end

local function AfterEnableClick()
	if not LueurOn() then
		return
	end
	MakeLueurReallyOn()
end

local enableHooked
local mapHooked

local function MinimapButton()
	local b = _G.LueurMinimapButton
	if type(b) == "table" then
		return b
	end
	b = _G.LibDBIcon10_Lueur
	if type(b) == "table" then
		return b
	end
	local stub = _G.LibStub
	if type(stub) == "table" and type(stub.GetLibrary) == "function" then
		local ok, icons = pcall(stub.GetLibrary, stub, "LibDBIcon-1.0", true)
		if ok and type(icons) == "table" and type(icons.GetMinimapButton) == "function" then
			local btn = icons:GetMinimapButton("Lueur")
			if type(btn) == "table" then
				return btn
			end
		end
	end
end

function HookLueurToggles()
	if not LueurLoaded() then
		return
	end
	local menu = _G.LueurMenu
	if type(menu) == "table" and not enableHooked then
		local box = FindEnable(menu)
		if box and box.HookScript then
			enableHooked = true
			pcall(box.HookScript, box, "OnClick", function(self)
				local ok, on = pcall(function()
					return self:GetChecked()
				end)
				if ok and on then
					AfterEnableClick()
				end
			end)
		end
	end
	if mapHooked then
		return
	end
	local btn = MinimapButton()
	if type(btn) ~= "table" or not btn.HookScript then
		return
	end
	mapHooked = true
	pcall(btn.HookScript, btn, "OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			AfterEnableClick()
		end
	end)
end

local function StartWatch()
	if watch or not LueurLoaded() then
		return
	end
	watch = CreateFrame("Frame")
	local acc = 0
	watch:SetScript("OnUpdate", function(_, elapsed)
		if not LueurLoaded() then
			return
		end
		acc = acc + (elapsed or 0)
		if acc < 0.1 then
			return
		end
		acc = 0
		Tick()
	end)
end

local function StartLueurSide()
	if not LueurLoaded() then
		return
	end
	HookMenu()
	HookLueurToggles()
	WatchKeep()
	Reassert(false)
	StartWatch()
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		if name == ADDON then
			EnsureDB()
			if LueurLoaded() then
				StartLueurSide()
			end
		elseif name == LUEUR then
			StartLueurSide()
		end
	elseif event == "PLAYER_LOGIN" then
		EnsureDB()
		ProbeCustomAtLogin()
		StartLueurSide()
	end
end)
