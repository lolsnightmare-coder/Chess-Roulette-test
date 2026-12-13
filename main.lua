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
