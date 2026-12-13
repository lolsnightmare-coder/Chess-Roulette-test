-- Chess Roulette. Start here.
-- The game code is split into small files under src/.
-- README.md explains what each file does.

local App = require("src.ui.app")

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
    App.mousepressed(x, y, button)
end

function love.wheelmoved(dx, dy)
    App.wheelmoved(dx, dy)
end

function love.keypressed(key)
    App.keypressed(key)
end

-- Touch support: a finger press acts like a mouse click.
-- The touch position is also set as the mouse position, so the
-- hover tints and hand lift follow the finger.
function love.touchpressed(id, x, y, dx, dy, pressure)
    love.mouse.setPosition(x, y)
    App.mousepressed(x, y, 1)
end

function love.touchmoved(id, x, y, dx, dy, pressure)
    love.mouse.setPosition(x, y)
end

function love.toucherased(id, x, y, dx, dy)
    -- Keep the last known position for hover.
end
