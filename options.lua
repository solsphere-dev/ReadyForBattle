-- ReadyForBattle/options.lua
-- Purpose: Minimal slash commands for testing and debugging. (Options UI later.)

local RFB = _G.ReadyForBattle

function RFB.Options_Init()
  SLASH_READYFORBATTLE1 = "/rfb"
  SlashCmdList["READYFORBATTLE"] = function(msg)
    msg = (msg or ""):lower()

    if msg == "test" then
      RFB.Popup_Show({
        mode = "dungeon",
        ctx = { instanceType = "party", instanceID = 0, instanceName = "Test" },
        instanceID = 0,
        title = "Ready for Battle (Test)",
        defaultLoadoutID = nil,
        defaultGearSet = nil,
      })
      return
    end

    if msg == "where" then
      local inInstance, instanceType = IsInInstance()
      local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
      print("|cff00ff00Ready for Battle|r where:")
      print("  inInstance:", inInstance, "type:", instanceType, "name:", name, "instanceID:", instanceID)
      return
    end

    print("|cff00ff00Ready for Battle|r commands:")
    print("  /rfb test   - show the selection popup")
    print("  /rfb where  - print current instance info (type + instanceID)")
  end
end
