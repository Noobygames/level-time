-- Boss- und Trash-Mechaniken im Einheiten-Tooltip (LT-10/LT-11, Einstellung tooltipMechanics im Reiter "Komfort",
-- Standard an; nur mit ns.Mechanics, also Classic Era und Forever): Gegner, deren NPC-ID in den Guide-Daten
-- (Assist/InstanceData/mechanics.lua) steht, bekommen bis zu MAX_LINES Zeilen "Symbol Typ: Text". Typ in eigener Farbe,
-- Symbol = bekanntes Spielersymbol des Typs (TYPE_SPELLS, z.B. Magiebannung für "Bannen"), nicht das Symbol des
-- Gegnerzaubers: das sagt, was zu tun ist. Unbekannter Typ: Zaubersymbol der Mechanik, sonst das Fragezeichen.
-- Gilt überall, wo der NPC auftaucht
-- (reine Tabellen-Abfrage per NPC-ID). Angehängt von Assist/Tooltip.lua.
-- NPC-ID aus UnitGUID; ist die GUID geheim (Forever in Instanzen möglich), fehlen die Zeilen (Debug-Check
-- LT10.mechanics.mouseover).
-- Text: deDE-Clients den deutschen, alle anderen den englischen (frFR/esES haben keine eigenen Guide-Texte).
-- Forever (LT-56): die Daten enthalten nur Zeilen dieses Flavors; ist eine gezeigte Zeile nur aus Classic übernommen
-- (ohne Kennung, keine Forever-Quelle bestätigt sie), trägt sie ein Sternchen und es folgt die Hinweiszeile
-- (Lib/UnverifiedHint.lua, wie bei der Bossbeute). Text deutsch nur bei Addon-Sprache deDE, sonst englisch.
local _, ns = ...
local L = ns.L

ns.RegisterDefaults({
  settings = {
    tooltipMechanics = true,
  },
})

local MechanicTips = {}
ns.MechanicTips = MechanicTips

MechanicTips.MAX_LINES = 3
local SPELL_ID, KIND, TEXT_DE, TEXT_EN, TAG = 1, 2, 3, 4, 5
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local TEXT_COLOR = ns.Theme.COLORS.textSecondary

-- Farbe je Typ (Typen wie in tools/mechanics); dispel/tank/adds sind bewusst feste Kategoriefarben ohne Theme-Gegenstück
MechanicTips.COLORS = {
  avoid = ns.Theme.COLORS.warning,
  interrupt = ns.Theme.COLORS.info,
  dispel = { 0.75, 0.5, 1 },
  tank = { 0.8, 0.65, 0.45 },
  survive = ns.Theme.COLORS.bad,
  adds = { 1, 0.85, 0.2 },
  positioning = ns.Theme.COLORS.good,
}

-- Typ -> Spieler-Zauber, dessen Symbol in WoW schon diese Bedeutung trägt (in allen Flavors vorhanden)
local TYPE_SPELLS = {
  dispel = 527,       -- Magiebannung
  interrupt = 1766,   -- Tritt
  tank = 71,          -- Verteidigungshaltung
  avoid = 2983,       -- Sprinten
  survive = 17,       -- Machtwort: Schild
  adds = 845,         -- Spalten (mehrere Gegner)
  positioning = 1494, -- Wildtiere aufspüren (Fußspuren)
}

-- Anzeigereihenfolge der Typen im Dungeon Guide und die Rolle, die ihn braucht (kein Eintrag = gilt für alle Rollen)
MechanicTips.ORDER = { "tank", "survive", "interrupt", "dispel", "avoid", "adds", "positioning" }
MechanicTips.ROLE = { tank = "tank", survive = "healer", dispel = "healer", interrupt = "damage", adds = "damage" }

function MechanicTips.IsAvailable()
  return ns.Mechanics ~= nil
end

-- Mechaniken einer NPC-ID (nicht verändern), nil ohne Eintrag
function MechanicTips.ForNpc(npcID)
  return ns.Mechanics and npcID and ns.Mechanics[npcID]
end

function MechanicTips.NpcOf(unit)
  return ns.QuestBlocklist.NpcId(UnitGUID(unit))
end

-- Tooltip-Text einer Mechanik: "|T...|t Typ: Text", Typ farbig; linkSpell: erster markierter Name wird Zauber-Link
-- (nur wo Links überfahrbar sind, z.B. Dungeon Guide; die Zeile hat genau eine Zauber-ID)
function MechanicTips.LineText(mechanic, linkSpell)
  local color = MechanicTips.COLORS[mechanic[KIND]] or TEXT_COLOR
  local spellID = TYPE_SPELLS[mechanic[KIND]] or (mechanic[SPELL_ID] > 0 and mechanic[SPELL_ID])
  local icon = spellID and ns.Widgets.SpellTexture(spellID) or FALLBACK_ICON
  local text = ns.Language() == "deDE" and mechanic[TEXT_DE] or mechanic[TEXT_EN]
  local link, linkName = linkSpell and mechanic[SPELL_ID] > 0 and "spell:" .. mechanic[SPELL_ID] or nil, nil
  if link then
    -- Linktext = Zaubername des Clients: die Guide-Texte nennen Zauber teils anders als der Tooltip (LT-415)
    local name = C_Spell.GetSpellName(mechanic[SPELL_ID])
    if type(name) == "string" and not ns.IsSecret(name) and name ~= "" then linkName = name end
  end
  text = ns.Format.Highlight(text, link, linkName)
  return string.format("|T%s:0|t |cff%02x%02x%02x%s:|r %s", icon, math.floor(color[1] * 255),
    math.floor(color[2] * 255), math.floor(color[3] * 255), L["MECHANIC_" .. mechanic[KIND]:upper()], text)
end

-- Teile einer Mechanik für Listenzeilen (Dungeon Guide): Typ, Zauber-ID (0 = keiner), Zaubersymbol (sonst Typsymbol),
-- Text der Addon-Sprache und ob die Zeile für Forever unbestätigt ist
function MechanicTips.Parts(mechanic)
  local kind, spellID = mechanic[KIND], mechanic[SPELL_ID]
  local icon = spellID > 0 and ns.Widgets.SpellTexture(spellID)
    or TYPE_SPELLS[kind] and ns.Widgets.SpellTexture(TYPE_SPELLS[kind]) or FALLBACK_ICON
  local text = ns.Language() == "deDE" and mechanic[TEXT_DE] or mechanic[TEXT_EN]
  return kind, spellID, icon, text, ns.Client.IsForever() and mechanic[TAG] == nil
end

-- Chat-Text einer Mechanik (Teilen aus dem Dungeon Guide): "Typ: Text" ohne Symbol und Farbe; der markierte Name wird
-- der Zauber-Link des Clients (im Chat nur gültige Links), ohne Link bleibt der Name als Text
function MechanicTips.ChatText(mechanic)
  local text = ns.Language() == "deDE" and mechanic[TEXT_DE] or mechanic[TEXT_EN]
  local link = mechanic[SPELL_ID] > 0 and C_Spell.GetSpellLink and C_Spell.GetSpellLink(mechanic[SPELL_ID]) or nil
  if type(link) == "string" and not ns.IsSecret(link) and link ~= "" then
    text = text:gsub("%*%*.-%*%*", (link:gsub("%%", "%%%%")), 1)
  end
  return L["MECHANIC_" .. mechanic[KIND]:upper()] .. ": " .. ns.Format.StripHighlight(text)
end

-- Zeilentexte der ersten maxLines Mechaniken (ohne maxLines alle) und ob eine davon für Forever unbestätigt ist
-- (ohne Kennung, nur im Forever-Client; solche Zeilen tragen das Sternchen). Auch für den Dungeon Guide (linkSpells).
function MechanicTips.Lines(mechanics, maxLines, linkSpells)
  local forever, unverified, lines = ns.Client.IsForever(), false, {}
  for index = 1, math.min(#mechanics, maxLines or #mechanics) do
    local text = MechanicTips.LineText(mechanics[index], linkSpells)
    if forever and mechanics[index][TAG] == nil then
      text = text .. " " .. ns.UnverifiedHint.Mark()
      unverified = true
    end
    lines[index] = text
  end
  return lines, unverified
end

function MechanicTips.AddUnitLines(tooltip, unit)
  local npcID = MechanicTips.NpcOf(unit)
  local mechanics = MechanicTips.ForNpc(npcID)
  -- Spieler (npcID nil) nicht loggen; sonst nur bei Änderung (Tooltip-Refresh alle 0,2 s)
  if npcID then ns.DebugOnChange("mechanics", "mechanicsTooltip", "unit tooltip npc %s: %s lines", npcID, mechanics and #mechanics or 0) end
  if not mechanics then return end
  local lines, unverified = MechanicTips.Lines(mechanics, MechanicTips.MAX_LINES)
  for _, text in ipairs(lines) do
    tooltip:AddLine(text, TEXT_COLOR[1], TEXT_COLOR[2], TEXT_COLOR[3], true)
  end
  if unverified then ns.UnverifiedHint.AddLine(tooltip) end
end
