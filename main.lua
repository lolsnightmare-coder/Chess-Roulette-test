-- Chess Roulette. Start here.
-- The game code is split into small files under src/.
-- README.md explains what each file does.
--
-- The game is plain Lua. The Cupid editor is a web page, and a tap there can
-- send a touch event and a mouse event. The game must use only one of them.
-- The finger position is kept for the hover tints.

local App = require("src.ui.app")

local lastTouch = {time = -1, x = -100, y = -100}

-- A tap in the browser can arrive as a touch event and a mouse event.
-- Keep the touch and drop the one mouse event that copies it. Later mouse
-- clicks always count, even two fast clicks on the same square.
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

-- Some browser builds have no mouse position. This must never stop the game.
local function movePointer(x, y)
    if love.mouse.setPosition then
        pcall(love.mouse.setPosition, x, y)
    end
end

-- The pictures, the sounds and the font live in assets.love. LÖVE does not
-- mount a package that sits in the game folder by its name. So read the bytes
-- and mount them from memory, at the top path, so "assets/..." still works.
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

-- Stop the game while the window is in the background.
function love.focus(focused)
    App.setFocus(focused)
end

-- Touch support: a finger press acts like a mouse click.
-- The finger position also becomes the mouse position, so the hover tints
-- and the hand lift follow the finger.
function love.touchpressed(id, x, y, dx, dy, pressure)
    movePointer(x, y)
    tap(x, y, 1, true)
end

function love.touchmoved(id, x, y, dx, dy, pressure)
    movePointer(x, y)
end

function love.toucherased(id, x, y, dx, dy)
    -- Keep the last known position for the hover tints.
end
