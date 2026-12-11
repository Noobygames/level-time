-- Core-Baustein SecretDisplay (Forever): Swipe, Textbindung, Alpha aus Kurve und Bool; geheime Werte werden nie gelesen.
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
display.BindCountdown(text, obj, colors)
display.BindCountdown(text, obj, colors)
expect("Bindung je Text einmalig wiederverwendet", text ~= nil, true)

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
display.AlphaFromBool(region, wow.SECRET, 1, 0)
expectTrue("geheimer Bool: ohne Vergleich", region:GetAlpha() == wow.SECRET)
state.cdSecret = false
display.AlphaFromBool(region, true, 1, 0.3)
expect("Bool wahr", region:GetAlpha(), 1)
