--[[ Lueur Sound — do not edit Lueur.
     /lueursound on | off. Never replace the PlaySound global (taints Esc / logout).
     On + ogg: Lueur detection sound set to none, we PlaySoundFile. Off: restore. ]]

local ADDON = ...
local LUEUR = "Lueur"

local CUSTOM_FILE = "Interface\\AddOns\\" .. ADDON .. "\\detection.ogg"
local CUSTOM_FILE_FWD = "Interface/AddOns/" .. ADDON .. "/detection.ogg"
-- nil = not probed, true = ogg plays, false = missing or invalid (never swap)
local customSound
local warnedInvalid

local enableHooked
local mapHooked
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

local function EnsureDB()
	LueurSoundCharDB = LueurSoundCharDB or {}
	local db = LueurSoundCharDB
	if db.replace == nil then
		local play = db.play
		local wasOn = false
		if type(play) == "table" then
			for _, v in pairs(play) do
				if v == true then
					wasOn = true
					break
				end
			end
		end
		db.replace = wasOn
	end
	return db
end

local function ReplaceOn()
	local db = LueurSoundCharDB
	return type(db) == "table" and db.replace == true
end

local function LSPrint(msg)
	print("|cff88ff88Lueur Sound:|r " .. tostring(msg))
end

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
	print("detection.ogg invalid, check sound_format.txt for more information")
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

local function OggReady()
	if customSound == nil then
		ProbeCustomAtLogin()
	end
	return customSound == true
end

local function SwapActive()
	return ReplaceOn() and LueurOn() and OggReady()
end

-- Lueur Glow.Chime no-ops when sound is "none". Stash/restore so we never wrap PlaySound
-- (that taints Esc logout: ADDON_ACTION_FORBIDDEN).
local function SilenceLueur()
	if not LueurLoaded() then
		return
	end
	local ldb = _G.LueurDB
	if type(ldb) ~= "table" then
		return
	end
	local ours = EnsureDB()
	if ours.stashedLueurSound ~= nil then
		return
	end
	ours.stashedLueurSound = ldb.sound or "none"
	ldb.sound = "none"
	ours.stashedLueurCatSound = {}
	if type(ldb.categorySettings) == "table" then
		for cat, own in pairs(ldb.categorySettings) do
			if type(own) == "table" and type(own.sound) == "string" then
				ours.stashedLueurCatSound[cat] = own.sound
				own.sound = "none"
			end
		end
	end
end

local function RestoreLueur()
	local ours = LueurSoundCharDB
	if type(ours) ~= "table" or ours.stashedLueurSound == nil then
		return
	end
	local ldb = _G.LueurDB
	if type(ldb) == "table" then
		ldb.sound = ours.stashedLueurSound
		if type(ours.stashedLueurCatSound) == "table" and type(ldb.categorySettings) == "table" then
			for cat, sound in pairs(ours.stashedLueurCatSound) do
				if type(ldb.categorySettings[cat]) == "table" then
					ldb.categorySettings[cat].sound = sound
				end
			end
		end
	end
	ours.stashedLueurSound = nil
	ours.stashedLueurCatSound = nil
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

local keepPew
local hookedBlizz
local loginTried
local hardwareTries = 0
local MAX_HARDWARE = 3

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
	local old = _G.LueurSoundPlaySound
	if type(old) == "table" and old.Hide then
		pcall(old.Hide, old)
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
		return enableHooked
	end
	local btn = MinimapButton()
	if type(btn) ~= "table" or not btn.HookScript then
		return enableHooked
	end
	mapHooked = true
	pcall(btn.HookScript, btn, "OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			AfterEnableClick()
		end
	end)
	return enableHooked
end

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

local cursorProbe
local lastNode
local heardAt = 0
local SOUND_APART = 0.25
local watch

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

local function OverlayKey()
	local unit = "softinteract"
	local obj = UnitFlag(UnitIsGameObject, unit)
	if obj == false then
		return nil
	end
	local api = C_NamePlate
	if type(api) ~= "table" or type(api.GetNamePlateForUnit) ~= "function" then
		return nil
	end
	local ok, plate = pcall(api.GetNamePlateForUnit, unit)
	if not ok or plate == nil then
		return nil
	end
	local cat = CategoryOf(unit)
	if not LueurCatOn(cat) then
		return nil
	end
	local g = UnitGUID and Plain(select(2, pcall(UnitGUID, unit)))
	if type(g) == "string" and g ~= "" then
		return g
	end
	local n = UnitName and Plain(select(2, pcall(UnitName, unit)))
	if type(n) == "string" and n ~= "" then
		return n
	end
	return unit
end

local function Tick()
	if not SwapActive() then
		lastNode = nil
		return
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
	local now = GetTime()
	if now - heardAt < SOUND_APART then
		return
	end
	heardAt = now
	TryPlayCustom()
end

local function StartWatch()
	if watch or not LueurLoaded() then
		return
	end
	watch = CreateFrame("Frame")
	local acc = 0
	watch:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + (elapsed or 0)
		if acc < 0.1 then
			return
		end
		acc = 0
		Tick()
	end)
end

local function ApplySwap()
	if SwapActive() then
		SilenceLueur()
		StartWatch()
	else
		RestoreLueur()
		lastNode = nil
	end
end

local waitToggles
local function WaitToggles()
	if waitToggles or not LueurLoaded() then
		return
	end
	waitToggles = CreateFrame("Frame")
	local acc = 0
	waitToggles:SetScript("OnUpdate", function(self, elapsed)
		if not LueurLoaded() then
			return
		end
		acc = acc + (elapsed or 0)
		if acc < 0.25 then
			return
		end
		acc = 0
		if HookLueurToggles() and mapHooked then
			self:SetScript("OnUpdate", nil)
		end
	end)
end

local function StatusLine()
	if not ReplaceOn() then
		return "off — Lueur's detection sound is unchanged"
	end
	if OggReady() then
		return "on — swapping Lueur's detection sound for detection.ogg"
	end
	return "on — detection.ogg missing or invalid, not swapping (see sound_format.txt)"
end

local function SetReplace(on)
	local db = EnsureDB()
	db.replace = on and true or false
	if on then
		customSound = nil
		warnedInvalid = false
	end
	ApplySwap()
	LSPrint(StatusLine())
end

SLASH_LUEURSOUND1 = "/lueursound"
SLASH_LUEURSOUND2 = "/lueurs"
SlashCmdList.LUEURSOUND = function(msg)
	msg = type(msg) == "string" and msg:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
	if msg == "on" then
		SetReplace(true)
		return
	end
	if msg == "off" then
		SetReplace(false)
		return
	end
	LSPrint(StatusLine())
	LSPrint("/lueursound on | off")
end

local function StartLueurSide()
	if not LueurLoaded() then
		return
	end
	HookLueurToggles()
	WaitToggles()
	WatchKeep()
	Reassert(false)
	ApplySwap()
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_LOGOUT")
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
	elseif event == "PLAYER_LOGOUT" then
		RestoreLueur()
	end
end)
