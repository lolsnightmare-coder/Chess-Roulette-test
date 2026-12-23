-- Headless smoke test for the UI files.
-- It gives the game a fake love table, so every screen can draw and every
-- click can run without a window.
-- Run from the project root:  lua5.1 test/smoke_ui.lua

package.path = "./?.lua;./?/init.lua;" .. package.path

local files = {}
local quit = false
local printed = {}
local lastSound = nil

local font = {getHeight = function() return 18 end}
local image = {setFilter = function() end}
local quad = {}

local function newSound(path)
    local sound = {path = path}
    function sound:stop() end
    function sound:setVolume() end
    function sound:play() lastSound = self.path end
    return sound
end

love = {
    graphics = {
        newFont = function() return font end,
        newImage = function() return image end,
        newQuad = function() return quad end,
        draw = function() end,
        print = function(text) printed[#printed + 1] = tostring(text) end,
        printf = function(text) printed[#printed + 1] = tostring(text) end,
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
        newSource = function(path) return newSound(path) end,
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
local Board = require("src.ui.board")
local Chess = require("src.chess")
local Match = require("src.match")
local Replay = require("src.replay")
local Hand = require("src.ui.hand")
local Screens = require("src.ui.screens")
local state = App._state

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
    printed = {}
    local good, err = pcall(App.draw)
    if not good then print("DRAW ERROR: " .. tostring(err)) end
    return good
end

local function text()
    return table.concat(printed, "\n")
end

local function has(str)
    return text():find(str, 1, true) ~= nil
end

App.load()
ok("the menu draws", draw())
ok("the menu title is drawn", has("Chess Roulette"))

-- Load with no save file shows a message on the menu.
click(695, 735)
ok("a missing save shows a message",
    draw() and state.screen == "menu" and has("No saved game"))

-- Profile screen and back.
click(110, 735)
ok("the profile draws", draw() and state.screen == "profile" and has("PROFILE"))
click(80, 746)
ok("back goes to the menu", draw() and state.screen == "menu")

-- Settings: volume, switches, speed, piece style and board theme.
click(450, 735)
ok("the settings draw", draw() and state.screen == "settings"
    and has("SETTINGS"))
local oldVolume = state.settings.volume
click(700, 138)
ok("the sound volume changes", state.settings.volume ~= oldVolume)
click(700, 180)
ok("all sounds turn off", state.settings.soundOn == false)
click(700, 180)
ok("all sounds turn on", state.settings.soundOn == true)
click(700, 225)
click(700, 225)
click(700, 269)
click(760, 445)
click(760, 489)
click(760, 533)
ok("the settings rows work", draw() and state.settings.style == 2
    and state.settings.speed == 3 and state.settings.theme == 2
    and state.settings.animations == false)
click(80, 746)
ok("settings back returns to the menu", draw() and state.screen == "menu")

-- Achievements and its pages.
click(220, 735)
ok("the achievements draw", draw() and state.screen == "achievements"
    and state.achPage == 1 and has("Page 1 of"))
click(660, 746)
ok("the achievements next page is page 2",
    draw() and state.achPage == 2 and has("Page 2 of"))
click(400, 746)
ok("the achievements prev page is page 1",
    draw() and state.achPage == 1 and not has("Page 2 of"))
click(400, 746)
ok("the achievements page stops at 1", draw() and state.achPage == 1)
click(80, 746)

-- Codex, its rooms and its pages.
click(340, 735)
ok("the codex draws", draw() and state.screen == "codex"
    and state.codexPage == 1 and has("Page 1 of"))
click(650, 746)
ok("the codex next page is page 2",
    draw() and state.codexPage == 2 and has("Page 2 of"))
click(400, 746)
ok("the codex prev page is page 1",
    draw() and state.codexPage == 1 and not has("Page 2 of"))
click(324, 694)
ok("the abilities room draws", draw() and state.codexRoom == 2
    and state.codexPage == 1)
click(650, 746)
draw()
click(580, 694)
ok("a room change resets the codex page",
    draw() and state.codexRoom == 4 and state.codexPage == 1)
click(200, 694)
draw()
click(80, 746)

-- Tutorial pages, including PREV on page 1.
click(580, 735)
ok("the tutorial draws", draw() and state.screen == "tutorial"
    and state.tutorialPage == 1 and has("Page 1 of"))
click(390, 746)
ok("tutorial PREV on page 1 stays on page 1",
    draw() and state.tutorialPage == 1 and has("Page 1 of"))
click(610, 746)
ok("tutorial NEXT goes to page 2",
    draw() and state.tutorialPage == 2 and has("Page 2 of"))
click(390, 746)
ok("tutorial PREV goes back to page 1", draw() and state.tutorialPage == 1)
for _ = 1, 16 do click(610, 746) end
ok("the tutorial stops at the last page",
    draw() and state.tutorialPage == #Screens.TUTORIAL_PAGES)
state.tutorialPage = 2
draw()
ok("the tutorial tells the free start draw", has("free draw at the start"))
state.tutorialPage = 3
draw()
ok("the tutorial says tier 1 starts at move 1",
    has("Move 1: tier 1 cards can appear"))
state.tutorialPage = 7
draw()
ok("the tutorial says the campaign has 24 stages",
    has("twenty-four stages"))
click(80, 746)
ok("tutorial back returns to the menu", draw() and state.screen == "menu")

-- Stats, collection and replays screens.
click(130, 681)
ok("the stats screen draws", draw() and state.screen == "stats"
    and has("STATS"))
click(80, 746)
click(290, 681)
ok("the card collection draws", draw() and state.screen == "collection"
    and state.collectionPage == 1 and has("Page 1 of"))
click(560, 746)
ok("the collection next page is page 2",
    draw() and state.collectionPage == 2 and has("Page 2 of"))
click(560, 746)
ok("the collection next page is page 3",
    draw() and state.collectionPage == 3 and has("Page 3 of"))
click(330, 746)
ok("the collection prev page is page 2",
    draw() and state.collectionPage == 2 and has("Page 2 of"))
click(700, 746)
ok("the collection filter works and resets page",
    draw() and state.collectionOwned == true and state.collectionPage == 1)
click(80, 746)
click(450, 681)
ok("the replay browser draws", draw() and state.screen == "replays")
click(80, 746)

-- A bot game with cards on: the player picks only their own draw.
click(200, 280)
ok("a bot game starts with your draw",
    draw() and state.screen == "play" and state.playMode == "bot"
    and state.game.pending and state.game.pending.colour == "w"
    and has("Pick one card"))
click(200, 400)
ok("your pick opens the bot draw",
    state.game.pending ~= nil and state.game.pending.colour == "b")
ok("the bot draft is hidden",
    draw() and not has("Pick one card")
    and has("The bot is picking a card"))
click(200, 400)
ok("the player cannot pick the bot card",
    state.game.pending ~= nil and state.game.pending.colour == "b"
    and #state.game.hands.b == 0)
App.update(2.0)
ok("the bot picks after its wait",
    draw() and state.game.pending == nil and #state.game.hands.b == 1
    and has("Your turn"))
App.keypressed("escape")
draw()

-- Daily, gauntlet and seed mode screens start.
click(150, 400)
ok("the daily game starts",
    draw() and state.screen == "play" and state.playMode == "daily"
    and state.seed ~= nil)
App.keypressed("escape")
click(320, 400)
ok("the gauntlet game starts",
    draw() and state.screen == "play" and state.playMode == "gauntlet")
App.keypressed("escape")
click(600, 681)
ok("the seed run starts",
    draw() and state.screen == "play" and state.playMode == "seed"
    and state.seed ~= nil)
local savedSeed = state.seed
App.keypressed("s")
state.seed = nil
App.keypressed("l")
ok("load restores the seed, colour and stats",
    draw() and state.seed == savedSeed and state.playerColour == "w"
    and state.stats ~= nil and state.playMode == "seed")
App.keypressed("escape")
draw()

-- Puzzles list, a missed try, a restart and the real solve.
click(327, 352)
ok("the puzzle list opens on page 1",
    draw() and state.screen == "puzzles" and state.puzzlePage == 1
    and has("Page 1 of"))
click(660, 746)
ok("the puzzle list next page is page 2",
    draw() and state.puzzlePage == 2 and has("Page 2 of"))
click(400, 746)
ok("the puzzle list prev page is page 1",
    draw() and state.puzzlePage == 1 and not has("Page 2 of"))
click(870, 123)
ok("a puzzle game starts",
    draw() and state.screen == "play" and state.playMode == "puzzle")

Board.layout(1000, 800)
local a1, a2, a8 = Chess.parseSquare("a1"), Chess.parseSquare("a2"),
    Chess.parseSquare("a8")
local a1x, a1y = Board.centre(a1)
local a2x, a2y = Board.centre(a2)
local a8x, a8y = Board.centre(a8)
local ratingBefore = state.profile.rating
click(a1x, a1y)
click(a2x, a2y)
ok("a wrong puzzle move ends the try",
    draw() and state.puzzleMissed == true and state.finished == true
    and has("Not the solution"))
click(a2x, a2y)
click(a8x, a8y)
ok("no second move after a missed puzzle",
    state.game.chess.board[a8] == "bk" and state.game.chess.board[a1] == nil)
App.keypressed("r")
ok("R restarts a missed puzzle",
    draw() and state.puzzleMissed == false
    and state.game.chess.board[a1] == "wr"
    and state.game.chess.turn == "w")
click(a1x, a1y)
click(a8x, a8y)
ok("the puzzle is solved with one move",
    draw() and state.game.chess.winner == "w" and state.finished
    and state.profile.puzzles.rook_ladder == true)
ok("a puzzle win does not change the rating",
    state.profile.rating == ratingBefore, state.profile.rating)
App.keypressed("v")
ok("the replay screen opens after a win",
    draw() and state.screen == "replay" and has("REPLAY")
    and has("Page 1 of 1"))
click(830, 646)
ok("the PGN screen draws", draw() and state.screen == "pgn")
click(140, 644)
click(330, 644)
click(770, 644)
click(530, 644)
ok("the PGN tools save and page", files["replay.pgn"] ~= nil
    and files["replay.pgn"]:find("%[Result") ~= nil)
App.keypressed("escape")
ok("escape goes back from the PGN to the replay",
    draw() and state.screen == "replay")

-- A long replay pages instead of cutting moves off.
local longEntries = {}
for i = 1, 60 do
    longEntries[#longEntries + 1] = {
        kind = "move", colour = (i % 2 == 1) and "w" or "b",
        fullmove = math.floor((i - 1) / 2) + 1, piece = "p",
        from = Chess.parseSquare("e2"), to = Chess.parseSquare("e4"),
    }
end
state.replay = {entries = longEntries,
    meta = {white = "A", black = "B", result = "*"}}
state.replayMovePage = 1
draw()
ok("a long replay starts on page 1 with the first moves",
    has("Page 1 of 2") and has("22. e4"))
click(680, 646)
ok("a long replay turns to page 2",
    draw() and state.replayMovePage == 2 and has("Page 2 of 2")
    and has("30. e4"))
click(500, 646)
ok("a long replay turns back to page 1",
    draw() and state.replayMovePage == 1 and has("Page 1 of 2"))
App.keypressed("escape")
ok("escape returns from the replay to the menu",
    draw() and state.screen == "menu")

-- A Black-to-move puzzle keeps its colour through save and load.
click(327, 352)
draw()
click(870, 553)
ok("the black puzzle starts with Black to move",
    draw() and state.screen == "play" and state.puzzleId == "black_reply"
    and state.playerColour == "b" and has("Your turn"))
local ratingBeforeBlack = state.profile.rating
App.keypressed("s")
App.keypressed("escape")
draw()
click(695, 735)
ok("load restores the black puzzle colour",
    draw() and state.screen == "play" and state.playerColour == "b")
local g2x, g2y = Board.centre(Chess.parseSquare("g2"))
local h1x, h1y = Board.centre(Chess.parseSquare("h1"))
click(g2x, g2y)
click(h1x, h1y)
ok("the black puzzle win counts as a win",
    draw() and state.game.chess.winner == "b" and state.finished
    and state.profile.puzzles.black_reply == true)
ok("the black puzzle win keeps the rating",
    state.profile.rating == ratingBeforeBlack, state.profile.rating)
App.keypressed("escape")
draw()

-- En passant plays the capture sound.
state.screen = "play"
state.playMode = "bot"
state.playerColour = "w"
state.finished = false
state.puzzleMissed = false
state.selected = nil
state.cardStep = nil
state.game = Match.new({cards = false,
    fen = "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1"})
state.stats = {moves = 0, cards = 0, usedCurse = false,
    cardTypes = {ability = 0, curse = 0}, cardTiers = {0, 0, 0}}
state.replay = Replay.new({white = "You", black = "Bot", result = "*"})
state.message = nil
state.messageTime = 0
lastSound = nil
local e5x, e5y = Board.centre(Chess.parseSquare("e5"))
local d6x, d6y = Board.centre(Chess.parseSquare("d6"))
click(e5x, e5y)
click(d6x, d6y)
ok("en passant plays the capture sound",
    draw() and state.game.lastMove and state.game.lastMove.flag == "ep"
    and lastSound == "assets/sounds/capture.wav", lastSound)
App.keypressed("escape")
draw()

-- Campaign list and a campaign game.
click(153, 352)
ok("the campaign list opens on page 1",
    draw() and state.screen == "campaign" and state.campaignPage == 1
    and has("Page 1 of"))
click(660, 746)
ok("the campaign next page is page 2",
    draw() and state.campaignPage == 2 and has("Page 2 of"))
click(400, 746)
ok("the campaign prev page is page 1",
    draw() and state.campaignPage == 1 and not has("Page 2 of"))
click(888, 113)
ok("a campaign game starts",
    draw() and state.screen == "play" and state.playMode == "campaign")

-- Play e2-e4 on the real board layout, then let the bot answer.
local e2 = Chess.parseSquare("e2")
local e4 = Chess.parseSquare("e4")
local e2x, e2y = Board.centre(e2)
local e4x, e4y = Board.centre(e4)
click(e2x, e2y)
click(e4x, e4y)
ok("the move screen still draws", draw() and state.stats.moves == 1)
App.update(1.0)
App.update(1.0)
ok("the bot turn still draws", draw() and state.game.lastMove
    and state.game.lastMove.colour == "b")

-- Save, load and the PGN writer must not crash.
App.keypressed("s")
App.keypressed("l")
App.keypressed("p")
ok("save, load and PGN run", files["savegame.lua"] ~= nil
    and files["last_game.pgn"] ~= nil)
ok("the save keeps the new fields",
    files["savegame.lua"]:find("playerColour") ~= nil
    and files["savegame.lua"]:find("gauntletStep") ~= nil
    and files["savegame.lua"]:find("stats") ~= nil
    and files["savegame.lua"]:find("replay") ~= nil)
ok("the profile file is written", files["profile.lua"] ~= nil)

-- Escape returns to the menu, then quits from the menu.
App.keypressed("escape")
ok("escape returns to the menu", draw() and state.screen == "menu")
App.keypressed("escape")
ok("escape quits from the menu", quit == true)

-- The profile and settings load again from the fake save files.
local App2 = require("src.ui.app")
App2.load()
ok("the game reloads the save files", draw())

-- The side panel draws the other hand while its open-hand timer runs.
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
if fail ~= 0 then os.exit(1) end
