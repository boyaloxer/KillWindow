-- KillWindow overlays: death-frame rim + kill-window countdown on Gladdy rows.
-- Copyright (C) 2026 boyaloxer. GPL-2.0.
--
-- Transparent center (Gladdy stays visible). Rim only. Big countdown in the middle.

local KW = KillWindow or {}
KillWindow = KW

local CreateFrame = CreateFrame
local GetTime = GetTime
local UIParent = UIParent
local floor = math.floor

local UNIT_COUNT = 5
local GOTHIC_TEXTURE = "Interface\\AddOns\\KillWindow\\Textures\\gothic_frame"
local PAD_DEFAULT = 10

local BLOOM_DUR = 0.25
local WILT_DUR = 0.2

KW.Overlay = KW.Overlay or {}
local Overlay = KW.Overlay
Overlay.frames = Overlay.frames or {}

local function db()
	KillWindowDB = KillWindowDB or {}
	return KillWindowDB
end

local function padding()
	local v = db().padding
	if type(v) ~= "number" then v = PAD_DEFAULT end
	return v
end

local function easeOutCubic(t)
	local u = 1 - t
	return 1 - u * u * u
end

local function easeInCubic(t)
	return t * t * t
end

local function formatCountdown(sec)
	if sec == nil or sec < 0 then sec = 0 end
	if sec >= 10 then
		return tostring(floor(sec + 0.5))
	end
	-- one decimal under 10s
	return string.format("%.1f", sec)
end

local function createOverlay(unit)
	local f = CreateFrame("Frame", "KillWindowOverlay_" .. unit, UIParent)
	f:SetFrameStrata("HIGH")
	f:SetFrameLevel(50)
	f:EnableMouse(false)
	f:Hide()
	f.unit = unit
	f.mode = nil -- "go" | "test"
	f.phase = "hidden"
	f.phaseStart = 0
	f.windowEndsAt = nil

	-- Rim only: no fill (bg alpha 0) so the Gladdy bar isn't masked.
	local anim = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate")
	anim:SetPoint("CENTER", f, "CENTER")
	anim:EnableMouse(false)
	f.anim = anim

	anim:SetBackdrop({
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	anim:SetBackdropColor(0, 0, 0, 0)
	anim:SetBackdropBorderColor(0.55, 0.05, 0.08, 0.95)

	-- Optional gothic TGA (transparent center). Harmless if missing.
	anim.art = anim:CreateTexture(nil, "ARTWORK")
	anim.art:SetAllPoints(anim)
	anim.art:SetBlendMode("BLEND")
	anim.art:SetVertexColor(1, 1, 1, 0.9)
	anim.art:SetTexture(GOTHIC_TEXTURE)

	-- Countdown only — no reason / "GO NS+Trinket" text.
	anim.text = anim:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	anim.text:SetPoint("CENTER", anim, "CENTER", 0, 0)
	anim.text:SetTextColor(0.95, 0.2, 0.2, 1)
	anim.text:SetShadowColor(0, 0, 0, 1)
	anim.text:SetShadowOffset(2, -2)
	anim.text:SetText("")
	local font = GameFontNormalHuge:GetFont()
	if font then anim.text:SetFont(font, 28, "THICKOUTLINE") end

	f.text = anim.text
	f.art = anim.art

	f:SetScript("OnUpdate", function(self, elapsed)
		Overlay:OnUpdate(self, elapsed)
	end)

	f:SetScript("OnSizeChanged", function(self, w, h)
		if w and h and w > 0 and h > 0 then
			self.anim:SetSize(w, h)
		end
	end)

	return f
end

function Overlay:Get(unit)
	local f = self.frames[unit]
	if not f then
		f = createOverlay(unit)
		self.frames[unit] = f
	end
	return f
end

function Overlay:ResolveAnchorButton(unit)
	if KW.previewActive and KW.previewButtons and KW.previewButtons[unit] then
		return KW.previewButtons[unit]
	end
	local Gladdy = KW.Gladdy
	return Gladdy and Gladdy.buttons and Gladdy.buttons[unit]
end

function Overlay:AnchorToGladdy(unit, pad)
	local f = self:Get(unit)
	local button = self:ResolveAnchorButton(unit)
	f:ClearAllPoints()
	if button and button.GetWidth then
		local parent = button:GetParent() or UIParent
		f:SetParent(parent)
		local p = pad or padding()
		f:SetPoint("TOPLEFT", button, "TOPLEFT", -p, p)
		f:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", p, -p)
		local w, h = button:GetWidth(), button:GetHeight()
		if w and h and w > 0 and h > 0 then
			f.anim:SetSize(w + p * 2, h + p * 2)
		end
	else
		f:SetParent(UIParent)
		f:Hide()
	end
end

function Overlay:BeginPhase(f, phase)
	f.phase = phase
	f.phaseStart = GetTime()
	local anim = f.anim
	if phase == "bloom" then
		anim:SetAlpha(0)
		f:Show()
	elseif phase == "hold" then
		anim:SetAlpha(1)
	elseif phase == "wilt" then
		-- keep current alpha
	elseif phase == "hidden" then
		f:Hide()
		anim:SetAlpha(1)
		f.mode = nil
		f.windowEndsAt = nil
		f.text:SetText("")
	end
end

--- Show death-frame + countdown. `remaining` seconds, or `windowEndsAt` absolute GetTime.
function Overlay:ShowGo(unit, remaining)
	local f = self:Get(unit)
	self:AnchorToGladdy(unit, padding())
	f.mode = "go"
	if type(remaining) == "number" then
		f.windowEndsAt = GetTime() + math.max(0, remaining)
	else
		f.windowEndsAt = GetTime() + 30
	end
	f.text:SetText(formatCountdown(f.windowEndsAt - GetTime()))
	f.anim:SetBackdropColor(0, 0, 0, 0)
	f.anim:SetBackdropBorderColor(0.55, 0.05, 0.08, 0.95)
	if f.phase == "hidden" or f.phase == "wilt" or not f:IsShown() then
		self:BeginPhase(f, "bloom")
	elseif f.phase ~= "bloom" then
		self:BeginPhase(f, "hold")
	end
end

function Overlay:HideUnit(unit, animate)
	local f = self.frames[unit]
	if not f or f.phase == "hidden" then return end
	if animate == false then
		self:BeginPhase(f, "hidden")
	else
		self:BeginPhase(f, "wilt")
	end
end

function Overlay:HideAll(animate)
	for i = 1, UNIT_COUNT do
		self:HideUnit("arena" .. i, animate)
	end
end

function Overlay:ShowTest(unit)
	unit = unit or "arena1"
	self:ShowGo(unit, 30)
	self:Get(unit).mode = "test"
end

function Overlay:OnUpdate(f, elapsed)
	if f.phase == "hidden" then return end
	local anim = f.anim
	local t = GetTime() - f.phaseStart

	-- Live countdown while visible.
	if f.windowEndsAt and (f.mode == "go" or f.mode == "test") then
		local left = f.windowEndsAt - GetTime()
		if left <= 0 and f.mode ~= "test" then
			self:BeginPhase(f, "wilt")
			return
		end
		f.text:SetText(formatCountdown(left))
	end

	if f.phase == "bloom" then
		local p = t / BLOOM_DUR
		if p >= 1 then
			anim:SetAlpha(1)
			self:BeginPhase(f, "hold")
			return
		end
		anim:SetAlpha(easeOutCubic(p))
	elseif f.phase == "hold" then
		anim:SetAlpha(1)
	elseif f.phase == "wilt" then
		local p = t / WILT_DUR
		if p >= 1 then
			self:BeginPhase(f, "hidden")
			return
		end
		anim:SetAlpha(1 - easeInCubic(p))
	end
end

function Overlay:ReanchorAll()
	for unit, f in pairs(self.frames) do
		if f:IsShown() and f.phase ~= "hidden" and f.phase ~= "wilt" then
			self:AnchorToGladdy(unit, padding())
		end
	end
end
