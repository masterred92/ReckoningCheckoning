-- Reckoning Checkoning window: a small holy-gold box. Blizzard textures and fonts only.
-- In combat the damage numbers from Blizzard's meter (and sometimes the Reckoning stack count) are secret: they go
-- straight into SetFormattedText and StatusBar values (both accept secret values) and are never compared or added.
local _, ns = ...
local C, Core = ns.Compat, ns.Core
local L = Core.L
local RC = ns.RC

local UI = {}
ns.UI = UI
local frame, db, settings, ticker
local ICON = "Interface\\Icons\\Spell_Holy_BlessingOfStrength" -- 135882, the Reckoning buff's own icon
local BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local GRIP = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"
local BG, EDGE = "Interface\\Tooltips\\UI-Tooltip-Background", "Interface\\Tooltips\\UI-Tooltip-Border"
local MIN_W, MIN_H, MAX_W, MAX_H = 180, 120, 480, 300
local LOCKED, UNLOCKED = "Interface\\Buttons\\LockButton-Locked-Up", "Interface\\Buttons\\LockButton-Unlocked-Up"
local COMPACT_H = 64
local hovering, flashLeft = false, 0
UI.DEFAULT_POINT = { "CENTER", 0, -210 }

local function fs(parent, font)
  local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  f:SetJustifyH("LEFT")
  return f
end

function UI.Place()
  local p = db.point or UI.DEFAULT_POINT
  frame:ClearAllPoints()
  frame:SetPoint(p[1], UIParent, p[1], p[2], p[3])
end

function UI.ApplyTheme(th)
  if not frame or not th then return end
  local fr, fg, fb = unpack(th.frame)
  local ar, ag, ab = unpack(th.accent)
  frame:SetBackdropBorderColor(fr, fg, fb, 1)
  frame.title:SetTextColor(unpack(th.title))
  frame.bar:SetStatusBarColor(ar, ag, ab)
  frame.flash:SetColorTexture(1, 0.9, 0.55, 1)
  frame.head:SetTextColor(ar, ag, ab)
  frame.rule:SetColorTexture(fr, fg, fb, 0.9)
  frame.tree:SetText(th.tree or "")
  UI.accent = { ar, ag, ab }
  UI.RefreshCharges()
end

function UI.UpdateAlpha()
  if frame then
    frame:SetAlpha((not settings.fade or hovering or RC.fight.inCombat or C.InCombat() or flashLeft > 0) and 1 or 0.35)
  end
end

function UI.UpdateLock()
  if not frame or (C.InCombat() and frame:IsProtected()) then return end
  local through = settings.locked and settings.clickThrough
  frame.lock.icon:SetTexture(settings.locked and LOCKED or UNLOCKED)
  frame.grip:SetShown(not settings.locked and not settings.compact)
  frame:EnableMouse(not through); frame.lock:EnableMouse(not through)
  frame.reset:EnableMouse(not through)
  if through then hovering = false end
  UI.UpdateAlpha()
end

function UI.ApplyLayout()
  if C.InCombat() and frame:IsProtected() then return end
  local compact = settings.compact == true
  frame:SetResizeBounds(MIN_W, compact and COMPACT_H or MIN_H, MAX_W, compact and COMPACT_H or MAX_H)
  frame:SetSize(settings.width, compact and COMPACT_H or settings.height)
  frame:SetScale(settings.scale)
  for _, item in ipairs({ frame.icon, frame.title, frame.tree, frame.rule, frame.lines }) do item:SetShown(not compact) end
  frame.reset:SetShown(not compact and not C.InCombat())
  frame.head:ClearAllPoints(); frame.big:ClearAllPoints(); frame.bar:ClearAllPoints()
  frame.head:SetPoint("TOPLEFT", 10, compact and -8 or -33)
  frame.head:SetPoint("RIGHT", -80, 0)
  frame.big:SetPoint("TOPRIGHT", compact and -28 or -12, compact and -7 or -32)
  frame.bar:SetPoint("BOTTOMLEFT", 10, compact and 9 or 30)
  frame.bar:SetPoint("BOTTOMRIGHT", -10, compact and 9 or 30)
  for i, p in ipairs(frame.pips) do
    p:ClearAllPoints(); p:SetPoint("TOPRIGHT", (compact and -28 or -12) - (RC.RECK_MAX - i) * 17, compact and -32 or -58)
  end
  UI.UpdateLock()
end

-- Shown when the setting is on and the character is a Paladin.
function UI.UpdateVisibility()
  if not frame then return end
  frame:SetShown(settings.shown and RC.ClassMatches())
end

function UI.Build(database, s)
  db, settings = database, s
  frame = CreateFrame("Frame", "KennyReckoningCheckoningFrame", UIParent, "BackdropTemplate")
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetBackdrop({ bgFile = BG, edgeFile = EDGE, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  frame:SetBackdropColor(0.07, 0.06, 0.05, 0.88) -- dark stone
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  frame:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnEnter", function() hovering = true; UI.UpdateAlpha() end)
  frame:SetScript("OnLeave", function() hovering = false; UI.UpdateAlpha() end)
  frame:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then UI.OpenMenu(self) end end)
  frame:SetScript("OnDragStart", function(self) if not settings.locked and not C.InCombat() then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, _, x, y = self:GetPoint()
    if p then db.point = { p, x, y } end
  end)

  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(ICON)
  icon:SetSize(18, 18)
  icon:SetPoint("TOPLEFT", 8, -7)
  frame.icon = icon
  frame.title = fs(frame, "GameFontNormal")
  frame.title:SetPoint("LEFT", icon, "RIGHT", 5, 0)
  frame.title:SetText("Reckoning Checkoning")
  frame.tree = fs(frame, "GameFontDisableSmall")
  local lock = CreateFrame("Button", nil, frame)
  lock:SetSize(16, 16); lock:SetPoint("TOPRIGHT", -7, -8)
  lock.icon = lock:CreateTexture(nil, "ARTWORK"); lock.icon:SetAllPoints()
  lock.icon:SetTexCoord(6 / 32, 25 / 32, 7 / 32, 25 / 32)
  lock:SetScript("OnClick", function() settings.locked = not settings.locked; UI.UpdateLock() end)
  frame.lock = lock
  frame.tree:SetPoint("RIGHT", lock, "LEFT", -2, 0)
  frame.tree:SetJustifyH("RIGHT")
  frame.title:SetPoint("RIGHT", frame.tree, "LEFT", -4, 0)
  frame.title:SetWordWrap(false)
  frame.rule = frame:CreateTexture(nil, "ARTWORK")
  frame.rule:SetHeight(1)
  frame.rule:SetPoint("TOPLEFT", 8, -28)
  frame.rule:SetPoint("TOPRIGHT", -8, -28)

  -- headline: COMMAND! / Reckoning charges
  frame.head = fs(frame, "GameFontNormalLarge")
  frame.head:SetPoint("TOPLEFT", 10, -33)
  frame.head:SetPoint("RIGHT", -80, 0)
  frame.head:SetWordWrap(false)
  -- big charge number on the right, four pips under it
  frame.big = fs(frame, "GameFontNormalHuge")
  frame.big:SetPoint("TOPRIGHT", -12, -32)
  frame.big:SetJustifyH("RIGHT")
  frame.pips = {}
  for i = 1, RC.RECK_MAX do
    local p = frame:CreateTexture(nil, "ARTWORK")
    p:SetSize(14, 6)
    p:SetPoint("TOPRIGHT", -12 - (RC.RECK_MAX - i) * 15, -58)
    frame.pips[i] = p
  end
  frame.lines = fs(frame)
  frame.lines:SetPoint("TOPLEFT", 10, -64)
  frame.lines:SetPoint("RIGHT", -10, 0)
  frame.lines:SetJustifyV("TOP")
  frame.lines:SetSpacing(2)

  frame.bar = CreateFrame("StatusBar", nil, frame)
  frame.bar:SetStatusBarTexture(BAR)
  frame.bar:SetPoint("BOTTOMLEFT", 10, 30)
  frame.bar:SetPoint("BOTTOMRIGHT", -10, 30)
  frame.bar:SetHeight(10)
  frame.lines:SetPoint("BOTTOM", frame.bar, "TOP", 0, 1)
  frame.bar:SetMinMaxValues(0, 1)
  frame.bar:SetValue(0)
  local barBg = frame.bar:CreateTexture(nil, "BACKGROUND")
  barBg:SetAllPoints()
  barBg:SetColorTexture(0, 0, 0, 0.5)
  frame.barText = fs(frame.bar, "GameFontHighlightSmall")
  frame.barText:SetPoint("CENTER")

  local reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  reset:SetSize(96, 18)
  reset:SetPoint("BOTTOMLEFT", 8, 7)
  reset:SetText(L["Reset session"])
  reset:SetScript("OnClick", function() RC.ResetSession(); Core.Print(L["session reset."]) end)
  frame.reset = reset

  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(14, 14)
  grip:SetPoint("BOTTOMRIGHT", -4, 4)
  grip:SetNormalTexture(GRIP)
  grip:SetScript("OnMouseDown", function() if not settings.locked and not C.InCombat() then frame:StartSizing("BOTTOMRIGHT") end end)
  grip:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    if settings.compact then return end
    settings.width = math.floor(frame:GetWidth() + 0.5)
    settings.height = math.floor(frame:GetHeight() + 0.5)
  end)

  frame.grip = grip
  -- flash: the whole box lights up gold and fades over half a second
  frame.flash = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  frame.flash:SetPoint("TOPLEFT", 3, -3)
  frame.flash:SetPoint("BOTTOMRIGHT", -3, 3)
  frame.flash:SetBlendMode("ADD")
  frame.flash:SetAlpha(0)

  UI.ApplyLayout()
  UI.Place()
  UI.ApplyTheme(RC.theme)
  UI.UpdateVisibility()
  UI.Refresh()
  return frame
end

function UI.Frame() return frame end

local function flashTick(_, elapsed)
  flashLeft = flashLeft - elapsed
  if flashLeft <= 0 then frame.flash:SetAlpha(0); frame:SetScript("OnUpdate", nil); UI.UpdateAlpha(); return end
  frame.flash:SetAlpha(0.45 * flashLeft / 0.5)
end
local function flash()
  flashLeft = 0.5
  frame.flash:SetAlpha(0.45)
  UI.UpdateAlpha()
  frame:SetScript("OnUpdate", flashTick)
end

function UI.OnCommand()
  if not frame then return end
  if RC.Mode() ~= "reckoning" then frame.head:SetText(L["COMMAND!"]) end
  flash()
  UI.Refresh()
end

function UI.OnGain()
  if not frame then return end
  if RC.Mode() ~= "command" then frame.head:SetText(L["RECKONING!"]) end
  flash()
  UI.Refresh()
end

function UI.OnSpent(n)
  if not frame then return end
  if RC.Mode() ~= "command" then frame.head:SetText(("%s +%d"):format(L["RECKONING SWING!"], n)) end
  flash()
  UI.Refresh()
end

-- Big number and pips. The number accepts a secret stack count; pips need a plain one. Hidden = "?".
function UI.RefreshCharges()
  if not frame then return end
  local showReck = RC.Mode() ~= "command"
  frame.big:SetShown(showReck)
  local a = UI.accent or { 1, 0.85, 0.4 }
  for i, p in ipairs(frame.pips) do
    p:SetShown(showReck and RC.chargesKnown)
    if RC.chargesKnown and i <= RC.charges then p:SetColorTexture(a[1], a[2], a[3], 1) else p:SetColorTexture(0.25, 0.22, 0.18, 0.9) end
  end
  if not showReck then return end
  if RC.chargesKnown then frame.big:SetFormattedText("%d/%d", RC.charges, RC.RECK_MAX)
  elseif RC.chargesRaw ~= nil then frame.big:SetFormattedText("%s", RC.chargesRaw)
  else frame.big:SetText("?/" .. RC.RECK_MAX) end
end

function UI.OnCombat(inCombat)
  if frame then
    if inCombat then
      frame:StopMovingOrSizing()
      local hw = UI.HistoryFrame and UI.HistoryFrame()
      if hw then hw:Hide() end
    end
    frame.reset:SetShown(not inCombat and not settings.compact)
    UI.UpdateAlpha()
  end -- no Reset button in combat
  if inCombat and not ticker then
    ticker = C_Timer.NewTicker(0.5, function() Core.SafeCall("live", UI.RenderLive) end)
  elseif not inCombat and ticker then
    ticker:Cancel(); ticker = nil
  end
  UI.Refresh()
end

-- Counts the game hid from us show as "?", never as 0.
local function n(v, known) return known and tostring(v) or "?" end
local NOTE_NONE = "|cffaaaaaa" .. L["Procs can't be counted on this client: the game hides them from addons. Damage shows after each fight when the game's meter lists it."] .. "|r"
local NOTE_SPENT = "|cffaaaaaa" .. L["Extra attacks spent are hidden by the game in combat here."] .. "|r"
UI.NOTE_NONE = NOTE_NONE

-- Plain-number view (out of combat): last fight + session.
function UI.Lines()
  local f, s = RC.lastFight, RC.SessionStats() or {}
  local mode = RC.Mode()
  local out = {}
  local cmdOn, reckOn = mode ~= "reckoning", mode ~= "command"
  local cmdKnown, gainKnown, spentKnown
  if f then cmdKnown, gainKnown, spentKnown = f.commandKnown, f.gainsKnown, f.spentKnown
  else cmdKnown, gainKnown, spentKnown = RC.CanCountCommand(), RC.CanCountGains(), RC.CanCountSpent() end
  local cur = f or RC.fight
  if cmdOn then
    local line = ("%s: %s %s"):format(L["Command"], n(cur.command, cmdKnown), L["procs"])
    if f and f.cmd then
      line = line .. (", %s (%s), %s %s"):format(RC.Short(f.cmd), RC.Pct(f.cmdShare), L["avg"], f.cmdAvg and RC.Short(f.cmdAvg) or "-")
        .. (f.record and ("  |cffffd200" .. L["new best!"] .. "|r") or "")
    end
    out[#out + 1] = line
  end
  if reckOn then
    local line = ("%s: %s %s, %s %s"):format(L["Reckoning"], n(cur.gained, gainKnown), L["gained"], n(cur.spent, spentKnown), L["swings"])
    if f and f.reck then line = line .. (", %s (%s)"):format(RC.Short(f.reck), RC.Pct(f.reckShare)) end
    out[#out + 1] = line
  end
  local sess = {}
  if cmdOn then sess[#sess + 1] = ("%s %s (%s)"):format(n(s.command or 0, RC.CanCountCommand() or (s.command or 0) > 0), L["Command"], RC.Pct(s.cmdShare)) end
  if reckOn then sess[#sess + 1] = ("%s %s"):format(n(s.spent or 0, RC.auraReadable or (s.spent or 0) > 0), L["swings"]) end
  out[#out + 1] = ("%s: %s"):format(L["Session"], table.concat(sess, ", "))
  if RC.detect == "none" then
    out[#out + 1] = NOTE_NONE
    return out
  end
  if reckOn and not spentKnown then out[#out + 1] = NOTE_SPENT end
  if cmdOn and db and db.commandSplits == false then
    out[#out + 1] = "|cffaaaaaa" .. L["No Command meter line: counting procs only."] .. "|r"
  elseif reckOn and db and db.reckSplits == false then
    out[#out + 1] = "|cffaaaaaa" .. L["No Reckoning meter line: counting procs only."] .. "|r"
  end
  return out
end

function UI.Refresh()
  if not frame then return end
  if UI.RefreshHistory then UI.RefreshHistory() end
  UI.RefreshCharges()
  if RC.fight.inCombat then UI.RenderLive() return end
  if not frame.head:GetText() or frame.head:GetText() == "" then frame.head:SetText(L["Light be with you"]) end
  frame.lines:SetText(table.concat(UI.Lines(), "\n"))
  local f, s = RC.lastFight, RC.SessionStats() or {}
  local share, label
  if RC.Mode() == "reckoning" then
    label = L["Reckoning share"]; if f then share = f.reckShare else share = s.reckShare end
  else
    label = L["Command share"]; if f then share = f.cmdShare else share = s.cmdShare end
  end
  frame.bar:SetMinMaxValues(0, 1)
  frame.bar:SetValue(share or 0)
  frame.barText:SetText(label .. " " .. RC.Pct(share))
end

-- Live view (in combat). Counts are plain; damage values may be secret and are only handed to widgets.
function UI.RenderLive()
  if not frame then return end
  local f = RC.fight
  local mode = RC.Mode()
  local parts = {}
  if mode ~= "reckoning" then parts[#parts + 1] = ("%s %s"):format(L["Command"], n(f.command, RC.CanCountCommand())) end
  if mode ~= "command" then parts[#parts + 1] = ("%s +%s, %s %s"):format(L["Reckoning"], n(f.gained, RC.CanCountGains()),
    n(f.spent, RC.CanCountSpent()), L["swings"]) end
  local head = L["Fight"] .. ": " .. table.concat(parts, "  ")
  local src = RC.LiveSource and RC.LiveSource()
  local total = src and src.totalAmount
  local cmdAmount, cmdRows = nil, 0
  if src and type(src.combatSpells) == "table" and not C.IsSecret(src.combatSpells) then
    for _, sp in ipairs(src.combatSpells) do
      local id = sp.spellID
      if not C.IsSecret(id) and RC.COMMAND_METER[id] then cmdRows = cmdRows + 1; cmdAmount = sp.totalAmount end
    end
  end
  if total ~= nil and AbbreviateNumbers and mode ~= "reckoning" and cmdRows == 1 then
    frame.lines:SetFormattedText("%s\n%s: %s   %s: %s", head, L["Command"], AbbreviateNumbers(cmdAmount), L["You"], AbbreviateNumbers(total))
    frame.bar:SetMinMaxValues(0, total)
    frame.bar:SetValue(cmdAmount)
    frame.barText:SetText(L["Command share (live)"])
  elseif total ~= nil and AbbreviateNumbers then
    frame.lines:SetFormattedText("%s\n%s: %s\n%s", head, L["You"], AbbreviateNumbers(total), L["Share after combat"])
  else
    frame.lines:SetText(head)
  end
end

UI.MIN_W, UI.MIN_H, UI.MAX_W, UI.MAX_H = MIN_W, MIN_H, MAX_W, MAX_H

-- ---------- slash command (names live in ns.SLASH, top of ReckoningCheckoning.lua) ----------

-- Separate, read-only history window. Existing chat history and saved rows are unchanged.
local historyWindow
function UI.RefreshHistory()
  if not historyWindow or not historyWindow:IsShown() then return end
  local history = db and db.history or {}
  local isReck = RC.Mode() == "reckoning"
  local metric = isReck and "Reckoning" or "Command"
  local key = isReck and "reck" or "cmd"
  historyWindow.title:SetText("Reckoning Checkoning - " .. metric)
  historyWindow.note:SetText(("%d stored fights | newest 10 | ? = unknown"):format(#history))
  local accent = RC.theme and RC.theme.accent or { 1, 0.82, 0.4 }
  historyWindow:SetBackdropBorderColor(unpack(RC.theme and RC.theme.frame or accent))
  for i, row in ipairs(historyWindow.rows) do
    local h = history[#history - i + 1]
    row:SetShown(h ~= nil)
    if h then
      row.when:SetText(date("%d %b %H:%M", h.at) .. " | " .. math.floor(h.duration or 0) .. "s")
      row.detail:SetText(("Command %s / gained %s / swings %s"):format(tostring(h.command or "?"), tostring(h.gained or "?"), tostring(h.spent or "?")))
      local damage, total = h[key], h.total
      local share = type(damage) == "number" and type(total) == "number" and total > 0 and damage / total or nil
      row.bar:SetStatusBarColor(unpack(accent))
      row.bar:SetValue(share and math.max(0, math.min(1, share)) or 0)
      row.value:SetText(RC.Short(damage) .. " / " .. RC.Short(total) .. " (" .. RC.Pct(share) .. ")")
    end
  end
end

function UI.ShowHistory()
  if not frame or C.InCombat() then return end
  if not historyWindow then
    local w = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    historyWindow = w
    w:SetSize(400, 422); w:SetPoint("CENTER"); w:SetFrameStrata("DIALOG")
    w:SetClampedToScreen(true); w:EnableMouse(true); w:SetMovable(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) if not C.InCombat() then self:StartMoving() end end)
    w:SetScript("OnDragStop", w.StopMovingOrSizing)
    w:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
      insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    w:SetBackdropColor(0.07, 0.06, 0.05, 0.96)
    w.title = fs(w, "GameFontNormalLarge"); w.title:SetPoint("TOPLEFT", 12, -12)
    w.note = fs(w); w.note:SetPoint("TOPLEFT", 12, -34)
    local close = CreateFrame("Button", nil, w, "UIPanelButtonTemplate")
    close:SetSize(60, 20); close:SetPoint("TOPRIGHT", -8, -8); close:SetText("Close")
    close:SetScript("OnClick", function() w:Hide() end)
    w.rows = {}
    for i = 1, 10 do
      local row = CreateFrame("Frame", nil, w)
      row:SetSize(376, 34); row:SetPoint("TOPLEFT", 12, -54 - (i - 1) * 35)
      row.when = fs(row); row.when:SetPoint("TOPLEFT", 0, 0)
      row.value = fs(row); row.value:SetPoint("TOPRIGHT", 0, 0); row.value:SetJustifyH("RIGHT")
      row.detail = fs(row); row.detail:SetPoint("TOPLEFT", 0, -12)
      row.bar = CreateFrame("StatusBar", nil, row)
      row.bar:SetPoint("BOTTOMLEFT", 0, 0); row.bar:SetPoint("BOTTOMRIGHT", 0, 0); row.bar:SetHeight(6)
      row.bar:SetStatusBarTexture(BAR); row.bar:SetMinMaxValues(0, 1)
      local back = row.bar:CreateTexture(nil, "BACKGROUND")
      back:SetAllPoints(); back:SetColorTexture(0, 0, 0, 0.55)
      w.rows[i] = row
    end
  end
  historyWindow:Show()
  UI.RefreshHistory()
end

function UI.HistoryFrame() return historyWindow end

local function help()
  Core.Print("/reck historyui - graphical fight history")
  local c = ns.SLASH[1]
  Core.Print(c .. " show | hide | lock | unlock | resetpos | scale 0.5-2 | size <w> <h> | reset | test")
  Core.Print(c .. " mode auto|reckoning|command|both  |  sound big|every|record|off  |  soundfile theme|chime|bell|holy")
  Core.Print(c .. " fade | compact | clickthrough | menu")
  Core.Print(c .. " meter (last fight's damage-meter lines) | theme | debug | report")
end

for i, cmd in ipairs(ns.SLASH) do _G["SLASH_KENNYRECKONINGCHECKONING" .. i] = cmd end
SlashCmdList.KENNYRECKONINGCHECKONING = function(msg)
  if not (db and frame) then return end
  local cmd, a, b = (msg or ""):lower():match("^(%S*)%s*(%S*)%s*(%S*)")
  if cmd == "show" then
    settings.shown = true
    if not RC.ClassMatches() then Core.Print(L["this box only shows on a Paladin."]) end
    UI.UpdateVisibility(); UI.Refresh()
  elseif cmd == "hide" then settings.shown = false; UI.UpdateVisibility()
  elseif cmd == "lock" then settings.locked = true; UI.UpdateLock(); Core.Print(L["frame locked."])
  elseif cmd == "unlock" then settings.locked = false; UI.UpdateLock(); Core.Print(L["frame unlocked."])
  elseif cmd == "fade" then settings.fade = not settings.fade; UI.UpdateAlpha()
  elseif cmd == "compact" then settings.compact = not settings.compact; UI.ApplyLayout(); UI.Refresh()
  elseif cmd == "clickthrough" then settings.clickThrough = not settings.clickThrough; UI.UpdateLock()
    if settings.clickThrough then Core.Print("Click-through when locked; /reck unlock restores mouse input.") end
  elseif cmd == "menu" then UI.OpenMenu(frame)
  elseif cmd == "resetpos" then
    db.point = nil; settings.width, settings.height, settings.scale = RC.DEFAULTS.width, RC.DEFAULTS.height, 1
    UI.ApplyLayout(); UI.Place(); Core.Print(L["frame moved back to its default spot and size."])
  elseif cmd == "scale" and tonumber(a) then
    settings.scale = math.max(0.5, math.min(2, tonumber(a))); UI.ApplyLayout()
  elseif cmd == "size" and tonumber(a) and tonumber(b) then
    settings.width = math.max(MIN_W, math.min(MAX_W, math.floor(tonumber(a))))
    settings.height = math.max(MIN_H, math.min(MAX_H, math.floor(tonumber(b))))
    UI.ApplyLayout()
  elseif cmd == "reset" then RC.ResetSession(); Core.Print(L["session reset."])
  elseif cmd == "mode" and RC.MODES[a] then settings.mode = a; frame.head:SetText(""); UI.Refresh(); Core.Print(L["mode:"] .. " " .. a)
  elseif cmd == "sound" and RC.SOUND_MODES[a] then settings.sound = a; Core.Print(L["chime:"] .. " " .. a)
  elseif cmd == "soundfile" and (a == "theme" or RC.SOUNDS[a]) then settings.soundFile = a; RC.Chime()
  elseif cmd == "test" then
    if C.InCombat() then Core.Print(L["not in combat."]) return end
    UI.OnCommand(); RC.Chime()
  elseif cmd == "theme" then
    local th = RC.UpdateTheme()
    Core.Print(L["theme"] .. ": " .. tostring(th.tree or L["class default"]) .. " (" .. RC.Mode() .. ")")
  elseif cmd == "meter" then
    if C.InCombat() then Core.Print(L["not in combat."]) return end
    local r, why = RC.ReadMeter()
    if not r then Core.Print(L["no readable meter data"] .. " (" .. tostring(why) .. ")") return end
    Core.Print(("%s %s"):format(L["your damage:"], RC.Short(r.total)))
    for i = 1, math.min(8, #r.rows) do
      local row = r.rows[i]
      local name = C_Spell and C_Spell.GetSpellName and C.Safe(C_Spell.GetSpellName(row.spellID)) or "?"
      local tag = RC.COMMAND_METER[row.spellID] and "  <- Seal of Command" or (RC.RECK_METER[row.spellID] and "  <- Reckoning" or "")
      Core.Print(("  %d  %s  %s%s"):format(row.spellID, tostring(name), RC.Short(row.amount), tag))
    end
  elseif cmd == "historyui" then UI.ShowHistory()
  elseif cmd == "history" then
    Core.Print("Recent fights: observed values only; unknown values are ?.")
    for _, line in ipairs(RC.HistoryLines()) do Core.Print(line) end
  elseif cmd == "debug" then Core.PrintDebug()
  elseif cmd == "report" then if C.InCombat() then Core.Print(L["not in combat."]) else Core.ShowReport(RC.StateLines()) end
  else help() end
end

-- Match the other class trackers' out-of-combat quick options without changing the theme.
function UI.OpenMenu(owner)
  if not frame or C.InCombat() or not (MenuUtil and MenuUtil.CreateContextMenu) then return false end
  return Core.SafeCall("menu", MenuUtil.CreateContextMenu, owner or frame, function(_, root)
    root:CreateTitle("Reckoning Checkoning")
    local run = SlashCmdList.KENNYRECKONINGCHECKONING
    local function act(msg) return function() if not C.InCombat() then run(msg) end end end
    local mode = root:CreateButton("Display mode")
    for _, m in ipairs({ "auto", "reckoning", "command", "both" }) do
      mode:CreateRadio(m, function() return settings.mode == m end, act("mode " .. m))
    end
    local sound = root:CreateButton("Sound")
    for _, m in ipairs({ "big", "every", "record", "off" }) do
      sound:CreateRadio(m, function() return settings.sound == m end, act("sound " .. m))
    end
    root:CreateCheckbox("Idle fade", function() return settings.fade end, act("fade"))
    root:CreateCheckbox("Compact mode", function() return settings.compact end, act("compact"))
    root:CreateCheckbox("Locked", function() return settings.locked end, function() if not C.InCombat() then run(settings.locked and "unlock" or "lock") end end)
    root:CreateCheckbox("Click-through when locked", function() return settings.clickThrough end, act("clickthrough"))
    root:CreateDivider()
    root:CreateButton("Fight history", act("historyui"))
    root:CreateButton("Test preview", act("test"))
    root:CreateButton("Reset session", act("reset"))
    root:CreateButton("Reset position", act("resetpos"))
  end)
end
