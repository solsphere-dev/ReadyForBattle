-- ReadyForBattle/ui_popup.lua
-- Purpose: Popup UI + docked side-panel selector + Apply&Save logic.
-- Styling: gold border + transparent black panels + custom button styling.
-- Layout: narrow main popup (selection moved to side panel).
-- Fix: DO NOT call SetNormalTexture(nil) on UIPanelButtonTemplate (causes "bad argument #2").

local RFB = _G.ReadyForBattle

-- ------------------------------------------------------------
-- Context/state
-- ------------------------------------------------------------
local frame
local sidePanel

local state = {
  selectedLoadoutID = nil,
  selectedLoadoutName = nil,
  selectedGearSetID = nil,
  selectedGearSetName = nil,
}

local context = {
  mode = nil,        -- "dungeon" | "raid"
  ctx = nil,         -- instance context table from core
  instanceID = nil,
  npcID = nil,
}

-- ------------------------------------------------------------
-- Talent loadouts (saved configs)
-- ------------------------------------------------------------
local function GetCurrentSpecID()
  if PlayerUtil and PlayerUtil.GetCurrentSpecID then
    return PlayerUtil.GetCurrentSpecID()
  end
  local specIndex = GetSpecialization and GetSpecialization()
  if not specIndex then return nil end
  if GetSpecializationInfo then
    return select(1, GetSpecializationInfo(specIndex))
  end
  return nil
end

local function GetTalentLoadouts()
  local loadouts = {}
  if not (C_ClassTalents and C_ClassTalents.GetConfigIDsBySpecID) then
    return loadouts
  end

  local specID = GetCurrentSpecID()
  local ids = C_ClassTalents.GetConfigIDsBySpecID(specID)
  if type(ids) ~= "table" then return loadouts end

  for _, configID in ipairs(ids) do
    local name
    if C_Traits and C_Traits.GetConfigInfo then
      local info = C_Traits.GetConfigInfo(configID)
      if info and info.name then
        name = info.name
      end
    end
    table.insert(loadouts, { id = configID, name = name or ("Loadout " .. tostring(configID)) })
  end

  table.sort(loadouts, function(a, b) return a.name < b.name end)
  return loadouts
end

local function ApplyTalentLoadout(configID)
  if not configID then
    return false, "No talent loadout selected."
  end
  if InCombatLockdown() then
    return false, "Can't change talents in combat."
  end

  if C_ClassTalents and C_ClassTalents.LoadConfig then
    local result = C_ClassTalents.LoadConfig(configID, true)
    if result then
      return true
    end
    return false, "Talent swap failed (restricted or invalid loadout)."
  end

  return false, "Talent apply API not available."
end

-- ------------------------------------------------------------
-- Equipment sets (use setID)
-- ------------------------------------------------------------
local function GetEquipmentSets()
  local sets = {}
  if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs and C_EquipmentSet.GetEquipmentSetInfo) then
    return sets
  end

  local ids = C_EquipmentSet.GetEquipmentSetIDs()
  if type(ids) ~= "table" then return sets end

  for _, setID in ipairs(ids) do
    local name = C_EquipmentSet.GetEquipmentSetInfo(setID)
    if name then
      table.insert(sets, { id = setID, name = name })
    end
  end

  table.sort(sets, function(a, b) return a.name < b.name end)
  return sets
end

local function EquipSet(setID)
  if not setID then
    return false, "No equipment set selected."
  end
  if InCombatLockdown() then
    return false, "Can't change gear in combat."
  end
  if not (C_EquipmentSet and C_EquipmentSet.UseEquipmentSet) then
    return false, "Equipment set API not available."
  end

  local ok = C_EquipmentSet.UseEquipmentSet(setID)
  if ok then
    return true
  end
  return false, "Gear swap failed (locked items, missing items, or restricted)."
end

-- ------------------------------------------------------------
-- Saving defaults
-- ------------------------------------------------------------
local function SaveDungeonDefaults(instanceID, loadoutID, gearSetID)
  local p = ReadyForBattleDB.profile
  p.dungeons = p.dungeons or {}
  p.dungeons[instanceID] = p.dungeons[instanceID] or { enabled = true }

  local d = p.dungeons[instanceID]
  d.enabled = true
  if loadoutID ~= nil then d.defaultLoadoutID = loadoutID end
  if gearSetID ~= nil then d.defaultGearSetID = gearSetID end
end

local function SaveRaidBossDefaults(raidInstanceID, npcID, loadoutID, gearSetID)
  local p = ReadyForBattleDB.profile
  p.raids = p.raids or {}
  p.raids[raidInstanceID] = p.raids[raidInstanceID] or { enabled = true, bosses = {} }

  local r = p.raids[raidInstanceID]
  r.enabled = true
  r.bosses = r.bosses or {}
  r.bosses[npcID] = r.bosses[npcID] or { enabled = true }

  local b = r.bosses[npcID]
  b.enabled = true
  if loadoutID ~= nil then b.defaultLoadoutID = loadoutID end
  if gearSetID ~= nil then b.defaultGearSetID = gearSetID end
end

local function SaveSelection(loadoutID, gearSetID)
  if context.mode == "dungeon" and context.instanceID then
    SaveDungeonDefaults(context.instanceID, loadoutID, gearSetID)
    return
  end
  if context.mode == "raid" and context.instanceID and context.npcID then
    SaveRaidBossDefaults(context.instanceID, context.npcID, loadoutID, gearSetID)
    return
  end
end

-- ------------------------------------------------------------
-- Styling helpers
-- ------------------------------------------------------------
local GOLD = { 1.0, 0.82, 0.0, 0.85 }
local GLASS_BG = { 0.0, 0.0, 0.0, 0.65 }
local GLASS_BG_SIDE = { 0.0, 0.0, 0.0, 0.78 }

local BTN_BG = { 0.16, 0.05, 0.05, 0.85 }
local BTN_HOVER = { 0.22, 0.08, 0.08, 0.92 }
local BTN_DOWN = { 0.12, 0.04, 0.04, 0.95 }
local BTN_BORDER = { 1.0, 0.82, 0.0, 0.50 }

local function AddGoldBorder(parent)
  parent._rfbBorder = parent._rfbBorder or {}
  local b = parent._rfbBorder

  local function mk()
    local t = parent:CreateTexture(nil, "BORDER")
    t:SetColorTexture(unpack(GOLD))
    return t
  end

  b.top = b.top or mk()
  b.bot = b.bot or mk()
  b.left = b.left or mk()
  b.right = b.right or mk()

  b.top:SetPoint("TOPLEFT", 0, 0)
  b.top:SetPoint("TOPRIGHT", 0, 0)
  b.top:SetHeight(1)

  b.bot:SetPoint("BOTTOMLEFT", 0, 0)
  b.bot:SetPoint("BOTTOMRIGHT", 0, 0)
  b.bot:SetHeight(1)

  b.left:SetPoint("TOPLEFT", 0, 0)
  b.left:SetPoint("BOTTOMLEFT", 0, 0)
  b.left:SetWidth(1)

  b.right:SetPoint("TOPRIGHT", 0, 0)
  b.right:SetPoint("BOTTOMRIGHT", 0, 0)
  b.right:SetWidth(1)
end

local function HideUIPanelButtonPieces(btn)
  -- UIPanelButtonTemplate uses these textures (Left/Middle/Right).
  -- Hide them so our custom styling shows through.
  if btn.Left then btn.Left:SetAlpha(0) end
  if btn.Middle then btn.Middle:SetAlpha(0) end
  if btn.Right then btn.Right:SetAlpha(0) end

  -- Some variants use Normal/Highlight/Pushed textures; if present as texture objects, hide them safely.
  local n = btn.GetNormalTexture and btn:GetNormalTexture()
  if n and n.Hide then n:Hide() end
  local h = btn.GetHighlightTexture and btn:GetHighlightTexture()
  if h and h.Hide then h:Hide() end
  local p = btn.GetPushedTexture and btn:GetPushedTexture()
  if p and p.Hide then p:Hide() end
end

local function StyleButton(btn)
  if btn._rfbStyled then return end
  btn._rfbStyled = true

  HideUIPanelButtonPieces(btn)

  btn.bg = btn:CreateTexture(nil, "BACKGROUND")
  btn.bg:SetAllPoints()
  btn.bg:SetColorTexture(unpack(BTN_BG))

  btn.border = btn:CreateTexture(nil, "BORDER")
  btn.border:SetPoint("TOPLEFT", 0, 0)
  btn.border:SetPoint("BOTTOMRIGHT", 0, 0)
  btn.border:SetColorTexture(unpack(BTN_BORDER))

  -- Preserve any existing OnClick; we only handle hover/press visuals here.
  btn:HookScript("OnEnter", function(self)
    if self:IsEnabled() then self.bg:SetColorTexture(unpack(BTN_HOVER)) end
  end)
  btn:HookScript("OnLeave", function(self)
    if self:IsEnabled() then self.bg:SetColorTexture(unpack(BTN_BG)) end
  end)
  btn:HookScript("OnMouseDown", function(self)
    if self:IsEnabled() then self.bg:SetColorTexture(unpack(BTN_DOWN)) end
  end)
  btn:HookScript("OnMouseUp", function(self)
    if self:IsEnabled() then self.bg:SetColorTexture(unpack(BTN_HOVER)) end
  end)
end

-- ------------------------------------------------------------
-- UI styling/layout
-- ------------------------------------------------------------
local function ApplyAppearance()
  local a = ReadyForBattleDB.profile.appearance

  frame.bg:SetColorTexture(unpack(GLASS_BG))
  AddGoldBorder(frame)

  frame.title:SetTextColor(unpack(a.textColor or GOLD))
  frame.talentLabel:SetTextColor(unpack(a.textColor or GOLD))
  frame.gearLabel:SetTextColor(unpack(a.textColor or GOLD))
  frame.status:SetTextColor(1, 1, 1, 1)

  local fs = a.fontSize or 16
  frame.title:SetFont(frame.title:GetFont(), fs + 5, "OUTLINE")
  frame.talentLabel:SetFont(frame.talentLabel:GetFont(), fs + 1, "OUTLINE")
  frame.gearLabel:SetFont(frame.gearLabel:GetFont(), fs + 1, "OUTLINE")
  frame.status:SetFont(frame.status:GetFont(), fs, "OUTLINE")
  frame.suppress.text:SetFont(frame.suppress.text:GetFont(), fs, "OUTLINE")

  StyleButton(frame.talentButton)
  StyleButton(frame.applyTalents)
  StyleButton(frame.gearButton)
  StyleButton(frame.equipGear)

  if sidePanel then
    sidePanel.bg:SetColorTexture(unpack(GLASS_BG_SIDE))
    AddGoldBorder(sidePanel)
    sidePanel.title:SetTextColor(unpack(a.textColor or GOLD))
    sidePanel.title:SetFont(sidePanel.title:GetFont(), fs + 3, "OUTLINE")
  end
end

local function Layout()
  local pad = 16
  local gap = 10
  local rightW = 130
  local w = frame:GetWidth()

  local leftW = w - (pad * 2) - gap - rightW
  if leftW < 220 then leftW = 220 end

  frame.talentButton:SetWidth(leftW)
  frame.applyTalents:SetWidth(rightW)

  frame.gearButton:SetWidth(leftW)
  frame.equipGear:SetWidth(rightW)

  frame.status:SetWidth(w - (pad * 2))
end

local function PositionSidePanel()
  if not sidePanel or not frame:IsShown() then return end

  sidePanel:ClearAllPoints()

  local gap = 10
  local panelW = sidePanel:GetWidth()
  local screenW = UIParent:GetWidth()

  local frameLeft = frame:GetLeft() or 0
  local frameRight = frame:GetRight() or 0

  local roomRight = screenW - frameRight
  local roomLeft = frameLeft

  if roomRight >= (panelW + gap) then
    sidePanel:SetPoint("TOPLEFT", frame, "TOPRIGHT", gap, 0)
  elseif roomLeft >= (panelW + gap) then
    sidePanel:SetPoint("TOPRIGHT", frame, "TOPLEFT", -gap, 0)
  else
    sidePanel:SetPoint("TOPLEFT", frame, "TOPRIGHT", gap, 0)
  end
end

-- ------------------------------------------------------------
-- Side panel list rendering
-- ------------------------------------------------------------
local function SidePanel_ClearItems()
  for _, b in ipairs(sidePanel.items) do
    b:Hide()
    b:SetParent(nil)
  end
  sidePanel.items = {}
end

local function SidePanel_SetTitle(text)
  sidePanel.title:SetText(text or "Select")
end

local function SidePanel_RenderList(items, onPick)
  SidePanel_ClearItems()

  local itemH = 26
  local contentW = sidePanel.content:GetWidth()
  local y = -2

  for _, it in ipairs(items) do
    local b = CreateFrame("Button", nil, sidePanel.content)
    b:SetSize(contentW, itemH)
    b:SetPoint("TOPLEFT", 0, y)

    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(0, 0, 0, 0.0)

    b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 10, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetText(it.text)

    b:SetScript("OnEnter", function(self)
      self.bg:SetColorTexture(1, 1, 1, 0.06)
    end)
    b:SetScript("OnLeave", function(self)
      self.bg:SetColorTexture(0, 0, 0, 0.0)
    end)

    b:SetScript("OnClick", function()
      if onPick then onPick(it) end
    end)

    table.insert(sidePanel.items, b)
    y = y - itemH
  end

  sidePanel.content:SetHeight(#items * itemH)
  sidePanel.scroll:SetVerticalScroll(0)
end

local function OpenSidePanel(mode)
  sidePanel:Show()
  PositionSidePanel()

  if mode == "talents" then
    SidePanel_SetTitle("Talent Loadouts")
    local loadouts = GetTalentLoadouts()
    if #loadouts == 0 then
      SidePanel_RenderList({ { text = "No saved talent loadouts found.", value = nil } }, function() end)
      return
    end

    local items = {}
    for _, lo in ipairs(loadouts) do
      table.insert(items, { text = lo.name, value = lo.id })
    end

    SidePanel_RenderList(items, function(it)
      if not it.value then return end
      state.selectedLoadoutID = it.value
      state.selectedLoadoutName = it.text
      frame.talentButton:SetText(it.text)
      frame.status:SetText("")
    end)

  elseif mode == "gear" then
    SidePanel_SetTitle("Equipment Sets")
    local sets = GetEquipmentSets()
    if #sets == 0 then
      SidePanel_RenderList({ { text = "No equipment sets found in Equipment Manager.", value = nil } }, function() end)
      return
    end

    local items = {}
    for _, s in ipairs(sets) do
      table.insert(items, { text = s.name, value = s.id })
    end

    SidePanel_RenderList(items, function(it)
      if not it.value then return end
      state.selectedGearSetID = it.value
      state.selectedGearSetName = it.text
      frame.gearButton:SetText(it.text)
      frame.status:SetText("")
    end)
  end
end

-- ------------------------------------------------------------
-- Frame builders
-- ------------------------------------------------------------
local function BuildSidePanel()
  if sidePanel then return end

  sidePanel = CreateFrame("Frame", "ReadyForBattleSidePanel", UIParent, "BackdropTemplate")
  sidePanel:SetSize(360, 380)
  sidePanel:SetFrameStrata("DIALOG")
  sidePanel:EnableMouse(true)
  sidePanel:Hide()

  sidePanel.bg = sidePanel:CreateTexture(nil, "BACKGROUND")
  sidePanel.bg:SetAllPoints()
  sidePanel.bg:SetColorTexture(unpack(GLASS_BG_SIDE))

  AddGoldBorder(sidePanel)

  sidePanel.title = sidePanel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  sidePanel.title:SetPoint("TOPLEFT", 14, -14)
  sidePanel.title:SetText("Select")

  local close = CreateFrame("Button", nil, sidePanel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 4, 4)
  close:SetScript("OnClick", function() sidePanel:Hide() end)

  sidePanel.scroll = CreateFrame("ScrollFrame", nil, sidePanel, "UIPanelScrollFrameTemplate")
  sidePanel.scroll:SetPoint("TOPLEFT", 14, -46)
  sidePanel.scroll:SetPoint("BOTTOMRIGHT", -30, 14)

  sidePanel.content = CreateFrame("Frame", nil, sidePanel.scroll)
  sidePanel.content:SetSize(300, 1)
  sidePanel.scroll:SetScrollChild(sidePanel.content)

  sidePanel.items = {}
end

local function BuildMainFrame()
  if frame then return end

  frame = CreateFrame("Frame", "ReadyForBattlePopup", UIParent, "BackdropTemplate")
  frame:SetSize(520, 360)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    PositionSidePanel()
  end)

  frame.bg = frame:CreateTexture(nil, "BACKGROUND")
  frame.bg:SetAllPoints()
  frame.bg:SetColorTexture(unpack(GLASS_BG))

  AddGoldBorder(frame)

  frame.title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  frame.title:SetPoint("TOPLEFT", 18, -14)
  frame.title:SetText("Ready for Battle")

  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 4, 4)
  close:SetScript("OnClick", function()
    frame:Hide()
    if sidePanel then sidePanel:Hide() end
  end)

  frame.suppress = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  frame.suppress:SetPoint("TOPLEFT", 18, -54)
  frame.suppress.text:SetText("Don't show again until I leave this instance")

  frame.talentLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  frame.talentLabel:SetPoint("TOPLEFT", 18, -92)
  frame.talentLabel:SetText("Talents")

  frame.talentButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.talentButton:SetHeight(26)
  frame.talentButton:SetPoint("TOPLEFT", 18, -118)
  frame.talentButton:SetText("Select Talent Loadout")

  frame.applyTalents = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.applyTalents:SetHeight(26)
  frame.applyTalents:SetPoint("TOPLEFT", frame.talentButton, "TOPRIGHT", 10, 0)
  frame.applyTalents:SetText("Apply & Save")

  frame.gearLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  frame.gearLabel:SetPoint("TOPLEFT", 18, -162)
  frame.gearLabel:SetText("Gear")

  frame.gearButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.gearButton:SetHeight(26)
  frame.gearButton:SetPoint("TOPLEFT", 18, -188)
  frame.gearButton:SetText("Select Equipment Set")

  frame.equipGear = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.equipGear:SetHeight(26)
  frame.equipGear:SetPoint("TOPLEFT", frame.gearButton, "TOPRIGHT", 10, 0)
  frame.equipGear:SetText("Equip & Save")

  frame.status = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  frame.status:SetPoint("BOTTOMLEFT", 18, 18)
  frame.status:SetJustifyH("LEFT")
  frame.status:SetJustifyV("BOTTOM")
  frame.status:SetText("")

  frame.talentButton:SetScript("OnClick", function()
    BuildSidePanel()
    OpenSidePanel("talents")
  end)

  frame.gearButton:SetScript("OnClick", function()
    BuildSidePanel()
    OpenSidePanel("gear")
  end)

  frame.applyTalents:SetScript("OnClick", function()
    SaveSelection(state.selectedLoadoutID, nil)
    local ok, err = ApplyTalentLoadout(state.selectedLoadoutID)
    if ok then
      frame.status:SetText("Talents applied and saved.")
    else
      frame.status:SetText((err or "Could not apply talents.") .. " (Saved anyway.)")
    end
  end)

  frame.equipGear:SetScript("OnClick", function()
    SaveSelection(nil, state.selectedGearSetID)
    local ok, err = EquipSet(state.selectedGearSetID)
    if ok then
      frame.status:SetText("Gear equipped and saved.")
    else
      frame.status:SetText((err or "Could not equip set.") .. " (Saved anyway.)")
    end
  end)

  frame.suppress:SetScript("OnClick", function(self)
    if self:GetChecked() and context.ctx then
      RFB.SuppressForThisInstance(context.ctx)
    end
  end)

  frame:SetScript("OnSizeChanged", function()
    Layout()
    PositionSidePanel()
  end)

  -- Style after creation so we can safely hide template pieces
  StyleButton(frame.talentButton)
  StyleButton(frame.applyTalents)
  StyleButton(frame.gearButton)
  StyleButton(frame.equipGear)
end

-- ------------------------------------------------------------
-- Preselect helpers
-- ------------------------------------------------------------
local function PreselectLoadout(configID)
  state.selectedLoadoutID = nil
  state.selectedLoadoutName = nil

  if not configID then
    frame.talentButton:SetText("Select Talent Loadout")
    return
  end

  for _, lo in ipairs(GetTalentLoadouts()) do
    if lo.id == configID then
      state.selectedLoadoutID = lo.id
      state.selectedLoadoutName = lo.name
      frame.talentButton:SetText(lo.name)
      return
    end
  end

  frame.talentButton:SetText("Select Talent Loadout")
end

local function PreselectGear(setID)
  state.selectedGearSetID = nil
  state.selectedGearSetName = nil

  if not setID then
    frame.gearButton:SetText("Select Equipment Set")
    return
  end

  for _, s in ipairs(GetEquipmentSets()) do
    if s.id == setID then
      state.selectedGearSetID = s.id
      state.selectedGearSetName = s.name
      frame.gearButton:SetText(s.name)
      return
    end
  end

  frame.gearButton:SetText("Select Equipment Set")
end

-- ------------------------------------------------------------
-- Public API
-- ------------------------------------------------------------
function RFB.Popup_Show(payload)
  BuildMainFrame()
  BuildSidePanel()

  context.mode = payload.mode
  context.ctx = payload.ctx
  context.instanceID = payload.instanceID
  context.npcID = payload.npcID

  frame.title:SetText(payload.title or "Ready for Battle")
  frame.status:SetText("")
  frame.suppress:SetChecked(false)

  local b = ReadyForBattleDB.profile.behavior
  frame.talentLabel:SetShown(b.showTalents)
  frame.talentButton:SetShown(b.showTalents)
  frame.applyTalents:SetShown(b.showTalents)

  frame.gearLabel:SetShown(b.showGear)
  frame.gearButton:SetShown(b.showGear)
  frame.equipGear:SetShown(b.showGear)

  PreselectLoadout(payload.defaultLoadoutID)
  PreselectGear(payload.defaultGearSetID)

  ApplyAppearance()
  Layout()

  frame:Show()
  sidePanel:Hide()
  PositionSidePanel()
end
