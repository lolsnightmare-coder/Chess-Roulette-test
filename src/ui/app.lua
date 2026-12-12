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
    game = nil,
    selected = nil,
    cardStep = nil,   -- {index=, kinds=, squares={}}
    message = nil,
    messageTime = 0,
    botWait = 0,
}

function App.load()
    Theme.load()
    Assets.load()
    math.randomseed(os.time())
end

local function say(text)
    state.message = text
    state.messageTime = 2.6
end

local function newGame()
    state.game = Match.new({cards = state.cardsOn})
    state.selected = nil
    state.cardStep = nil
    state.botWait = 0.8
    state.screen = "play"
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

local function startCard(index)
    local card = Match.cardInfo(state.game, "w", index)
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
    for _, candidate in ipairs(Cards.targetSquares(state.game, "w", kind)) do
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
        elseif hit.kind == "start" then
            newGame()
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
            else
                say(err)
            end
        end
        return
    end

    if m.chess.turn ~= "w" then return end

    local cardIndex = Hand.hit(x, y, #m.hands.w)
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
    if piece and Chess.colourOf(piece) == "w" then
        state.selected = sq
    else
        state.selected = nil
    end
end

function App.keypressed(key)
    if key == "escape" then love.event.quit() end
    if key == "r" then
        if state.screen == "play" then newGame() end
    end
end

local function botPick()
    local m = state.game
    if m.chess.turn == "b" and not m.pending then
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

    if m.chess.turn == "b" then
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
        Menu.draw(state.elo, state.cardsOn)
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
        .. (state.cardsOn and "on" or "off") .. ". R restarts. Esc quits.",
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
        marks.cardTargets = Cards.targetSquares(m, "w",
            step.kinds[#step.squares + 1])
    end

    Board.draw(m.chess, state.selected, marks)
    Hand.draw(m, state.cardStep and state.cardStep.index)
    if m.pending then Hand.drawDraft(m.pending) end
end

return App
