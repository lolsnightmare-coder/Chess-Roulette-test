-- Simple chess bot for Chess Roulette.
-- The Elo label is a guide. Strength comes from search depth and blunder chance.
-- This file has no love.* calls, so the terminal tests can run it.

local Chess = require("src.chess")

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

function Bot.search(s, colour, depth, alpha, beta, ply)
    if s.winner then
        if s.winner == colour then return Bot.WIN - ply end
        return -Bot.WIN + ply
    end
    if depth <= 0 then return Bot.evaluate(s, colour) end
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
    for _, move in ipairs(moves) do
        local nextState = Chess.applyMove(chess, move)
        if nextState then
            local score = -Bot.search(nextState, Chess.other(colour),
                level.depth - 1, -math.huge, math.huge, 1)
            score = score + math.random() * 6   -- tiny noise, no fixed play
            if score > bestScore then
                bestScore, bestMove = score, move
            end
        end
    end
    return bestMove
end

return Bot
