-- KillWindow cooldown tracker for arena1-5.
-- Copyright (C) 2026 boyaloxer. GPL-2.0.

local KW = KillWindow or {}
KillWindow = KW

local GetTime = GetTime
local UnitGUID = UnitGUID
local UnitClass = UnitClass
local UnitExists = UnitExists
local UnitIsUnit = UnitIsUnit
local UnitCanAttack = UnitCanAttack
local CombatLogGetCurrentEventInfo = CombatLogGetCurrentEventInfo

local UNIT_COUNT = 5

KW.Tracker = KW.Tracker or {}
local Tracker = KW.Tracker

-- unit -> { outs = { key = { expires, label } }, blockers = { spellId = true }, class, spec, isHealer }
Tracker.state = {}

local function enabledKeySet(role, options)
	local keys = {}
	for _, opt in ipairs(options or {}) do
		if opt.key ~= "trinket" and KW.IsOutEnabled(role, opt.key) then
			keys[opt.key] = true
		end
	end
	return keys
end

local function healerOutKeys()
	return enabledKeySet("healer", KW.HEALER_OUT_OPTIONS)
end

local function personalOutKeys()
	return enabledKeySet("personal", KW.PERSONAL_OUT_OPTIONS)
end

local function now()
	return GetTime()
end

local function ensure(unit)
	local s = Tracker.state[unit]
	if not s then
		s = { outs = {}, blockers = {}, class = nil, spec = nil, isHealer = false }
		Tracker.state[unit] = s
	end
	return s
end

function Tracker:Reset()
	wipe(self.state)
	for i = 1, UNIT_COUNT do
		ensure("arena" .. i)
	end
end

function Tracker:ResetUnit(unit)
	self.state[unit] = { outs = {}, blockers = {}, class = nil, spec = nil, isHealer = false }
end

function Tracker:SetUnitMeta(unit, class, spec)
	local s = ensure(unit)
	if class then s.class = class end
	if spec then
		s.spec = spec
		local likely = KW.RogueLikelyHasPrep and KW.RogueLikelyHasPrep(spec)
		if likely ~= nil then s.hasPrep = likely end
	end
	self:RefreshHealerFlags()
end

--- True if this rogue still has Preparation available (ready to reset Vanish/Evasion).
function Tracker:RoguePrepReady(unit)
	local s = ensure(unit)
	if (s.class or "") ~= "ROGUE" then return false end
	if s.hasPrep == nil then
		local likely = KW.RogueLikelyHasPrep and KW.RogueLikelyHasPrep(s.spec)
		-- Unknown rogue: assume Prep exists (safer — don't GO into a live Prep).
		s.hasPrep = (likely ~= false)
	end
	if not s.hasPrep then return false end
	return not self:OutOnCooldown(unit, KW.OUT_PREPARATION or "preparation")
end

function Tracker:RefreshHealerFlags()
	local healers = {}
	for i = 1, UNIT_COUNT do
		local unit = "arena" .. i
		local s = ensure(unit)
		local button = KW.Gladdy and KW.Gladdy.buttons and KW.Gladdy.buttons[unit]
		if button then
			s.class = s.class or button.class
			s.spec = s.spec or button.spec
		end
		s.isHealer = false
		if s.spec and KW.IsHealerSpec(s.spec) then
			s.isHealer = true
			healers[#healers + 1] = unit
		elseif s.class and KW.IsHealerClass(s.class) then
			healers[#healers + 1] = unit
		end
	end

	-- If specs aren't in yet, pick the sole healer-class unit.
	local marked = 0
	for i = 1, UNIT_COUNT do
		if ensure("arena" .. i).isHealer then marked = marked + 1 end
	end
	if marked == 0 and #healers == 1 then
		ensure(healers[1]).isHealer = true
	elseif marked == 0 and #healers > 1 then
		-- Prefer priest, then paladin, then druid, then shaman.
		local rank = { PRIEST = 1, PALADIN = 2, DRUID = 3, SHAMAN = 4 }
		table.sort(healers, function(a, b)
			local ca = ensure(a).class or ""
			local cb = ensure(b).class or ""
			return (rank[ca] or 9) < (rank[cb] or 9)
		end)
		ensure(healers[1]).isHealer = true
	end
end

function Tracker:GetHealerUnit()
	self:RefreshHealerFlags()
	for i = 1, UNIT_COUNT do
		local unit = "arena" .. i
		if ensure(unit).isHealer then return unit end
	end
	return nil
end

local function pruneExpired(s)
	local t = now()
	for key, info in pairs(s.outs) do
		if info.expires and info.expires <= t then
			s.outs[key] = nil
		end
	end
end

function Tracker:OutOnCooldown(unit, key)
	local s = ensure(unit)
	pruneExpired(s)
	local info = s.outs[key]
	return info and info.expires and info.expires > now()
end

function Tracker:AnyOutOnCooldown(unit, keySet)
	local s = ensure(unit)
	pruneExpired(s)
	local t = now()
	local labels = {}
	for key, info in pairs(s.outs) do
		if info.expires and info.expires > t and (not keySet or keySet[key]) then
			labels[#labels + 1] = info.label or key
		end
	end
	return #labels > 0, labels
end

function Tracker:HealerOutsSpent(unit)
	local trinket = KW.IsOutEnabled("healer", "trinket") and self:OutOnCooldown(unit, KW.OUT_TRINKET)
	local save, labels = self:AnyOutOnCooldown(unit, healerOutKeys())
	local all = {}
	if trinket then all[#all + 1] = "Trinket" end
	for _, l in ipairs(labels) do all[#all + 1] = l end
	return trinket or save, all
end

function Tracker:PersonalOutsSpent(unit)
	local trinket = KW.IsOutEnabled("personal", "trinket") and self:OutOnCooldown(unit, KW.OUT_TRINKET)
	local personal, labels = self:AnyOutOnCooldown(unit, personalOutKeys())
	local all = {}
	if trinket then all[#all + 1] = "Trinket" end
	for _, l in ipairs(labels) do all[#all + 1] = l end
	local spent = trinket or personal
	-- Rogue Prep gate (disabled by default). When on: no GO while Prep is ready.
	local db = KillWindowDB
	if spent and db and db.gateRoguePrep and self:RoguePrepReady(unit) then
		all[#all + 1] = "Prep ready"
		return false, all
	end
	return spent, all
end

--- Latest expiry among outs that keep this unit "spent" for the given key set (+ trinket).
function Tracker:OutsSpentUntil(unit, keySet, includeTrinket)
	local s = ensure(unit)
	pruneExpired(s)
	local t = now()
	local latest = 0
	for key, info in pairs(s.outs) do
		if info.expires and info.expires > t then
			local ok = (keySet and keySet[key])
				or (includeTrinket and key == KW.OUT_TRINKET)
			if ok and info.expires > latest then latest = info.expires end
		end
	end
	return latest > 0 and latest or nil
end

--- Kill window ends when healer OR kill-target outs recover (whichever first).
function Tracker:KillWindowRemaining(healerUnit, killUnit)
	local healerUntil = healerUnit and self:OutsSpentUntil(
		healerUnit, healerOutKeys(), KW.IsOutEnabled("healer", "trinket"))
	local killUntil = killUnit and self:OutsSpentUntil(
		killUnit, personalOutKeys(), KW.IsOutEnabled("personal", "trinket"))
	if not healerUntil or not killUntil then return 0 end
	local ends = math.min(healerUntil, killUntil)
	return math.max(0, ends - now())
end

function Tracker:HasActiveBlocker(unit)
	if KillWindowDB and KillWindowDB.respectBlockers == false then
		return false
	end
	local s = ensure(unit)
	for _ in pairs(s.blockers) do
		return true
	end
	return false
end

function Tracker:MarkUsed(unit, key, cd, label)
	if not unit or not key then return end
	local s = ensure(unit)
	local expires = now() + (cd or 120)
	local prev = s.outs[key]
	if prev and prev.expires and prev.expires > expires then
		return -- keep longer remaining CD
	end
	s.outs[key] = { expires = expires, label = label or key }
	-- Preparation resets Evasion (not Cloak) in TBC.
	if key == (KW.OUT_PREPARATION or "preparation") then
		s.hasPrep = true
		s.outs.evasion = nil
	end
	if KW.OnTrackerChanged then KW.OnTrackerChanged(unit) end
end

function Tracker:MarkBlocker(unit, spellId, active)
	local s = ensure(unit)
	if active then
		s.blockers[spellId] = true
	else
		s.blockers[spellId] = nil
	end
	if KW.OnTrackerChanged then KW.OnTrackerChanged(unit) end
end

function Tracker:UnitFromGUID(guid)
	if not guid then return nil end
	for i = 1, UNIT_COUNT do
		local unit = "arena" .. i
		if UnitExists(unit) and UnitGUID(unit) == guid then
			return unit
		end
	end
	-- Gladdy sometimes stores guids
	if KW.Gladdy and KW.Gladdy.guids and KW.Gladdy.guids[guid] then
		return KW.Gladdy.guids[guid]
	end
	return nil
end

function Tracker:HandleSpell(unit, spellId)
	local entry = KW.LookupSpell(spellId)
	if not entry then return end
	local info = entry.info
	if entry.role == "trinket" then
		self:MarkUsed(unit, info.key, info.cd, info.label)
		return
	end
	if entry.role == "preparation" then
		local s = ensure(unit)
		local classOk = not info.classes or not s.class or info.classes[s.class]
		if classOk then
			self:MarkUsed(unit, info.key, info.cd, info.label)
		end
		return
	end
	-- Apply if class matches (or unknown class yet).
	local s = ensure(unit)
	local classOk = not info.classes or not s.class or info.classes[s.class]
	if classOk then
		self:MarkUsed(unit, info.key, info.cd, info.label)
	end
	if entry.alsoPersonal then
		local p = entry.alsoPersonal
		local pOk = not p.classes or not s.class or p.classes[s.class]
		if pOk then
			self:MarkUsed(unit, p.key, p.cd, p.label)
		end
	end
end

function Tracker:OnCombatLog()
	local _, subEvent, _, srcGUID, _, _, _, dstGUID, _, _, _, spellId = CombatLogGetCurrentEventInfo()
	if type(spellId) ~= "number" then return end

	if subEvent == "SPELL_CAST_SUCCESS" then
		local unit = self:UnitFromGUID(srcGUID)
		if unit then
			self:HandleSpell(unit, spellId)
		end
	elseif subEvent == "SPELL_AURA_APPLIED" or subEvent == "SPELL_AURA_REFRESH" then
		if KW.ACTIVE_BLOCKERS[spellId] then
			local unit = self:UnitFromGUID(dstGUID) or self:UnitFromGUID(srcGUID)
			if unit then self:MarkBlocker(unit, spellId, true) end
		end
	elseif subEvent == "SPELL_AURA_REMOVED" then
		if KW.ACTIVE_BLOCKERS[spellId] then
			local unit = self:UnitFromGUID(dstGUID) or self:UnitFromGUID(srcGUID)
			if unit then self:MarkBlocker(unit, spellId, false) end
		end
	end
end

function Tracker:OnTrinketUsed(unit)
	self:MarkUsed(unit, KW.OUT_TRINKET, 120, "Trinket")
end

local function unitAvailable(unit)
	if UnitExists(unit) then return true end
	local Gladdy = KW.Gladdy
	local button = Gladdy and Gladdy.buttons and Gladdy.buttons[unit]
	if KW.previewActive and button then return true end
	return button and button.IsShown and button:IsShown()
end

function Tracker:ResolveKillTarget(healerUnit)
	-- Prefer current target / focus if it's an arena enemy (not the healer).
	for _, candidate in ipairs({ "target", "focus" }) do
		if UnitExists(candidate) then
			for i = 1, UNIT_COUNT do
				local unit = "arena" .. i
				if UnitIsUnit(candidate, unit) and unit ~= healerUnit then
					return unit
				end
			end
		end
	end
	-- Else first non-healer with personal outs spent.
	for i = 1, UNIT_COUNT do
		local unit = "arena" .. i
		if unit ~= healerUnit and unitAvailable(unit) then
			local spent = self:PersonalOutsSpent(unit)
			if spent then return unit end
		end
	end
	-- Fallback: first non-healer that exists / is shown in Gladdy.
	for i = 1, UNIT_COUNT do
		local unit = "arena" .. i
		if unit ~= healerUnit and unitAvailable(unit) then
			return unit
		end
	end
	return nil
end

-- Event frame
local events = CreateFrame("Frame")
events:Hide()

function Tracker:Start()
	events:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	events:RegisterEvent("PLAYER_TARGET_CHANGED")
	events:RegisterEvent("PLAYER_FOCUS_CHANGED")
	events:RegisterEvent("ARENA_OPPONENT_UPDATE")
	events:SetScript("OnEvent", function(_, event, ...)
		if event == "COMBAT_LOG_EVENT_UNFILTERED" then
			Tracker:OnCombatLog()
		elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
			if KW.OnTrackerChanged then KW.OnTrackerChanged() end
		elseif event == "ARENA_OPPONENT_UPDATE" then
			local unit = ...
			if unit and KW.Gladdy and KW.Gladdy.buttons and KW.Gladdy.buttons[unit] then
				local b = KW.Gladdy.buttons[unit]
				Tracker:SetUnitMeta(unit, b.class, b.spec)
			end
			if KW.OnTrackerChanged then KW.OnTrackerChanged(unit) end
		end
	end)
end

function Tracker:Stop()
	events:UnregisterAllEvents()
	events:SetScript("OnEvent", nil)
end
