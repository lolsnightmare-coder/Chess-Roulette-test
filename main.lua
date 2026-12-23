-- chess roulette, start here, dont get lost
-- game code split into small files under src/, tidy-ish
-- README.md explains the files, read it maybe
--
-- plain lua game. the cupid editor is a web page, a tap there can
-- send a touch event and a mouse event. use only one of them
-- finger position kept for hover tints

local App = require("src.ui.app")

local lastTouch = {time = -1, x = -100, y = -100}

-- a browser tap can arrive as touch and mouse
-- keep the touch, drop the copycat mouse event. later mouse
-- clicks always count, even two fast ones on the same square
local function tap(x, y, button, fromTouch)
    local now = love.timer.getTime()
    if fromTouch then
        lastTouch.time, lastTouch.x, lastTouch.y = now, x, y
    elseif now - lastTouch.time < 0.5
        and math.abs(x - lastTouch.x) < 8
        and math.abs(y - lastTouch.y) < 8 then
        lastTouch.time = -1
        return
    else
        lastTouch.time = -1
    end
    App.mousepressed(x, y, button)
end

-- some browsers have no mouse position, game must not die
local function movePointer(x, y)
    if love.mouse.setPosition then
        pcall(love.mouse.setPosition, x, y)
    end
end

-- pictures, sounds and font live in assets.love. LÖVE does not
-- mount a package in the game folder by name, so read the bytes
-- and mount from memory, top path, so assets still work
local function mountAssets()
    if not (love.filesystem and love.filesystem.mount) then return end
    if not (love.data and love.data.newFileData) then return end
    local okRead, bytes = pcall(love.filesystem.read, "assets.love")
    if not okRead or not bytes or #bytes == 0 then return end
    local okData, filedata = pcall(love.data.newFileData, bytes, "assets.love")
    if not okData or not filedata then return end
    pcall(love.filesystem.mount, filedata, "", true)
end

function love.load()
    mountAssets()
    App.load()
end

function love.update(dt)
    App.update(dt)
end

function love.draw()
    App.draw()
end

function love.mousepressed(x, y, button)
    tap(x, y, button, false)
end

function love.wheelmoved(dx, dy)
    App.wheelmoved(dx, dy)
end

function love.keypressed(key)
    if key == "f11" then
        App.toggleFullscreen()
    elseif key == "f12" then
        App.screenshot()
    else
        App.keypressed(key)
    end
end

-- stop the game while window is in background
function love.focus(focused)
    App.setFocus(focused)
end

-- touch support: finger press acts like mouse click
-- finger position becomes mouse position, so hover tints
-- and hand lift follow the finger
function love.touchpressed(id, x, y, dx, dy, pressure)
    movePointer(x, y)
    tap(x, y, 1, true)
end

function love.touchmoved(id, x, y, dx, dy, pressure)
    movePointer(x, y)
end

function love.toucherased(id, x, y, dx, dy)
    -- keep last known position for hover tints
end
