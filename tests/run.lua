-- usage: lua5.4 tests/run.lua, from the repository root
package.path = "x64/scripts/?.lua;tests/?.lua;" .. package.path
local mixer, combat, port = require("battle_music.mixer"), require("battle_music.combat"), require("battle_music.music_port")
local at, fake = require("battle_music.addresses"), require("fake_memory")
local passed, failed = 0, 0
local function test(name, body)
  local ok, err = xpcall(body, debug.traceback)
  if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. "\n" .. err) end
end
-- Plays the game's part: a song that is asked for goes to state 4, and is ready after `loading` seconds.
local function game(loading)
  local g = { song = 20, volume = 127, orders = {}, mix = mixer.new({ [20] = "field", [50] = "other field" }, 106) }
  function g.run(seconds, fighting)
    local from = #g.orders
    for _ = 1, math.floor(seconds * 60 + 0.5) do
      if g.slot == 4 then g.wait = g.wait - 1 / 60; if g.wait <= 0 then g.slot = 5 end end
      local order = g.mix:update({ fighting = fighting, song = g.song, volume = g.volume, dimmed = g.dimmed or false, slot = g.slot }, 1 / 60)
      if order and order.save then g.saves = (g.saves or 0) + 1 end
      if order and (order.battle or order.field or order.load or order.free) then
        g.orders[#g.orders + 1] = order
        if order.load then assert(not g.slot); g.slot, g.wait = 4, loading or 0.5 end
        if order.play then assert(g.slot == 5, "played before it was ready") end
        if order.free then g.slot = nil end
      end
    end
    return table.unpack(g.orders, from + 1)
  end
  return g
end

test("a fight brings the battle song in, calm gives the field song back, and the battle song is let go", function()
  local g = game()
  assert(not g.run(5, false) and not g.run(0.3, true))
  local load, play = g.run(10, true)
  assert(load.load and not load.field and play.play and play.field.song == 20 and play.field.volume == 0 and play.battle.volume == 127)
  assert(not g.run(5, false), "too early")
  local back, free = g.run(9, false)
  assert(back.battle.volume == 0 and back.field.volume == 127 and free.free and not g.slot and #g.orders == 4)
  local again = g.run(5, true); assert(again.load)
end)
test("short fights are left alone, and fights in a row share the song", function()
  local g = game(); g.run(0.3, true); assert(not g.run(9, false))
  g.run(5, true); assert(not g.run(4, false) and not g.run(9, true) and not g.run(4, false))
end)
test("the place in the battle song is saved every second and when it starts to fade, not after", function()
  local g = game(); g.run(5.5, true); assert(g.saves == 4, g.saves)
  local back = g.run(6.2, false); assert(back.save)
  local saves = g.saves; g.run(9, false); assert(g.saves == saves)
end)
test("a fight that starts during the fade brings the battle song back up without loading it again", function()
  local g = game(); g.run(9, true); assert(g.run(7, false).field.volume == 127)
  local up, more = g.run(9, true)
  assert(up.battle.volume == 127 and up.field.volume == 0 and not up.load and not up.play and not more)
  assert(g.run(6.5, false).save)
end)
test("a fight that ends while the song loads never plays it", function()
  local g = game(3); g.run(3, true); local free = g.run(9, false); assert(free.free and #g.orders == 2)
end)
test("a song that never comes leaves the field song playing, and is not asked for again here", function()
  local g = game(1e9); local load, free, more = g.run(60, true); assert(load.load and free.free and not more)
  g.song = 50; assert(g.run(3, true).load)
end)
test("songs that are not listed, and no song, are never touched", function()
  for _, song in ipairs({ 36, 114, -1 }) do local g = game(); g.song = song; assert(not g.run(9, true) and not g.run(9, false)) end
end)
test("a boss theme or a scene's own volume ends the battle song and keeps the field song as the game wants it", function()
  for _, change in ipairs({ { "song", 36 }, { "volume", 40 } }) do
    local g = game(); g.run(9, true); g[change[1]] = change[2]
    local cut, free, more = g.run(20, true)
    assert(cut.battle.volume == 0 and not cut.field and free.free and not more, change[1])
  end
end)
test("the party menu turns the battle song down and back up, however long it is open, and keeps the field song silent", function()
  local g = game(); g.run(9, true)
  g.dimmed = true; local down, more = g.run(30, false)
  assert(down.battle.volume == 50 and down.field.volume == 0 and not more)
  g.dimmed = false; local up, other = g.run(9, true)
  assert(up.battle.volume == 127 and up.field.volume == 0 and not other)
  assert(not g.run(5, false) and g.run(2, false).field.volume == 127)
end)
test("the menu does not start or end anything by itself, and a boss theme still cuts in", function()
  local g = game(); g.dimmed = true; assert(not g.run(9, false)); g.dimmed = false; assert(g.run(3, true).load)
  g = game(3); g.run(1, true); g.dimmed = true; assert(not g.run(30, false)); g.dimmed = false; assert(g.run(3, true).play)
  g = game(); g.run(9, true); g.dimmed = true; g.run(2, false); g.song = 36; assert(g.run(1, false).battle.volume == 0)
  g = game(); g.run(9, true); g.run(6.5, false); g.dimmed = true; assert(g.run(9, false).free)
end)
test("the game's own use of the battle song is left alone", function()
  local g = game(); g.slot = 5; assert(not g.run(20, true))
  g = game(); g.run(9, true); g.song = 106; assert(not g.run(9, true) and not g.run(9, false))
end)
test("a map change that drops the battle song brings the field song back", function()
  local g = game(); g.run(9, true); g.slot = nil; local back = g.run(1, false)
  assert(back.field.volume == 127 and not back.play)
end)
test("stopping puts everything back, also after a song without a volume", function()
  local g = game(); g.volume = 0; g.run(9, true)
  local order = g.mix:release(); assert(order.free and order.field.volume == 127 and not g.mix:release())
end)

local function world()
  local m, a, s = fake.new(), at.actors, at.save
  m:putU8(at.state.gameState, 2); m:putU32(at.state.mapLoadState, 1)
  m:putU64(s.pointer, s.party); m:putU32(s.party, s.marker)
  for i = 0, 3 do m:putU16(s.party + s.slots + 2 * i, i == 0 and 0 or 0xFF) end
  local pool, foe = 0x30000000, 0x31000000
  m:putU64(a.poolPointer, pool); m:putS32(a.count, 2)
  local hero, enemy = pool, pool + a.stride
  m:putU64(hero + a.record, s.party + s.records); m:putS32(s.party + s.records + a.recordHp, 10)
  m:putU64(enemy + a.record, foe); m:putU8(foe + a.recordSide, 1); m:putS32(foe + a.recordHp, 10)
  m:putU8(hero, 0x10); m:putU8(enemy, 0x10)
  local h, list = at.handles, 0x32000000
  m:putU8(h.gate, 0x10); m:putU64(h.manager, 1); m:putU64(h.manager + 8, list); m:putU8(h.manager + 0x10, 1)
  m:putS32(h.manager + 0x20, 3); m:putS32(list, 3)
  for i, actor in ipairs({ hero, enemy }) do
    local wrapper = 0x33000000 + i * 0x100
    m:putU64(list + 8 + 8 * i, wrapper); m:putU16(wrapper + h.generation, 5); m:putU64(wrapper + h.actor, actor)
  end
  return m, hero, enemy, foe
end
local HERO, ENEMY = 5 << 20 | 1, 5 << 20 | 2
test("combat: an enemy after the party, or one the party attacks with weapons out", function()
  local m, hero, enemy, foe = world(); local c = combat.new(m:api(), at)
  assert(not c:check(0)); m:putU32(enemy + at.actors.targetHandle, HERO); assert(c:check(0))
  m:putS32(foe + at.actors.recordHp, 0); assert(not c:check(0)); m:putS32(foe + at.actors.recordHp, 10)
  m:putU32(enemy + at.actors.targetHandle, 0); m:putU32(hero + at.actors.targetHandle, ENEMY); assert(not c:check(0))
  m:putU8(at.state.weaponFlags, 4); assert(c:check(0))
  m:putU8(at.state.gameState, 1); assert(not c:check(0))
end)
test("port: sees through the menu's dimming, but not through a scene's volume", function()
  local m = fake.new(); local p, menu = port.new(m:api(), at, 106), 0x34000000
  local function is(volume, dimmed) local _, v, d = p:playing(); assert(v == volume and d == dimmed, v) end
  m:putS32(at.music.song, 20); m:putU8(at.music.volume, 50); is(50, false)
  m:putU64(at.music.menu, menu); is(50, false)
  m:putU8(menu + at.music.menuSaved, 127); is(127, true)
  m:putU8(at.music.volume, 0); is(0, false)
end)
test("port: refuses another version or a used hook, finds the song's slot and sends whole orders", function()
  local m = fake.new(); local api, symbols = m:api(); local p = port.new(api, at, 106)
  assert(not p:install())
  m:putU16(at.imageBase, 0x5A4D); m:putBytes(at.signature.address, at.signature.bytes)
  assert(select(2, p:install()) == "hook already used by another mod")
  m:putBytes(at.music.hook, at.music.original); assert(p:install() and p:isFree())
  assert(not p:slot()); m:putU8(at.slots.list + 0x18 + 1, 106); assert(not p:slot()); m:putU8(at.slots.list + 0x18, 5); assert(p:slot() == 5)
  p:send({ play = true, battle = { volume = 127, seconds = 1 }, field = { song = 20, volume = 0, seconds = 1.5 } })
  local function value(name) return m:getU32(symbols[name]) end
  assert(value("bm_orders") == 14 and value("bm_battle") == 106 and value("bm_battle_time") == 60 and not p:isFree())
  assert(value("bm_field") == 20 and value("bm_field_time") == 90 and value("bm_field_volume") == 0)
end)
print(passed .. " passed, " .. failed .. " failed"); os.exit(failed == 0)
