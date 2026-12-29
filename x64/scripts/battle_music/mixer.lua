-- Decides when the battle song takes over from the field song and gives back. Never touches game memory.
-- The battle song is loaded once a fight has lasted a moment, starts when the game has it ready, and is let go
-- afterwards; the next fight picks it up where it began to fade. The field song only goes down once there is something to replace it.
local M = {}
M.__index = M

local START_SECONDS, CALM_SECONDS = 0.5, 6   -- a fight has to last, and be over, this long
local FIELD_DOWN, BATTLE_UP = 1.5, 1         -- length of the fades
local FIELD_UP, BATTLE_DOWN, CUT = 3, 2.5, 1
local LOAD_SECONDS = 10                      -- longer than this and the song will not come
local MARGIN = 0.3
local SAVE_SECONDS = 1                       -- how often its place is saved, as leaving the area drops the song
local FULL = 127
local DIMMED, DIM_SECONDS = 50, 1             -- what the game does to the field song while the party menu is open
M.READY = 5                                  -- what the game calls a loaded song

function M.new(songs, battleSong)
  return setmetatable({ songs = songs, battle = battleSong, state = "idle", dimmed = false, fighting = 0, calm = 0, time = 0 }, M)
end

local function enter(self, state) self.state, self.time = state, 0 end

local function field(self, volume, seconds) return { song = self.song, volume = volume, seconds = seconds } end
local function battle(volume, seconds) return { volume = volume, seconds = seconds } end

-- Some ways of starting a song leave the game's volume at 0.
local function usual(self) return self.volume > 0 and self.volume or FULL end

-- `now` = { fighting, song = number of the song that plays, volume = what the game wants it at,
--           dimmed = the party menu is open and turns that volume down,
--           slot = how far the game is with the battle song, nil while it is not loaded }
-- Returns what to do, or nil: { load, play, save, free = booleans, battle, field = { song, volume, seconds } }
function M:update(now, dt)
  -- Another song, or a volume the game has set itself: a scene is in charge.
  local taken = now.song ~= self.song or now.volume ~= self.volume
  local turned = now.dimmed ~= self.dimmed
  self.dimmed = now.dimmed
  -- The game fades the field song when the menu opens and closes, so that one has to be silenced again both times.
  if self.state == "playing" and turned and not taken then
    return { battle = battle(now.dimmed and DIMMED or FULL, DIM_SECONDS), field = field(self, 0, DIM_SECONDS) }
  end
  -- Nothing can be told about the fight from inside the menu, so it waits.
  if now.dimmed and not taken and self.state ~= "ending" then return nil end

  self.time = self.time + dt
  if not now.dimmed then
    self.fighting = now.fighting and self.fighting + dt or 0
    self.calm = now.fighting and 0 or self.calm + dt
    if not now.fighting then self.handsOff = false end
  end

  if self.state == "idle" then
    self.song, self.volume = now.song, now.volume
    if self.fighting < START_SECONDS or self.handsOff or not self.songs[now.song] or self.failed == now.song then return nil end
    if now.slot then return nil end  -- the game has loaded it for itself
    enter(self, "loading")
    return { load = true }
  elseif self.state == "loading" then
    if taken or not now.fighting or self.time > LOAD_SECONDS then
      if self.time > LOAD_SECONDS then self.failed = self.song end
      self.handsOff = taken
      enter(self, "idle")
      return { free = true }
    end
    if now.slot ~= M.READY then return nil end
    enter(self, "playing")
    return { play = true, battle = battle(FULL, BATTLE_UP), field = field(self, 0, FIELD_DOWN) }
  elseif self.state == "playing" then
    if now.song == self.battle then enter(self, "idle"); self.handsOff = true; return nil end  -- the game plays it now
    if taken then
      self.handsOff, self.ending = true, CUT
      enter(self, "ending")
      return { battle = battle(0, CUT) }
    end
    if now.slot ~= M.READY then enter(self, "idle"); return { field = field(self, usual(self), FIELD_UP) } end
    if self.calm < CALM_SECONDS then
      if self.time < SAVE_SECONDS then return nil end
      self.time = 0
      return { save = true }
    end
    self.ending = BATTLE_DOWN
    enter(self, "ending")
    return { save = true, battle = battle(0, BATTLE_DOWN), field = field(self, usual(self), FIELD_UP) }
  end
  if now.song == self.battle then enter(self, "idle"); return nil end
  if now.fighting and self.ending == BATTLE_DOWN and not taken and now.slot == M.READY then
    enter(self, "playing")
    return { battle = battle(FULL, BATTLE_UP), field = field(self, 0, FIELD_DOWN) }
  end
  if self.time < self.ending + MARGIN then return nil end
  enter(self, "idle")
  return { free = true }
end

-- Puts everything back now, for when the mod has to stop.
function M:release()
  if self.state == "idle" then return nil end
  local order = { free = true, field = self.state == "playing" and field(self, self.dimmed and DIMMED or usual(self), FIELD_UP) or nil }
  enter(self, "idle")
  return order
end

return M
