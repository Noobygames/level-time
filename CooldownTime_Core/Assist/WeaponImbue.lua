-- Waffen-Verzauberung der Haupthand (Schamanen-Waffen, Gifte): trägt sie eine zeitweilige Verzauberung?
-- Forever: nur C_Item.GetWeaponEnchantInfo(Enum.WeaponSlot.MainHand) (Liste von WeaponEnchantInfo); das globale
-- GetWeaponEnchantInfo liegt dort in Blizzard_Deprecated und lädt nur mit CVar. Era/Retail: globales Mehrfach-Return.
-- shortcut: Kopie aus Level Times Assist/ClassBuffs.lua (mit beiden Addons erinnern beide an die Verzauberung); gemeinsamer
--   Baustein in LevelTimer_Core, wenn ein drittes Modul sie braucht.
-- shortcut: nur die Haupthand; die Nebenhand (Schamanen mit Zwei Waffen) folgt, wenn der Spieltest die Rückgabe bestätigt.
CooldownTimeCore.Define("Assist/WeaponImbue", function(_, ns)

local WeaponImbue = {}
ns.WeaponImbue = WeaponImbue

local MAIN_HAND_SLOT = 16

local MS_PER_SECOND = 1000
local function seconds(milliseconds)  -- nil, wenn nicht lesbar
  if type(milliseconds) ~= "number" or ns.IsSecret(milliseconds) then return nil end
  return milliseconds / MS_PER_SECOND
end

-- Verzaubert (true/false oder nil, wenn nicht lesbar) und Restzeit in Sekunden (nur wenn lesbar)
local function mainHandEnchanted()
  if C_Item and C_Item.GetWeaponEnchantInfo and Enum and Enum.WeaponSlot then
    local enchants = C_Item.GetWeaponEnchantInfo(Enum.WeaponSlot.MainHand)
    if ns.IsSecret(enchants) or type(enchants) ~= "table" then return nil end
    for _, enchant in pairs(enchants) do  -- wie Blizzard_BuffFrame (pairs); timeLeft in ms (BuffFrame.lua:774)
      if ns.IsSecret(enchant.hasEnchant) then return nil end
      if enchant.hasEnchant then return true, seconds(enchant.timeLeft) end
    end
    return false
  end
  if not GetWeaponEnchantInfo then return nil end
  local hasMainHand, expiration = GetWeaponEnchantInfo()  -- Era: Restzeit der Haupthand in ms an zweiter Stelle
  if ns.IsSecret(hasMainHand) then return nil end
  local enchanted = hasMainHand == true or hasMainHand == 1
  return enchanted, enchanted and seconds(expiration) or nil
end

-- true = verzaubert, false = Waffe ohne Verzauberung, nil = nicht lesbar oder keine Waffe in der Haupthand;
-- zweiter Wert: Restzeit der Verzauberung in Sekunden (falls lesbar)
function WeaponImbue.MainHand()
  local itemID = GetInventoryItemID and GetInventoryItemID("player", MAIN_HAND_SLOT)
  if ns.IsSecret(itemID) or not itemID then return nil end
  return mainHandEnchanted()
end
end)
