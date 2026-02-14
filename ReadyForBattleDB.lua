EncounterTalentSwapDB = {
  profile = {
    appearance = {
      font = "Friz Quadrata TT",
      fontSize = 14,
      textColor = {1,1,1,1},
      bgColor = {0,0,0,0.7},
      borderColor = {1,1,1,0.3},
    },

    dungeons = {
      -- [instanceID] = { loadoutID = 12345, showGearWindow = true }
      [2516] = { loadoutID = 12345, showGearWindow = true },
      [2468] = { loadoutID = 23456, showGearWindow = true },
    },

    raids = {
      -- [raidInstanceID] = { bosses = { [npcID] = { loadoutID = 67890, showGearWindow = true } } }
      [2549] = {
        bosses = {
          [123456] = { loadoutID = 67890, showGearWindow = true },
        }
      }
    },

    behavior = {
      onlyOutOfCombat = true,
      showFailureReasons = true,
      throttleSeconds = 2,
    }
  }
}
