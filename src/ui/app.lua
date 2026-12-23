-- The game screen and the screen router.
-- This file connects the data modules to the pictures on screen.

local Chess = require("src.chess")
local Cards = require("src.cards")
local Match = require("src.match")
local Bot = require("src.bot")
local Theme = require("src.ui.theme")
local Assets = require("src.ui.assets")
local Board = require("src.ui.board")
local Hand = require("src.ui.hand")
local Menu = require("src.ui.menu")
local Screens = require("src.ui.screens")
local Widgets = require("src.ui.widgets")
local Profile = require("src.profile")
local Settings = require("src.settings")
local Achievements = require("src.achievements")
local Replay = require("src.replay")
local Campaign = require("src.campaign")
local Puzzles = require("src.puzzles")
local Hint = require("src.hint")
local Modes = require("src.modes")

local App = {}

local state = {
    screen = "menu",
    elo = 1200,
    cardsOn = true,
    handAnim = 0,        -- seconds left of the hand draw animation
    game = nil,
    selected = nil,
    cardStep = nil,      -- {index=, kinds=, squares={}}
    message = nil,
    messageTime = 0,
    botWait = 0,
    playMode = "bot",    -- bot, campaign, puzzle, daily, seed, gauntlet
    stageIndex = nil,
    puzzleId = nil,
    seed = nil,
    gauntletStep = 1,
    flash = nil,         -- short square flash after a move
    collectionPage = 1,
    collectionOwned = false,
    replayPage = 1,
    replayMovePage = 1,
    puzzleMissed = false,
    settings = Settings.new(),
    profile = Profile.new(),
    replay = nil,
    stats = nil,
    finished = false,
    toasts = {},
    toastTime = 0,
    codexPage = 1,
    codexRoom = 1,
    pgnPage = 1,
    tutorialPage = 1,
    campaignPage = 1,
    achPage = 1,
    puzzlePage = 1,
    paused = false,      -- true while the window has no focus
}

-- Profiles and settings are small Lua tables in the save folder.
local function dumpValue(v)
    local t = type(v)
    if t == "string" then return string.format("%q", v)
    elseif t == "number" or t == "boolean" then return tostring(v)
    elseif t == "table" then
        local parts = {}
        for k, val in pairs(v) do
            local key
            if type(k) == "number" then key = "[" .. k .. "]"
            else key = "[" .. string.format("%q", k) .. "]" end
            parts[#parts + 1] = key .. " = " .. dumpValue(val)
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    return "nil"
end

local function writeData(name, data)
    local ok = pcall(function()
        love.filesystem.write(name, "return " .. dumpValue(data))
    end)
    return ok
end

local function readData(name)
    local text
    local ok = pcall(function() text = love.filesystem.read(name) end)
    if not ok or not text then return nil end
    local chunk = loadstring(text)
    if not chunk then return nil end
    setfenv(chunk, {})
    local good, data = pcall(chunk)
    if good and type(data) == "table" then return data end
    return nil
end

local function saveProfile()
    writeData("profile.lua", Profile.toData(state.profile))
end

local function saveSettings()
    writeData("settings.lua", Settings.toData(state.settings))
end

local function toast(text)
    state.toasts[#state.toasts + 1] = text
    state.toastTime = 4
end

function App.load()
    Theme.load()
    Assets.load()
    math.randomseed(os.time())

    state.settings = Settings.fromData(readData("settings.lua"))
    state.profile = Profile.fromData(readData("profile.lua"))
    state.elo = 1200
    Assets.setVolume(state.settings.volume)
end

local function applyVolume()
    if Assets.setVolume then
        local volume = state.settings.soundOn and state.settings.volume or 0
        Assets.setVolume(volume)
    end
end

-- Play a sound when the matching switch is on. Click is a UI sound.
local function playSound(name, isClick)
    if not state.settings.soundOn then return end
    if isClick and not state.settings.clickSounds then return end
    Assets.play(name, state.settings.volume)
end

-- How long a slide, a draw animation or a bot wait takes now.
local function animTime(base)
    return base * Settings.speedFactor(state.settings)
end

local function botDelay()
    local base = state.settings.fastBot and 0.2 or 0.8
    return base * math.max(0.25, Settings.speedFactor(state.settings))
end

local function say(text)
    state.message = text
    state.messageTime = 2.6
end

local function modeElo()
    if state.playMode == "gauntlet" then
        return Modes.gauntletElo(state.gauntletStep)
    elseif state.playMode == "campaign" then
        local stage = Campaign.stage(state.stageIndex)
        return stage and stage.elo or state.elo
    elseif state.playMode == "puzzle" then
        return state.profile.rating
    end
    return state.elo
end

local function newReplay(mode, stage, puzzle)
    local blackName = "Bot " .. tostring(state.elo)
    if mode == "campaign" and stage then
        blackName = stage.name .. " (" .. stage.elo .. ")"
    elseif mode == "puzzle" and puzzle then
        blackName = "Puzzle: " .. puzzle.name
    elseif mode == "gauntlet" then
        blackName = "Gauntlet " .. state.gauntletStep .. " ("
            .. Modes.gauntletElo(state.gauntletStep) .. ")"
    elseif mode == "daily" then
        blackName = "Bot " .. tostring(state.elo) .. " Daily"
    end
    return Replay.new({
        white = "You", black = blackName,
        result = "*", date = os.date("%Y.%m.%d"),
        whiteElo = state.profile.rating, blackElo = modeElo(),
        mode = mode, seed = state.seed,
    })
end

local function newStats()
    return {moves = 0, cards = 0, usedCurse = false,
        cardTypes = {ability = 0, curse = 0}, cardTiers = {0, 0, 0}}
end

local function startGame(mode, opts)
    opts = opts or {}
    state.playMode = mode
    state.stageIndex = opts.stageIndex
    state.puzzleId = opts.puzzleId
    state.seed = opts.seed
    state.gauntletStep = opts.gauntletStep or state.gauntletStep or 1
    local cards = opts.cards
    if cards == nil then
        cards = state.cardsOn and mode ~= "puzzle"
    end
    state.game = Match.new({cards = cards, fen = opts.fen,
        seed = opts.seed})
    state.selected = nil
    state.cardStep = nil
    state.handAnim = 0
    state.slide = nil
    state.botWait = botDelay()
    state.finished = false
    state.puzzleMissed = false
    state.stats = newStats()
    state.playerColour = state.game.chess.turn
    local stage, puzzle
    if opts.stageIndex then stage = Campaign.stage(opts.stageIndex) end
    if opts.puzzleId then puzzle = Puzzles.byId[opts.puzzleId] end
    state.replay = newReplay(mode, stage, puzzle)
    state.screen = "play"
    applyVolume()
end

local function startBot()
    startGame("bot", {
        cards = state.cardsOn,
    })
end

local function startCampaign(index)
    local stage = Campaign.stage(index)
    if not stage then return end
    if Campaign.status(state.profile, index) == "locked" then
        toast("Win the stage before this one first.")
        return
    end
    startGame("campaign", {
        stageIndex = index,
        cards = stage.cards,
        fen = nil,
    })
end

local function startPuzzle(id)
    local puzzle = Puzzles.byId[id]
    if not puzzle then return end
    startGame("puzzle", {
        puzzleId = id,
        cards = false,
        fen = puzzle.fen,
    })
    say("Take the enemy king in one move.")
end

local function startDaily()
    local seed = Modes.dailySeed()
    startGame("daily", {cards = state.cardsOn, seed = seed})
    say("Daily game. Seed " .. seed .. ". Same draws for all.")
end

local function startSeed()
    local seed = Modes.nextSeed(state.profile)
    startGame("seed", {cards = state.cardsOn, seed = seed})
    say("Seed run " .. seed .. ". Same seed, same draws.")
end

local function startGauntletGame()
    local elo = Modes.gauntletElo(state.gauntletStep)
    startGame("gauntlet", {cards = state.cardsOn,
        gauntletStep = state.gauntletStep})
    say("Gauntlet step " .. state.gauntletStep .. ": beat " .. elo .. ".")
end

local function startGauntlet()
    if state.gauntletStep > #Modes.GAUNTLET then state.gauntletStep = 1 end
    startGauntletGame()
end

local function restart()
    if state.playMode == "campaign" then
        startCampaign(state.stageIndex)
    elseif state.playMode == "puzzle" then
        startPuzzle(state.puzzleId)
    elseif state.playMode == "daily" then
        startDaily()
    elseif state.playMode == "seed" then
        startSeed()
    elseif state.playMode == "gauntlet" then
        startGauntletGame()
    else
        startBot()
    end
end

local function backToMenu()
    state.screen = "menu"
    state.game = nil
    state.selected = nil
    state.cardStep = nil
    state.slide = nil
    saveProfile()
end

local function handColour()
    return state.playerColour or "w"
end

-- Record one move in the replay and in the game stats.
local function recordMove(before, after)
    local lm = after.lastMove
    if not lm then return end
    Replay.addMove(state.replay, {
        colour = lm.colour,
        fullmove = before.chess.fullmove,
        piece = Chess.typeOf(lm.piece),
        from = lm.from, to = lm.to,
        capture = lm.capture, promo = lm.promo,
        fen = Chess.toFen(before.chess),
    })
    state.stats.moves = state.stats.moves + 1
end

local function recordCard(before, after)
    if not after.lastCard then return end
    local card = Cards.byId[after.lastCard]
    Replay.addCard(state.replay, after.lastCardBy,
        card and card.name or after.lastCard)
    state.stats.cards = state.stats.cards + 1
    if card then
        local kind = card.type == Cards.CURSE and "curse" or "ability"
        state.stats.cardTypes[kind] = state.stats.cardTypes[kind] + 1
        if card.tier >= 1 and card.tier <= 3 then
            state.stats.cardTiers[card.tier]
                = state.stats.cardTiers[card.tier] + 1
        end
        Profile.seeCard(state.profile, card.id)
    end
    if card and card.type == Cards.CURSE then
        state.stats.usedCurse = true
    end
end

local function recordDraft(before, index)
    if not before.pending then return end
    local id = before.pending.cards[index]
    if id then Replay.addDraft(state.replay, before.pending.colour, id) end
end

-- Work out the result and update the profile, campaign and puzzles once.
local function finishIfOver()
    if state.finished or not state.game then return end
    local result = Chess.result(state.game.chess)
    if not result then return end
    state.finished = true

    local replayResult = "*"
    if result == "draw" then replayResult = "1/2-1/2"
    elseif result == "w" then replayResult = "1-0"
    else replayResult = "0-1" end
    state.replay.meta.result = replayResult

    local won = result == state.playerColour
    local botElo = modeElo()
    local _, summary = Profile.finishGame(state.profile, {
        result = result, colour = state.playerColour,
        botElo = botElo,
        moves = state.stats.moves, cardsUsed = state.stats.cards,
        usedCurse = state.stats.usedCurse, mode = state.playMode,
        unrated = state.playMode == "puzzle",
        cardTypes = state.stats.cardTypes,
        cardTiers = state.stats.cardTiers,
        date = os.date("%Y.%m.%d"),
    })
    Profile.addReplay(state.profile, state.replay)
    if summary.delta ~= 0 then
        toast("Rating " .. (summary.delta > 0 and "+" or "")
            .. summary.delta .. "  ->  " .. summary.rating)
    end

    if state.playMode == "campaign" and won then
        local reward = Campaign.complete(state.profile, state.stageIndex, true)
        if reward > 0 then
            Profile.addXp(state.profile, reward)
            toast("Stage clear! +" .. reward .. " XP")
        end
    end

    if state.playMode == "puzzle" and won then
        if not Puzzles.solved(state.profile, state.puzzleId) then
            Puzzles.markSolved(state.profile, state.puzzleId)
            Profile.addXp(state.profile, 20)
            toast("Puzzle solved! +20 XP")
        end
    end

    if state.playMode == "daily" then
        local first = Modes.finishDaily(state.profile, state.seed, won, result)
        if first then toast("Daily " .. tostring(state.seed) .. " saved.") end
    elseif state.playMode == "gauntlet" then
        local step, best = Modes.finishGauntlet(state.profile,
            state.gauntletStep, won)
        state.gauntletStep = step
        if won then
            toast("Gauntlet cleared! Next step " .. step .. ". Best " .. best)
        else
            toast("Gauntlet run over. Best " .. best .. ". Press R.")
        end
    end

    local oldLevel = state.profile.level or 1
    local unlocks = Achievements.check(state.profile)
    state.profile.level = Profile.levelFor(state.profile.xp)
    if state.profile.level > oldLevel then
        state.profile.levelUp = true
    end
    for _, def in ipairs(unlocks) do
        toast("Achievement: " .. def.name)
    end
    if state.profile.levelUp then
        toast("New level: " .. Profile.title(state.profile))
        state.profile.levelUp = false
    end

    saveProfile()
end

local function useCard(index, squares)
    local before = state.game
    local nextState, err = Match.useCard(before, index, squares)
    if nextState then
        state.game = nextState
        state.cardStep = nil
        state.botWait = botDelay()
        playSound("card")
        recordCard(before, nextState)
        if nextState.lastMove then
            state.flash = {sq = nextState.lastMove.to, t = 0.24}
        end
        if nextState.message then say(nextState.message) end
        finishIfOver()
    else
        say(err or "That card did not work.")
    end
end

local function startCard(index)
    local card = Match.cardInfo(state.game, handColour(), index)
    if not card then return end
    if not card.apply then
        say("This card is not ready in this build.")
        return
    end
    if #card.targets == 0 then
        useCard(index, {})
        return
    end
    state.cardStep = {index = index, kinds = card.targets, squares = {}}
    state.selected = nil
    state.message = "Pick a square for " .. card.name .. "."
    state.messageTime = 4
end

local function addCardSquare(sq)
    local step = state.cardStep
    local kind = step.kinds[#step.squares + 1]
    local valid = false
    for _, candidate in ipairs(Cards.targetSquares(state.game,
        handColour(), kind)) do
        if candidate == sq then valid = true break end
    end
    if not valid then
        say("Pick a square that is marked.")
        return
    end
    step.squares[#step.squares + 1] = sq
    if #step.squares == #step.kinds then
        useCard(step.index, step.squares)
    end
end

local loadGame, saveGame, saveReplayPgn, copyReplayPgn

local function menuClick(hit)
    playSound("click", true)
    local kind = hit.kind
    if kind == "elo" then
        state.elo = hit.value
    elseif kind == "cards" then
        state.cardsOn = not state.cardsOn
    elseif kind == "hints" then
        state.settings.showHints = not state.settings.showHints
        saveSettings()
    elseif kind == "play" then
        startBot()
    elseif kind == "campaign" then
        state.campaignPage = 1
        state.screen = "campaign"
    elseif kind == "puzzles" then
        state.puzzlePage = 1
        state.screen = "puzzles"
    elseif kind == "profile" then
        state.screen = "profile"
    elseif kind == "achievements" then
        state.achPage = 1
        state.screen = "achievements"
    elseif kind == "codex" then
        state.codexPage = 1
        state.codexRoom = 1
        state.screen = "codex"
    elseif kind == "settings" then
        state.screen = "settings"
    elseif kind == "tutorial" then
        state.tutorialPage = 1
        state.screen = "tutorial"
    elseif kind == "load" then
        loadGame()
    elseif kind == "stats" then
        state.screen = "stats"
    elseif kind == "collection" then
        state.collectionPage = 1
        state.collectionOwned = false
        state.screen = "collection"
    elseif kind == "replays" then
        state.replayPage = 1
        state.screen = "replays"
    elseif kind == "daily" then
        startDaily()
    elseif kind == "gauntlet" then
        startGauntlet()
    elseif kind == "seed" then
        startSeed()
    end
end

local function settingClick(hit)
    playSound("click", true)
    local s = state.settings
    if hit.kind == "theme" then
        Settings.cycleTheme(s, hit.value)
        say("Board theme: " .. Settings.themeName(s))
    elseif hit.kind == "style" then
        Settings.cycleStyle(s, hit.value)
        say("Piece style: " .. Settings.styleName(s))
    elseif hit.kind == "speed" then
        Settings.cycleSpeed(s, hit.value)
        say("Animation speed: " .. Settings.speedName(s))
    elseif hit.kind == "setting" then
        local key = hit.value
        if key == "volume" then
            s.volume = math.floor(((s.volume + 0.1) % 1.0) * 10 + 0.5) / 10
            if s.volume <= 0.1 then s.volume = 0 end
        else
            s[key] = not s[key]
        end
        applyVolume()
    end
    saveSettings()
end

local function playClick(x, y)
    local m = state.game
    if not m then return end
    if state.finished or state.puzzleMissed then return end
    if Chess.result(m.chess) then return end

    if state.cardStep then
        local sq = Board.squareAt(x, y)
        if sq then addCardSquare(sq) end
        return
    end

    if m.pending then
        -- The player picks only their own draw. The bot picks its own card.
        if m.pending.colour ~= handColour() then return end
        local index = Hand.draftHit(x, y)
        if index then
            local before = m
            local nextState, err = Match.pickDraft(before, index)
            if nextState then
                recordDraft(before, index)
                Profile.ownCard(state.profile, before.pending.cards[index])
                state.game = nextState
                playSound("shuffle")
                state.botWait = botDelay()
                state.handAnim = state.settings.animations and animTime(0.35) or 0
                finishIfOver()
            else
                say(err)
            end
        end
        return
    end

    if m.chess.turn ~= handColour() then return end

    local who = handColour()
    local cardIndex = Hand.hit(x, y, #m.hands[who])
    if cardIndex then
        playSound("click", true)
        startCard(cardIndex)
        return
    end

    local sq = Board.squareAt(x, y)
    if not sq then return end
    if state.selected then
        if sq == state.selected then
            state.selected = nil
            return
        end
        local before = m
        local fromSq = state.selected
        local nextState, err = Match.playMove(before, fromSq, sq)
        if nextState then
            local captured = nextState.lastMove
                and nextState.lastMove.capture ~= nil
            recordMove(before, nextState)
            state.game = nextState
            -- A puzzle takes one move. A move that does not take the king
            -- ends the try; the player can press R to start it again.
            if state.playMode == "puzzle"
                and not Chess.result(nextState.chess) then
                state.puzzleMissed = true
                state.finished = true
                state.message = "Not the solution. Press R to try again."
                state.messageTime = 4
            end
            local slideTime = animTime(0.14)
            if state.settings.animations and slideTime > 0 then
                state.slide = {from = fromSq, to = sq,
                    piece = before.chess.board[fromSq],
                    t = slideTime, duration = slideTime}
            end
            state.selected = nil
            state.hintMark = nil
            state.flash = {sq = sq, t = 0.24}
            state.botWait = botDelay()
            playSound(captured and "capture" or "move")
            finishIfOver()
            return
        end
        if err then say(err) end
    end
    local piece = m.chess.board[sq]
    if piece and Chess.colourOf(piece) == handColour() then
        state.selected = sq
    else
        state.selected = nil
    end
end

-- LÖVE extras -----------------------------------------------------------
-- F11 toggles fullscreen. Some systems refuse it, so a failure is ignored.
function App.toggleFullscreen()
    if not (love.window and love.window.setFullscreen) then return end
    local okFull, isFull = pcall(love.window.getFullscreen)
    local okSet = pcall(love.window.setFullscreen, not (okFull and isFull))
    if not okSet then toast("Fullscreen is not available here.") end
end

-- F12 writes the screen to the save folder as a PNG file.
local shotCount = 0
function App.screenshot()
    if not love.graphics.captureScreenshot then return end
    shotCount = shotCount + 1
    local name = "screen" .. shotCount .. ".png"
    local ok = pcall(love.graphics.captureScreenshot, name)
    if ok then toast("Screenshot saved as " .. name)
    else toast("Could not take a screenshot.") end
end

-- The game waits while the window has no focus, so the bot and the clock stop.
function App.setFocus(focused)
    state.paused = not focused
end

function App.mousepressed(x, y, button)
    if button ~= 1 then return end

    local screen = state.screen
    if screen == "menu" then
        local hit = Menu.hit(x, y)
        if hit then menuClick(hit) end
        return
    end

    if screen == "play" then
        playClick(x, y)
        return
    end

    if screen == "settings" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            else settingClick(hit) end
        end
        return
    end

    if screen == "codex" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            elseif hit.kind == "codepage" then
                state.codexPage = state.codexPage + hit.value
                if state.codexPage < 1 then state.codexPage = 1 end
            elseif hit.kind == "coderoom" then
                state.codexRoom = hit.value
                state.codexPage = 1
            end
        end
        return
    end

    if screen == "campaign" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            elseif hit.kind == "stage" then startCampaign(hit.value)
            elseif hit.kind == "campage" then
                state.campaignPage = math.max(1, state.campaignPage + hit.value)
            end
        end
        return
    end

    if screen == "achievements" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            elseif hit.kind == "achpage" then
                state.achPage = math.max(1, state.achPage + hit.value)
            end
        end
        return
    end

    if screen == "puzzles" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            elseif hit.kind == "puzzle" then startPuzzle(hit.value)
            elseif hit.kind == "puzpage" then
                state.puzzlePage = math.max(1, state.puzzlePage + hit.value)
            end
        end
        return
    end

    if screen == "tutorial" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            elseif hit.kind == "tutorial" then
                state.tutorialPage = math.max(1,
                    state.tutorialPage + hit.value)
            end
        end
        return
    end

    if screen == "collection" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            elseif hit.kind == "colpage" then
                state.collectionPage = math.max(1,
                    state.collectionPage + hit.value)
            elseif hit.kind == "colfilter" then
                state.collectionOwned = not state.collectionOwned
                state.collectionPage = 1
            end
        end
        return
    end

    if screen == "replays" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            elseif hit.kind == "repage" then
                state.replayPage = math.max(1, state.replayPage + hit.value)
            elseif hit.kind == "viewreplay" then
                local saved = state.profile.replays
                    and state.profile.replays[hit.value]
                if saved then
                    state.replay = saved
                    state.replayMovePage = 1
                    state.screen = "replay"
                end
            end
        end
        return
    end

    if screen == "replay" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then backToMenu()
            elseif hit.kind == "viewpgn" then
                state.pgnPage = 1
                state.screen = "pgn"
            elseif hit.kind == "replaypage" then
                state.replayMovePage = math.max(1,
                    state.replayMovePage + hit.value)
            end
        end
        return
    end

    if screen == "pgn" then
        local hit = Screens.hit(x, y)
        if hit then
            if hit.kind == "back" then state.screen = "replay"
            elseif hit.kind == "pgnpage" then
                state.pgnPage = math.max(1, state.pgnPage + hit.value)
            elseif hit.kind == "savepgn" then
                saveReplayPgn()
            elseif hit.kind == "copypgn" then
                copyReplayPgn()
            end
        end
        return
    end

    -- Profile, achievements and stats have a back button only.
    local hit = Screens.hit(x, y)
    if hit and hit.kind == "back" then backToMenu() end
end

function App.wheelmoved(dx, dy)
    if state.screen == "codex" then
        state.codexPage = math.max(1, state.codexPage - dy)
    elseif state.screen == "collection" then
        state.collectionPage = math.max(1, state.collectionPage - dy)
    end
end

-- Save and load a game in the middle of a match.
saveGame = function()
    if not state.game then return end
    local data = Match.toData(state.game)
    data.elo = state.elo
    data.playMode = state.playMode
    data.stageIndex = state.stageIndex
    data.puzzleId = state.puzzleId
    data.playerColour = state.playerColour
    data.seed = state.seed
    data.gauntletStep = state.gauntletStep
    data.stats = state.stats
    data.replay = state.replay
    local text = "return " .. dumpValue(data)
    local written = love.filesystem.write("savegame.lua", text)
    if written then toast("Game saved.")
    else toast("Could not save the game.") end
end

loadGame = function()
    local text = love.filesystem.read("savegame.lua")
    if not text then toast("No saved game.") return end
    local chunk = loadstring(text)
    if not chunk then toast("Save file is bad.") return end
    setfenv(chunk, {})
    local ok, data = pcall(chunk)
    if not ok or type(data) ~= "table" then
        toast("Save file is bad.")
        return
    end
    local m, err = Match.fromData(data)
    if not m then toast(err or "Load failed.") return end
    state.game = m
    state.elo = data.elo or 1200
    state.cardsOn = m.cardsOn
    state.playMode = data.playMode or "bot"
    if state.playMode == "two" then state.playMode = "bot" end
    state.stageIndex = data.stageIndex
    state.puzzleId = data.puzzleId
    state.playerColour = data.playerColour or "w"
    state.seed = data.seed
    state.gauntletStep = data.gauntletStep or 1
    state.selected = nil
    state.cardStep = nil
    state.finished = false
    state.puzzleMissed = false
    state.stats = data.stats or newStats()
    state.replay = data.replay or newReplay(state.playMode, nil, nil)
    state.screen = "play"
    toast("Game loaded.")
end

local function writePgnFile(r, name)
    local ok = pcall(function()
        love.filesystem.write(name, Replay.toPgn(r))
    end)
    if ok then say("PGN saved as " .. name .. ".")
    else say("Could not write the PGN.") end
    return ok
end

local function writePgn()
    if not state.replay then return end
    writePgnFile(state.replay, "last_game.pgn")
end

saveReplayPgn = function()
    if not state.replay then say("No replay to save.") return end
    return writePgnFile(state.replay, "replay.pgn")
end

copyReplayPgn = function()
    if not state.replay then say("No replay to copy.") return end
    if not (love.system and love.system.setClipboardText) then
        say("The clipboard is not available here.")
        return
    end
    local ok = pcall(love.system.setClipboardText, Replay.toPgn(state.replay))
    if ok then say("PGN copied to the clipboard.")
    else say("Could not copy the PGN.") end
end

function App.keypressed(key)
    if key == "escape" then
        if state.screen == "play" and state.cardStep then
            state.cardStep = nil
            say("Card use cancelled.")
        elseif state.screen == "play" then
            saveProfile()
            state.screen = "menu"
            state.game = nil
        elseif state.screen == "menu" then
            love.event.quit()
        elseif state.screen == "pgn" then
            state.screen = "replay"
        else
            backToMenu()
        end
        return
    end

    if state.screen == "play" then
        if key == "r" then restart() end
        if key == "s" then saveGame() end
        if key == "l" then loadGame() end
        if key == "p" then writePgn() end
        if key == "v" and state.finished then
            state.replayMovePage = 1
            state.screen = "replay"
        end
        if key == "h" and not state.finished then
            local move = Hint.suggest(state.game)
            if move then
                state.hintMark = {move.from, move.to}
                say("Hint: " .. (Hint.describe(move) or ""))
            end
        end
    elseif state.screen == "replay" then
        if key == "p" then writePgn() end
    elseif state.screen == "codex" then
        if key == "up" then state.codexPage = math.max(1, state.codexPage - 1) end
        if key == "down" then state.codexPage = state.codexPage + 1 end
    end
end

-- Bot -------------------------------------------------------------------
local function botPick()
    local before = state.game
    if before.chess.turn == handColour() or before.pending then return end
    local nextState, kind = Bot.act(before, "b", modeElo())
    if not nextState then
        -- No card and no legal move: the bot passes its turn.
        if #Match.legalMoves(before) == 0 then
            local passed = Match.passTurn(before)
            if passed then
                state.game = passed
                state.selected = nil
                toast("No legal move. The bot passes.")
                finishIfOver()
            end
        end
        return
    end
    state.game = nextState
    if kind == "card" then
        recordCard(before, nextState)
        playSound("card")
        if nextState.message then say(nextState.message) end
        finishIfOver()
        return
    end
    local last = nextState.lastMove
    if last then
        local captured = last.capture ~= nil
        recordMove(before, nextState)
        state.flash = {sq = last.to, t = 0.24}
        playSound(captured and "capture" or "move")
        local slideTime = animTime(0.14)
        if state.settings.animations and slideTime > 0 then
            state.slide = {from = last.from, to = last.to,
                piece = before.chess.board[last.from],
                t = slideTime, duration = slideTime}
        end
    end
    finishIfOver()
end

function App.update(dt)
    if state.paused then return end
    if state.slide then
        state.slide.t = state.slide.t - dt
        if state.slide.t <= 0 then state.slide = nil end
    end
    if state.handAnim > 0 then state.handAnim = state.handAnim - dt end
    if state.flash then
        state.flash.t = state.flash.t - dt
        if state.flash.t <= 0 then state.flash = nil end
    end
    if state.messageTime > 0 then
        state.messageTime = state.messageTime - dt
        if state.messageTime <= 0 then state.message = nil end
    end
    if state.toastTime > 0 then
        state.toastTime = state.toastTime - dt
        if state.toastTime <= 0 then state.toasts = {} end
    end
    if state.screen ~= "play" or not state.game then return end
    local m = state.game
    finishIfOver()
    if Chess.result(m.chess) then return end

    if m.pending then
        if state.playMode ~= "puzzle" and m.pending.colour ~= handColour() then
            state.botWait = state.botWait - dt
            if state.botWait <= 0 then
                local before = m
                local index = Bot.chooseDraft(before, modeElo())
                    or math.random(#m.pending.cards)
                local nextState = Match.pickDraft(before, index)
                if nextState then
                    recordDraft(before, index)
                    state.game = nextState
                end
                state.botWait = botDelay()
            end
        end
        return
    end

    if state.playMode ~= "puzzle" and m.chess.turn ~= handColour() then
        state.botWait = state.botWait - dt
        if state.botWait <= 0 then
            botPick()
            state.botWait = botDelay()
        end
    elseif state.playMode ~= "puzzle" and #Match.legalMoves(m) == 0 then
        -- The player has no legal move. Pass after a short wait, so a card
        -- can still be used first.
        state.botWait = state.botWait - dt
        if state.botWait <= 0 then
            local passed = Match.passTurn(m)
            if passed then
                state.game = passed
                state.selected = nil
                say("No legal move. You pass.")
                state.botWait = botDelay()
            end
        end
    end
end

-- Drawing ---------------------------------------------------------------
-- Result and turn text come first. The open-hand note is a second line.
local function statusLine(m)
    if state.puzzleMissed then
        return "Not the solution. Press R to try again."
    end
    local result = Chess.result(m.chess)
    if result == "draw" then
        return "Draw at move " .. Chess.DRAW_MOVE .. ". Press R."
    elseif result then
        if result == state.playerColour then
            return "You win by king capture. Press R. V shows the replay."
        end
        return "The bot wins by king capture. Press R. V shows the replay."
    elseif m.pending then
        if m.pending.colour == handColour() then
            return "Roulette draw for you."
        end
        return "The bot is picking a card."
    elseif m.chess.turn == handColour() then
        return "Your turn. Move " .. m.chess.fullmove
            .. ". Cards held: " .. #m.hands[handColour()]
    else
        return "Bot is thinking. Move " .. m.chess.fullmove
    end
end

local function openHandNote(m)
    local eb = m.effects and m.effects.b
    local ew = m.effects and m.effects.w
    local botOpen = eb and eb.openBook and eb.openBook > 0
    local youOpen = ew and ew.openBook and ew.openBook > 0
    if botOpen and youOpen then return "Both hands are open." end
    if botOpen then return "The bot's hand is open to you." end
    if youOpen then return "Your hand is open to the bot." end
    return nil
end

local function materialText(m)
    local total = {w = 0, b = 0}
    for sq = 1, 64 do
        local piece = m.chess.board[sq]
        if piece then
            local colour = Chess.colourOf(piece)
            total[colour] = total[colour]
                + (Bot.VALUE[Chess.typeOf(piece)] or 0)
        end
    end
    local diff = (total.w - total.b) / 100
    if diff == 0 then return "Material: even" end
    return string.format("Material: +%g for %s", math.abs(diff),
        diff > 0 and "you" or "the bot")
end

local function drawMatchInfo(m, side)
    local viewer = handColour()
    local foe = viewer == "w" and "b" or "w"
    local y = side.y + side.h - 174
    local own = Match.effectsText(m, viewer)
    if own ~= "" then
        Widgets.tiny("You: " .. own, side.x, y, side.w, Theme.dim)
    end
    local other = Match.effectsText(m, foe)
    if other ~= "" then
        Widgets.tiny((foe == "b" and "Bot: " or "Enemy: ") .. other,
            side.x, y + 34, side.w, Theme.dim)
    end

    local parts = {materialText(m)}
    local card = m.lastCard and Cards.byId[m.lastCard]
    if card then
        local who = m.lastCardBy == state.playerColour and "you" or "bot"
        parts[#parts + 1] = "Last card: " .. card.name .. " (" .. who .. ")"
    end
    Widgets.tiny(table.concat(parts, "  |  "), side.x, y + 68, side.w,
        Theme.faint)
end

local function modeName()
    if state.playMode == "campaign" then
        local stage = Campaign.stage(state.stageIndex)
        return "Campaign: " .. (stage and stage.name or "?")
    elseif state.playMode == "puzzle" then
        local puzzle = Puzzles.byId[state.puzzleId]
        return "Puzzle: " .. (puzzle and puzzle.name or "?")
    elseif state.playMode == "daily" then
        return "Daily " .. tostring(state.seed) .. ". Bot " .. state.elo
    elseif state.playMode == "seed" then
        return "Seed " .. tostring(state.seed) .. ". Bot " .. state.elo
    elseif state.playMode == "gauntlet" then
        return "Gauntlet step " .. state.gauntletStep .. ". Bot "
            .. modeElo()
    end
    return "Bot " .. state.elo .. " Elo"
end

local function drawToasts()
    if state.toastTime <= 0 or #state.toasts == 0 then return end
    local w = love.graphics.getWidth()
    for i, text in ipairs(state.toasts) do
        local y = 56 + (i - 1) * 30
        love.graphics.setColor(0, 0, 0, 0.55)
        love.graphics.rectangle("fill", w / 2 - 220, y - 4, 440, 26, 6)
        Widgets.small(text, w / 2 - 210, y, 420, Theme.gold, "center")
    end
end

local function drawPlay()
    local m = state.game
    if not m then return end

    local w, h = love.graphics.getDimensions()
    local side = Board.frame(w, h).side

    Widgets.small(modeName(), 28, 26, 520, Theme.brass)
    local clock = ""
    if m.cardsOn and type(m.nextDraw) == "number" then
        clock = ". Next draw: move " .. m.nextDraw
    end
    Widgets.tiny("Cards: " .. (m.cardsOn and "on" or "off") .. clock,
        w - 428, 27, 400, Theme.faint, "right")

    Widgets.panel({x = side.x, y = side.y, w = side.w, h = 78},
        Theme.panel, Theme.line)
    Widgets.small(statusLine(m), side.x + 18, side.y + 14, side.w - 36,
        Theme.text)
    local note = openHandNote(m)
    if note then
        Widgets.small(note, side.x + 18, side.y + 44, side.w - 36,
            Theme.brass)
    end

    if state.message then
        Widgets.small(state.message, side.x, side.y + side.h - 84, side.w,
            Theme.brass)
    end

    Widgets.tiny("R restarts. Esc opens the menu.",
        side.x, side.y + side.h - 46, side.w)
    Widgets.tiny("S saves. L loads. H hints.",
        side.x, side.y + side.h - 28, side.w)

    local marks = {hints = {}}
    if state.settings.showHints and state.selected then
        for _, move in ipairs(Match.legalMoves(m)) do
            if move.from == state.selected then
                marks.hints[#marks.hints + 1] = move.to
            end
        end
    end
    if m.lastMove then
        marks.lastMove = {m.lastMove.from, m.lastMove.to}
    end
    if state.cardStep then
        local step = state.cardStep
        marks.cardTargets = Cards.targetSquares(m, handColour(),
            step.kinds[#step.squares + 1])
    end
    if state.hintMark then
        marks.hintSquares = state.hintMark
    end

    Board.draw(m.chess, state.selected, marks, state.settings.theme,
        state.settings.showCoords, state.slide, state.settings.style)
    if state.flash then
        local fx, fy = Board.centre(state.flash.sq)
        love.graphics.setColor(Theme.gold[1], Theme.gold[2], Theme.gold[3],
            0.5 * state.flash.t / 0.24)
        love.graphics.circle("fill", fx, fy, Board.size * 0.45)
    end
    Hand.draw(m, state.cardStep and state.cardStep.index, handColour(),
        state.settings.animations and state.handAnim or 0)
    Hand.drawOpen(m, handColour())
    drawMatchInfo(m, side)

    if m.pending and m.pending.colour == handColour() then
        -- Cards shown to the player count for the card collection.
        for _, id in ipairs(m.pending.cards) do
            Profile.seeCard(state.profile, id)
        end
        Hand.drawDraft(m.pending)
    end

    if state.paused then
        local w2, h2 = love.graphics.getDimensions()
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, w2, h2)
        Widgets.label("Paused", 0, h2 / 2 - 30, w2, "center", Theme.big)
        Widgets.small("Click the window to go on.", 0, h2 / 2 + 20, w2,
            Theme.dim, "center")
    end
end

function App.draw()
    love.graphics.clear(Theme.background)
    local screen = state.screen

    if screen == "menu" then
        Menu.draw(state)
        drawToasts()
        return
    elseif screen == "profile" then
        Screens.profile(state.profile)
    elseif screen == "settings" then
        Screens.settings(state.settings)
    elseif screen == "achievements" then
        local maxPage = Screens.achievements(state.profile, state.achPage)
        if state.achPage > maxPage then state.achPage = maxPage end
    elseif screen == "codex" then
        local maxPage = Screens.codex(state.codexPage, state.codexRoom)
        if state.codexPage > maxPage then state.codexPage = maxPage end
    elseif screen == "campaign" then
        local maxPage = Screens.campaign(state.profile, state.campaignPage)
        if state.campaignPage > maxPage then state.campaignPage = maxPage end
    elseif screen == "puzzles" then
        local maxPage = Screens.puzzles(state.profile, state.puzzlePage)
        if state.puzzlePage > maxPage then state.puzzlePage = maxPage end
    elseif screen == "tutorial" then
        local maxPage = #Screens.TUTORIAL_PAGES
        if state.tutorialPage > maxPage then state.tutorialPage = maxPage end
        if state.tutorialPage < 1 then state.tutorialPage = 1 end
        Screens.tutorial(state.tutorialPage)
    elseif screen == "stats" then
        Screens.stats(state.profile)
    elseif screen == "collection" then
        local maxPage = Screens.collection(state.profile,
            state.collectionPage, state.collectionOwned)
        if state.collectionPage > maxPage then
            state.collectionPage = maxPage
        end
    elseif screen == "replays" then
        local maxPage = Screens.replays(state.profile, state.replayPage)
        if state.replayPage > maxPage then state.replayPage = maxPage end
    elseif screen == "replay" then
        local maxPage = Screens.replay(state.replay, state.replayMovePage)
        if state.replayMovePage > maxPage then
            state.replayMovePage = maxPage
        end
    elseif screen == "pgn" then
        local maxPage = Screens.pgn(state.replay, state.pgnPage)
        if state.pgnPage > maxPage then state.pgnPage = maxPage end
    elseif screen == "play" then
        drawPlay()
    end
    -- Toasts belong to the game. On a side screen they cover the title.
    if screen == "menu" or screen == "play" then drawToasts() end
end

-- The tests read the screen state from here.
App._state = state

return App
