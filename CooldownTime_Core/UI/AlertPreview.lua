-- Vorschau eines Alarms in einem festen Feld der Einstellungen (Seiten "Alarme" und "Alarm-Editor", builder.SetSidePanel):
-- derselbe Weg wie der echte Alarm (Effects.Build), je Alarm ein Bausatz; der Leuchtrand zeigt nur eine kleine Randprobe
-- im Kasten. Gezeichnet wird auf Anforderung (Draw), kein Polling.
CooldownTimeCore.Define("UI/AlertPreview", function(_, ns)
local L = ns.L
local Rules, Config, Effects = ns.AuraRules, ns.RuleConfig, ns.AlertEffects

local AlertPreview = {}
ns.AlertPreview = AlertPreview

AlertPreview.WIDTH = 200  -- Breite des Felds; Kasten quadratisch
local EDGE_SCALE = 0.22  -- Randprobe: Leuchtrand des Bildschirms auf den Kasten verkleinert
local FIT = 100  -- größte Symbolgröße, die samt Leuchten (Faktor 1,7) noch in den Kasten passt
local BACKDROP = { 0, 0, 0, 0.45 }

-- Titel, Kasten und Zeile "Echte Größe" in frame anlegen; Rückgabe: Vorschau-Objekt mit title, Kit(rule), Draw(rule)
function AlertPreview.New(frame)
  local preview = { kits = {} }
  preview.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  preview.title:SetPoint("TOPLEFT")
  local box = CreateFrame("Frame", nil, frame)
  box:SetPoint("TOPLEFT", preview.title, "BOTTOMLEFT", 0, -ns.Widgets.GROUP_GAP)
  box:SetPoint("TOPRIGHT", preview.title, "BOTTOMRIGHT", 0, -ns.Widgets.GROUP_GAP)
  box:SetHeight(AlertPreview.WIDTH)
  local background = box:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  background:SetColorTexture(unpack(BACKDROP))
  local sizeText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sizeText:SetPoint("TOP", box, "BOTTOM", 0, -ns.Widgets.LINE_GAP)
  sizeText:SetWidth(AlertPreview.WIDTH)

  function preview.Kit(rule)
    -- Warn-Aussehen wird beim Bauen festgelegt, daher je Bedingung ein eigenes Kit
    local warning = Rules.Warns(rule)
    local cacheKey = warning and rule.id .. ":missing" or rule.id
    local kit = preview.kits[cacheKey]
    if not kit then
      kit = Effects.Build(box, rule, { anchor = box, edgeParent = box, edgeAnchor = box,
        edgeWidth = Effects.EDGE_WIDTH * EDGE_SCALE, warning = warning })
      Effects.SetIcon(kit, ns.AuraAlerts.RuleIcon(rule))
      preview.kits[cacheKey] = kit
    end
    return kit
  end

  -- Alarm rule (nil = leer) neu zeichnen; liest nur die Datenbank (Config.Set schreibt sie sofort, auch beim verzögerten Anwenden)
  function preview.Draw(rule)
    for _, kit in pairs(preview.kits) do Effects.SetShown(kit, false) end
    sizeText:SetText("")
    if not rule then return end
    local kit = preview.Kit(rule)
    Effects.Resize(kit, box, 0)
    -- größere Symbole als der Kasten (samt Leuchten) werden verkleinert gezeigt, die echte Größe steht darunter
    local size = Effects.IconSize()
    local scale = math.min(1, FIT / size)
    if kit.icon then kit.icon:SetScale(scale) end
    if scale < 1 then sizeText:SetText(L.CT_PREVIEW_REAL_SIZE:format(size)) end
    Effects.Recolor(kit, Config.Color(rule))
    if kit.glow then kit.glow:SetShown(Rules.GlowOn(rule)) end
    Effects.SetShown(kit, true, Rules.EdgeOn(rule))
    Effects.SetText(kit, ns.AlertConditions.Text(rule, ns.AlertConditions.Sample(rule)))
  end
  return preview
end
end)
