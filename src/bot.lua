-- Bot for Chess Roulette. Single player only: the bot runs on the same
-- machine as the player. It has no network calls.
-- The Elo label is a guide. Strength comes from search depth and blunder chance.
-- This file has no love.* calls, so the terminal tests can run it.

local Chess = require("src.chess")
local Cards = require("src.cards")
local Match = require("src.match")
local Openings = require("src.openings")

local Bot = {}

Bot.VALUE = {p = 100, n = 320, b = 330, r = 500, q = 900, k = 0}
Bot.WIN = 1000000
Bot.CARD_MARGIN = 50

-- Five levels from the design notes. A weaker level looks fewer moves deep
-- and picks a move from a small pool of near-best moves. It never picks a
-- move from the whole legal list, so it does not play random moves.
Bot.LEVELS = {
    {elo = 600,  depth = 1, window = 70, choices = 3},
    {elo = 900,  depth = 1, window = 40, choices = 2},
    {elo = 1200, depth = 2, window = 20, choices = 2},
    {elo = 1600, depth = 3, window = 0,  choices = 1},
    {elo = 2000, depth = 4, window = 0,  choices = 1},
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

-- Training weights. test/train_bot.lua changes these to tune the bot.
-- Values from self-play training in test/train_bot.lua.
Bot.W = {
    pst = 1.0,
    bishopPair = 20,
    doubled = -20,
    isolated = -15,
    passed = 1.0,
    rookOpen = 15,
    rookSemi = 8,
    rook7 = 20,
    connected = 8,
    shield = 10,
}

-- Piece-square tables. Rows run from rank 8 to rank 1, a-file first.
-- Values are for White. Black reads the same table turned over.
local function table64(rows)
    local t = {}
    for i = 1, 8 do
        local row = rows[i]
        local rank = 9 - i
        for f = 1, 8 do
            t[(rank - 1) * 8 + f] = row[f]
        end
    end
    return t
end

local PST = {
    p = table64({
        { 0,  0,  0,  0,  0,  0,  0,  0},
        {50, 50, 50, 50, 50, 50, 50, 50},
        {10, 10, 20, 30, 30, 20, 10, 10},
        { 5,  5, 10, 25, 25, 10,  5,  5},
        { 0,  0,  0, 20, 20,  0,  0,  0},
        { 5, -5,-10,  0,  0,-10, -5,  5},
        { 5, 10, 10,-20,-20, 10, 10,  5},
        { 0,  0,  0,  0,  0,  0,  0,  0},
    }),
    n = table64({
        {-50,-40,-30,-30,-30,-30,-40,-50},
        {-40,-20,  0,  0,  0,  0,-20,-40},
        {-30,  0, 10, 15, 15, 10,  0,-30},
        {-30,  5, 15, 20, 20, 15,  5,-30},
        {-30,  0, 15, 20, 20, 15,  0,-30},
        {-30,  5, 10, 15, 15, 10,  5,-30},
        {-40,-20,  0,  5,  5,  0,-20,-40},
        {-50,-40,-30,-30,-30,-30,-40,-50},
    }),
    b = table64({
        {-20,-10,-10,-10,-10,-10,-10,-20},
        {-10,  0,  0,  0,  0,  0,  0,-10},
        {-10,  0,  5, 10, 10,  5,  0,-10},
        {-10,  5,  5, 10, 10,  5,  5,-10},
        {-10,  0, 10, 10, 10, 10,  0,-10},
        {-10, 10, 10, 10, 10, 10, 10,-10},
        {-10,  5,  0,  0,  0,  0,  5,-10},
        {-20,-10,-10,-10,-10,-10,-10,-20},
    }),
    r = table64({
        {  0,  0,  0,  0,  0,  0,  0,  0},
        {  5, 10, 10, 10, 10, 10, 10,  5},
        { -5,  0,  0,  0,  0,  0,  0, -5},
        { -5,  0,  0,  0,  0,  0,  0, -5},
        { -5,  0,  0,  0,  0,  0,  0, -5},
        { -5,  0,  0,  0,  0,  0,  0, -5},
        { -5,  0,  0,  0,  0,  0,  0, -5},
        {  0,  0,  0,  5,  5,  0,  0,  0},
    }),
    q = table64({
        {-20,-10,-10, -5, -5,-10,-10,-20},
        {-10,  0,  0,  0,  0,  0,  0,-10},
        {-10,  0,  5,  5,  5,  5,  0,-10},
        { -5,  0,  5,  5,  5,  5,  0, -5},
        {  0,  0,  5,  5,  5,  5,  0, -5},
        {-10,  5,  5,  5,  5,  5,  0,-10},
        {-10,  0,  5,  0,  0,  0,  0,-10},
        {-20,-10,-10, -5, -5,-10,-10,-20},
    }),
    km = table64({
        {-30,-40,-40,-50,-50,-40,-40,-30},
        {-30,-40,-40,-50,-50,-40,-40,-30},
        {-30,-40,-40,-50,-50,-40,-40,-30},
        {-30,-40,-40,-50,-50,-40,-40,-30},
        {-20,-30,-30,-40,-40,-30,-30,-20},
        {-10,-20,-20,-20,-20,-20,-20,-10},
        { 20, 20,  0,  0,  0,  0, 20, 20},
        { 20, 30, 10,  0,  0, 10, 30, 20},
    }),
    ke = table64({
        {-50,-40,-30,-20,-20,-30,-40,-50},
        {-30,-20,-10,  0,  0,-10,-20,-30},
        {-30,-10, 20, 30, 30, 20,-10,-30},
        {-30,-10, 30, 40, 40, 30,-10,-30},
        {-30,-10, 30, 40, 40, 30,-10,-30},
        {-30,-10, 20, 30, 30, 20,-10,-30},
        {-30,-30,  0,  0,  0,  0,-30,-30},
        {-50,-30,-30,-30,-30,-30,-30,-50},
    }),
}

local PASSED = {0, 0, 5, 10, 20, 35, 60, 90, 0}

-- Turn a square over for the other colour.
local FLIP = {}
for sq = 1, 64 do
    local f = (sq - 1) % 8 + 1
    local r = math.floor((sq - 1) / 8) + 1
    FLIP[sq] = (8 - r) * 8 + f
end

local function fileOf(sq) return (sq - 1) % 8 + 1 end
local function rankOf(sq) return math.floor((sq - 1) / 8) + 1 end

-- Board score for one side: material, piece squares, pawn structure, rook
-- files, bishop pair and a pawn shield for the king. Positive is good.
-- `phase` runs from 0 (endgame) to 256 (midgame), so the score moves slowly
-- from one game stage to the next, like the tapered eval in Stockfish.
local function sideEval(board, colour, phase)
    local W = Bot.W
    local score = 0
    local pawns = {}
    local pawnFiles = {}
    local pawnAt = {}
    local foePawnAt = {}
    local king = nil
    local bishops = 0
    local rooks = {}

    for sq = 1, 64 do
        local piece = board[sq]
        if piece then
            local pcl = Chess.colourOf(piece)
            local kind = Chess.typeOf(piece)
            if pcl == colour then
                local idx = colour == "w" and sq or FLIP[sq]
                score = score + (Bot.VALUE[kind] or 0)
                if kind == "p" then
                    local f, r = fileOf(sq), rankOf(sq)
                    score = score + (PST.p[idx] or 0) * W.pst
                    pawns[#pawns + 1] = {file = f, rank = r}
                    pawnFiles[f] = (pawnFiles[f] or 0) + 1
                    if not pawnAt[f] then pawnAt[f] = {} end
                    pawnAt[f][#pawnAt[f] + 1] = r
                elseif kind == "k" then
                    king = {file = fileOf(sq), rank = rankOf(sq)}
                else
                    local pst = PST[kind]
                    if pst then score = score + (pst[idx] or 0) * W.pst end
                    if kind == "b" then bishops = bishops + 1
                    elseif kind == "r" then
                        local rel = colour == "w" and rankOf(sq) or (9 - rankOf(sq))
                        if rel == 7 then score = score + W.rook7 end
                        rooks[#rooks + 1] = fileOf(sq)
                    end
                end
            elseif kind == "p" then
                local f, r = fileOf(sq), rankOf(sq)
                if not foePawnAt[f] then foePawnAt[f] = {} end
                foePawnAt[f][#foePawnAt[f] + 1] = r
            end
        end
    end

    local eg = 1 - phase / 256
    if king then
        local idx = colour == "w" and
            ((king.rank - 1) * 8 + king.file)
            or (((9 - king.rank) - 1) * 8 + king.file)
        local k = PST.km[idx] + (PST.ke[idx] - PST.km[idx]) * eg
        score = score + k * W.pst
    end
    if bishops >= 2 then score = score + W.bishopPair end

    for f = 1, 8 do
        local n = pawnFiles[f] or 0
        if n > 1 then score = score + W.doubled * (n - 1) end
    end
    local function pawnNear(file, rank)
        local list = file >= 1 and file <= 8 and pawnAt[file]
        if not list then return false end
        for i = 1, #list do
            if list[i] >= rank - 1 and list[i] <= rank + 1 then return true end
        end
        return false
    end
    for _, p in ipairs(pawns) do
        local f, r = p.file, p.rank
        local left = f > 1 and (pawnFiles[f - 1] or 0) or 0
        local right = f < 8 and (pawnFiles[f + 1] or 0) or 0
        if left == 0 and right == 0 then score = score + W.isolated end
        if pawnNear(f - 1, r) or pawnNear(f + 1, r) then
            score = score + W.connected
        end
        local passed = true
        for df = -1, 1 do
            local file = f + df
            if file >= 1 and file <= 8 and foePawnAt[file] then
                for _, er in ipairs(foePawnAt[file]) do
                    if (colour == "w" and er > r) or (colour == "b" and er < r) then
                        passed = false
                        break
                    end
                end
            end
            if not passed then break end
        end
        if passed then
            local rel = colour == "w" and r or (9 - r)
            local bonus = (PASSED[rel] or 0) * W.passed
            bonus = bonus * (1 + 0.5 * eg)
            score = score + bonus
        end
    end
    for _, f in ipairs(rooks) do
        if (pawnFiles[f] or 0) == 0 then
            if not foePawnAt[f] then
                score = score + W.rookOpen
            else
                score = score + W.rookSemi
            end
        end
    end
    if king then
        local shield = 0
        for df = -1, 1 do
            local f = king.file + df
            if f >= 1 and f <= 8 and pawnAt[f] then
                for _, r in ipairs(pawnAt[f]) do
                    local ahead = colour == "w" and (r - king.rank)
                        or (king.rank - r)
                    if ahead == 1 or ahead == 2 then
                        shield = shield + 1
                        break
                    end
                end
            end
        end
        score = score + W.shield * math.min(shield, 3)
    end
    return score
end

-- Piece values decide the board phase. Pawns and kings do not count.
local PHASE = {n = 1, b = 1, r = 2, q = 4}

-- Static evaluation from the point of view of `colour`.
function Bot.evaluate(s, colour)
    if not s or not s.board then return 0 end
    local phase = 0
    for sq = 1, 64 do
        local piece = s.board[sq]
        if piece then
            phase = phase + (PHASE[Chess.typeOf(piece)] or 0)
        end
    end
    -- The start position has 24 phase points. `phase` is 0 in the endgame
    -- and 256 in the midgame.
    if phase > 24 then phase = 24 end
    phase = phase * 256 / 24
    local white = sideEval(s.board, "w", phase)
    local black = sideEval(s.board, "b", phase)
    if colour == "w" then return white - black end
    return black - white
end

-- Search -----------------------------------------------------------------
Bot.QDEPTH = 4

local function newCtx(limit)
    return {
        killer1 = {}, killer2 = {}, history = {}, nullPly = -1,
        nodes = 0, maxNodes = limit or Bot.MAX_NODES or 120000,
        aborted = false,
    }
end

local function orderKey(ctx, move, ply)
    if move.capture then
        local kind = Chess.typeOf(move.capture)
        if kind == "k" then return 10000000 end
        local victim = Bot.VALUE[kind] or 0
        local attacker = Bot.VALUE[Chess.typeOf(move.piece)] or 0
        return 1000000 + victim * 10 - attacker
    end
    if move.promo then
        return 900000 + (Bot.VALUE[move.promo] or 0)
    end
    if ctx and ply then
        local k1 = ctx.killer1[ply]
        if k1 and k1.from == move.from and k1.to == move.to
            and k1.promo == move.promo then
            return 800000
        end
        local k2 = ctx.killer2[ply]
        if k2 and k2.from == move.from and k2.to == move.to
            and k2.promo == move.promo then
            return 700000
        end
        local h = ctx.history[move.from * 64 + move.to]
        if h then return h end
    end
    return 0
end

local function orderMoves(ctx, moves, ply)
    local keys = {}
    for _, mv in ipairs(moves) do keys[mv] = orderKey(ctx, mv, ply) end
    table.sort(moves, function(a, b)
        local ka, kb = keys[a], keys[b]
        if ka ~= kb then return ka > kb end
        return false
    end)
    return moves
end

local quiesce, negamax

function quiesce(ctx, s, colour, alpha, beta, depth, ply)
    if s.winner then
        if s.winner == colour then return Bot.WIN - ply end
        return -Bot.WIN + ply
    end
    if s.fullmove and s.fullmove > Chess.DRAW_MOVE then return 0 end
    if ctx.nodes >= ctx.maxNodes then
        ctx.aborted = true
        return Bot.evaluate(s, colour)
    end
    ctx.nodes = ctx.nodes + 1
    local stand = Bot.evaluate(s, colour)
    if depth <= 0 then return stand end
    if stand >= beta then return stand end
    if stand > alpha then alpha = stand end

    local moves = {}
    for _, move in ipairs(Chess.moves(s)) do
        if move.capture or move.promo then moves[#moves + 1] = move end
    end
    orderMoves(ctx, moves, 0)
    for _, move in ipairs(moves) do
        if ctx.aborted then break end
        local skip = false
        if move.capture and not move.promo
            and Chess.typeOf(move.capture) ~= "k" then
            local gain = Bot.VALUE[Chess.typeOf(move.capture)] or 0
            if stand + gain + 200 < alpha then skip = true end
        end
        if not skip then
            local nextState = Chess.applyMove(s, move)
            if nextState then
                local score = -quiesce(ctx, nextState, Chess.other(colour),
                    -beta, -alpha, depth - 1, ply + 1)
                if score >= beta then return score end
                if score > alpha then alpha = score end
            end
        end
    end
    return alpha
end

-- True when `colour` has a knight, bishop, rook or queen on the board.
-- Null move pruning is unsafe without a heavy piece that can make a threat.
local function hasNonPawn(s, colour)
    for sq = 1, 64 do
        local piece = s.board[sq]
        if piece and Chess.colourOf(piece) == colour then
            local kind = Chess.typeOf(piece)
            if kind ~= "p" and kind ~= "k" then return true end
        end
    end
    return false
end

-- Search with the Stockfish ideas: null move pruning, late move reductions,
-- futility pruning and principal variation search. Weak levels still get
-- exact scores for their near-best pools.
-- A reverse futility rule (cut a node when the static score is far above
-- beta) was tried and removed. At a shallow depth it cut moves that win a
-- bishop, so the bot gave back a winning knight.
function negamax(ctx, s, colour, depth, alpha, beta, ply)
    if s.winner then
        if s.winner == colour then return Bot.WIN - ply end
        return -Bot.WIN + ply
    end
    if s.fullmove and s.fullmove > Chess.DRAW_MOVE then return 0 end
    if ctx.aborted or ctx.nodes >= ctx.maxNodes then
        ctx.aborted = true
        return Bot.evaluate(s, colour)
    end
    ctx.nodes = ctx.nodes + 1
    if depth <= 0 then
        return quiesce(ctx, s, colour, alpha, beta, Bot.QDEPTH, ply)
    end

    local wide = beta > -Bot.WIN / 2 and beta < Bot.WIN / 2

    -- Null move pruning: let the foe move twice. If the foe still beats
    -- beta, the real best move will do at least as well.
    if depth >= 3 and ply > 0 and ctx.nullPly ~= ply - 1 and wide
        and hasNonPawn(s, colour) then
        local ev = Bot.evaluate(s, colour)
        if ev >= beta then
            local prevNull = ctx.nullPly
            ctx.nullPly = ply
            local nullState = {
                board = s.board, turn = Chess.other(colour),
                castling = s.castling, ep = nil,
                fullmove = s.fullmove, winner = s.winner,
            }
            local score = -negamax(ctx, nullState, Chess.other(colour),
                depth - 3, -beta, -beta + 1, ply + 1)
            ctx.nullPly = prevNull
            if not ctx.aborted and score >= beta then return beta end
        end
    end

    local moves = Chess.moves(s)
    if #moves == 0 then return Bot.evaluate(s, colour) end
    orderMoves(ctx, moves, ply)

    -- At the frontier, a quiet move that is far below alpha cannot help.
    local stand = nil
    if depth == 1 and alpha > -Bot.WIN / 2 and alpha < Bot.WIN / 2 then
        stand = Bot.evaluate(s, colour)
    end

    local best = -math.huge
    local count = 0
    for _, move in ipairs(moves) do
        local quiet = not move.capture and not move.promo
        local prune = false
        if stand and quiet and count > 0
            and stand + 130 + (count > 6 and 60 or 0) <= alpha then
            prune = true
        end
        if not prune then
            local nextState = Chess.applyMove(s, move)
            if nextState then
                count = count + 1
                local newDepth = depth - 1
                local score
                if count == 1 then
                    -- The first move gets the full window.
                    score = -negamax(ctx, nextState, Chess.other(colour),
                        newDepth, -beta, -alpha, ply + 1)
                else
                    -- Late move reductions: quiet moves near the end of the
                    -- list get a shallower look first.
                    local reduce = 0
                    if quiet and depth >= 3 and count > 3 then
                        reduce = 1
                        if depth >= 4 and count > 7 then reduce = 2 end
                    end
                    score = -negamax(ctx, nextState, Chess.other(colour),
                        newDepth - reduce, -alpha - 1, -alpha, ply + 1)
                    if reduce > 0 and score > alpha and not ctx.aborted then
                        score = -negamax(ctx, nextState, Chess.other(colour),
                            newDepth, -beta, -alpha, ply + 1)
                    elseif reduce == 0 and score > alpha and score < beta
                        and not ctx.aborted then
                        -- Principal variation search: re-search with the
                        -- full window only when the null window failed high.
                        score = -negamax(ctx, nextState, Chess.other(colour),
                            newDepth, -beta, -alpha, ply + 1)
                    end
                end
                if score > best then best = score end
                if best > alpha then alpha = best end
                if ctx.aborted then break end
                if alpha >= beta then
                    if not move.capture then
                        local k1 = ctx.killer1[ply]
                        if not (k1 and k1.from == move.from and k1.to == move.to) then
                            ctx.killer2[ply] = k1
                            ctx.killer1[ply] = move
                        end
                        local key = move.from * 64 + move.to
                        ctx.history[key] = (ctx.history[key] or 0) + depth * depth
                    end
                    break
                end
            end
        end
    end
    return best
end

function Bot.quiesce(s, colour, alpha, beta, depth)
    local ctx = newCtx()
    return quiesce(ctx, s, colour, alpha, beta, depth or Bot.QDEPTH, 0)
end

function Bot.search(s, colour, depth, alpha, beta, ply)
    local ctx = newCtx()
    return negamax(ctx, s, colour, depth, alpha, beta, ply or 0)
end

local function withTurn(chess, colour)
    if chess.turn == colour then return chess end
    local copy = Chess.clone(chess)
    copy.turn = colour
    return copy
end

-- Score every legal move with iterative deepening. Returns a list sorted
-- from best to worst: {{move = move, score = n}, ...}.
local function rootSearch(chess, colour, moves, maxDepth, exactAll)
    chess = withTurn(chess, colour)
    local ctx = newCtx()
    local ordered = {}
    for i = 1, #moves do ordered[i] = moves[i] end
    local final = {}
    for d = 1, math.max(maxDepth, 1) do
        ctx.killer1, ctx.killer2, ctx.nullPly = {}, {}, -1
        local scored = {}
        local complete = true
        local alpha = -math.huge
        for i = 1, #ordered do
            local mv = ordered[i]
            local nextState = Chess.applyMove(chess, mv)
            local score = -math.huge
            if nextState then
                if nextState.winner == colour then
                    score = Bot.WIN
                elseif nextState.winner then
                    score = -Bot.WIN + 1
                else
                    local beta = exactAll and math.huge or -alpha
                    score = -negamax(ctx, nextState, Chess.other(colour),
                        d - 1, -math.huge, beta, 1)
                end
            end
            if ctx.aborted then
                complete = false
                break
            end
            if score > alpha then alpha = score end
            scored[#scored + 1] = {move = mv, score = score, idx = i}
        end
        if not complete then break end
        table.sort(scored, function(a, b)
            if a.score ~= b.score then return a.score > b.score end
            return a.idx < b.idx
        end)
        final = scored
        for i = 1, #scored do ordered[i] = scored[i].move end
    end
    return final
end

-- Pick from the best moves. Low levels may pick a move close to the best.
local function pickFromScored(scored, level)
    if not scored or #scored == 0 then return nil end
    local choices = level.choices or 1
    local window = level.window or 0
    local pool = {scored[1]}
    for i = 2, math.min(#scored, choices) do
        if scored[i].score >= scored[1].score - window then
            pool[#pool + 1] = scored[i]
        end
    end
    return pool[math.random(#pool)].move
end

-- Pick a move from a list of legal moves. The list comes from Match, so
-- frozen pieces and curses are respected at the first move.
function Bot.chooseMove(chess, colour, moves, elo)
    if not moves or #moves == 0 then return nil end
    local level = type(elo) == "table" and elo or Bot.levelFor(elo)

    -- Always take the king when the move is there.
    for _, move in ipairs(moves) do
        if move.capture and Chess.typeOf(move.capture) == "k" then
            return move
        end
    end

    chess = withTurn(chess, colour)
    local bookMove = Openings.pick(chess, moves)
    if bookMove then return bookMove end

    local exactAll = (level.choices or 1) > 1 or (level.window or 0) > 0
    local scored = rootSearch(chess, colour, moves, Bot.depthFor(level), exactAll)
    return pickFromScored(scored, level) or moves[1]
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
                    local look = math.max(math.min(depth, 2) - 1, 0)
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

-- Best legal move on the real match state, with its value and a flag that
-- says the move came from the opening book.
local function bestMove(m, colour, elo)
    local moves = Match.legalMoves(m)
    if #moves == 0 then return nil, -math.huge, false end
    for _, move in ipairs(moves) do
        if move.capture and Chess.typeOf(move.capture) == "k" then
            return move, Bot.WIN, false
        end
    end
    local level = type(elo) == "table" and elo or Bot.levelFor(elo)
    local depth = type(elo) == "table" and level.depth or Bot.depthFor(level)
    local chess = withTurn(m.chess, colour)
    local bookMove = Openings.pick(chess, moves)
    if bookMove then
        local scored = rootSearch(chess, colour, {bookMove}, depth, true)
        local value = scored[1] and scored[1].score or 0
        return bookMove, value, true
    end
    local exactAll = (level.choices or 1) > 1 or (level.window or 0) > 0
    local scored = rootSearch(chess, colour, moves, depth, exactAll)
    local move = pickFromScored(scored, level)
    local value = scored[1] and scored[1].score or -math.huge
    return move, value, false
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
    local move, moveValue, book = bestMove(m, colour, elo)

    if cardState then
        -- A card that costs the turn gives up the move, so it must be
        -- clearly better than the best move. A free card keeps the turn and
        -- only has to make the position better. In the opening the bot does
        -- not give up a book move for a small card trick.
        local card = Cards.byId[m.hands[colour][cardIndex]]
        local margin = Bot.CARD_MARGIN
        if card and card.free then
            margin = 0
        elseif book then
            margin = 250
        end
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
