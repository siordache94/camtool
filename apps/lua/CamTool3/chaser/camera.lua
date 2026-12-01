-- CamTool 3 chaser-camera script. Replays the timeline the CamTool 3 app hands
-- over while CSP's chase camera slot is current. All logic is in chaser/host.
local host = require('chaser/host')

local h = host.new()

function script.update(dt, cameraIndex)
  host.update(h, dt)
end
