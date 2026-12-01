-- Taschenplätze der Blizzard-Taschenfenster für Markierungen (Assist/BagItemMarks.lua, Assist/BagSetMarks.lua):
-- ContainerFrame1..NUM_CONTAINER_FRAMES (+ ContainerFrameCombinedBags in Forever), Knöpfe über EnumerateValidItems
-- oder <Frame>Item<i>. BagButtons.Register(fn(button, bag, slot)) ruft fn für jeden Knopf sichtbarer Taschen bei
-- BAG_UPDATE_DELAYED, Apply und OnShow eines Taschenfensters; weitere Anlässe rufen BagButtons.Refresh.
-- Fremde Taschen-Addons ersetzen die Frames: dann nichts zu tun.
local _, ns = ...

local BagButtons = {}
ns.BagButtons = BagButtons

local DEFAULT_FRAME_COUNT = 13
local COMBINED_FRAME = "ContainerFrameCombinedBags"

local updaters = {}
local hooked = {}  -- [Taschenfenster] = true

function BagButtons.Register(fn)
  updaters[#updaters + 1] = fn
end

local function buttonsOf(frame)
  if frame.EnumerateValidItems then
    local list = {}
    for _, button in frame:EnumerateValidItems() do list[#list + 1] = button end
    return list
  end
  local list, name = {}, frame:GetName()
  for i = 1, (frame.size or 0) do list[#list + 1] = _G[name .. "Item" .. i] end
  return list
end

local function updateFrame(frame)
  for _, button in ipairs(buttonsOf(frame)) do
    local bag = button.GetBagID and button:GetBagID() or frame:GetID()
    local slot = button.GetID and button:GetID()
    for _, fn in ipairs(updaters) do ns.SafeCall(fn, button, bag, slot) end
  end
end

local function forEachFrame(fn)
  for i = 1, NUM_CONTAINER_FRAMES or DEFAULT_FRAME_COUNT do
    local frame = _G["ContainerFrame" .. i]
    if frame then fn(frame) end
  end
  if _G[COMBINED_FRAME] then fn(_G[COMBINED_FRAME]) end
end

function BagButtons.Refresh()
  if not ns.db then return end
  forEachFrame(function(frame)
    if not hooked[frame] and frame.HookScript then
      hooked[frame] = true
      frame:HookScript("OnShow", function(self) ns.SafeCall(updateFrame, self) end)
    end
    if frame:IsShown() then updateFrame(frame) end
  end)
end

-- Kleine Textur je Knopf und Zweck (key), einmal angelegt; setup(texture, button) setzt Bild, Größe und Ecke
local overlays = setmetatable({}, { __mode = "k" })  -- [Knopf] = { [key] = Textur }

function BagButtons.Overlay(button, key, setup)
  overlays[button] = overlays[button] or {}
  local texture = overlays[button][key]
  if not texture then
    texture = button:CreateTexture(nil, "OVERLAY")
    setup(texture, button)
    overlays[button][key] = texture
  end
  return texture
end

-- Vorhandene Textur ohne Anlegen (nil, wenn der Knopf nie markiert war)
function BagButtons.ExistingOverlay(button, key)
  return overlays[button] and overlays[button][key]
end

ns.RegisterEvent("BAG_UPDATE_DELAYED", BagButtons.Refresh)
ns.RegisterApply(BagButtons.Refresh)
