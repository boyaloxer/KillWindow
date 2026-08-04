-- KillWindow spell catalog: outs that define a TBC arena kill window.
-- Copyright (C) 2026 boyaloxer. GPL-2.0.

local KW = KillWindow or {}
KillWindow = KW

-- Tag keys stored on unit state. "trinket" counts for both healer and DPS sides.
KW.OUT_TRINKET = "trinket"

-- Active buffs that mean "do not flash GO" (they're currently immune / walled).
KW.ACTIVE_BLOCKERS = {
	[45438] = true, -- Ice Block
	[642] = true,   -- Divine Shield
	[1020] = true,  -- Divine Shield rank
	[31224] = true, -- Cloak of Shadows
	[33206] = true, -- Pain Suppression
	[44416] = true, -- Pain Suppression (alt)
	[1022] = true,  -- Blessing of Protection
	[5599] = true,
	[10278] = true,
	[5277] = true,  -- Evasion
	[26669] = true,
	[871] = true,   -- Shield Wall
	[12975] = true, -- Last Stand
	[19263] = true, -- Deterrence
}

-- Healer Tier-A saves (besides trinket).
local HEALER_SAVES = {
	[33206] = { key = "pain_suppression", cd = 120, label = "PS", classes = { PRIEST = true } },
	[44416] = { key = "pain_suppression", cd = 120, label = "PS", classes = { PRIEST = true } },
	[642] = { key = "divine_shield", cd = 300, label = "Bubble", classes = { PALADIN = true } },
	[1020] = { key = "divine_shield", cd = 300, label = "Bubble", classes = { PALADIN = true } },
	[17116] = { key = "natures_swiftness", cd = 180, label = "NS", classes = { DRUID = true } },
	[16188] = { key = "natures_swiftness", cd = 180, label = "NS", classes = { SHAMAN = true } },
}

-- Kill-target major personals (besides trinket).
local PERSONAL_OUTS = {
	[45438] = { key = "ice_block", cd = 300, label = "Block", classes = { MAGE = true } },
	[642] = { key = "divine_shield", cd = 300, label = "Bubble", classes = { PALADIN = true } },
	[1020] = { key = "divine_shield", cd = 300, label = "Bubble", classes = { PALADIN = true } },
	[31224] = { key = "cloak", cd = 60, label = "Cloak", classes = { ROGUE = true } },
	[5277] = { key = "evasion", cd = 300, label = "Evasion", classes = { ROGUE = true } },
	[26669] = { key = "evasion", cd = 300, label = "Evasion", classes = { ROGUE = true } },
	[871] = { key = "shield_wall", cd = 1800, label = "Wall", classes = { WARRIOR = true } },
	[12975] = { key = "last_stand", cd = 180, label = "LS", classes = { WARRIOR = true } },
	[19263] = { key = "deterrence", cd = 300, label = "Deterrence", classes = { HUNTER = true } },
	[1022] = { key = "bop", cd = 180, label = "BoP", classes = { PALADIN = true } },
	[5599] = { key = "bop", cd = 180, label = "BoP", classes = { PALADIN = true } },
	[10278] = { key = "bop", cd = 180, label = "BoP", classes = { PALADIN = true } },
}

-- Rogue Preparation: optional gate while ready (resets Vanish/Evasion; not Cloak).
KW.OUT_PREPARATION = "preparation"
local PREPARATION = {
	[14185] = { key = KW.OUT_PREPARATION, cd = 600, label = "Prep", classes = { ROGUE = true } },
}

local TRINKET_SPELLS = {
	[42292] = { key = KW.OUT_TRINKET, cd = 120, label = "Trinket" },
	[59752] = { key = KW.OUT_TRINKET, cd = 120, label = "Trinket" },
}

-- UI / config catalogs (unique keys).
KW.HEALER_OUT_OPTIONS = {
	{ key = "trinket", label = "PvP Trinket", detail = "Medallion / Insignia (2 min)" },
	{ key = "pain_suppression", label = "Pain Suppression", detail = "Priest — 2 min" },
	{ key = "divine_shield", label = "Divine Shield", detail = "Paladin bubble — 5 min" },
	{ key = "natures_swiftness", label = "Nature's Swiftness", detail = "Druid / Shaman — 3 min" },
}

KW.PERSONAL_OUT_OPTIONS = {
	{ key = "trinket", label = "PvP Trinket", detail = "Medallion / Insignia (2 min)" },
	{ key = "ice_block", label = "Ice Block", detail = "Mage — 5 min" },
	{ key = "divine_shield", label = "Divine Shield", detail = "Paladin bubble — 5 min" },
	{ key = "cloak", label = "Cloak of Shadows", detail = "Rogue — 1 min" },
	{ key = "evasion", label = "Evasion", detail = "Rogue — 5 min" },
	{ key = "shield_wall", label = "Shield Wall", detail = "Warrior — 30 min" },
	{ key = "last_stand", label = "Last Stand", detail = "Warrior — 3 min" },
	{ key = "deterrence", label = "Deterrence", detail = "Hunter — 5 min" },
	{ key = "bop", label = "Blessing of Protection", detail = "Paladin BoP — 3 min" },
}

KW.HEALER_CLASSES = {
	PRIEST = true,
	PALADIN = true,
	DRUID = true,
	SHAMAN = true,
}

KW.HEALER_SPECS = {
	["Restoration"] = true,
	["Holy"] = true,
	["Discipline"] = true,
}

local bySpellId = {}
for id, info in pairs(HEALER_SAVES) do
	bySpellId[id] = { role = "healer", info = info }
end
for id, info in pairs(PERSONAL_OUTS) do
	if bySpellId[id] then
		bySpellId[id].alsoPersonal = info
	else
		bySpellId[id] = { role = "personal", info = info }
	end
end
for id, info in pairs(TRINKET_SPELLS) do
	bySpellId[id] = { role = "trinket", info = info }
end
for id, info in pairs(PREPARATION) do
	bySpellId[id] = { role = "preparation", info = info }
end

function KW.LookupSpell(spellId)
	return bySpellId[spellId]
end

function KW.RogueLikelyHasPrep(spec)
	if type(spec) ~= "string" or spec == "" then return nil end
	local lower = spec:lower()
	if lower:find("subtle", 1, true) then return true end
	if lower:find("combat", 1, true) or lower:find("assassin", 1, true) then return false end
	return nil
end

function KW.IsHealerSpec(spec)
	if type(spec) ~= "string" or spec == "" then return false end
	if KW.HEALER_SPECS[spec] then return true end
	local lower = spec:lower()
	return lower:find("restoration", 1, true)
		or lower:find("holy", 1, true)
		or lower:find("discipline", 1, true)
end

function KW.IsHealerClass(class)
	return class and KW.HEALER_CLASSES[class] or false
end

local function defaultOutMap(options)
	local t = {}
	for _, opt in ipairs(options) do
		t[opt.key] = true
	end
	return t
end

function KW.DefaultOutConfig()
	return {
		healer = defaultOutMap(KW.HEALER_OUT_OPTIONS),
		personal = defaultOutMap(KW.PERSONAL_OUT_OPTIONS),
	}
end

function KW.EnsureOutConfig()
	KillWindowDB = KillWindowDB or {}
	local cfg = KillWindowDB.outs
	if type(cfg) ~= "table" then
		cfg = KW.DefaultOutConfig()
		KillWindowDB.outs = cfg
	end
	cfg.healer = cfg.healer or {}
	cfg.personal = cfg.personal or {}
	for _, opt in ipairs(KW.HEALER_OUT_OPTIONS) do
		if cfg.healer[opt.key] == nil then cfg.healer[opt.key] = true end
	end
	for _, opt in ipairs(KW.PERSONAL_OUT_OPTIONS) do
		if cfg.personal[opt.key] == nil then cfg.personal[opt.key] = true end
	end
	return cfg
end

--- role = "healer" | "personal"
function KW.IsOutEnabled(role, key)
	local cfg = KW.EnsureOutConfig()
	local map = cfg[role]
	if not map then return true end
	if map[key] == nil then return true end
	return map[key] and true or false
end

function KW.SetOutEnabled(role, key, on)
	local cfg = KW.EnsureOutConfig()
	cfg[role] = cfg[role] or {}
	cfg[role][key] = on and true or false
	if KW.OnTrackerChanged then KW.OnTrackerChanged() end
end

function KW.ResetOutConfig()
	KillWindowDB = KillWindowDB or {}
	KillWindowDB.outs = KW.DefaultOutConfig()
	if KW.OnTrackerChanged then KW.OnTrackerChanged() end
end
