-- Simple chess bot for Chess Roulette.
-- The Elo label is a guide. Strength comes from search depth and blunder chance.
-- This file has no love.* calls, so the terminal tests can run it.

local Chess = require("src.chess")
local Cards = require("src.cards")
local Match = require("src.match")

local Bot = {}

Bot.VALUE = {p = 100, n = 320, b = 330, r = 500, q = 900, k = 0}
Bot.WIN = 1000000

-- Five levels from the design notes.
Bot.LEVELS = {
    {elo = 600,  depth = 1, blunder = 1 / 3},
    {elo = 900,  depth = 1, blunder = 1 / 5},
    {elo = 1200, depth = 2, blunder = 1 / 10},
    {elo = 1600, depth = 3, blunder = 1 / 25},
    {elo = 2000, depth = 4, blunder = 1 / 100},
}

function Bot.levelFor(elo)
    local best = Bot.LEVELS[1]
    local gap = math.huge
    for _, level in ipairs(Bot.LEVELS) do
        local d = math.abs(level.elo - (elo or 1200))
        if d < gap then gap, best = d, level end
    end
    return best
end

-- Cupid runs the game in a browser, and that build has no LuaJIT. A deep
-- search there takes seconds and stops the page. Keep the search short.
local FAST = jit ~= nil

function Bot.depthFor(level)
    if FAST then return level.depth end
    return math.min(level.depth, 3)
end

-- Material plus a small bonus for the number of moves.
function Bot.evaluate(s, colour)
    if not s.board then return 0 end
    local score = 0
    for sq = 1, 64 do
        local piece = s.board[sq]
        if piece then
            local value = Bot.VALUE[Chess.typeOf(piece)] or 0
            if Chess.colourOf(piece) == colour then
                score = score + value
            else
                score = score - value
            end
        end
    end
    return score
end

-- Captures first, so alpha-beta cuts more branches.
local function orderMoves(moves)
    table.sort(moves, function(a, b)
        local ca = a.capture and (Bot.VALUE[Chess.typeOf(a.capture)] or 0) or -1
        local cb = b.capture and (Bot.VALUE[Chess.typeOf(b.capture)] or 0) or -1
        return ca > cb
    end)
    return moves
end

-- Look at captures only, so the bot does not stop in the middle of a trade.
function Bot.quiesce(s, colour, alpha, beta, depth)
    if s.winner then
        if s.winner == colour then return Bot.WIN - depth end
        return -Bot.WIN + depth
    end
    local stand = Bot.evaluate(s, colour)
    if depth <= 0 then return stand end
    if stand >= beta then return beta end
    if stand > alpha then alpha = stand end

    local moves = {}
    for _, move in ipairs(Chess.moves(s)) do
        if move.capture then moves[#moves + 1] = move end
    end
    orderMoves(moves)
    for _, move in ipairs(moves) do
        local nextState = Chess.applyMove(s, move)
        if nextState then
            local score = -Bot.quiesce(nextState, Chess.other(colour),
                -beta, -alpha, depth - 1)
            if score >= beta then return score end
            if score > alpha then alpha = score end
        end
    end
    return alpha
end

function Bot.search(s, colour, depth, alpha, beta, ply)
    if s.winner then
        if s.winner == colour then return Bot.WIN - ply end
        return -Bot.WIN + ply
    end
    if depth <= 0 then
        return Bot.quiesce(s, colour, alpha, beta, 1)
    end
    local moves = Chess.moves(s)
    if #moves == 0 then return Bot.evaluate(s, colour) end
    orderMoves(moves)
    local best = -math.huge
    for _, move in ipairs(moves) do
        local nextState = Chess.applyMove(s, move)
        if nextState then
            local score = -Bot.search(nextState, Chess.other(colour),
                depth - 1, -beta, -alpha, ply + 1)
            if score > best then best = score end
            if best > alpha then alpha = best end
            if alpha >= beta then break end
        end
    end
    return best
end

-- Pick a move from a list of legal moves. The list comes from Match, so
-- frozen pieces and curses are respected at the first move.
function Bot.chooseMove(chess, colour, moves, elo)
    if not moves or #moves == 0 then return nil end
    local level = Bot.levelFor(elo)

    -- Always take the king when the move is there.
    for _, move in ipairs(moves) do
        if move.capture and Chess.typeOf(move.capture) == "k" then
            return move
        end
    end

    if math.random() < level.blunder then
        return moves[math.random(#moves)]
    end

    local bestMove = moves[1]
    local bestScore = -math.huge
    local depth = Bot.depthFor(level)
    for _, move in ipairs(moves) do
        local nextState = Chess.applyMove(chess, move)
        if nextState then
            local score = -Bot.search(nextState, Chess.other(colour),
                depth - 1, -math.huge, math.huge, 1)
            score = score + math.random() * 6   -- tiny noise, no fixed play
            if score > bestScore then
                bestScore, bestMove = score, move
            end
        end
    end
    return bestMove
end

-- Try to use a card that wins material or saves the king.
-- Returns a new match state if a card was used, else nil.
-- It never reads the other player's hand. It only looks at its own hand.
function Bot.tryUseCard(m, colour, elo)
    local level = Bot.levelFor(elo)
    if not m or m.chess.turn ~= colour or m.pending then return nil end
    local ok = Match.canUseCards(m, colour)
    if not ok then return nil end
    -- Low levels use cards at random and rarely.
    if elo <= 900 and math.random() > 0.35 then return nil end

    local hand = m.hands[colour]
    for i, id in ipairs(hand) do
        local card = Cards.byId[id]
        if card and card.apply then
            local function try(sqs)
                local nextState = Match.useCard(m, i, sqs)
                return nextState
            end
            local function bestTarget(kind)
                local foe = Chess.other(colour)
                local bestSq, bestVal = nil, -1
                for sq = 1, 64 do
                    local sqs = {sq}
                    -- only first target matters for these one-click cards
                    local piece = m.chess.board[sq]
                    if piece then
                        local val = Bot.VALUE[Chess.typeOf(piece)] or 0
                        if kind == "enemy" and Chess.colourOf(piece) == foe
                            and Chess.typeOf(piece) ~= "k" and val > bestVal then
                            bestVal, bestSq = val, sq
                        end
                        if kind == "own" and Chess.colourOf(piece) == colour
                            and Chess.typeOf(piece) ~= "k" and val > bestVal then
                            bestVal, bestSq = val, sq
                        end
                    end
                end
                return bestSq
            end
            local function firstEmpty()
                for sq = 1, 64 do if not m.chess.board[sq] then return sq end end
            end
            local function kingAttacked()
                local ksq = nil
                for sq = 1, 64 do if m.chess.board[sq] == colour .. "k" then ksq = sq break end end
                if not ksq then return false end
                for sq2 = 1, 64 do
                    local piece = m.chess.board[sq2]
                    if piece and Chess.colourOf(piece) ~= colour then
                        local scratch = Chess.clone(m.chess)
                        scratch.turn = Chess.other(colour)
                        for _, mv in ipairs(Chess.movesFrom(scratch, sq2)) do
                            if mv.to == ksq then return true end
                        end
                    end
                end
                return false
            end

            if id == "demolish" then
                local t = bestTarget("enemy")
                if t then local ns = try({t}) if ns then return ns end end
            elseif id == "bribe" then
                for sq = 1, 64 do
                    local piece = m.chess.board[sq]
                    if piece and Chess.colourOf(piece) ~= colour and Chess.typeOf(piece) == "p" then
                        local ns = try({sq}) if ns then return ns end
                    end
                end
            elseif id == "escape" or id == "bunker" then
                if kingAttacked() then
                    if id == "bunker" then local ns = try({}) if ns then return ns end
                    else local t = firstEmpty() if t then local ns = try({t}) if ns then return ns end end end
                end
            elseif id == "teleport" then
                local from = bestTarget("own")
                local to = firstEmpty()
                if from and to then local ns = try({from, to}) if ns then return ns end end
            elseif id == "swap" then
                local mine, theirs = bestTarget("own"), bestTarget("enemy")
                if mine and theirs then local ns = try({mine, theirs}) if ns then return ns end end
            elseif id == "trade" then
                -- trade a pawn for an equal or weaker enemy piece
                for sq = 1, 64 do
                    if m.chess.board[sq] == colour .. "p" then
                        local t = bestTarget("enemy")
                        if t then local ns = try({sq, t}) if ns then return ns end end
                        break
                    end
                end
            elseif id == "freeze" then
                for sq = 1, 64 do
                    local piece = m.chess.board[sq]
                    if piece and Chess.typeOf(piece) == "q" and Chess.colourOf(piece) ~= colour then
                        local ns = try({sq}) if ns then return ns end
                    end
                end
            elseif id == "reinforce" then
                for sq = 1, 64 do
                    if m.chess.board[sq] == colour .. "p" then local ns = try({sq}) if ns then return ns end break end
                end
            elseif id == "silence" then
                if elo >= 1200 then local ns = try({}) if ns then return ns end end
            elseif id == "rewind" then
                if m.lastMove and m.lastMove.colour ~= colour and m.lastMove.capture then
                    local ns = try({}) if ns then return ns end
                end
            elseif card.type == Cards.CURSE then
                -- Curses hurt the user. Use only at the lowest levels by mistake.
                if elo <= 600 then local ns = try({}) if ns then return ns end end
            end
        end
    end
    return nil
end

return Bot
