-- Tells whether an enemy is fighting the party.
local M = {}
M.__index = M

local RESCAN_SECONDS = 1

function M.new(memory, addresses) return setmetatable({ memory = memory, at = addresses, sinceScan = 0 }, M) end

function M:reset() self.known = nil end

function M:scan()
  local m, s, a = self.memory, self.at.save, self.at.actors
  if m.readU64(s.pointer) ~= s.party or m.readU32(s.party) ~= s.marker then return nil end
  local base, count, members = m.readU64(a.poolPointer), m.readS32(a.count), {}
  if base == 0 or count <= 0 or count > a.maxCount then return nil end
  for slot = 0, s.slotCount - 1 do
    local id = m.readU16(s.party + s.slots + 2 * slot) & 0xFF
    if id <= s.maxMember then members[s.party + s.records + id * s.recordSize] = true end
  end
  local known = { base = base, party = {}, enemies = {} }
  for i = 0, count - 1 do
    local actor = base + i * a.stride
    local record = m.readU64(actor + a.record)
    if record ~= 0 then
      local list = members[record] and known.party or m.readU8(record + a.recordSide) == 1 and known.enemies
      if list then list[#list + 1] = { actor = actor, record = record } end
    end
  end
  return known
end

function M:targetOf(actor)
  local m, h = self.memory, self.at.handles
  local handle = m.readU32(actor + self.at.actors.targetHandle)
  if handle == 0 or (m.readU8(h.gate) & 0x10) == 0 then return nil end
  local class, index, generation = (handle >> 16) & 0xF, handle & 0xFFFF, (handle >> 20) & 0x7FF
  if class >= 5 then return nil end
  local manager = h.manager + class * h.stride
  local list = m.readU64(manager + 8)
  if list == 0 or m.readU64(manager) == 0 or (m.readU8(manager + 0x10) & 1) == 0 then return nil end
  if index >= m.readS32(manager + 0x20) or index >= m.readS32(list) then return nil end
  local wrapper = m.readU64(list + 8 + 8 * index)
  if wrapper == 0 or m.readU16(wrapper + h.generation) ~= generation then return nil end
  return m.readU64(wrapper + h.actor)
end

-- An actor slot whose record changed has been reused.
function M:isFighting(entry)
  local m, a = self.memory, self.at.actors
  return m.readU64(entry.actor + a.record) == entry.record and (m.readU8(entry.actor + a.flags) & 0x10) ~= 0
    and m.readS32(entry.record + a.recordHp) > 0
end

function M:check(dt)
  local m, s = self.memory, self.at.state
  if m.readU8(s.gameState) ~= 2 or m.readU32(s.mapLoadState) ~= 1 then self:reset(); return false end
  self.sinceScan = self.sinceScan + dt
  if not self.known or self.known.base ~= m.readU64(self.at.actors.poolPointer) or self.sinceScan >= RESCAN_SECONDS then
    self.known, self.sinceScan = self:scan(), 0
    if not self.known then return false end
  end
  local party, targeted = {}, {}
  for _, entry in ipairs(self.known.party) do
    if self:isFighting(entry) then
      party[entry.actor] = true
      targeted[self:targetOf(entry.actor) or 0] = true
    end
  end
  local weaponsNeeded = (m.readU8(s.weaponFlags) & 0x04) ~= 0
  for _, entry in ipairs(self.known.enemies) do
    if self:isFighting(entry) and (party[self:targetOf(entry.actor) or 0] or weaponsNeeded and targeted[entry.actor]) then
      return true
    end
  end
  return false
end

return M
