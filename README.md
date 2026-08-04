# Kill Window

Kill-window cue for **TBC Anniversary** arena. When the enemy healer’s outs **and** the kill-target’s outs are spent, a **death-frame rim** appears around that enemy’s [Gladdy](https://github.com/XiconQoo/Gladdy-TBC) row with a **countdown** for how long the window lasts.

Formerly named **GoTime**. Companion to Gladdy — not a fork.

## Requirements

- **Gladdy** (hard dependency)
- WoW TBC Classic / Anniversary (`Interface` 20504–20506)

## Install

1. Copy the `KillWindow` folder into `World of Warcraft\_anniversary_\Interface\AddOns\`.
2. Enable **Gladdy** and **Kill Window** at the character select addon list (disable old **GoTime** if present).
3. `/reload`

Folder must be named exactly `KillWindow`.

## How the kill window works

Fires when **both** are true:

1. **Healer outs spent** — PvP trinket **or** a Tier-A save  
   (Pain Suppression / Divine Shield / Nature’s Swiftness)
2. **Kill-target outs spent** — PvP trinket **or** a major personal  
   (Ice Block / Cloak / Evasion / Shield Wall / Last Stand / Deterrence / Bubble / BoP)

…and neither unit currently has a tracked immunity/wall **buff active** (don’t flash into Block/PS).

**Rogues + Preparation:** optional gate (`/killwindow prep on`) — while Prep is ready, don’t flash GO (they can reset Vanish / Evasion; Cloak is **not** reset by Prep in TBC). **Off by default.**

## Options UI

- **Minimap button** — left-click opens the conditions panel; right-click toggles on/off; drag to move
- **`/killwindow config`** — same panel

Toggle which outs count, Prep gate, and immunity blocking.

## Commands

| Command | Description |
| --- | --- |
| `/killwindow` or `/kw` | Status |
| `/killwindow config` | Open conditions panel |
| `/killwindow minimap` | Show / hide minimap button |
| `/killwindow on` / `off` | Enable / disable |
| `/killwindow preview` `[2-5]` | Show real Gladdy frames (quiet preview) |
| `/killwindow preview hide` | Hide the preview |
| `/killwindow test` | Preview + force bloom on `arena1` |
| `/killwindow test off` | Stop test overlay |
| `/killwindow prep on` / `off` | Gate on rogue Preparation |
| `/killwindow eval` | Print healer / kill-target board state |
| `/killwindow sim` | Preview + fake spent outs → evaluate |

**Do not use `/gladdy test`.** Use `/killwindow preview` instead.

## Notes

- Overlays are mouse-transparent; Gladdy clicks still work.
- Cooldown tracking is Kill Window’s own (combat log + Gladdy `TRINKET_USED`).
- Settings migrate automatically from old `GoTimeDB` if present.
