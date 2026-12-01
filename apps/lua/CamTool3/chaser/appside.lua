--[[
  The app's half of the chaser hand-off, as one panel block.

  Spike scope: a button publishes the document in hand, a checkbox switches the
  chaser script on. Publishing on every edit comes later, when the app is
  rearchitected; until then the person editing presses the button.

  Kept out of CamTool3.lua on purpose: that file only shrinks.
]]

local handoff = require('chaser/handoff')

local appside = { link = nil, opened = false, message = nil }

local function open()
  if appside.opened then return appside.link end
  appside.opened = true
  if ac.connect == nil or ac.StructItem == nil then return nil end
  local ok, link = pcall(handoff.open)
  if ok then appside.link = link end
  return appside.link
end

---Draw the block. Safe to call every frame.
---@param doc table|nil @the document in hand
function appside.draw(doc)
  ui.header('Chaser camera (spike)')
  local link = open()
  if link == nil then
    ui.text('hand-off unavailable in this build')
    return
  end

  if doc ~= nil and ui.button('Publish to chaser camera') then
    local ok, err = handoff.publish(link, doc)
    appside.message = ok and 'published' or tostring(err)
  end
  if ui.checkbox('Chaser camera drives', link.struct.active) then
    handoff.setActive(link, not link.struct.active)
  end
  if appside.message ~= nil then ui.text(appside.message) end

  local s = link.struct
  ui.text(string.format('published v%d, applied v%d, live camera %d, handed to %d',
    s.version, s.appliedVersion, s.activeCam, s.handedTo))
end

return appside
