-- Core-Baustein SecretDisplay (Forever): Swipe, Textbindung, Alpha aus Kurve; geheime Werte werden nie gelesen.
local display = cooldownTime.SecretDisplay
local state = wow.state

wow.login({ class = "SHAMAN" })
expectTrue("Duration-API vorhanden", display.Supported())

local obj = C_DurationUtil.CreateDuration()
local cooldown = CreateFrame("Cooldown", nil, UIParent)
expectTrue("Swipe gebunden", display.BindSwipe(cooldown, obj))
expect("Swipe zeigt das Objekt", cooldown._cdObject, obj)
display.BindSwipe(cooldown, nil)
expect("nil leert den Swipe", rawget(cooldown, "_cdObject"), nil)

local text = UIParent:CreateFontString()
local colors = display.ColorStepCurve({ { 0, 1, 0, 0 }, { 5, 1, 1, 1 } })
local bindings, createBinding = {}, C_DurationUtil.CreateDurationTextBinding
C_DurationUtil.CreateDurationTextBinding = function()
  bindings[#bindings + 1] = createBinding()
  return bindings[#bindings]
end
expectTrue("Countdown gebunden", display.BindCountdown(text, obj, colors))
local later = C_DurationUtil.CreateDuration()
display.BindCountdown(text, later, colors)
expect("Bindung je Text einmalig wiederverwendet", #bindings, 1)
expect("Bindung schreibt in den Text", bindings[1]._fontString, text)
expect("Bindung zeigt das neue Objekt", bindings[1]._duration, later)
expect("Bindung mit Farbkurve", bindings[1]._colorCurve, colors)
expect("Bindung läuft", bindings[1]._enabled, true)
text:SetText("5")
display.BindCountdown(text, nil)
expect("ohne Objekt: Bindung aus", bindings[1]._enabled, false)
expect("ohne Objekt: Text leer", text:GetText(), "")
C_DurationUtil.CreateDurationTextBinding = createBinding

-- Alpha aus Kurve: lesbar und geheim
local region = CreateFrame("Frame", nil, UIParent)
local curve = display.StepCurve({ { 0, 0 }, { 0.05, 1 } })
local running = C_DurationUtil.CreateDuration()
running._remaining = 3
display.AlphaFromCurve(region, running, curve)
expect("laufende Abklingzeit: Alpha 1", region:GetAlpha(), 1)
display.AlphaFromCurve(region, obj, curve)
expect("bereit: Alpha 0", region:GetAlpha(), 0)
state.cdSecret = true
display.AlphaFromCurve(region, running, curve)
expectTrue("geheim: Alpha ungelesen gesetzt", region:GetAlpha() == wow.SECRET)
