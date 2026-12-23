-- Tests for the tap filter in main.lua.
-- Run from the project root:  lua5.1 test/run_input.lua

package.path = "./?.lua;./?/init.lua;" .. package.path

local pass, fail = 0, 0
local function ok(name, cond, detail)
    if cond then
        pass = pass + 1
        print("PASS  " .. name)
    else
        fail = fail + 1
        print("FAIL  " .. name .. (detail and ("  -- got " .. tostring(detail)) or ""))
    end
end

local clicks = 0
package.loaded["src.ui.app"] = {
    mousepressed = function() clicks = clicks + 1 end,
    keypressed = function() end,
    wheelmoved = function() end,
    setFocus = function() end,
}

local now = 0
love = {
    timer = {getTime = function() return now end},
    mouse = {},
    graphics = {},
    filesystem = {},
    data = {},
    event = {},
}

dofile("main.lua")

-- A browser tap sends a touch event and then a mouse event at the same spot.
love.touchpressed(1, 100, 200, 0, 0, 1)
love.mousepressed(100, 200, 1, 0, 0)
ok("a touch and its mouse copy give one click", clicks == 1, clicks)

-- Two real mouse clicks on the same square, 50 ms apart, both count.
now = now + 0.05
love.mousepressed(100, 200, 1, 0, 0)
ok("a fast second mouse click is kept", clicks == 2, clicks)
now = now + 0.02
love.mousepressed(100, 200, 1, 0, 0)
ok("two fast mouse clicks both count", clicks == 3, clicks)

-- A mouse click far from the touch is not a copy.
love.touchpressed(1, 100, 200, 0, 0, 1)
now = now + 0.01
love.mousepressed(400, 500, 1, 0, 0)
ok("a mouse click far from the touch counts", clicks == 5, clicks)

-- A later mouse click at the touch spot counts again.
now = now + 1.0
love.mousepressed(100, 200, 1, 0, 0)
ok("a mouse click after the touch window counts", clicks == 6, clicks)

print("")
print("pass " .. pass .. ", fail " .. fail)
os.exit(fail == 0 and 0 or 1)
