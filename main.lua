-- Chess Roulette. Start here.
-- The game code is split into small files under src/.
-- README.md explains what each file does.
--
-- Cupid runs this game in a browser. Two browser problems are handled here:
-- a tap can send a touch event and a mouse event (the game must use one),
-- and the game must keep the finger position for the hover tints.

local App = require("src.ui.app")

local lastTap = {time = -1, x = -100, y = -100}

-- A tap in the browser can arrive as a touch event and as a mouse event.
-- Keep the first one only, or the game gets two clicks for one finger.
local function tap(x, y, button)
    local now = love.timer.getTime()
    if now - lastTap.time < 0.15
        and math.abs(x - lastTap.x) < 8
        and math.abs(y - lastTap.y) < 8 then
        return
    end
    lastTap.time, lastTap.x, lastTap.y = now, x, y
    App.mousepressed(x, y, button)
end

-- Some browser builds have no mouse position. This must never stop the game.
local function movePointer(x, y)
    if love.mouse.setPosition then
        pcall(love.mouse.setPosition, x, y)
    end
end

function love.load()
    App.load()
end

function love.update(dt)
    App.update(dt)
end

function love.draw()
    App.draw()
end

function love.mousepressed(x, y, button)
    tap(x, y, button)
end

function love.wheelmoved(dx, dy)
    App.wheelmoved(dx, dy)
end

function love.keypressed(key)
    App.keypressed(key)
end

-- Touch support: a finger press acts like a mouse click.
-- The finger position also becomes the mouse position, so the hover tints
-- and the hand lift follow the finger.
function love.touchpressed(id, x, y, dx, dy, pressure)
    movePointer(x, y)
    tap(x, y, 1)
end

function love.touchmoved(id, x, y, dx, dy, pressure)
    movePointer(x, y)
end

function love.toucherased(id, x, y, dx, dy)
    -- Keep the last known position for the hover tints.
end
