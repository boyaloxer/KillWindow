-- KillWindow - kill-window frames around Gladdy arena enemies.
-- Copyright (C) 2026 boyaloxer. GPL-2.0.
--
-- Blooms a frame around the kill-target's Gladdy row when the enemy healer's
-- outs AND the kill-target's outs are spent. Soft rim on the healer. Requires Gladdy.

local ADDON = ...
local KW = KillWindow or {}
KillWindow = KW

local PREFIX = "|cffff8844Kill Window|r"
local UNIT_COUNT = 5

local LibStub = LibStub
local C_Timer = C_Timer
local UnitExists = UnitExists

local function printmsg(...)
	local parts = { PREFIX }
	local n = select("#", ...)
	for i = 1, n do
		parts[#parts + 1] = tostring(select(i, ...))
	end
	DEFAULT_CHAT_FRAME:AddMessage(table.concat(parts, " "))
end

local function db()
	if not KillWindowDB and type(GoTimeDB) == "table" then
		KillWindowDB = GoTimeDB
	end
	KillWindowDB = KillWindowDB or {}
	if KillWindowDB.enabled == nil then KillWindowDB.enabled = true end
	if KillWindowDB.softAware == nil then KillWindowDB.softAware = false end
	-- Rogue Prep kill-window gate (off for now; later: melee-only).
	if KillWindowDB.gateRoguePrep == nil then KillWindowDB.gateRoguePrep = false end
	if KillWindowDB.respectBlockers == nil then KillWindowDB.respectBlockers = true end
	if KW.EnsureOutConfig then KW.EnsureOutConfig() end
	return KillWindowDB
end

function KW.IsEnabled()
	return db().enabled ~= false
end

function KW.SetEnabled(on, silent)
	db().enabled = on and true or false
	if not on then
		KW.Overlay:HideAll(true)
		KW.testMode = false
	end
	if not silent then
		printmsg(on and "|cff00ff00on|r" or "|cffff6666off|r")
	end
end

local function unitKnown(unit)
	if not unit then return false end
	if UnitExists(unit) then return true end
	local Gladdy = KW.Gladdy
	local button = Gladdy and Gladdy.buttons and Gladdy.buttons[unit]
	if KW.previewActive and button then return true end
	return button and button:IsShown()
end

-- Evaluate board state → drive overlays.
function KW.Evaluate()
	if KW.testMode then return end
	if not KW.IsEnabled() then
		KW.Overlay:HideAll(false)
		return
	end

	local Tracker = KW.Tracker
	local Overlay = KW.Overlay
	Tracker:RefreshHealerFlags()

	local healer = Tracker:GetHealerUnit()
	local healerSpent = false
	if healer and unitKnown(healer) then
		healerSpent = Tracker:HealerOutsSpent(healer)
	end

	local killTarget = Tracker:ResolveKillTarget(healer)
	local targetSpent = false
	if killTarget and unitKnown(killTarget) then
		targetSpent = Tracker:PersonalOutsSpent(killTarget)
	end

	local goActive = healerSpent and targetSpent
		and killTarget
		and not Tracker:HasActiveBlocker(killTarget)
		and not (healer and Tracker:HasActiveBlocker(healer))

	local remaining = 0
	if goActive then
		remaining = Tracker:KillWindowRemaining(healer, killTarget)
		if remaining <= 0 then goActive = false end
	end

	-- Only the kill-target gets a death-frame + countdown. No reason text, no healer mask.
	for i = 1, UNIT_COUNT do
		local unit = "arena" .. i
		local f = Overlay.frames[unit]
		if goActive and unit == killTarget then
			Overlay:ShowGo(unit, remaining)
		elseif f and f.mode ~= "test" then
			Overlay:HideUnit(unit, true)
		end
	end
end

function KW.OnTrackerChanged()
	if KW._evalQueued then return end
	KW._evalQueued = true
	C_Timer.After(0.05, function()
		KW._evalQueued = false
		KW.Evaluate()
	end)
end

---------------------------
-- Quiet Gladdy preview = real Gladdy rows, no Test(), no announcements.
---------------------------

local FALLBACK_TEST = {
	["arena1"] = { name = "Swift", class = "DRUID", classLoc = "Druid", testSpec = "Restoration", health = 67, healthMax = 100 },
	["arena2"] = { name = "Vilden", class = "MAGE", classLoc = "Mage", testSpec = "Frost", health = 99, healthMax = 100 },
	["arena3"] = { name = "Krymu", class = "ROGUE", classLoc = "Rogue", testSpec = "Subtlety", health = 55, healthMax = 100 },
	["arena4"] = { name = "Talmon", class = "HUNTER", classLoc = "Hunter", testSpec = "Beast Mastery", health = 40, healthMax = 100 },
	["arena5"] = { name = "Hydra", class = "PRIEST", classLoc = "Priest", testSpec = "Discipline", health = 70, healthMax = 100 },
}

local function previewTestData(Gladdy, unit)
	return (Gladdy and Gladdy.testData and Gladdy.testData[unit]) or FALLBACK_TEST[unit]
end

local function destroyFakePreview()
	if KW.previewRoot then
		KW.previewRoot:Hide()
		KW.previewRoot:SetParent(nil)
		KW.previewRoot = nil
	end
	KW.previewButtons = nil
end

local function hookAnnouncementsMute(Gladdy)
	local Ann = Gladdy.modules and Gladdy.modules.Announcements
	if not Ann or not Ann.Send or KW._annHooked then return end
	local orig = Ann.Send
	Ann.Send = function(self, ...)
		if KW.previewActive then return end
		return orig(self, ...)
	end
	KW._annHooked = true
end

local function applyIdentity(button, td)
	button.name = td.name
	button.race = td.race
	button.raceLoc = td.raceLoc
	button.class = td.class
	button.classLoc = td.classLoc
	button.spec = td.testSpec
	-- Use full-scale health so Gladdy text/% looks normal.
	local max = 10000
	local pct = (td.healthMax and td.healthMax > 0) and (td.health / td.healthMax) or 0.7
	button.health = math.floor(max * pct)
	button.healthMax = max
	button.power = td.power
	button.powerMax = td.powerMax
	button.powerType = td.powerType
end

--- Paint a Gladdy row without SendMessage (avoids party "ENEMY SPOTTED" etc.).
local function paintGladdyRow(Gladdy, unit)
	local button = Gladdy.buttons[unit]
	if not button then return end

	local ClassIcon = Gladdy.modules["Class Icon"]
	if ClassIcon and ClassIcon.ENEMY_SPOTTED then
		ClassIcon:ENEMY_SPOTTED(unit)
	end

	local HealthBar = Gladdy.modules["Health Bar"]
	if HealthBar then
		local hb = button.healthBar
		if hb and hb.hp then
			hb.hp.current = button.health
			hb.hp.max = button.healthMax
			hb.hp:SetMinMaxValues(0, button.healthMax)
			hb.hp:SetValue(button.health)
		end
		if HealthBar.SetText then
			HealthBar:SetText(unit, button.health, button.healthMax)
		end
		if HealthBar.SetHealthStatusBarColor then
			HealthBar:SetHealthStatusBarColor(unit, button.health, button.healthMax)
		end
	end

	local PowerBar = Gladdy.modules["Power Bar"] or Gladdy.modules.Powerbar
	if PowerBar and PowerBar.ENEMY_SPOTTED and Gladdy.db.powerBarEnabled then
		PowerBar:ENEMY_SPOTTED(unit)
	end
end

--- Show your real Gladdy frames (same look/position as arena), without /gladdy test clutter.
function KW.ShowArenaPreview(bracket)
	local Gladdy = LibStub("Gladdy", true)
	if not Gladdy then
		printmsg("|cffff6666Gladdy not found.|r")
		return false
	end
	if InCombatLockdown and InCombatLockdown() then
		printmsg("leave combat first.")
		return false
	end

	KW.Gladdy = Gladdy
	hookAnnouncementsMute(Gladdy)
	destroyFakePreview()
	KW.Overlay:HideAll(false)
	KW.testMode = false

	bracket = tonumber(bracket) or 3
	if bracket < 1 then bracket = 1 end
	if bracket > 5 then bracket = 5 end

	-- Clear any previous Gladdy test / leftover state (also drops announcement listeners).
	if Gladdy.HideFrame then
		Gladdy:HideFrame()
	end

	Gladdy.curBracket = bracket
	Gladdy.startTest = nil
	if not Gladdy.frame and Gladdy.CreateFrame then
		Gladdy:CreateFrame()
	end
	if not Gladdy.frame then
		printmsg("|cffff6666Gladdy frame missing — open /gladdy ui once, then retry.|r")
		return false
	end

	for i = 1, bracket do
		if not Gladdy.buttons["arena" .. i] and Gladdy.CreateButton then
			Gladdy:CreateButton(i)
		end
	end

	-- Important: previewActive BEFORE UpdateFrame so announcement hook is live if anything fires.
	KW.previewActive = true
	Gladdy.frame.testing = true

	if Gladdy.UpdateFrame then
		Gladdy:UpdateFrame()
	end
	Gladdy.frame:Show()

	-- Do NOT Gladdy:SendMessage("JOINED_ARENA" / "ENEMY_SPOTTED") — that party-spams and
	-- pulls cooldown/DR/aura Test-like noise. Paint class + health directly instead.
	KW.Tracker:Reset()

	for i = 1, bracket do
		local unit = "arena" .. i
		local button = Gladdy.buttons[unit]
		local td = previewTestData(Gladdy, unit)
		if button and td then
			applyIdentity(button, td)
			button:SetAlpha(1)
			paintGladdyRow(Gladdy, unit)
			KW.Tracker:SetUnitMeta(unit, button.class, button.spec)
			KW.Overlay:Get(unit)
			KW.Overlay:AnchorToGladdy(unit)
		end
	end

	for i = bracket + 1, UNIT_COUNT do
		local button = Gladdy.buttons["arena" .. i]
		if button then button:SetAlpha(0) end
		KW.Overlay:HideUnit("arena" .. i, false)
	end

	-- Re-apply layout/position once more after identity paint (matches live arena).
	if Gladdy.UpdateFrame then
		Gladdy:UpdateFrame()
	end
	for i = 1, bracket do
		paintGladdyRow(Gladdy, "arena" .. i)
		local b = Gladdy.buttons["arena" .. i]
		if b then b:SetAlpha(1) end
	end

	KW.Overlay:ReanchorAll()

	local db = Gladdy.db
	if db and (tonumber(db.x) or 0) == 0 and (tonumber(db.y) or 0) == 0 then
		printmsg("tip: Gladdy position is still default center — move/lock it in an arena so preview matches.")
	end

	printmsg("|cff00ff00preview|r", bracket .. "v" .. bracket,
		"— real Gladdy frames, no test spam / party chat. |cffffffff/killwindow preview hide|r")
	return true
end

function KW.HideArenaPreview()
	local Gladdy = KW.Gladdy or LibStub("Gladdy", true)
	KW.previewActive = false
	KW.testMode = false
	KW.Overlay:HideAll(false)
	destroyFakePreview()
	if Gladdy and Gladdy.HideFrame then
		Gladdy:HideFrame()
	end
	printmsg("preview hidden.")
end

function KW.EnsurePreview(bracket)
	local Gladdy = KW.Gladdy or LibStub("Gladdy", true)
	if KW.previewActive and Gladdy and Gladdy.frame and Gladdy.frame:IsShown() then
		return true
	end
	return KW.ShowArenaPreview(bracket)
end

---------------------------
-- Gladdy module
---------------------------

local function registerModule()
	local Gladdy = LibStub("Gladdy", true)
	if not Gladdy then
		printmsg("|cffff6666Gladdy not found.|r")
		return nil
	end
	KW.Gladdy = Gladdy

	-- Avoid double-register on reload of this file.
	local mod = Gladdy.modules and Gladdy.modules["Kill Window"]
	if not mod then
		mod = Gladdy:NewModule("Kill Window", 1, {
			killWindowEnabled = true,
			killWindowPadding = 14,
		})
	end
	KW.module = mod

	function mod:Initialize()
		KW.Tracker:Reset()
		for i = 1, UNIT_COUNT do
			KW.Overlay:Get("arena" .. i)
		end
		KW.Tracker:Start()
		self:RegisterMessage("JOINED_ARENA")
		self:RegisterMessage("ENEMY_SPOTTED")
		self:RegisterMessage("UNIT_SPEC")
		self:RegisterMessage("UNIT_SPEC_PREPARATION")
		self:RegisterMessage("UNIT_DEATH")
		self:RegisterMessage("TRINKET_USED")
		-- Reset / ResetUnit are invoked via Gladdy:Call, not SendMessage.
	end

	function mod:CreateFrame(unit)
		KW.Overlay:Get(unit)
		KW.Overlay:AnchorToGladdy(unit)
	end

	function mod:UpdateFrame(unit)
		KW.Overlay:AnchorToGladdy(unit)
	end

	function mod:UpdateFrameOnce()
		KW.Overlay:ReanchorAll()
	end

	function mod:JOINED_ARENA()
		KW.Tracker:Reset()
		KW.Overlay:HideAll(false)
		for i = 1, UNIT_COUNT do
			local unit = "arena" .. i
			local b = Gladdy.buttons[unit]
			if b then
				KW.Tracker:SetUnitMeta(unit, b.class, b.spec)
			end
		end
		KW.Evaluate()
	end

	function mod:ENEMY_SPOTTED(unit)
		local b = Gladdy.buttons[unit]
		if b then
			KW.Tracker:SetUnitMeta(unit, b.class, b.spec)
		end
		KW.Overlay:AnchorToGladdy(unit)
		KW.Evaluate()
	end

	function mod:UNIT_SPEC(unit, spec)
		local b = Gladdy.buttons[unit]
		KW.Tracker:SetUnitMeta(unit, b and b.class, spec or (b and b.spec))
		KW.Evaluate()
	end

	function mod:UNIT_SPEC_PREPARATION(unit, spec)
		self:UNIT_SPEC(unit, spec)
	end

	function mod:UNIT_DEATH(unit)
		KW.Overlay:HideUnit(unit, true)
		KW.Evaluate()
	end

	function mod:TRINKET_USED(unit)
		KW.Tracker:OnTrinketUsed(unit)
	end

	function mod:Reset()
		KW.Tracker:Reset()
		KW.Overlay:HideAll(false)
		KW.testMode = false
	end

	function mod:ResetUnit(unit)
		KW.Tracker:ResetUnit(unit)
		KW.Overlay:HideUnit(unit, false)
	end

	function mod:Test(unit)
		-- When Gladdy test mode runs, leave overlays alone unless /killwindow test.
	end

	-- Self-init: Gladdy already finished Initialize for built-in modules.
	if mod.Initialize then
		mod:Initialize()
	end
	for i = 1, UNIT_COUNT do
		local unit = "arena" .. i
		if Gladdy.buttons and Gladdy.buttons[unit] then
			mod:CreateFrame(unit)
		end
	end

	-- Keep overlays glued when Gladdy relayouts.
	if not KW._updateHooked and Gladdy.UpdateFrame then
		hooksecurefunc(Gladdy, "UpdateFrame", function()
			KW.Overlay:ReanchorAll()
		end)
		KW._updateHooked = true
	end

	return mod
end

---------------------------
-- Slash
---------------------------

local function HandleSlash(msg)
	local sub = strtrim((msg or ""):lower())
	if sub == "" or sub == "status" then
		local healer = KW.Tracker:GetHealerUnit()
		printmsg(KW.IsEnabled() and "|cff00ff00enabled|r" or "|cffff6666disabled|r",
			"· healer:", healer or "?",
			KW.testMode and "· |cff00ff00TEST|r" or "")
		printmsg("open conditions: |cffffffff/killwindow config|r or minimap button")
	elseif sub == "config" or sub == "options" or sub == "ui" or sub == "panel" then
		if KW.ToggleOptions then KW.ToggleOptions() end
	elseif sub == "minimap" then
		local d = db()
		d.minimapHide = not d.minimapHide
		if KW.SetMinimapShown then KW.SetMinimapShown(not d.minimapHide) end
		printmsg("minimap", d.minimapHide and "hidden" or "shown")
	elseif sub == "on" or sub == "enable" then
		KW.SetEnabled(true)
		KW.Evaluate()
	elseif sub == "off" or sub == "disable" then
		KW.SetEnabled(false)
	elseif sub:match("^preview") or sub:match("^frames") then
		if sub:match("hide") or sub:match("off") then
			KW.HideArenaPreview()
		else
			local n = sub:match("(%d)")
			KW.ShowArenaPreview(n and tonumber(n) or 3)
		end
	elseif sub == "test" or sub == "test on" then
		KW.EnsurePreview(3)
		KW.testMode = true
		KW.Overlay:ShowTest("arena1")
		printmsg("|cff00ff00test|r bloom on arena1 — |cffffffff/killwindow test off|r to stop.")
	elseif sub == "test off" or sub == "test stop" then
		KW.testMode = false
		KW.Overlay:HideAll(true)
		printmsg("test off (preview frames stay — |cffffffff/killwindow preview hide|r).")
		KW.Evaluate()
	elseif sub == "soft on" then
		db().softAware = true
		printmsg("soft aware |cff00ff00on|r")
		KW.Evaluate()
	elseif sub == "soft off" then
		db().softAware = false
		printmsg("soft aware |cffff6666off|r")
		KW.Evaluate()
	elseif sub == "prep on" then
		db().gateRoguePrep = true
		printmsg("rogue Prep gate |cff00ff00on|r (no GO while Prep ready)")
		KW.Evaluate()
	elseif sub == "prep off" then
		db().gateRoguePrep = false
		printmsg("rogue Prep gate |cffff6666off|r")
		KW.Evaluate()
	elseif sub == "eval" or sub == "debug" then
		local healer = KW.Tracker:GetHealerUnit()
		local hs, hl = false, {}
		if healer then hs, hl = KW.Tracker:HealerOutsSpent(healer) end
		local kt = KW.Tracker:ResolveKillTarget(healer)
		local ts, tl = false, {}
		if kt then ts, tl = KW.Tracker:PersonalOutsSpent(kt) end
		printmsg("healer", healer or "nil", hs and table.concat(hl, "+") or "full",
			"· target", kt or "nil", ts and table.concat(tl, "+") or "full")
		KW.Evaluate()
	elseif sub:match("^sim") then
		KW.EnsurePreview(3)
		local healer = KW.Tracker:GetHealerUnit() or "arena1"
		local kt = "arena2"
		local Gladdy = KW.Gladdy
		local hBtn = Gladdy and Gladdy.buttons and Gladdy.buttons[healer]
		local kBtn = Gladdy and Gladdy.buttons and Gladdy.buttons[kt]
		KW.Tracker:SetUnitMeta(healer, (hBtn and hBtn.class) or "DRUID", (hBtn and hBtn.spec) or "Restoration")
		KW.Tracker:SetUnitMeta(kt, (kBtn and kBtn.class) or "MAGE", (kBtn and kBtn.spec) or "Frost")
		KW.Tracker.state[healer].isHealer = true
		for i = 1, UNIT_COUNT do
			local u = "arena" .. i
			if u ~= healer and KW.Tracker.state[u] then
				KW.Tracker.state[u].isHealer = false
			end
		end
		KW.Tracker:MarkUsed(healer, "trinket", 120, "Trinket")
		KW.Tracker:MarkUsed(healer, "natures_swiftness", 180, "NS")
		KW.Tracker:MarkUsed(kt, "ice_block", 300, "Block")
		KW.testMode = false
		printmsg("simulated outs on", healer, "+", kt, "— evaluate.")
		KW.Evaluate()
	else
		printmsg("kill-window frames on Gladdy rows.")
		print("  |cffffffff/killwindow config|r — conditions panel (also minimap button)")
		print("  |cffffffff/killwindow preview|r [2-5] · |cffffffff/killwindow preview hide|r")
		print("  |cffffffff/killwindow test|r / |cfffffffftest off|r · |cffffffff/killwindow sim|r")
		print("  |cffffffff/killwindow on|off|r · |cffffffff/killwindow soft on|off|r · |cffffffff/killwindow prep on|off|r · |cffffffff/killwindow eval|r")
		print("  tip: preview = real Gladdy (muted) — never |cffffffff/gladdy test|r.")
	end
end

---------------------------
-- Boot
---------------------------

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		db()
		SLASH_KILLWINDOW1 = "/killwindow"
		SLASH_KILLWINDOW2 = "/kw"
		SlashCmdList["KILLWINDOW"] = HandleSlash
		if KW.EnsureOptionsPanel then KW.EnsureOptionsPanel() end
		if KW.EnsureMinimapButton then KW.EnsureMinimapButton() end
		registerModule()
	elseif event == "PLAYER_ENTERING_WORLD" then
		if not KW.module then
			registerModule()
		end
		if KW.EnsureMinimapButton then KW.EnsureMinimapButton() end
		C_Timer.After(0.5, function()
			KW.Overlay:ReanchorAll()
			if not KW.testMode then KW.Evaluate() end
		end)
	end
end)
