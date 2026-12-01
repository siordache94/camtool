--[[
  The hand-off between the CamTool 3 app and its chaser-camera script.

  The one module that knows how the two halves talk, so both sides use the
  same code and a test can drive either. Two channels, as the research page
  (camera-host-research-2026-12-01) suggested:

    the file    the timeline, as the camera document JSON. Big, survives a
                reload, written only when the document changes.
    the struct  an ac.connect block in the Shared namespace: a version counter
                that says "the file changed", an on/off switch, and what the
                script reports back (version it applied, camera it has live,
                the AC camera it handed the view to).

  The app calls publish and setActive. The script calls poll and report.

  Every global is read through `deps`, so tests hand in fakes.
]]

local data = require('core/data')
local serialise = require('core/serialise')

local handoff = {}

---Where the timeline goes. Outside apps/lua/CamTool3, which the sync script
---mirrors with /MIR and would wipe it.
handoff.FILE = 'extension/state/camtool3/chaser_timeline.json'

handoff.KEY = 'camtool3.chaser_v1'

---Nothing live, nothing handed over.
handoff.NO_CAMERA = -1

---@param deps table|nil @{ ac, io, JSON } -- defaults to the globals
function handoff.open(deps)
  deps = deps or {}
  local ac = deps.ac or _G.ac
  local h = {
    io = deps.io or _G.io,
    JSON = deps.JSON or _G.JSON,
    seen = 0,
  }
  -- Both sides declare the same layout; the key is what joins them.
  h.struct = ac.connect({
    ac.StructItem.key(handoff.KEY),
    version = ac.StructItem.uint32(),
    active = ac.StructItem.boolean(),
    appliedVersion = ac.StructItem.uint32(),
    activeCam = ac.StructItem.int32(),
    handedTo = ac.StructItem.int32(),
  }, false, ac.SharedNamespace.Shared)
  return h
end

---App side: write the timeline and tell the script it changed.
---@param h table @from handoff.open
---@param doc table @a migrated camera document
---@return boolean ok, string|nil error
function handoff.publish(h, doc)
  local ok, text = pcall(serialise.toJson, doc)
  if not ok then return false, tostring(text) end
  if not h.io.save(handoff.FILE, text, true) then
    return false, 'could not write ' .. handoff.FILE
  end
  h.struct.version = h.struct.version + 1
  return true, nil
end

---App side: switch the script on or off. Off, it leaves the camera alone.
function handoff.setActive(h, on)
  h.struct.active = on == true
end

---Script side: has a new timeline arrived, and is the script switched on?
---
---The file is read only when the version moved, never per frame. A read that
---fails is retried next frame, so a half-written file costs a frame, not the
---timeline.
---@param h table @from handoff.open
---@return table|nil doc @the new document, only on the frame it arrives
---@return boolean active
function handoff.poll(h)
  local s = h.struct
  local active = s.active
  local version = s.version
  if version == h.seen then return nil, active end

  local text = h.io.load(handoff.FILE)
  local parsed = text and h.JSON.parse(text)
  if type(parsed) ~= 'table' then return nil, active end
  local ok, doc = pcall(data.load, parsed)
  if not ok then return nil, active end

  h.seen = version
  s.appliedVersion = version
  return doc, active
end

---Script side: report what is live, for the app's panel.
function handoff.report(h, activeCam, handedTo)
  h.struct.activeCam = activeCam or handoff.NO_CAMERA
  h.struct.handedTo = handedTo or handoff.NO_CAMERA
end

return handoff
