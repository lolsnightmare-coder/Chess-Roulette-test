function love.conf(t)
    t.version = "11.5"
    t.identity = "chess-roulette"
    t.window.title = "Chess Roulette"
    t.window.width = 1000
    t.window.height = 800
    t.window.resizable = true
    t.window.minwidth = 600
    t.window.minheight = 600
    t.modules.joystick = false
    t.modules.physics = false
end

-- Under --frames, print errors and exit 1 instead of the blue error screen.
if arg and table.concat(arg, " "):find("--frames", 1, true) then
    function love.errorhandler(msg)
        print("ERROR: " .. tostring(msg) .. debug.traceback("", 2))
        return function() return 1 end
    end
end
