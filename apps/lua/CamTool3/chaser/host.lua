--[[
  The chaser-camera host: a thin adapter between CSP's per-frame callback and
  core/playback.

  All the camera maths is core/playback; all the replay clock is
  core/replaytime. This reads the replay and the followed car out of CSP, hands
  them to the core as plain numbers, and writes the answer to ac.Camera.
  Nothing here decides where the camera goes.

  Coordinates: the core is CamTool's own, Z up; AC is Y up. toWorld swaps them,
  as CamTool3.lua does.
]]

local playbackCore = require('core/playback')
local replaytime = require('core/replaytime')
local pitlane = require('core/pitlane')
local angles = require('core/angles')
local cameramode = require('core/cameramode')
local handoff = require('chaser/handoff')

local host = {}

---@param deps table|nil @{ handoff = <open handoff> } for tests
function host.new(deps)
  deps = deps or {}
  return {
    link = deps.handoff or handoff.open(),
    pb = playbackCore.new(),
    clock = replaytime.new(),
    pbIn = {},
    doc = nil,
    lastFrame = nil,
    handedTo = nil,
  }
end

local function toWorld(x, y, z)
  return vec3(x, z, y)
end

---How much replay time this frame: sim.dt is the replay's own step (0 while
---paused, scaled by slow motion), the same clock the app uses.
local function replayDelta(sim)
  local d = sim.dt
  return (type(d) == 'number' and d > 0) and d or 0
end

---Ask AC for one of its own cameras, as the app does for a hand-over. The
---script stops ticking once AC leaves the chase slot, so there is no way back
---from here: that is one of the things the spike is for.
local function handOver(h, entry)
  h.handedTo = entry.value
  ac.setCurrentCamera(ac.CameraMode[entry.mode])
  if entry.drivable ~= nil then ac.setCurrentDrivableCamera(entry.drivable) end
  if entry.carCamera ~= nil then ac.setCurrentCarCamera(entry.carCamera) end
end

---One frame. Registered as script.update in chaser/camera.lua.
---@param h table @from host.new
---@param dt number @frame time, unused: the replay clock is sim.dt
function host.update(h, dt)
  local newDoc, active = handoff.poll(h.link)
  if newDoc ~= nil then
    h.doc = newDoc
    playbackCore.applyMode(h.pb, newDoc.interpolation_mode)
  end
  if not active or h.doc == nil then return end

  local sim = ac.getSim()
  if not sim.isReplayActive then return end

  local index = sim.focusedCar
  local car = index ~= nil and index >= 0 and ac.getCar(index) or nil
  if car == nil then return end

  local frame = sim.replayCurrentFrame
  -- A scrub: the car history is about a stretch of track it has left.
  if h.lastFrame ~= nil and math.abs(frame - h.lastFrame) >= replaytime.JUMP then
    playbackCore.jumped(h.pb)
  end
  h.lastFrame = frame

  local pbIn = h.pbIn
  pbIn.replayPos = replaytime.update(h.clock, frame, sim.replayFrameMs, replayDelta(sim))
  pbIn.frameMs = sim.replayFrameMs
  pbIn.trackPos = car.splinePosition
  local p = car.position
  pbIn.carX, pbIn.carY, pbIn.carZ = p.x, p.z, p.y
  pbIn.inPitlane = pitlane.isCarInPitlane(h.doc, pbIn.trackPos, pbIn.carX, pbIn.carY,
    car.isInPitlane == true)
  pbIn.replayRate = sim.replayPlaybackRate
  pbIn.clock = frame * sim.replayFrameMs / 1000
  if not h.pb.haveAim then
    local d = ac.Camera.direction
    if d ~= nil then
      pbIn.seedHeading, pbIn.seedPitch = angles.fromLook(d.x, d.y, d.z)
    end
  end

  local out = playbackCore.frame(h.pb, h.doc, pbIn)
  if not out.active then
    handoff.report(h.link, nil, h.handedTo)
    return
  end
  handoff.report(h.link, out.activeCam, h.handedTo)

  local entry = cameramode.find(out.specificCam)
  if entry ~= nil then
    if h.handedTo ~= entry.value then handOver(h, entry) end
    return
  end
  h.handedTo = nil

  if out.x ~= nil then ac.Camera.position = toWorld(out.x, out.y, out.z) end
  ac.Camera.direction = vec3(out.lookX, out.lookY, out.lookZ)
  ac.Camera.up = vec3(out.upX, out.upY, out.upZ)
  if out.fov ~= nil then ac.Camera.fov = out.fov end
end

return host
