local addresses = require("battle_music.addresses")
local songs = require("battle_music.songs")
local combat = require("battle_music.combat")
local musicPort = require("battle_music.music_port")
local mixer = require("battle_music.mixer")

local BATTLE_SONG = 106  -- "Flash of Steel"; the game has it twice, as 95 and 106

local function log(text) print("Battle Music: " .. text) end

if not (checkMinVersion and checkMinVersion(1, 9, 8)) then
  log("LUA Loader 1.9.8 or higher is required.")
  return
end

local music = musicPort.new(memory, addresses, BATTLE_SONG)
local installed, reason = music:install()
if not installed then log("not started: " .. reason .. "."); return end

local fights, mix = combat.new(memory, addresses), mixer.new(songs, BATTLE_SONG)
local previous, lastSong, wasFighting, lastSlot, stopped

local function carryOut(order)
  if not order then return end
  music:send(order)
  local text = {}
  for _, name in ipairs({ "load", "play", "free" }) do if order[name] then text[#text + 1] = name end end
  for _, name in ipairs({ "battle", "field" }) do
    local to = order[name]
    if to then text[#text + 1] = string.format("%s to volume %d in %.1f s", name, to.volume, to.seconds) end
  end
  if #text > 0 then log(table.concat(text, ", ")) end
end

local function frame(dt)
  local song, volume, dimmed = music:playing()
  local slot, fighting = music:slot(), fights:check(dt)
  if song ~= lastSong then
    log(string.format("song %d plays at volume %d, %s", song, volume, songs[song] or "not on the list"))
    lastSong = song
  end
  if slot ~= lastSlot then log("battle song: " .. (slot and "state " .. slot or "not loaded")); lastSlot = slot end
  if fighting ~= wasFighting then log(fighting and "fight" or "no fight"); wasFighting = fighting end
  if music:isFree() then
    carryOut(mix:update({ fighting = fighting, song = song, volume = volume, dimmed = dimmed, slot = slot }, dt))
  end
end

-- The loader drops a callback that raises an error, which would leave the song silent.
event.registerEventAsync("onFlip", function()
  if stopped then return end
  local now = event.getClock()
  local dt = previous and (now - previous) / 1e6 or 0
  previous = now
  local ok, err = pcall(frame, dt)
  if not ok then stopped = true; log("stopped: " .. tostring(err)); pcall(function() carryOut(mix:release()) end) end
end)

event.registerEventAsync("onMapJump", function() fights:reset() end)

log("started.")
