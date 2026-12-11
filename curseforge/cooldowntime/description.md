# Cooldown Time: cooldown and buff bars with class presets

Cooldown Time puts the cooldowns, buffs and debuffs that matter for your class into small icon bars, with a colored countdown on every icon. It is made for WoW Forever and also runs on Retail. You do not build anything from scratch: the addon starts with a ready selection for your class, and you only untick what you do not want or add what is missing. It speaks English, German, French and Spanish, and `/ct` opens the settings.

## Cooldown bar

Shows your spells, items and charges with a swipe and a countdown. The global cooldown is filtered out, so the bar does not flicker on every cast. The countdown turns yellow and then red as the time runs low. Outside combat a ready spell gets a golden glow and the bar is sorted by time left.

## Buff and debuff bar

Shows your own buffs and your own damage-over-time effects on your target, with stack counts and the time left. A buff that is missing stays on the bar as a greyed-out icon, so you notice when it has run out.

## Sounds

Pick a sound per buff for when it starts, when it ends and when it gains a stack. A preview button plays the sound while you choose.

## Ready for your class

Each class comes with a preset: its main cooldowns, buffs and damage-over-time effects, using the spell ranks of WoW Forever. When you learn a higher rank, the bar switches to it. Your own changes are kept.

## Icons and layout

Icons are 32 px by default and can be sized from 24 to 48 px. Move the bars in the layout mode (`/ct edit`). Choose when the bars show (always, only in combat, only with a target) and how opaque they are outside combat. Changes made during combat apply when the fight ends.

## Combat in WoW Forever

In combat, WoW Forever hides cooldown and buff values from addons. Cooldown Time still shows the countdown, swipe and stacks by handing Blizzard's own values to the icons. In combat the bars are display only: no ready glow, no re-sorting, no reminders. The settings window says so as well.

## Works with Level Time

Cooldown Time runs on its own, with its own settings window. If you also use Level Time, its settings get a "Cooldown Time" tab, the bars move in Level Time's layout mode, and you get no second minimap button. Level Time's history then shows, per level, how long your chosen buffs were up and how often you used your cooldowns. Only time that WoW lets addons read is counted, and the history shows a dash when too little was measured.

Cooldown Time needs the small library Level Time Core. The CurseForge app installs it for you.

Found a bug or missing a spell in your class preset? Leave a comment.
