-- Bot for Chess Roulette. Single player only: the bot runs on the same
-- machine as the player. It has no network calls.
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

-- Some players run the game without LuaJIT. A deep search there takes
-- seconds. Keep the search short when LuaJIT is absent.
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

-- Card play ---------------------------------------------------------------
-- The bot scores a card on the board the same way it scores a move: it tries
-- the card on a copy of the match, looks a few moves ahead and compares the
-- result with its best move. A card that costs the turn must give a clearly
-- better result than the best move. A free card keeps the turn, so it only
-- has to make the position better. A curse hurts the bot that plays it, so
-- its score is lower and the bot keeps the curse in the hand.
-- The bot only looks at its own hand. It never reads the player's hand.

local function pieceValue(piece)
    return piece and (Bot.VALUE[Chess.typeOf(piece)] or 0) or 0
end

-- Card effects and hand size add to the board score. Positive is good for
-- `colour`.
local function sideScore(m, colour)
    local e = m.effects[colour]
    local board = m.chess.board
    local score = 0
    score = score + 35 * (e.kingSafe or 0)
    score = score - 45 * (e.silence or 0)
    score = score - 10 * (e.narrow or 0)
    if e.pawnOnly then score = score - 25 end
    if e.noCapture then score = score - 35 end
    if e.samePiece then score = score - 12 end
    if e.skipNext then score = score - 180 end
    if e.openBook and e.openBook > 0 then score = score - 5 * e.openBook end
    for sq, turns in pairs(e.frozen or {}) do
        local val = pieceValue(board[sq])
        score = score - (val * 0.25 + 30) * math.min(turns, 3)
    end
    for sq, turns in pairs(e.shielded or {}) do
        score = score + pieceValue(board[sq]) * 0.08 * math.min(turns, 3)
    end
    if e.spy then
        score = score + pieceValue(board[e.spy]) * 0.3
    end
    score = score + 18 * #m.hands[colour]
    return score
end

-- Score a whole match state from the point of view of `colour`.
function Bot.scoreMatch(m, colour)
    if m.chess.winner then
        if m.chess.winner == colour then return Bot.WIN end
        return -Bot.WIN
    end
    local foe = Chess.other(colour)
    return Bot.evaluate(m.chess, colour) + sideScore(m, colour)
        - sideScore(m, foe)
end

-- Board search plus the card score. depth is the number of moves to look
-- ahead from the side to move.
local function valueOf(m, colour, depth)
    if m.chess.winner then
        return m.chess.winner == colour and Bot.WIN or -Bot.WIN
    end
    local extra = Bot.scoreMatch(m, colour) - Bot.evaluate(m.chess, colour)
    local side = m.chess.turn
    local look = math.max(depth, 0)
    if side == colour then
        return Bot.search(m.chess, colour, look, -math.huge, math.huge, 1)
            + extra
    end
    return -Bot.search(m.chess, side, look, -math.huge, math.huge, 1) + extra
end

local function copyList(list)
    local out = {}
    for i = 1, #(list or {}) do out[i] = list[i] end
    return out
end

local function copyTable(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = copyTable(v) end
    return out
end

-- A light copy of a match. The bot does not copy the undo stack, so a try
-- costs little.
local function cloneMatch(m)
    return {
        chess = Chess.clone(m.chess),
        hands = {w = copyList(m.hands.w), b = copyList(m.hands.b)},
        effects = copyTable(m.effects),
        lost = copyTable(m.lost),
        lastMoved = copyTable(m.lastMoved),
        lastMove = copyTable(m.lastMove),
        lastCard = m.lastCard,
        lastCardBy = m.lastCardBy,
        pending = nil,
        queue = copyList(m.queue),
        nextDraw = m.nextDraw,
        cardsOn = m.cardsOn,
        history = {},
        prior = {},
    }
end

-- Try one card with the given square picks. Returns the new match or nil
-- when the card or the picks are not legal.
local function tryCard(m, colour, index, squares)
    local id = m.hands[colour][index]
    local card = id and Cards.byId[id]
    if not card or not card.apply then return nil end
    local n = cloneMatch(m)
    if not Cards.checkTargets(n, colour, card, squares) then return nil end
    if not card.apply(n, colour, squares) then return nil end
    table.remove(n.hands[colour], index)
    n.lastCard, n.lastCardBy = id, colour
    if card.free then return n end
    -- A card that costs the turn passes the turn, like a chess move.
    n.chess.turn = Chess.other(colour)
    return Match.finishTurn(n, colour, false)
end

-- How many pieces of `by` can move to each square.
local function attackMap(m, by)
    local counts = {}
    local scratch = Chess.clone(m.chess)
    scratch.turn = by
    for from = 1, 64 do
        local piece = scratch.board[from]
        if piece and Chess.colourOf(piece) == by then
            for _, mv in ipairs(Chess.movesFrom(scratch, from)) do
                counts[mv.to] = (counts[mv.to] or 0) + 1
            end
        end
    end
    return counts
end

local function pawnRankIn(colour, sq)
    local r = Chess.rankOf(sq)
    if colour == "w" then return r end
    return 9 - r
end

local function centre(sq)
    return -math.abs(Chess.fileOf(sq) - 4.5)
        - math.abs(Chess.rankOf(sq) - 4.5)
end

-- Highest score first, then square number, so the same position gives the
-- same pick.
local function ranked(m, colour, kind, scoreFn, limit)
    local list = Cards.targetSquares(m, colour, kind)
    table.sort(list, function(a, b)
        local sa, sb = scoreFn(a), scoreFn(b)
        if sa ~= sb then return sa > sb end
        return a < b
    end)
    while limit and #list > limit do list[#list] = nil end
    return list
end

-- Build a short list of square picks to try for one card.
local function cardCandidates(m, colour, card, maps)
    local out = {}
    if #card.targets == 0 then return { {} } end
    local id = card.id
    local board = m.chess.board
    local foe = Chess.other(colour)
    local MAX = 12

    local function valAt(sq)
        return pieceValue(board[sq])
    end
    local function safety(sq)
        local own = maps.own[sq] or 0
        local theirs = maps.foe[sq] or 0
        return 50 * (own - 2 * theirs) + 2 * centre(sq)
    end
    local function add(squares)
        out[#out + 1] = squares
        return #out >= MAX
    end
    local function pair(list1, list2)
        for _, a in ipairs(list1) do
            for _, b in ipairs(list2) do
                if a ~= b and add({a, b}) then return end
            end
        end
    end

    local function ownByValue(desc, limit)
        return ranked(m, colour, "ownNonKing", function(sq)
            if desc then return valAt(sq) end
            return -valAt(sq)
        end, limit)
    end
    local function foeByValue(limit)
        return ranked(m, colour, "enemyNonKing", function(sq)
            return valAt(sq)
        end, limit)
    end
    local function enemyPawns(limit)
        return ranked(m, colour, "enemyPawn", function(sq)
            return pawnRankIn(foe, sq)
        end, limit)
    end

    if id == "sidestep" then
        for _, from in ipairs(ranked(m, colour, "ownPawn", function(sq)
            return pawnRankIn(colour, sq)
        end, 6)) do
            local f, r = Chess.fileOf(from), Chess.rankOf(from)
            for _, df in ipairs({-1, 1}) do
                if f + df >= 1 and f + df <= 8 then
                    local to = Chess.sqIndex(f + df, r)
                    if not board[to] and add({from, to}) then return out end
                end
            end
        end
    elseif id == "swap" or id == "trade" then
        pair(ownByValue(false, 5), foeByValue(4))
    elseif id == "teleport" then
        local function farFromFoe(sq)
            local ksq = nil
            for i = 1, 64 do
                if board[i] == foe .. "k" then ksq = i break end
            end
            local d = 0
            if ksq then
                d = math.abs(Chess.fileOf(sq) - Chess.fileOf(ksq))
                    + math.abs(Chess.rankOf(sq) - Chess.rankOf(ksq))
            end
            return safety(sq) - 6 * d
        end
        pair(ownByValue(true, 4),
            ranked(m, colour, "empty", farFromFoe, 5))
    elseif id == "twin" then
        for _, from in ipairs(ownByValue(true, 4)) do
            local f, r = Chess.fileOf(from), Chess.rankOf(from)
            for df = -1, 1 do
                for dr = -1, 1 do
                    if (df ~= 0 or dr ~= 0) and f + df >= 1 and f + df <= 8
                        and r + dr >= 1 and r + dr <= 8 then
                        local to = Chess.sqIndex(f + df, r + dr)
                        if not board[to] and add({from, to}) then return out end
                    end
                end
            end
        end
    elseif id == "double_step" then
        local scratch = Chess.clone(m.chess)
        scratch.turn = colour
        local pieces = ranked(m, colour, "ownPiece", function(sq)
            return valAt(sq)
        end, 3)
        for _, from in ipairs(pieces) do
            local firsts = Chess.movesFrom(scratch, from)
            table.sort(firsts, function(a, b)
                local ca = a.capture and 1 or 0
                local cb = b.capture and 1 or 0
                if ca ~= cb then return ca > cb end
                return a.to < b.to
            end)
            local made = 0
            for _, m1 in ipairs(firsts) do
                local takesKing = m1.capture and Chess.typeOf(m1.capture) == "k"
                if not takesKing then
                    local s2 = Chess.applyMove(scratch, m1)
                    if s2 then
                        s2.turn = colour
                        local made2 = 0
                        for _, m2 in ipairs(Chess.movesFrom(s2, m1.to)) do
                            if not m2.capture then
                                if add({from, m1.to, m2.to}) then return out end
                                made2 = made2 + 1
                                if made2 >= 2 then break end
                            end
                        end
                    end
                    made = made + 1
                    if made >= 3 then break end
                end
            end
        end
    elseif id == "revive" or id == "pocket" then
        local lost = m.lost[colour]
        local last = lost[#lost]
        if last then
            local file = Chess.fileOf(last.sq)
            local function score(sq)
                if id == "revive" then
                    if Chess.fileOf(sq) ~= file then return -1e9 end
                    return safety(sq)
                end
                local back = colour == "w" and (9 - Chess.rankOf(sq))
                    or Chess.rankOf(sq)
                return safety(sq) + 8 * back
            end
            for _, s in ipairs(ranked(m, colour, "empty", score, 8)) do
                if id ~= "revive" or Chess.fileOf(s) == file then
                    if add({s}) then return out end
                end
            end
        end
    elseif id == "escape" then
        for _, s in ipairs(ranked(m, colour, "empty", safety, 8)) do
            if add({s}) then return out end
        end
    elseif id == "summon" or id == "bodyguard" or id == "ambush"
        or id == "second_wind" then
        for _, s in ipairs(ranked(m, colour, "emptyHome", safety, 6)) do
            if add({s}) then return out end
        end
    elseif id == "bribe" or id == "sniper" then
        for _, s in ipairs(enemyPawns(6)) do
            if add({s}) then return out end
        end
    elseif id == "storm" then
        local pawns = enemyPawns(6)
        for i = 1, #pawns do
            for j = i + 1, #pawns do
                if add({pawns[i], pawns[j]}) then return out end
            end
        end
    else
        -- One-click cards: own piece (shield, bait), enemy piece (freeze,
        -- spy, demolish) or a pawn to promote.
        local kind, desc, limit = nil, true, 4
        if id == "shield" or id == "bait" or id == "royal_swap" then
            kind = "ownNonKing"
        elseif id == "freeze" or id == "spy" or id == "demolish" then
            kind = "enemyNonKing"
        elseif id == "reinforce" or id == "promote" then
            kind = "ownPawn"
            desc = false
            if id == "promote" then kind = "ownPawnHigh" limit = 4 end
        end
        if kind then
            for _, s in ipairs(ranked(m, colour, kind, function(sq)
                if desc then return valAt(sq) end
                return pawnRankIn(colour, sq)
            end, limit)) do
                if add({s}) then return out end
            end
            return out
        end
        -- Fallback for a card with other targets: a small grid of squares.
        local lists = {}
        for i, k in ipairs(card.targets) do
            lists[i] = ranked(m, colour, k, safety, 4)
        end
        local picks = {}
        local function walk(i)
            if #out >= 10 then return end
            if i > #lists then
                local copy = {}
                for k = 1, #picks do copy[k] = picks[k] end
                out[#out + 1] = copy
                return
            end
            for _, sq in ipairs(lists[i]) do
                picks[i] = sq
                walk(i + 1)
                if #out >= 10 then return end
            end
        end
        walk(1)
    end
    return out
end

-- Best card to use now: returns the new match, its value, the hand index
-- and the square picks, or nil.
local function bestCard(m, colour, elo)
    local ok = Match.canUseCards(m, colour)
    if not ok then return nil end
    local hand = m.hands[colour]
    if #hand == 0 then return nil end
    -- Low levels use cards at random and rarely.
    if elo <= 900 and math.random() > 0.35 then return nil end

    local level = Bot.levelFor(elo)
    local depth = Bot.depthFor(level)
    local foe = Chess.other(colour)
    local maps = {own = attackMap(m, colour), foe = attackMap(m, foe)}
    local bestState, bestValue, bestIndex, bestSquares
    bestValue = -math.huge
    for index = 1, #hand do
        local card = Cards.byId[hand[index]]
        if card and card.apply then
            for _, squares in ipairs(cardCandidates(m, colour, card, maps)) do
                local n = tryCard(m, colour, index, squares)
                if n then
                    local look = depth
                    if not card.free then look = depth - 1 end
                    local value = valueOf(n, colour, look)
                    if value > bestValue then
                        bestValue, bestState = value, n
                        bestIndex, bestSquares = index, squares
                    end
                end
            end
        end
    end
    if not bestState then return nil end
    return bestState, bestValue, bestIndex, bestSquares
end

-- Best legal move on the real match state, with its value.
local function bestMove(m, colour, elo)
    local moves = Match.legalMoves(m)
    if #moves == 0 then return nil, -math.huge end
    for _, move in ipairs(moves) do
        if move.capture and Chess.typeOf(move.capture) == "k" then
            return move, Bot.WIN
        end
    end
    local level = Bot.levelFor(elo)
    local depth = Bot.depthFor(level)
    if math.random() < level.blunder then
        local lucky = moves[math.random(#moves)]
        if lucky.capture and Chess.typeOf(lucky.capture) == "k" then
            return lucky, Bot.WIN
        end
        local nextState = Chess.applyMove(m.chess, lucky)
        if nextState then
            return lucky, -Bot.search(nextState, Chess.other(colour),
                depth - 1, -math.huge, math.huge, 1)
        end
        return lucky, -math.huge
    end
    local bestMove, bestValue = moves[1], -math.huge
    for _, move in ipairs(moves) do
        local nextState = Chess.applyMove(m.chess, move)
        if nextState then
            local score = -Bot.search(nextState, Chess.other(colour),
                depth - 1, -math.huge, math.huge, 1)
            score = score + math.random() * 6   -- tiny noise, no fixed play
            if score > bestValue then bestValue, bestMove = score, move end
        end
    end
    return bestMove, bestValue
end

-- Do one bot turn: use a card or play a move, whichever is better.
-- Returns the new match state and "card" or "move", or nil when the bot has
-- nothing to do.
function Bot.act(m, colour, elo)
    if not m or m.chess.turn ~= colour or m.chess.winner or m.pending then
        return nil
    end
    local cardState, cardValue, cardIndex, cardSquares =
        bestCard(m, colour, elo)
    local move, moveValue = bestMove(m, colour, elo)

    if cardState then
        -- A card that costs the turn gives up the move, so it must be
        -- clearly better than the best move. A free card keeps the turn and
        -- only has to make the position better.
        local card = Cards.byId[m.hands[colour][cardIndex]]
        local margin = 25
        if card and card.free then margin = 0 end
        if cardValue > moveValue + margin then
            local nextState = Match.useCard(m, cardIndex, cardSquares)
            if nextState then return nextState, "card" end
        end
    end

    if move then
        local nextState = Match.playMove(m, move.from, move.to, move.promo)
        if nextState then return nextState, "move" end
    end
    return nil
end

-- Try to use a card that wins material or saves the king.
-- Returns a new match state if a card was used, else nil.
-- It never reads the other player's hand. It only looks at its own hand.
function Bot.tryUseCard(m, colour, elo)
    local nextState, kind = Bot.act(m, colour, elo)
    if kind == "card" then return nextState end
    return nil
end

-- Pick a card from an open draw. An ability is better than a curse, and a
-- higher tier is better than a lower one. The weakest level picks at random.
function Bot.chooseDraft(m, elo)
    if not m or not m.pending then return nil end
    local offered = m.pending.cards
    if #offered == 0 then return nil end
    if (elo or 1200) <= 600 then return math.random(#offered) end
    local bestIndex, bestScore = 1, -math.huge
    for i, id in ipairs(offered) do
        local card = Cards.byId[id]
        local score = 0
        if card then
            score = card.tier * 10
            if card.type == Cards.ABILITY then score = score + 100 end
        end
        if score > bestScore then bestIndex, bestScore = i, score end
    end
    return bestIndex
end

return Bot
