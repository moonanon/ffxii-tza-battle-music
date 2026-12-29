-- Absolute addresses for the Steam 1.0.4.0 executable (fixed image base 0x120000).
return {
  imageBase = 0x120000,
  signature = { address = 0x00229D20, bytes = { 0x0F, 0xB6, 0x0D, 0xAA, 0xAD, 0xE3, 0x01 } },

  music = {
    song = 0x0215EF44,            -- number of the song that plays, -1 for none
    volume = 0x0215EF4D,          -- 0 to 127, the volume the game last asked for
    dimmed = 50,                  -- the volume while the party menu is open
    menu = 0x0209AC30, menuSaved = 0xDEE,  -- pointer to the menu's data, and in it the volume from before, 0 while closed
    hook = 0x00259820,            -- runs once a frame on the game's thread
    original = { 0x48, 0x89, 0x5C, 0x24, 0x08, 0x48, 0x89, 0x74, 0x24, 0x10 },
  },

  -- Songs the game has loaded or is loading.
  slots = { list = 0x022CB9F0, count = 4, stride = 0x18, song = 1 },  -- first byte: 0 free, 5 ready

  state = {
    gameState = 0x02064AD3,       -- 2 while in the field
    mapLoadState = 0x02ADD0D8,    -- 1 once the map is ready
    weaponFlags = 0x022C1F48,     -- 0x04: weapons needed now
  },

  save = {
    pointer = 0x02EBF190, party = 0x021B290C, marker = 0x05071901,
    slots = 0x5A5A, slotCount = 4, records = 0x08, recordSize = 0x1C8, maxMember = 0x27,
  },

  actors = {
    poolPointer = 0x0208E688, count = 0x0208E6A0, stride = 0xF50, maxCount = 1024,
    flags = 0x00,                 -- 0x10 while the actor takes part in battle
    record = 0x698, targetHandle = 0x710,
    recordHp = 0x48, recordSide = 0x05,  -- side 1 is an enemy
  },

  handles = { manager = 0x02098E10, stride = 0x288, gate = 0x02089340, generation = 0x16, actor = 0x30 },
}
