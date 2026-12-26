-- Was die Bibliotheken je API-Nummer anbieten (geprüft von library_exports_cooldowntime_test.lua, Anleitung dort).
return {
  -- absent = Namen, die es in einem Client nicht gibt (Schlüssel wie Client.Flavor)
  LevelTimer_Core = { api = 10, absent = { forever = "Client.CombatLogEventInfo" }, names = [[
    ADDON_ID
    AUTO_LANGUAGE
    AddCallback
    ApplySettings
    BattlegroundSettings BattlegroundSettings.AddOptions BattlegroundSettings.BATTLEGROUNDS
      BattlegroundSettings.Get BattlegroundSettings.IsOverridable BattlegroundSettings.KEYS
      BattlegroundSettings.Reset BattlegroundSettings.Set BattlegroundSettings.SetEffective
      BattlegroundSettings.SetKeyProvider BattlegroundSettings.Stored
    ChatFrames
    ChatPatterns ChatPatterns.Compile ChatPatterns.CompileGlobals ChatPatterns.LINK ChatPatterns.Match
      ChatPatterns.MatchAny
    Client Client.CharacterKey Client.CombatLogEventInfo Client.Flavor Client.FullName
      Client.GetInterfaceVersion Client.HasBattlegroundScores Client.HasGuildBank Client.IsBurningCrusade
      Client.IsClassicEra Client.IsForever Client.IsInBattleground Client.IsRetail Client.KnowsSpell
      Client.RealmName Client.SURNAME_SEPARATOR Client.UnitNameAndRealm
    Comm Comm.Frame Comm.InboxSize Comm.Listen Comm.MAX_PARTS Comm.PREFIX Comm.ParseFrame Comm.QueueSize
      Comm.Receive Comm.RegisterCodec Comm.Send Comm.Unlisten
    CommFojji CommFojji.DecodeQueue CommFojji.EncodeQueue CommFojji.PREFIX
    CopyValue
    DISPLAY_NAME
    Debug
    DebugActive
    DebugOnChange
    DefaultLanguage
    Dropdown Dropdown.Close Dropdown.IsOpen Dropdown.Normalize Dropdown.Open Dropdown.SEARCH_MIN_ENTRIES
      Dropdown.State
    EditMode EditMode.AddToolbarCheck EditMode.AnchorFor EditMode.ConfirmResetAll EditMode.Drop EditMode.Enter
      EditMode.GRID_SIZE EditMode.IsActive EditMode.Leave EditMode.NUDGE EditMode.NUDGE_FAST EditMode.Nudge
      EditMode.OnEnter EditMode.OnLeave EditMode.Overlay EditMode.PopupReg EditMode.RectOf
      EditMode.SNAP_DISTANCE EditMode.ShowPopup EditMode.Snap EditMode.Toggle EditMode.WHEEL_STEP
      EditMode.toolbar
    Every
    Export Export.New Export.Show Export.ShowImport Export.ToCsv
    Format Format.ClassName Format.Clock Format.Duration Format.Gold Format.Highlight Format.Integer
      Format.Money Format.NO_VALUE Format.NameWithoutRealm Format.Number Format.PENDING Format.Percent
      Format.PercentPrecise Format.PlainMoney Format.PlainText Format.SPLIT_AHEAD_LOSING
      Format.SPLIT_BEHIND_GAINING Format.SPLIT_EVEN Format.SPLIT_GOLD Format.SignedDuration Format.SignedMoney
      Format.SplitDelta Format.StripHighlight
    FormatDebug
    Frames Frames.ActionsText Frames.All Frames.CanDrag Frames.ClampScale Frames.DEFAULT_SLOTS
      Frames.DefaultOwner Frames.Get Frames.GetPosition Frames.GetScale Frames.GetStoredScale Frames.HasPosition
      Frames.IsDragging Frames.IsPreviewing Frames.MAX_SCALE Frames.MIN_SCALE Frames.PREVIEW_SECONDS
      Frames.Preview Frames.Register Frames.Reset Frames.ResetAll Frames.Restore Frames.SavePosition
      Frames.SetPosition Frames.SetPreview Frames.SetScale Frames.SetStoredScale
    GlobalName
    GroupChat GroupChat.AddonApi GroupChat.GuildChannel GroupChat.IsOwnSender GroupChat.Locked
      GroupChat.MAX_TEXT GroupChat.NewAddonQueue GroupChat.PartyChannel GroupChat.PremadeChannel
      GroupChat.Preview GroupChat.RegisterPrefix GroupChat.Sanitize GroupChat.Send GroupChat.SendWithLinks
      GroupChat.ShouldRetry
    InCombat
    IsProfiling
    IsSecret
    L
    Language
    Migrate Migrate.ApplyDefaults Migrate.Run
    MinimapButton MinimapButton.New
    NewEventGroup
    NowAndNextFrame
    OnLogin
    OnLogout
    OptionsBuilder OptionsBuilder.BUTTON_HEIGHT OptionsBuilder.CHOOSER_TAB_GAP OptionsBuilder.DEFAULT_HOST
      OptionsBuilder.Localized OptionsBuilder.MARGIN OptionsBuilder.New OptionsBuilder.ROW_BUTTON
      OptionsBuilder.Requires OptionsBuilder.TEXT_INPUT_BORDER OptionsBuilder.Toggle OptionsBuilder.WIDTH_FILL
    PopupKey
    Print
    QueueMessage QueueMessage.Build QueueMessage.KeyFor QueueMessage.Parse QueueMessage.Signature
      QueueMessage.TOPIC
    QuickMenu QuickMenu.Close QuickMenu.IsOpen QuickMenu.State QuickMenu.Toggle
    RawSafeCall
    Readable
    RefreshTasks
    RegisterApply
    RegisterDefaults
    RegisterEvent
    RegisterUnitEvent
    RememberSource
    RequestApply
    RunCallbacks
    RunLogin
    SafeCall
    SecretDisplay SecretDisplay.AlphaFromCurve SecretDisplay.BindCountdown SecretDisplay.BindSwipe
      SecretDisplay.ColorStepCurve SecretDisplay.StepCurve SecretDisplay.Supported
    Set
    SetBatch
    SetChatName
    SetDebugRecorder
    SetDeferred
    SetEventScript
    SetProfiler
    SetUpdateScript
    SettingDefault
    SlashCommands SlashCommands.Register
    SourceOf
    SpeaksClientLanguage
    TabStrip TabStrip.New
    TableOrder TableOrder.CompareKeys TableOrder.FilterAndSort TableOrder.NewAppendOnly TableOrder.SortKey
    TableView TableView.BOTTOM_BAR_HEIGHT TableView.Create TableView.HeaderTip
    Theme Theme.ACCENTS Theme.ACCENT_ORDER Theme.Apply Theme.ApplyBackground Theme.ApplyCard Theme.ApplyPanel
      Theme.BACKGROUND_DEFAULT Theme.BORDER_FLAT Theme.BORDER_NONE Theme.BORDER_TOOLTIP Theme.BUILTIN_BARS
      Theme.BarTextureChoices Theme.BarTexturePath Theme.CHROMA Theme.COLORS Theme.ClassColor Theme.ClassHex
      Theme.DEFAULT Theme.Font Theme.FontChoices Theme.FontPath Theme.Hex Theme.MAX_FONT_OFFSET
      Theme.MIN_FONT_OFFSET Theme.MIN_READABLE_SIZES Theme.MinReadableScale Theme.NEUTRAL Theme.ORDER
      Theme.OUTLINE_ORDER Theme.PRESETS Theme.RGB Theme.RegisterCard Theme.RegisterPanel Theme.SetBarTexture
      Theme.SetPixelSize Theme.TOOLTIP_BACKDROP Theme.WHITE_TEXTURE
    UnregisterEvent
    Widgets Widgets.AttachTooltip Widgets.AttachTruncatedTooltip Widgets.BAR_HEIGHTS Widgets.BUTTON_TEXT_PADDING
      Widgets.CARD_PADDING Widgets.CHECKBOX_LABEL_GAP Widgets.CHECKBOX_SIZE Widgets.CLASS_ICONS
      Widgets.CLOSE_BUTTON_SIZE Widgets.COLORS Widgets.ClampOffset Widgets.ConfirmPopup Widgets.CreateButton
      Widgets.CreateCheckbox Widgets.CreateChip Widgets.CreateCloseButton Widgets.CreateHelpIcon
      Widgets.CreateItemIcon Widgets.CreateKpiBar Widgets.CreateLabelValue Widgets.CreateListRow
      Widgets.CreateOutlineBadge Widgets.CreatePanel Widgets.CreateProgressBar Widgets.CreateResizeGrip
      Widgets.CreateScrollArea Widgets.CreateScrollBar Widgets.CreateSectionHeader Widgets.CreateSizeGrip
      Widgets.CreateSlider Widgets.CreateStatusDot Widgets.CreateSwitch Widgets.CreateTab
      Widgets.CreateWindowHeader Widgets.EnableItemLinks Widgets.FitButton Widgets.ForgetText Widgets.GROUP_GAP
      Widgets.HEADER_GAP Widgets.HEADER_HEIGHT Widgets.ICON Widgets.ICON_TEXT_GAP Widgets.LINE_GAP
      Widgets.QUALITY_BORDER Widgets.ROW_COMPACT Widgets.ROW_LIST Widgets.SECTION_GAP
      Widgets.SECTION_HEADER_LARGE_HEIGHT Widgets.SLIDER_MAX_WIDTH Widgets.SWITCH_KNOB_SIZE
      Widgets.SWITCH_TRACK_HEIGHT Widgets.SWITCH_TRACK_WIDTH Widgets.SetButtonText Widgets.SetClassIcon
      Widgets.SetDefaultBackground Widgets.SetIcon Widgets.SetScaleKeepingTopLeft Widgets.SetTextIfChanged
      Widgets.SpellRank Widgets.SpellTexture Widgets.WHITE_TEXTURE Widgets.WINDOW_PAD_X Widgets.WINDOW_PAD_Y
      Widgets.WidestText
    defaults defaults.counters defaults.ranges defaults.settings
    languages
    locales
  ]] },
  CooldownTime_Core = { api = 3, names = [[
    ActionGlow ActionGlow.State ActionGlow.Update
    AlertConditions AlertConditions.FormatTime AlertConditions.Met AlertConditions.Sample AlertConditions.Text
    AlertEditor AlertEditor.Build AlertEditor.PreviewKit AlertEditor.Select AlertEditor.Selected
    AlertEffects AlertEffects.AddSharedMedia AlertEffects.AuraSoundInfo AlertEffects.Build
      AlertEffects.DEFAULT_ICON_SIZE AlertEffects.EDGE_WIDTH AlertEffects.ICON_GAP AlertEffects.IconSize
      AlertEffects.PlayFile AlertEffects.PlaySound AlertEffects.Pulse AlertEffects.Recolor AlertEffects.Resize
      AlertEffects.SOUNDS AlertEffects.SetIcon AlertEffects.SetShown AlertEffects.SetText AlertEffects.SoundFile
    AlertPreview AlertPreview.New AlertPreview.WIDTH
    AttachHost
    AuraAlerts AuraAlerts.CoverState AuraAlerts.CreateContainer AuraAlerts.HolderShown AuraAlerts.IsPreviewing
      AuraAlerts.PREVIEW_SECONDS AuraAlerts.Preview AuraAlerts.RebuildOnAuraChange AuraAlerts.Refresh
      AuraAlerts.RuleIcon AuraAlerts.State AuraAlerts.TogglePreview AuraAlerts.Trace AuraAlerts.Update
    AuraBar AuraBar.ContainerStyle AuraBar.GROUP_GAP AuraBar.Layout AuraBar.Refresh AuraBar.SoundTargets
      AuraBar.State
    AuraRules AuraRules.Available AuraRules.CanWarn AuraRules.DisplayName AuraRules.DisplaySpell
      AuraRules.EdgeOn AuraRules.FindForPlayer AuraRules.ForEachBuff AuraRules.ForPlayer AuraRules.GlowOn
      AuraRules.Icon AuraRules.Ids AuraRules.ImbueResult AuraRules.IsActive AuraRules.IsEnabled
      AuraRules.ItemResult AuraRules.LearnFromSpellBook AuraRules.Matches AuraRules.OwnResult
      AuraRules.Restricted AuraRules.Revision AuraRules.Scan AuraRules.Shown AuraRules.SoundOn AuraRules.Warns
    AuraSounds AuraSounds.AddCustom AuraSounds.CHANNELS AuraSounds.Config AuraSounds.OFF AuraSounds.RemoveCustom
      AuraSounds.STACKS_DEFAULT AuraSounds.STACKS_MAX AuraSounds.STACKS_MIN AuraSounds.Scan AuraSounds.Set
      AuraSounds.State AuraSounds.Sync AuraSounds.Targets
    AuraSprites AuraSprites.Compose AuraSprites.HasShape AuraSprites.IsShape AuraSprites.IsTheme
      AuraSprites.Path AuraSprites.SHAPES AuraSprites.STYLES AuraSprites.StyleCount AuraSprites.THEMES
    AuraStyleData AuraStyleData.maxShape AuraStyleData.mirrored AuraStyleData.pieces
    BarPreview BarPreview.AURAS BarPreview.Build BarPreview.COOLDOWNS BarPreview.Instance BarPreview.New
      BarPreview.Positions BarPreview.RefreshAll BarPreview.SampleTextures BarPreview.State BarPreview.WIDTH
    CT_OPTS CT_OPTS.savedVariables CT_OPTS.slash CT_OPTS.slashId CT_OPTS.tab
    ClassSets ClassSets.Active ClassSets.ClaimedBy ClassSets.ForPlayer ClassSets.Register
    ConditionOptions ConditionOptions.Add ConditionOptions.Fixed
    Conditions Conditions.Apply Conditions.COMBAT Conditions.Get Conditions.Met Conditions.OnChange
      Conditions.PLACES Conditions.Set Conditions.State
    CooldownBar CooldownBar.AddCustom CooldownBar.BuildEntries CooldownBar.Layout CooldownBar.MergeGroups
      CooldownBar.Refresh CooldownBar.RemoveCustom CooldownBar.State
    CooldownSpells CooldownSpells.AllPresets CooldownSpells.Combine CooldownSpells.Dissolve
      CooldownSpells.ForEachSpellBookSpell CooldownSpells.ForPlayer CooldownSpells.GroupIndexOf
      CooldownSpells.Groups CooldownSpells.IsKnown CooldownSpells.IsTracked CooldownSpells.KeyOf
      CooldownSpells.PickedIds CooldownSpells.PickerList CooldownSpells.PresetList CooldownSpells.SetTracked
      CooldownSpells.SpellBook
    IconFrame IconFrame.Build IconFrame.SetMissing IconFrame.SetRing IconFrame.StyleTexts
    MinimapButtonFrame MinimapButtonFrame.CreateFontString MinimapButtonFrame.CreateLine
      MinimapButtonFrame.CreateMaskTexture MinimapButtonFrame.CreateTexture MinimapButtonFrame.GetStringWidth
      MinimapButtonFrame.SetJustifyH MinimapButtonFrame.SetJustifyV MinimapButtonFrame.SetWordWrap
      MinimapButtonFrame._checked MinimapButtonFrame._events MinimapButtonFrame._height
      MinimapButtonFrame._level MinimapButtonFrame._name MinimapButtonFrame._normalTexture
      MinimapButtonFrame._parent MinimapButtonFrame._points MinimapButtonFrame._scale
      MinimapButtonFrame._scripts MinimapButtonFrame._shown MinimapButtonFrame._text MinimapButtonFrame._type
      MinimapButtonFrame._width
    MinimapHidden
    MinimapHiddenDefault
    OptionsPages OptionsPages.Build OptionsPages.FIRST_PAGE OptionsPages.TAB
    PREVIEW_KEY
    PrepBar PrepBar.Missing PrepBar.Refresh PrepBar.Scan PrepBar.ShowToast PrepBar.State
    RuleConfig RuleConfig.COLORS RuleConfig.COLOR_ORDER RuleConfig.CONDITIONS RuleConfig.COUNT_MAX
      RuleConfig.Color RuleConfig.Default RuleConfig.EdgeOn RuleConfig.GLOW_SPELL_NONE RuleConfig.GLOW_TYPES
      RuleConfig.Get RuleConfig.PulseOn RuleConfig.REMAINING_MAX RuleConfig.REMAINING_STEP RuleConfig.Reset
      RuleConfig.ResetAll RuleConfig.STACKS_MAX RuleConfig.STACKS_MIN RuleConfig.Set RuleConfig.SoundFile
      RuleConfig.TEXTS
    SetMinimapHidden
    ShowOptionsPage
    SoundList SoundList.CATEGORIES SoundList.ENTRIES
    StackAuraPreview StackAuraPreview.Build StackAuraPreview.Refresh StackAuraPreview.State
    StackAuras StackAuras.Layout StackAuras.MaxStacks StackAuras.Preview StackAuras.Rules StackAuras.State
      StackAuras.Style StackAuras.Theme StackAuras.Update
    StoreMinimapHidden
    ToggleOptions
    WeaponImbue WeaponImbue.MainHand
    engineLocales engineLocales.deDE engineLocales.enUS engineLocales.esES engineLocales.frFR
  ]] },
}
