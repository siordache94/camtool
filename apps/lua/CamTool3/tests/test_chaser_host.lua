--[[
  The chaser-camera host, driven through a fake script.update(dt) over one
  committed trace (tests/fixtures/trace_seb, a real Silverstone lap).

  The host is meant to be a thin adapter, so the main check is exactly that:
  the camera it writes is, frame for frame, what core/playback says for the
  same inputs. What these tests cannot say is whether CSP honours any of it;
  that is the in-game checklist in apps/docs/camtool/chaser-spike-2026-12-01.md.
]]

local runner = require('tests/runner')
local dataModule = require('core/data')
local playbackCore = require('core/playback')
local replaytime = require('core/replaytime')
local serialise = require('core/serialise')
local handoff = require('chaser/handoff')

local test, eq = runner.test, runner.eq

local TRACE = require('tests/fixtures/trace_seb')
local CAMERA_FILE = require('tests/fixtures/camera_file_seb')

local FRAMES = 900
local FRAME_MS = 16.6

--------------------------------------------------------------------------------
-- A fake CSP, just big enough for the chaser script
--------------------------------------------------------------------------------

local DEFAULTS = { uint32 = 0, int32 = 0, boolean = false }

---@return table world @what the script sees, and what it did
local function newWorld()
  local files = {}
  local parsedFrom = {}
  local world = {
    files = files,
    sim = {
      isReplayActive = true, focusedCar = 0, carsCount = 1,
      replayCurrentFrame = 0, replayFrameMs = FRAME_MS, dt = 0,
      replayPlaybackRate = 1,
    },
    car = { position = { x = 0, y = 0, z = 0 }, splinePosition = 0, isInPitlane = false },
    camera = {},
    asked = {},
  }

  -- Every struct is shared by key, as the Shared namespace does.
  local structs = {}
  local fakeAc = {
    StructItem = {
      key = function(k) return { key = k } end,
      uint32 = function() return 'uint32' end,
      int32 = function() return 'int32' end,
      boolean = function() return 'boolean' end,
    },
    SharedNamespace = { Shared = 'shared' },
    CameraMode = { Drivable = 'Drivable', Car = 'Car', Free = 'Free' },
    connect = function(layout)
      local key = layout[1].key
      if structs[key] == nil then
        local s = {}
        for name, kind in pairs(layout) do
          if name ~= 1 then s[name] = DEFAULTS[kind] end
        end
        structs[key] = s
      end
      return structs[key]
    end,
    getSim = function() return world.sim end,
    getCar = function() return world.car end,
    Camera = world.camera,
    setCurrentCamera = function(mode) world.asked[#world.asked + 1] = { 'camera', mode } end,
    setCurrentDrivableCamera = function(n) world.asked[#world.asked + 1] = { 'drivable', n } end,
    setCurrentCarCamera = function(n) world.asked[#world.asked + 1] = { 'car', n } end,
  }

  world.deps = {
    ac = fakeAc,
    io = {
      save = function(path, text) files[path] = text return true end,
      load = function(path) return files[path] end,
    },
    -- The text the app wrote is parsed back to the fixture it came from; a
    -- real parser is CSP's, not ours.
    JSON = { parse = function(text) return parsedFrom[text] end },
  }
  world.expectParse = function(raw)
    parsedFrom[serialise.toJson(dataModule.load(raw))] = raw
  end
  world.fakeAc = fakeAc
  return world
end

---Run the host inside a fake world, the way chaser/camera.lua does.
---@return table world, table host, function tick
local function boot(opts)
  opts = opts or {}
  require('tests/fakes/csp').installGlobals()
  local world = newWorld()
  local previousAc = _G.ac
  _G.ac = world.fakeAc

  local host = require('chaser/host')
  local h = host.new({ handoff = handoff.open(world.deps) })

  -- The app's half of the hand-off.
  local appLink = handoff.open(world.deps)
  local raw = opts.raw or CAMERA_FILE
  world.expectParse(raw)
  local doc = dataModule.load(raw)
  if opts.edit then opts.edit(doc) end
  if opts.edit then
    -- An edited document is a different text; teach the fake parser it.
    world.deps.JSON.parse = function() return doc end
  end
  eq(handoff.publish(appLink, doc), true)
  if opts.active ~= false then handoff.setActive(appLink, true) end

  local function tick(row, i)
    world.sim.replayCurrentFrame = row.f
    world.sim.dt = row.dt
    world.car.position = { x = row.carpos0[1], y = row.carpos0[2], z = row.carpos0[3] }
    world.car.splinePosition = row.x
    -- script.update(dt, cameraIndex) as CSP calls it.
    host.update(h, row.dt, 1)
  end

  return world, h, tick, function() _G.ac = previousAc end, doc, appLink
end

--------------------------------------------------------------------------------
-- Tests
--------------------------------------------------------------------------------

test('chaser host: the camera it writes is what core/playback says, frame for frame', function()
  local world, _, tick, restore, doc = boot()

  -- The same inputs, straight through the core with no adapter.
  local state = playbackCore.new()
  playbackCore.applyMode(state, doc.interpolation_mode)
  local clock = replaytime.new()
  local pitlane = require('core/pitlane')
  local angles = require('core/angles')
  local input = {}

  local frames = {}
  for i = 1, FRAMES do frames[i] = TRACE.frames[i] end

  local compared = 0
  for i, row in ipairs(frames) do
    tick(row, i)

    local c = row.carpos0
    input.replayPos = replaytime.update(clock, row.f, FRAME_MS, row.dt)
    input.frameMs = FRAME_MS
    input.trackPos = row.x
    input.carX, input.carY, input.carZ = c[1], c[3], c[2]
    input.inPitlane = pitlane.isCarInPitlane(doc, row.x, c[1], c[3], false)
    input.replayRate = 1
    input.clock = row.f * FRAME_MS / 1000
    if not state.haveAim then
      -- The fake camera has no direction before the first write.
      input.seedHeading, input.seedPitch = nil, nil
    end
    local out = playbackCore.frame(state, doc, input)

    if out.active and out.x ~= nil then
      local cam = world.camera
      eq(cam.position.x, out.x, 'frame ' .. i .. ' x')
      eq(cam.position.y, out.z, 'frame ' .. i .. ' y (AC is Y up)')
      eq(cam.position.z, out.y, 'frame ' .. i .. ' z')
      eq(cam.direction.x, out.lookX, 'frame ' .. i .. ' look')
      eq(cam.up.y, out.upY, 'frame ' .. i .. ' up')
      if out.fov ~= nil then eq(cam.fov, out.fov, 'frame ' .. i .. ' fov') end
      compared = compared + 1
    end
  end
  restore()
  eq(compared > FRAMES * 0.9, true, 'almost every frame should have a camera, got ' .. compared)
end)

test('chaser host: every value written over the trace is finite', function()
  local world, _, tick, restore = boot()
  local function finite(v) return v == v and v > -math.huge and v < math.huge end
  for i = 1, FRAMES do
    tick(TRACE.frames[i], i)
    local cam = world.camera
    if cam.position ~= nil then
      eq(finite(cam.position.x) and finite(cam.position.y) and finite(cam.position.z),
        true, 'position, frame ' .. i)
      eq(finite(cam.direction.x) and finite(cam.direction.y) and finite(cam.direction.z),
        true, 'direction, frame ' .. i)
    end
  end
  restore()
end)

test('chaser host: switched off, it never touches the camera', function()
  local world, _, tick, restore = boot({ active = false })
  for i = 1, 60 do tick(TRACE.frames[i], i) end
  restore()
  eq(world.camera.position, nil)
  eq(world.camera.direction, nil)
end)

test('chaser host: outside a replay it leaves the camera alone', function()
  local world, _, tick, restore = boot()
  world.sim.isReplayActive = false
  for i = 1, 60 do tick(TRACE.frames[i], i) end
  restore()
  eq(world.camera.position, nil)
end)

test('chaser host: a scrub drops the car history, as playback.jumped does', function()
  local world, h, tick, restore = boot()
  for i = 1, 100 do tick(TRACE.frames[i], i) end
  local before = #h.pb.carHistory
  -- Jump a minute of replay ahead.
  local row = TRACE.frames[600]
  tick(row, 600)
  restore()
  -- The history restarted: it holds this frame's car, not a hundred old ones.
  eq(#h.pb.carHistory < before or #h.pb.carHistory <= 1, true,
    'history should restart after a scrub, was ' .. before .. ' now ' .. #h.pb.carHistory)
end)

test('chaser hand-off: publish bumps the version, the script applies it once and reports', function()
  local world, h, tick, restore, _, appLink = boot()
  eq(appLink.struct.version, 1)
  tick(TRACE.frames[1], 1)
  eq(appLink.struct.appliedVersion, 1)
  eq(appLink.struct.activeCam ~= handoff.NO_CAMERA, true, 'the live camera is reported')

  -- No new version, no new read.
  local reads = 0
  local load = world.deps.io.load
  world.deps.io.load = function(p) reads = reads + 1 return load(p) end
  for i = 2, 30 do tick(TRACE.frames[i], i) end
  eq(reads, 0, 'the file is not read per frame')
  restore()
end)

test('chaser hand-off: a timeline that cannot be read is retried, not lost', function()
  local world, _, _, restore, doc, appLink = boot()
  local good = world.files[handoff.FILE]
  world.files[handoff.FILE] = '{ half written'
  local script = handoff.open(world.deps)
  script.seen = 0
  local got = handoff.poll(script)
  eq(got, nil)
  eq(script.seen, 0, 'the version is not consumed by a failed read')

  world.files[handoff.FILE] = good
  world.deps.JSON.parse = function() return doc end
  got = handoff.poll(script)
  restore()
  eq(type(got), 'table')
  eq(script.struct.appliedVersion, appLink.struct.version)
end)

test('chaser hand-off: a camera that hands over to an AC camera asks for it and stops writing', function()
  local world, h, tick, restore = boot({
    edit = function(doc)
      for _, camera in ipairs(doc.pos) do camera.camera_use_specific_cam = 12 end
    end,
  })
  tick(TRACE.frames[1], 1)
  tick(TRACE.frames[2], 2)
  restore()

  -- Asked once, not every frame: drivable camera 3 (subjective, F1 family).
  local drivable = 0
  for _, ask in ipairs(world.asked) do
    if ask[1] == 'drivable' then drivable = drivable + 1; eq(ask[2], 3) end
  end
  eq(drivable, 1)
  eq(world.camera.position, nil, 'the script does not move a camera it handed away')
  eq(h.link.struct.handedTo, 12)
end)

test('chaser app side: the panel block publishes and switches the script on', function()
  local world, _, _, restore, doc = boot({ active = false })
  local appside = require('chaser/appside')
  appside.opened, appside.link = false, nil

  local pressed = { ['Publish to chaser camera'] = true, ['Chaser camera drives'] = true }
  local texts = {}
  local previousUi = _G.ui
  _G.ui = {
    header = function() end,
    text = function(t) texts[#texts + 1] = t end,
    button = function(label) return pressed[label] end,
    checkbox = function(label) return pressed[label] end,
  }
  -- The block opens the hand-off with the globals, as it does in game.
  local previousIo, previousJson = _G.io, _G.JSON
  _G.io = setmetatable({ save = world.deps.io.save, load = world.deps.io.load },
    { __index = previousIo })
  _G.JSON = world.deps.JSON
  appside.draw(doc)
  _G.ui, _G.io, _G.JSON = previousUi, previousIo, previousJson
  restore()

  eq(appside.link.struct.active, true)
  eq(appside.link.struct.version, 2, 'boot published once, the button once more')
  eq(texts[#texts]:find('published v2', 1, true) ~= nil, true)
end)
