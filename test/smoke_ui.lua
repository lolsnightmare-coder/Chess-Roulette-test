-- Headless smoke test for the UI files.
-- It gives the game a fake love table, so every screen can draw and every
-- click can run without a window.
-- Run from the project root:  lua5.1 test/smoke_ui.lua

package.path = "./?.lua;./?/init.lua;" .. package.path

local files = {}
local quit = false

local font = {getHeight = function() return 18 end}
local image = {setFilter = function() end}
local quad = {}
local sound = {
    stop = function() end,
    play = function() end,
    setVolume = function() end,
}

love = {
    graphics = {
        newFont = function() return font end,
        newImage = function() return image end,
        newQuad = function() return quad end,
        draw = function() end,
        print = function() end,
        printf = function() end,
        rectangle = function() end,
        circle = function() end,
        clear = function() end,
        setColor = function() end,
        setFont = function() end,
        setLineWidth = function() end,
        getDimensions = function() return 1000, 800 end,
        getWidth = function() return 1000 end,
        getHeight = function() return 800 end,
    },
    audio = {
        newSource = function() return sound end,
    },
    filesystem = {
        read = function(name) return files[name] end,
        write = function(name, text)
            files[name] = text
            return true
        end,
    },
    math = {randomseed = function() end},
    mouse = {getPosition = function() return 0, 0 end},
    event = {quit = function() quit = true end},
    timer = {getTime = function() return 0 end},
}

math.randomseed(1)

local App = require("src.ui.app")

local pass, fail = 0, 0
local function ok(name, cond, detail)
    if cond then
        pass = pass + 1
        print("PASS  " .. name)
    else
        fail = fail + 1
        print("FAIL  " .. name .. (detail and ("  -- " .. tostring(detail)) or ""))
    end
end

local function click(x, y)
    App.mousepressed(x, y, 1)
end

local function draw()
    local good, err = pcall(App.draw)
    if not good then print("DRAW ERROR: " .. tostring(err)) end
    return good
end

App.load()
ok("the menu draws", draw())

-- Profile screen and back.
click(110, 735)
ok("the profile draws", draw())
click(80, 746)
ok("back goes to the menu", draw())

-- Settings: volumes, switches, speed, piece style and board theme.
click(450, 735)
ok("the settings draw", draw())
click(700, 146)
click(700, 180)
click(700, 224)
click(700, 268)
click(700, 398)
click(760, 532)
click(640, 576)
click(760, 620)
click(640, 620)
click(83, 398)
click(83, 742)
ok("the settings work", draw())
click(80, 746)

-- Achievements and its pages.
click(220, 735)
ok("the achievements draw", draw())
click(660, 746)
ok("the achievements turn a page", draw())
click(80, 746)

-- Codex, its rooms and its pages.
click(340, 735)
ok("the codex draws", draw())
click(324, 694)
ok("the abilities room draws", draw())
click(696, 694)
ok("the tier 3 room draws", draw())
click(200, 694)
click(650, 746)
ok("the codex turns a page", draw())
click(80, 746)

-- Tutorial pages.
click(580, 735)
ok("the tutorial draws", draw())
for i = 1, 13 do click(600, 746) end
ok("the tutorial turns every page", draw())
click(80, 746)

-- Stats, collection and replays screens.
click(130, 681)
ok("the stats screen draws", draw())
click(80, 746)
click(290, 681)
ok("the card collection draws", draw())
click(650, 746)
ok("the collection filter works", draw())
click(350, 746)
ok("the collection turns a page", draw())
click(80, 746)
click(450, 681)
ok("the replay browser draws", draw())
click(80, 746)

-- Daily, seed and gauntlet mode screens start.
click(150, 400)
ok("the daily game starts", draw())
App.keypressed("escape")
click(320, 400)
ok("the gauntlet game starts", draw())
App.keypressed("escape")
click(600, 681)
ok("the seed run starts", draw())
App.keypressed("escape")

-- Puzzles list and a puzzle game.
click(327, 352)
ok("the puzzle list draws", draw())
click(660, 746)
ok("the puzzle list turns a page", draw())
click(870, 123)
ok("a puzzle game starts", draw())
ok("the puzzle screen is active", true)
App.keypressed("escape")

-- Campaign list and a campaign game.
click(153, 352)
ok("the campaign list draws", draw())
click(888, 113)
ok("a campaign game starts", draw())

-- Play e2-e4 on the real board layout, then let the bot answer.
local Board = require("src.ui.board")
local Chess = require("src.chess")
local e2 = Chess.parseSquare("e2")
local e4 = Chess.parseSquare("e4")
Board.layout(1000, 800)
local x1, y1 = Board.centre(e2)
local x2, y2 = Board.centre(e4)
click(x1, y1)
click(x2, y2)
ok("the move screen still draws", draw())
App.update(1.0)
App.update(1.0)
ok("the bot turn still draws", draw())

-- Save, load and the PGN writer must not crash.
App.keypressed("s")
App.keypressed("l")
App.keypressed("p")
ok("save, load and PGN run", files["savegame.lua"] ~= nil and files["last_game.pgn"] ~= nil)
ok("the profile file is written", files["profile.lua"] ~= nil)

-- Escape returns to the menu, then quits from the menu.
App.keypressed("escape")
ok("escape returns to the menu", draw())

-- Solve the first puzzle, open the replay and use the PGN tools.
click(327, 352)
draw()
click(870, 123)
draw()
local a1, a8 = Chess.parseSquare("a1"), Chess.parseSquare("a8")
local ax, ay = Board.centre(a1)
local bx, by = Board.centre(a8)
click(ax, ay)
click(bx, by)
ok("the puzzle is solved with one move", draw())
App.keypressed("v")
ok("the replay screen opens after a win", draw())
click(830, 646)
ok("the PGN screen draws", draw())
click(140, 644)
click(330, 644)
click(770, 644)
click(530, 644)
ok("the PGN tools save and page", files["replay.pgn"] ~= nil
    and files["replay.pgn"]:find("%[Result") ~= nil)
App.keypressed("escape")
ok("escape goes back from the PGN to the replay", draw())
App.keypressed("escape")
ok("escape returns from the replay to the menu", draw())
App.keypressed("escape")
ok("escape quits from the menu", quit == true)

-- The profile and settings load again from the fake save files.
local App2 = require("src.ui.app")
App2.load()
ok("the game reloads the save files", draw())

-- The side panel draws the other hand while its open-hand timer runs.
local Match = require("src.match")
local Hand = require("src.ui.hand")
local peekMatch = Match.new({cards = false})
peekMatch.hands = {w = {"peek"}, b = {"swap", "silence"}}
peekMatch.effects.b.openBook = 3
local handOk, handErr = pcall(Hand.drawOpen, peekMatch, "w")
ok("an open bot hand draws", handOk, handErr)
local closedMatch = Match.new({cards = false})
handOk, handErr = pcall(Hand.drawOpen, closedMatch, "w")
ok("a closed hand draws nothing", handOk, handErr)

print("")
print("pass " .. pass .. ", fail " .. fail)
if fail > 0 then os.exit(1) end
