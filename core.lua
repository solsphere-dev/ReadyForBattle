-- ReadyForBattle/core.lua
-- Purpose: Detect dungeon contexts and open the Ready for Battle popup.
-- Design principle: Never auto-swap. Only show a popup; user clicks Apply/Equip.

ReadyForBattleDB = ReadyForBattleDB or {}

local ADDON_NAME = "ReadyForBattle"
local RFB = {}
_G.ReadyForBattle = RFB

-- ------------------------------------------------------------
-- Defaults
-- ------------------------------------------------------------
local function ApplyDefaults()
  ReadyForBattleDB.profile = ReadyForBattleDB.profile or {}
  local p = ReadyForBattleDB.profile

  p.behavior = p.behavior or {
    throttleSeconds = 1.5,
    showOncePerInstance = false,
    showGear = true,
    showTalents = true,
  }

  p.dungeons = p.dungeons or {}
  -- Keep raids table for DB compatibility with existing installs, but core ignores it for now.
  p.raids = p.raids or {}

  p.appearance = p.appearance or {
    fontSize = 16,
    textColor = {1, 0.82, 0, 1},
    bgColor = {0, 0, 0, 0.55},
    borderColor = {1, 1, 1, 0.20},
  }
end

-- ------------------------------------------------------------
-- Helpers
-- ------------------------------------------------------------
local function Now() return GetTime() end

local function GetInstanceContext()
  local inInstance, instanceType = IsInInstance()
  if not inInstance then return nil end

  local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
  return {
    instanceType = instanceType,
    instanceID = instanceID,
    instanceName = name,
  }
end

-- ------------------------------------------------------------
-- Throttle / suppression
-- ------------------------------------------------------------
local lastPopupTime = 0
local suppressedForThisInstance = false
local suppressedInstanceKey = nil

local function MakeInstanceKey(ctx)
  if not ctx then return nil end
  return tostring(ctx.instanceType) .. ":" .. tostring(ctx.instanceID)
end

local function ResetSuppression()
  suppressedForThisInstance = false
  suppressedInstanceKey = nil
end

function RFB.SuppressForThisInstance(ctx)
  suppressedForThisInstance = true
  suppressedInstanceKey = MakeInstanceKey(ctx)
end

local function IsSuppressed(ctx)
  if not suppressedForThisInstance then return false end
  return suppressedInstanceKey == MakeInstanceKey(ctx)
end

local function ShouldShowPopup(ctx)
  local b = ReadyForBattleDB.profile.behavior

  if (Now() - lastPopupTime) < (b.throttleSeconds or 1.5) then
    return false
  end

  if IsSuppressed(ctx) then
    return false
  end

  return true
end

local function MarkPopupShown()
  lastPopupTime = Now()
end

-- ------------------------------------------------------------
-- Auto-create config entries ("learn-as-you-go")
-- ------------------------------------------------------------
local function EnsureDungeonEntry(instanceID)
  local p = ReadyForBattleDB.profile
  p.dungeons[instanceID] = p.dungeons[instanceID] or {
    enabled = true,
    defaultLoadoutID = nil, -- talent configID
    defaultGearSetID = nil, -- equipment setID
  }
  return p.dungeons[instanceID]
end

-- ------------------------------------------------------------
-- Popup openers
-- ------------------------------------------------------------
local function OpenDungeonPopup(ctx)
  local cfg = EnsureDungeonEntry(ctx.instanceID)
  if cfg.enabled == false then return end
  if not ShouldShowPopup(ctx) then return end
  MarkPopupShown()

  RFB.Popup_Show({
    mode = "dungeon",
    ctx = ctx,
    instanceID = ctx.instanceID,
    title = "Dungeon: " .. (ctx.instanceName or ("Instance " .. ctx.instanceID)),
    defaultLoadoutID = cfg.defaultLoadoutID,
    defaultGearSetID = cfg.defaultGearSetID,
  })
end

-- ------------------------------------------------------------
-- Events (Dungeon only)
-- ------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")

f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
    ApplyDefaults()
    if RFB.Options_Init then RFB.Options_Init() end
    return
  end

  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    local ctx = GetInstanceContext()
    if not ctx then
      ResetSuppression()
      return
    end

    -- Dungeon entry only
    if ctx.instanceType == "party" then
      OpenDungeonPopup(ctx)
    end
    return
  end
end)
