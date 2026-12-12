-- The game screen: input, bot turns, card use and drawing.

local Chess = require("src.chess")
local Cards = require("src.cards")
local Match = require("src.match")
local Bot = require("src.bot")
local Theme = require("src.ui.theme")
local Assets = require("src.ui.assets")
local Board = require("src.ui.board")
local Hand = require("src.ui.hand")
local Menu = require("src.ui.menu")

local App = {}

local state = {
    screen = "menu",
    elo = 1200,
    cardsOn = true,
    twoPlayer = false,
    passStep = nil,    -- "show" = press to reveal the next player's hand
    handAnim = 0,      -- seconds left of the hand draw animation
    handAnimFrom = nil,
    game = nil,
    selected = nil,
    cardStep = nil,   -- {index=, kinds=, squares={}}
    message = nil,
    messageTime = 0,
    botWait = 0,
}

local function dumpValue(v)
    local t = type(v)
    if t == "string" then return string.format("%q", v)
    elseif t == "number" or t == "boolean" then return tostring(v)
    elseif t == "table" then
        local parts = {}
        for k, val in pairs(v) do
            local key
            if type(k) == "number" then key = "[" .. k .. "]"
            else key = k end
            parts[#parts + 1] = key .. " = " .. dumpValue(val)
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    return "nil"
end

function App.load()
    Theme.load()
    Assets.load()
    math.randomseed(os.time())
end

local function say(text)
    state.message = text
    state.messageTime = 2.6
end

local loadGame
local function newGame()
    state.game = Match.new({cards = state.cardsOn})
    state.selected = nil
    state.cardStep = nil
    state.passStep = nil
    state.handAnim = 0
    state.botWait = 0.8
    state.screen = "play"
    if state.twoPlayer and state.game.pending then
        state.passStep = "show"
    end
end

local function useCard(index, squares)
    local nextState, err = Match.useCard(state.game, index, squares)
    if nextState then
        state.game = nextState
        state.cardStep = nil
        state.botWait = 0.8
        Assets.play("card")
        if nextState.message then say(nextState.message) end
    else
        say(err or "That card did not work.")
    end
end

local function handColour()
    if state.twoPlayer then return state.game.chess.turn end
    return "w"
end

local function finishPending()
    -- A draft was picked. In 2-player mode the next player must press
    -- to see their hand. In bot mode play just continues.
    if state.twoPlayer and state.game.pending then
        state.passStep = "show"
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
    for _, candidate in ipairs(Cards.targetSquares(state.game, handColour(), kind)) do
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

function App.mousepressed(x, y, button)
    if button ~= 1 then return end

    if state.screen == "menu" then
        local hit = Menu.hit(x, y)
        if not hit then return end
        Assets.play("click")
        if hit.kind == "elo" then
            state.elo = hit.value
        elseif hit.kind == "cards" then
            state.cardsOn = not state.cardsOn
        elseif hit.kind == "mode" then
            state.twoPlayer = not state.twoPlayer
        elseif hit.kind == "start" then
            newGame()
        elseif hit.kind == "load" then
            loadGame()
        end
        return
    end

    local m = state.game
    if not m then return end
    if Chess.result(m.chess) then return end

    if m.pending then
        local index = Hand.draftHit(x, y)
        if index then
            local nextState, err = Match.pickDraft(m, index)
            if nextState then
                state.game = nextState
                Assets.play("shuffle")
                state.botWait = 0.8
                state.handAnim = 0.35
                finishPending()
            else
                say(err)
            end
        end
        return
    end

    if state.passStep == "show" then
        state.passStep = nil
        Assets.play("click")
        return
    end

    if not state.twoPlayer and m.chess.turn ~= "w" then return end

    local who = handColour()
    local cardIndex = Hand.hit(x, y, #m.hands[who])
    if cardIndex then
        Assets.play("click")
        startCard(cardIndex)
        return
    end

    if state.cardStep then
        local sq = Board.squareAt(x, y)
        if sq then addCardSquare(sq) end
        return
    end

    local sq = Board.squareAt(x, y)
    if not sq then return end
    if state.selected then
        if sq == state.selected then
            state.selected = nil
            return
        end
        local nextState, err = Match.playMove(m, state.selected, sq)
        if nextState then
            local captured = m.chess.board[sq] ~= nil
            state.game = nextState
            state.selected = nil
            state.botWait = 0.8
            Assets.play(captured and "capture" or "move")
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

local saveGame
saveGame = function()
    local data = Match.toData(state.game)
    data.elo = state.elo
    local text = "return " .. dumpValue(data)
    love.filesystem.write("savegame.lua", text)
    say("Game saved.")
end

loadGame = function()
    local text = love.filesystem.read("savegame.lua")
    if not text then say("No saved game.") return end
    local chunk = loadstring(text)
    if not chunk then say("Save file is bad.") return end
    local data = chunk()
    local m, err = Match.fromData(data)
    if not m then say(err or "Load failed.") return end
    state.game = m
    state.elo = data.elo or 1200
    state.cardsOn = m.cardsOn
    state.selected = nil
    state.cardStep = nil
    state.screen = "play"
    say("Game loaded.")
end

function App.keypressed(key)
    if key == "escape" then
        if state.cardStep then state.cardStep = nil say("Card use cancelled.") return end
        love.event.quit()
    end
    if key == "r" then
        if state.screen == "play" then newGame() end
    end
    if key == "s" and state.screen == "play" then saveGame() end
    if key == "l" and state.screen == "play" then loadGame() end
end

local function botPick()
    local m = state.game
    if m.chess.turn == "b" and not m.pending then
        -- Bot cards: use a card when it wins material or saves the king.
        local afterCard = Bot.tryUseCard(m, "b", state.elo)
        if afterCard then
            state.game = afterCard
            Assets.play("card")
            if afterCard.message then say(afterCard.message) end
            return
        end
        local moves = Match.legalMoves(m)
        local move = Bot.chooseMove(m.chess, "b", moves, state.elo)
        if move then
            local nextState, err = Match.playMove(m, move.from, move.to, move.promo)
            if nextState then
                local captured = m.chess.board[move.to] ~= nil
                Assets.play(captured and "capture" or "move")
                state.game = nextState
                return
            end
            if err then say(err) end
        end
    end
end

function App.update(dt)
    if state.handAnim > 0 then state.handAnim = state.handAnim - dt end
    if state.messageTime > 0 then
        state.messageTime = state.messageTime - dt
        if state.messageTime <= 0 then state.message = nil end
    end
    if state.screen ~= "play" or not state.game then return end
    local m = state.game
    if Chess.result(m.chess) then return end

    if m.pending then
        if m.pending.colour == "b" then
            state.botWait = state.botWait - dt
            if state.botWait <= 0 then
                local nextState = Match.pickDraft(m,
                    math.random(#m.pending.cards))
                if nextState then state.game = nextState end
                state.botWait = 0.6
            end
        end
        return
    end

    if state.passStep == "show" then return end
    if not state.twoPlayer and m.chess.turn == "b" then
        state.botWait = state.botWait - dt
        if state.botWait <= 0 then
            botPick()
            state.botWait = 0.6
        end
    end
end

local function statusLine(m)
    local result = Chess.result(m.chess)
    if result == "draw" then
        return "Draw at move " .. Chess.DRAW_MOVE .. ". Press R."
    elseif result then
        return (result == "w" and "White" or "Black")
            .. " wins by king capture. Press R."
    elseif m.pending then
        return "Roulette draw for "
            .. (m.pending.colour == "w" and "you" or "the bot") .. "."
    elseif state.twoPlayer then
        local who = m.chess.turn
        return (who == "w" and "White" or "Black") .. " to move. Move "
            .. m.chess.fullmove .. ". Cards held: " .. #m.hands[who]
    elseif m.chess.turn == "w" then
        return "Your turn. Move " .. m.chess.fullmove
            .. ". Cards held: " .. #m.hands.w
    else
        return "Bot is thinking. Move " .. m.chess.fullmove
    end
end

function App.draw()
    love.graphics.clear(Theme.background)
    if state.screen == "menu" then
        Menu.draw(state.elo, state.cardsOn, state.twoPlayer)
        return
    end
    local m = state.game
    if not m then return end

    love.graphics.setFont(Theme.font)
    love.graphics.setColor(Theme.text)
    love.graphics.print(statusLine(m), 24, 22)

    if state.message then
        love.graphics.setFont(Theme.small)
        love.graphics.setColor(Theme.gold)
        love.graphics.print(state.message, 24, 48)
    end

    love.graphics.setFont(Theme.small)
    love.graphics.setColor(Theme.dim)
    love.graphics.printf("Bot " .. state.elo .. " Elo. Cards: "
        .. (state.cardsOn and "on" or "off") .. ". R restarts. S saves. L loads.",
        -24, 22, love.graphics.getWidth() - 24, "right")

    local marks = {}
    if state.selected then
        marks.hints = {}
        for _, move in ipairs(Match.legalMoves(m)) do
            if move.from == state.selected then
                marks.hints[#marks.hints + 1] = move.to
            end
        end
    end
    if state.cardStep then
        local step = state.cardStep
        marks.cardTargets = Cards.targetSquares(m, handColour(),
            step.kinds[#step.squares + 1])
    end

    Board.draw(m.chess, state.selected, marks)
    Hand.draw(m, state.cardStep and state.cardStep.index, handColour(), state.handAnim)
    if state.passStep == "show" then
        local w, h = love.graphics.getDimensions()
        love.graphics.setColor(0, 0, 0, 0.82)
        love.graphics.rectangle("fill", 0, 0, w, h)
        love.graphics.setColor(Theme.text)
        love.graphics.setFont(Theme.big)
        local who = m.pending and m.pending.colour or m.chess.turn
        love.graphics.printf((who == "w" and "WHITE" or "BLACK")
            .. " - pass the mouse", 0, h / 2 - 60, w, "center")
        love.graphics.setFont(Theme.font)
        love.graphics.setColor(Theme.dim)
        love.graphics.printf("Press to see your cards. The other player looks away.",
            0, h / 2 - 10, w, "center")
    elseif m.pending then
        Hand.drawDraft(m.pending)
    end
end

return App
