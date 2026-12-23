-- settings for the game, keep it simple or the whole thing dies
-- game starts, so a mistake here stops the whole game
function love.conf(t)
    t.identity = "chess-roulette"
    t.window.title = "Chess Roulette"
    t.window.width = 1000
    t.window.height = 800
end
