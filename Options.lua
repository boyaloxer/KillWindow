-- KillWindow options: minimap button + kill-window conditions panel.
-- Copyright (C) 2026 boyaloxer. GPL-2.0.

local ADDON = ...
local KW = KillWindow or {}
KillWindow = KW

local PREFIX = "|cffff8844Kill Window|r"
local ICON_TEX = "Interface\\Icons\\Ability_Creature_Cursed_05"

local panel, miniBtn

local function db()
	if not KillWindowDB and type(GoTimeDB) == "table" then
		KillWindowDB = GoTimeDB
	end
	KillWindowDB = KillWindowDB or {}
	if KillWindowDB.enabled == nil then KillWindowDB.enabled = true end
	if KillWindowDB.softAware == nil then KillWindowDB.softAware = false end
	if KillWindowDB.gateRoguePrep == nil then KillWindowDB.gateRoguePrep = false end
	if KillWindowDB.respectBlockers == nil then KillWindowDB.respectBlockers = true end
	if KillWindowDB.minimapAngle == nil then KillWindowDB.minimapAngle = 210 end
	if KillWindowDB.minimapHide == nil then KillWindowDB.minimapHide = false end
	KW.EnsureOutConfig()
	return KillWindowDB
end

local function printmsg(...)
	local parts = { PREFIX }
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring(select(i, ...))
	end
	DEFAULT_CHAT_FRAME:AddMessage(table.concat(parts, " "))
end

local function addCheck(parent, label, tip, get, set, y)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", 8, y)
	cb:SetSize(24, 24)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
	fs:SetText(label)
	cb:SetScript("OnClick", function(self)
		set(self:GetChecked())
		if KW.Evaluate and not KW.testMode then KW.Evaluate() end
	end)
	cb:SetScript("OnEnter", function(self)
		if not tip then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(label, 1, 0.82, 0)
		GameTooltip:AddLine(tip, 0.9, 0.9, 0.9, true)
		GameTooltip:Show()
	end)
	cb:SetScript("OnLeave", GameTooltip_Hide)
	cb._kwGet = get
	cb._kwLabel = fs
	return cb, y - 26
end

local function refreshChecks(list)
	for _, cb in ipairs(list) do
		if cb._kwGet then
			cb:SetChecked(cb._kwGet() and true or false)
		end
	end
end

local function buildSection(parent, title, blurb, y)
	local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h:SetPoint("TOPLEFT", 8, y)
	h:SetText(title)
	h:SetTextColor(1, 0.75, 0.2)
	y = y - 18
	if blurb then
		local b = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		b:SetPoint("TOPLEFT", 8, y)
		b:SetWidth(340)
		b:SetJustifyH("LEFT")
		b:SetText(blurb)
		y = y - 28
	end
	return y
end

function KW.ToggleOptions(show)
	db()
	if not panel then KW.EnsureOptionsPanel() end
	if show == nil then
		panel:SetShown(not panel:IsShown())
	else
		panel:SetShown(show and true or false)
	end
	if panel:IsShown() and panel.Refresh then panel:Refresh() end
end

function KW.EnsureOptionsPanel()
	if panel then return panel end
	db()

	local f = CreateFrame("Frame", "KillWindowOptionsPanel", UIParent, "BackdropTemplate")
	f:SetSize(400, 560)
	f:SetPoint("CENTER")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		edgeSize = 24,
		insets = { left = 6, right = 6, top = 6, bottom = 6 },
	})
	f:SetBackdropColor(0.05, 0.05, 0.06, 0.96)
	f:Hide()
	panel = f

	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 18, -16)
	title:SetText("Kill Window")
	title:SetTextColor(1, 0.55, 0.25)

	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -4, -4)

	local scroll = CreateFrame("ScrollFrame", "KillWindowOptionsScroll", f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 12, -42)
	scroll:SetPoint("BOTTOMRIGHT", -30, 14)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(350, 10)
	scroll:SetScrollChild(content)

	local checks = {}
	local y = -4

	local explain = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	explain:SetPoint("TOPLEFT", 8, y)
	explain:SetWidth(340)
	explain:SetJustifyH("LEFT")
	explain:SetText(
		"A kill window flashes on the Gladdy kill-target when BOTH are true:\n" ..
		"1) Enemy healer outs spent  ·  2) Kill-target outs spent\n" ..
		"…and neither has an active immunity/wall (unless you disable that).\n\n" ..
		"Toggle which cooldowns count below."
	)
	y = y - 72

	y = buildSection(content, "General", nil, y)
	local cb
	cb, y = addCheck(content, "Enable Kill Window", "Master on/off for kill-window overlays.",
		function() return db().enabled ~= false end,
		function(on) KW.SetEnabled(on, true) end, y)
	checks[#checks + 1] = cb

	cb, y = addCheck(content, "Respect active immunities / walls",
		"Don't flash GO while Ice Block, PS, Cloak, Evasion, Bubble, etc. are active.",
		function() return db().respectBlockers ~= false end,
		function(on) db().respectBlockers = on and true or false end, y)
	checks[#checks + 1] = cb

	cb, y = addCheck(content, "Gate on rogue Preparation",
		"If the kill target is a rogue with Prep still ready, don't flash (they can reset Vanish/Evasion). Off by default. Prep does not reset Cloak in TBC.",
		function() return db().gateRoguePrep and true or false end,
		function(on) db().gateRoguePrep = on and true or false end, y)
	checks[#checks + 1] = cb

	y = y - 8
	y = buildSection(content, "Healer outs (either one spent)",
		"Enemy healer side of the window.", y)
	for _, opt in ipairs(KW.HEALER_OUT_OPTIONS) do
		local key = opt.key
		cb, y = addCheck(content, opt.label, opt.detail,
			function() return KW.IsOutEnabled("healer", key) end,
			function(on) KW.SetOutEnabled("healer", key, on) end, y)
		checks[#checks + 1] = cb
	end

	y = y - 8
	y = buildSection(content, "Kill-target outs (either one spent)",
		"DPS / kill-target side of the window.", y)
	for _, opt in ipairs(KW.PERSONAL_OUT_OPTIONS) do
		local key = opt.key
		cb, y = addCheck(content, opt.label, opt.detail,
			function() return KW.IsOutEnabled("personal", key) end,
			function(on) KW.SetOutEnabled("personal", key, on) end, y)
		checks[#checks + 1] = cb
	end

	y = y - 10
	local reset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
	reset:SetSize(160, 24)
	reset:SetPoint("TOPLEFT", 8, y)
	reset:SetText("Reset outs to defaults")
	reset:SetScript("OnClick", function()
		KW.ResetOutConfig()
		db().respectBlockers = true
		db().gateRoguePrep = false
		refreshChecks(checks)
		printmsg("outs reset to defaults")
		if KW.Evaluate and not KW.testMode then KW.Evaluate() end
	end)
	y = y - 36

	local foot = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	foot:SetPoint("TOPLEFT", 8, y)
	foot:SetWidth(340)
	foot:SetJustifyH("LEFT")
	foot:SetText("Requires Gladdy. /killwindow · /killwindow config · minimap button.")
	y = y - 40

	content:SetHeight(math.abs(y) + 20)

	f.Refresh = function()
		refreshChecks(checks)
	end
	f:SetScript("OnShow", function() f:Refresh() end)

	return f
end

local function UpdateMinimapPosition()
	if not miniBtn then return end
	local d = db()
	local angle = math.rad(d.minimapAngle or 210)
	miniBtn:ClearAllPoints()
	miniBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * 80, math.sin(angle) * 80)
end

function KW.EnsureMinimapButton()
	if miniBtn then return miniBtn end
	db()

	local btn = CreateFrame("Button", "KillWindowMinimapButton", Minimap)
	btn:SetSize(32, 32)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel(8)
	btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:RegisterForDrag("LeftButton")

	local overlay = btn:CreateTexture(nil, "OVERLAY")
	overlay:SetSize(53, 53)
	overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	overlay:SetPoint("TOPLEFT")

	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetPoint("TOPLEFT", 6, -6)

	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetTexture(ICON_TEX)
	icon:SetPoint("TOPLEFT", 7, -7)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	btn.icon = icon

	btn:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			KW.SetEnabled(not KW.IsEnabled())
			if KW.Evaluate and KW.IsEnabled() and not KW.testMode then KW.Evaluate() end
		else
			KW.ToggleOptions()
		end
	end)
	btn:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = GetCursorPosition()
			local cx, cy = Minimap:GetCenter()
			local scale = Minimap:GetEffectiveScale()
			db().minimapAngle = math.deg(math.atan2(my / scale - cy, mx / scale - cx))
			UpdateMinimapPosition()
		end)
	end)
	btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Kill Window", 1, 0.55, 0.25)
		GameTooltip:AddLine(KW.IsEnabled() and "Status: |cff88ff88ON|r" or "Status: |cffff8888OFF|r", 1, 1, 1)
		GameTooltip:AddLine("Left-click: kill-window conditions", 0.75, 0.75, 0.75)
		GameTooltip:AddLine("Right-click: enable / disable", 0.75, 0.75, 0.75)
		GameTooltip:AddLine("Drag: move", 0.75, 0.75, 0.75)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", GameTooltip_Hide)

	miniBtn = btn
	UpdateMinimapPosition()
	btn:SetShown(not db().minimapHide)
	return btn
end

function KW.SetMinimapShown(show)
	db().minimapHide = not show
	if miniBtn then miniBtn:SetShown(show) end
end
