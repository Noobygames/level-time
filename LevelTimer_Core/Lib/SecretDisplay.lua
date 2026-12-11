-- Anzeige mit geheimen Werten (WoW Forever, Retail): Blizzard-Widgets zeichnen Swipe, Balken, Zahl und Alpha aus einem
-- Duration-Objekt (C_DurationUtil), ohne dass Lua je einen Wert liest oder vergleicht. Ein Duration-Objekt wird nur
-- weitergereicht (z. B. C_Spell.GetSpellCooldownDuration); die Zahl in Bindungen und Kurven bleibt geheim.
--   SecretDisplay.Supported()                      Duration- und Kurven-API vorhanden
--   SecretDisplay.BindSwipe(cooldown, obj)         Swipe aus dem Objekt (nil/leer = löschen)
--   SecretDisplay.BindTimerBar(bar, obj, direction) StatusBar füllt sich aus dem Objekt ("remaining" oder "elapsed")
--   SecretDisplay.BindCountdown(fontString, obj, colorCurve) Blizzard schreibt die Restzeit selbst, Farbe aus der Kurve
--   SecretDisplay.AlphaFromCurve(region, obj, curve, total) Alpha = Kurve über Restzeit (total: Gesamtdauer)
--   SecretDisplay.AlphaFromBool(region, bool, on, off)      Alpha aus einem (geheimen) Wahrheitswert
--   SecretDisplay.StepCurve(points), ColorStepCurve(points) Stufenkurven {{x, y}} bzw. {{x, r, g, b}}
-- Ohne Duration-API (Classic Era) liefern die Bindungen false: der Aufrufer fällt auf lesbare Zahlen zurück.
LevelTimerCore.Define("SecretDisplay", function(_, ns)
  local SecretDisplay = {}
  ns.SecretDisplay = SecretDisplay

  local STEP = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step or 1
  local IMMEDIATE = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0
  local DIRECTIONS = {
    elapsed = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.ElapsedTime or 0,
    remaining = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime or 1,
  }
  local REMAINING_PROPERTY = Enum and Enum.DurationTextBindingProperty
    and Enum.DurationTextBindingProperty.RemainingDuration or 0

  local bindings = setmetatable({}, { __mode = "k" })  -- FontString -> Textbindung (eine je Text)

  function SecretDisplay.Supported()
    return C_DurationUtil ~= nil and C_DurationUtil.CreateDurationTextBinding ~= nil
      and C_CurveUtil ~= nil and C_CurveUtil.CreateCurve ~= nil
  end

  function SecretDisplay.BindSwipe(cooldown, obj)
    if not cooldown.SetCooldownFromDurationObject then return false end
    if obj == nil then
      cooldown:Clear()
    else
      cooldown:SetCooldownFromDurationObject(obj, true)  -- true = bei Dauer 0 leeren (GCD-frei: kein Swipe)
    end
    return true
  end

  function SecretDisplay.BindTimerBar(bar, obj, direction)
    if not bar.SetTimerDuration or obj == nil then return false end
    bar:SetTimerDuration(obj, IMMEDIATE, DIRECTIONS[direction or "remaining"])
    return true
  end

  -- colorCurve optional (ColorStepCurve): Farbe nach Restzeit, ebenfalls von Blizzard angewandt
  function SecretDisplay.BindCountdown(fontString, obj, colorCurve)
    if not SecretDisplay.Supported() then return false end
    local binding = bindings[fontString]
    if not binding then
      binding = C_DurationUtil.CreateDurationTextBinding()
      binding:SetFontString(fontString)
      if colorCurve and binding.SetTextColorCurve then binding:SetTextColorCurve(colorCurve, REMAINING_PROPERTY) end
      bindings[fontString] = binding
    end
    if obj == nil then
      binding:Disable()
      fontString:SetText("")
    else
      binding:SetDuration(obj)
      binding:Enable()
    end
    return true
  end

  function SecretDisplay.AlphaFromCurve(region, obj, curve, total)
    if obj == nil or not obj.EvaluateRemainingDuration then return false end
    region:SetAlpha(total and obj:EvaluateTotalDuration(curve) or obj:EvaluateRemainingDuration(curve))
    return true
  end

  function SecretDisplay.AlphaFromBool(region, value, on, off)
    if C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean then
      region:SetAlpha(C_CurveUtil.EvaluateColorValueFromBoolean(value, on, off))
    elseif not ns.IsSecret(value) then
      region:SetAlpha(value and on or off)
    end
  end

  -- points = { { restzeit, wert }, ... }: ab jeder Restzeit gilt der Wert bis zur nächsten Stufe
  function SecretDisplay.StepCurve(points)
    if not SecretDisplay.Supported() then return nil end
    local curve = C_CurveUtil.CreateCurve()
    curve:SetType(STEP)
    for _, point in ipairs(points) do curve:AddPoint(point[1], point[2]) end
    return curve
  end

  -- points = { { restzeit, r, g, b }, ... }
  function SecretDisplay.ColorStepCurve(points)
    if not (SecretDisplay.Supported() and C_CurveUtil.CreateColorCurve) then return nil end
    local curve = C_CurveUtil.CreateColorCurve()
    curve:SetType(STEP)
    for _, point in ipairs(points) do curve:AddPoint(point[1], CreateColor(point[2], point[3], point[4], 1)) end
    return curve
  end
end)
