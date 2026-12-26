-- Abklingzeiten wie in Forever/Retail: Duration-Objekte, Kurven, Textbindung und Cooldown-Rahmen (SetCooldown...).
-- state.cdFake[spellID] = { remaining, total, gcd = true, charges = { current, max, remaining, total } }; fehlt der
-- Eintrag, ist der Zauber bereit (Objekt mit Dauer 0). state.cdSecret = true: Kurvenwerte kommen als wow.SECRET zurück.
-- Nur Forever (16001) und Retail; Era behält C_Spell.GetSpellCooldown mit lesbaren Zahlen.
local stub = ...
local state = stub.state
local era = state.interface == 11509

state.cdFake = {}
state.cdSecret = false

local function durationObject(remaining, total)
  local obj = { _remaining = remaining or 0, _total = total or 0 }
  local function evaluate(curve, x)
    if state.cdSecret then return wow.SECRET end
    local value
    for _, point in ipairs(curve.points) do
      if point[1] <= x then value = point[2] end
    end
    return value
  end
  function obj:SetTimeFromStart(start, duration)
    if start == wow.SECRET or duration == wow.SECRET then return end
    self._total = duration
    self._remaining = duration > 0 and math.max(start + duration - GetTime(), 0) or 0
    self._expires = duration > 0 and start + duration or nil
  end
  function obj:EvaluateRemainingDuration(curve)
    -- wie im Spiel: Restzeit zum Zeitpunkt des Aufrufs
    return evaluate(curve, self._expires and math.max(self._expires - GetTime(), 0) or self._remaining)
  end
  function obj:EvaluateTotalDuration(curve) return evaluate(curve, self._total) end
  return obj
end

local function newCurve()
  local curve = { points = {} }
  function curve:SetType(kind) self._type = kind end
  function curve:AddPoint(x, y) table.insert(self.points, { x, y }) end
  return curve
end

if not era then
C_DurationUtil = {
  CreateDuration = function() return durationObject() end,
  CreateDurationTextBinding = function()
    local binding = { _enabled = false }
    function binding:SetFontString(fontString) self._fontString = fontString end
    function binding:SetDuration(obj) self._duration = obj end
    function binding:SetTextColorCurve(curve) self._colorCurve = curve end
    function binding:Enable() self._enabled = true end
    function binding:Disable() self._enabled = false end
    return binding
  end,
}
-- Ergänzt die Kurven aus stub/units.lua (Forever: CreateCurve mit Evaluate für UnitHealthPercent), statt sie zu ersetzen
C_CurveUtil = C_CurveUtil or {}
C_CurveUtil.CreateCurve = C_CurveUtil.CreateCurve or newCurve
C_CurveUtil.CreateColorCurve = newCurve
C_CurveUtil.EvaluateColorValueFromBoolean = function(value, on, off)
  if value == wow.SECRET then return wow.SECRET end
  return value and on or off
end

local function entry(spellID) return state.cdFake[spellID] end

C_Spell.GetSpellCooldownDuration = function(spellID, ignoreGCD)
  local fake = entry(spellID)
  if not fake or (fake.gcd and ignoreGCD) then return durationObject(0, 0) end
  return durationObject(fake.remaining, fake.total)
end
C_Spell.GetSpellChargeDuration = function(spellID)
  local charges = entry(spellID) and entry(spellID).charges
  if charges then return durationObject(charges.remaining, charges.total) end
end
C_Spell.GetSpellCharges = function(spellID)
  local charges = entry(spellID) and entry(spellID).charges
  if charges then
    local secret = state.cdSecret
    return { currentCharges = secret and wow.SECRET or charges.current, maxCharges = secret and wow.SECRET or charges.max,
      cooldownStartTime = GetTime() - (charges.total - charges.remaining), cooldownDuration = charges.total }
  end
end
-- lesbare Zahlen passend zu cdFake; im Kampf (cdSecret) geheim. Ohne cdFake-Eintrag gilt der Stub aus stub/units.lua
-- (state.spellCooldowns, z. B. Berufs-Abklingzeiten)
local baseGetSpellCooldown = C_Spell.GetSpellCooldown
C_Spell.GetSpellCooldown = function(spellID)
  local fake = entry(spellID)
  if not fake and baseGetSpellCooldown then return baseGetSpellCooldown(spellID) end
  local duration = fake and fake.total or 0
  return { startTime = fake and (GetTime() - (duration - fake.remaining)) or 0,
    duration = state.cdSecret and wow.SECRET or duration, isEnabled = true, modRate = 1 }
end
end

-- Cooldown-Rahmen: merkt das Objekt (Forever) oder Start/Dauer (Era-Pfad)
local createPlain = CreateFrame
CreateFrame = function(kind, name, parent, template)
  local frame = createPlain(kind, name, parent, template)
  if kind == "Cooldown" then
    frame.SetCooldownFromDurationObject = function(self, obj) self._cdObject = obj end
    frame.Clear = function(self) self._cdObject, self._cdStart, self._cdDuration = nil, nil, nil end
    frame.SetCooldown = function(self, start, duration) self._cdStart, self._cdDuration = start, duration end
    frame.SetHideCountdownNumbers = function(self, hide)
      -- SecretArguments = "AllowedWhenUntainted": Addons dürfen keinen geheimen Wert übergeben
      if hide == wow.SECRET then error("bad argument #1 to 'SetHideCountdownNumbers' (secret value)") end
      self._hideNumbers = hide == true
    end
    frame.GetHideCountdownNumbers = function(self) return self._hideNumbers == true end
  end
  return frame
end
