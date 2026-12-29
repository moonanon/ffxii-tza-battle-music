-- Passes orders to the game's own music player. They are carried out on the game's thread, once a frame:
--   0x361630(song) loads a song next to the others, 0x360E50(song) stops it and lets it go,
--   0x1DBBD0(song) plays it from its saved place if it has one, 0x1DBCA0(song, time in 1/60 s, volume) fades it,
--   0x1DBC30(song) saves the place of every song that plays, 0x1DBC10(song) forgets one (all of them below 0).
-- None of these change which song the game thinks is playing. The field song is only faded if it still is that one.
local M = {}
M.__index = M

local LOAD, PLAY, BATTLE, FIELD, FREE, SAVE = 1, 2, 4, 8, 16, 32

M.stub = [[
bm_hook:
  mov eax,[bm_orders]
  test eax,eax
  je bm_return
  push rcx
  push rbx
  sub rsp,0x28
  mov ebx,eax
  mov dword ptr [bm_orders],0x00

  test ebx,0x01
  je bm_save
  mov ecx,[bm_battle]
  call 0x00361630
bm_save:
  test ebx,0x20
  je bm_play
  mov ecx,[bm_battle]
  call 0x001DBC30
  mov ecx,[0x0215EF44]
  test ecx,ecx
  js bm_play
  call 0x001DBC10
bm_play:
  test ebx,0x02
  je bm_fade_battle
  mov ecx,[bm_battle]
  call 0x001DBBD0
  mov ecx,[bm_battle]
  xor edx,edx
  xor r8d,r8d
  call 0x001DBCA0
bm_fade_battle:
  test ebx,0x04
  je bm_fade_field
  mov ecx,[bm_battle]
  mov edx,[bm_battle_time]
  mov r8d,[bm_battle_volume]
  call 0x001DBCA0
bm_fade_field:
  test ebx,0x08
  je bm_free
  mov ecx,[bm_field]
  mov eax,[0x0215EF44]
  cmp ecx,eax
  jne bm_free
  mov edx,[bm_field_time]
  mov r8d,[bm_field_volume]
  call 0x001DBCA0
bm_free:
  test ebx,0x10
  je bm_done
  mov ecx,[bm_battle]
  call 0x00360E50
bm_done:
  add rsp,0x28
  pop rbx
  pop rcx
bm_return:
  mov [rsp+0x08],rbx
  mov [rsp+0x10],rsi
  jmp 0x0025982A

  .align 0x10
bm_orders:
  .dd 0x00
bm_battle:
  .dd 0x00
bm_battle_time:
  .dd 0x00
bm_battle_volume:
  .dd 0x00
bm_field:
  .dd 0x00
bm_field_time:
  .dd 0x00
bm_field_volume:
  .dd 0x00
]]

M.symbols = { "bm_hook", "bm_orders", "bm_battle", "bm_battle_time", "bm_battle_volume", "bm_field", "bm_field_time",
              "bm_field_volume" }

function M.new(memory, addresses, battleSong)
  return setmetatable({ memory = memory, at = addresses, battle = battleSong }, M)
end

local function sameBytes(memory, address, expected)
  local actual = memory.readArray(address, #expected)
  for i = 1, #expected do if actual[i] ~= expected[i] then return false end end
  return true
end

function M:install()
  local m, at = self.memory, self.at
  if m.readU16(at.imageBase) ~= 0x5A4D or not sameBytes(m, at.signature.address, at.signature.bytes) then
    return false, "unsupported game version"
  end
  if not sameBytes(m, at.music.hook, at.music.original) then return false, "hook already used by another mod" end
  if m.assemble(M.stub, M.symbols) == 0 then return false, "could not assemble the hook" end
  local symbols = {}
  for _, name in ipairs(M.symbols) do
    symbols[name] = m.getSymbol(name)
    if symbols[name] == 0 then return false, "missing symbol " .. name end
  end
  if m.assemble("jmp %bm_hook%\nnop 0x05", at.music.hook) == 0 then return false, "could not patch the hook" end
  m.writeU32(symbols.bm_battle, self.battle)
  self.symbols = symbols
  return true
end

-- The song, its volume without the menu's dimming, and whether the menu dims it now.
function M:playing()
  local m, at = self.memory, self.at.music
  local song, volume, menu = m.readS32(at.song), m.readU8(at.volume), m.readU64(at.menu)
  local saved = menu ~= 0 and m.readU8(menu + at.menuSaved) or 0
  if saved > at.dimmed and saved <= 127 and (volume == at.dimmed or volume == saved) then return song, saved, true end
  return song, volume, false
end

-- How far the game is with the battle song, or nil while it is not loaded.
function M:slot()
  local m, s = self.memory, self.at.slots
  for i = 0, s.count - 1 do
    local at = s.list + i * s.stride
    local state = m.readU8(at)
    if state ~= 0 and m.readU8(at + s.song) == self.battle then return state end
  end
end

-- False while the last order has not been carried out yet.
function M:isFree() return self.memory.readU32(self.symbols.bm_orders) == 0 end

function M:send(order)
  local m, s, bits = self.memory, self.symbols, 0
  local function fade(name, bit, to)
    if not to then return end
    m.writeU32(s[name .. "_time"], math.floor(to.seconds * 60))
    m.writeU32(s[name .. "_volume"], to.volume)
    bits = bits | bit
  end
  if order.load then bits = bits | LOAD end
  if order.play then bits = bits | PLAY end
  if order.save then bits = bits | SAVE end
  if order.free then bits = bits | FREE end
  fade("bm_battle", BATTLE, order.battle)
  if order.field then m.writeU32(s.bm_field, order.field.song) end
  fade("bm_field", FIELD, order.field)
  m.writeU32(s.bm_orders, bits)  -- last, so the game never sees half an order
end

return M
