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
Bot.CARD_MARGIN = 75
Bot.CARD_TRIES = 4
Bot.DRAFT_TIER = 10
Bot.DRAFT_FREE = 15

-- Five levels from the design notes. A weaker level looks fewer moves deep
-- and picks a move from a small pool of near-best moves. It never picks a
-- move from the whole legal list, so it does not play random moves.
Bot.LEVELS = {
    {elo = 600,  depth = 1, window = 70, choices = 3},
    {elo = 900,  depth = 1, window = 40, choices = 2},
    {elo = 1200, depth = 2, window = 0,  choices = 1},
    {elo = 1600, depth = 3, window = 0,  choices = 1},
    {elo = 2000, depth = 4, window = 0,  choices = 1},
    {elo = 2400, depth = 5, window = 0,  choices = 1},
    {elo = 2800, depth = 6, window = 0,  choices = 1},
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

function Bot.depthFor(level)
    -- Each level searches one ply deeper than its base depth, so every
    -- level keeps its own search depth. Weak levels score every legal move
    -- with a full window, so they stay fast at the same depth. The node
    -- limit keeps a deep search bounded on plain Lua.
    return (level.depth or 1) + 1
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
    rookSemi = 13, -- raised from 8 in 5000-game self-play (test/train_selfplay.lua)
    rook7 = 20,
    connected = 8,
    shield = 10,
    kingOpen = -12,
    kingAttack = 2,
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

-- Fast square and piece lookups. The score runs at every search leaf, so it
-- does not call string helpers or build tables there.
local FILE, RANK = {}, {}
for sq = 1, 64 do
    FILE[sq] = (sq - 1) % 8 + 1
    RANK[sq] = math.floor((sq - 1) / 8) + 1
end
local KIND_OF, IS_WHITE = {}, {}
for _, c in ipairs({"w", "b"}) do
    for _, k in ipairs({"p", "n", "b", "r", "q", "k"}) do
        local piece = c .. k
        KIND_OF[piece] = k
        IS_WHITE[piece] = c == "w"
    end
end

local function pieceValue(piece)
    return piece and (Bot.VALUE[KIND_OF[piece]] or 0) or 0
end

-- Scratch arrays for sideEval. The function fills and clears them on each
-- call, so a leaf score allocates no tables.
local EV_PF, EV_PR, EV_ROOK = {}, {}, {}
local EV_OWN, EV_FILE = {}, {}
local EV_FOE_MIN, EV_FOE_MAX = {}, {}

-- Board score for one side: material, piece squares, pawn structure, rook
-- files, bishop pair and a pawn shield for the king. Positive is good.
-- `phase` runs from 0 (endgame) to 256 (midgame), so the score moves slowly
-- from one game stage to the next, like the tapered eval in Stockfish.
local function sideEval(board, colour, phase, ekFile, ekRank)
    local W = Bot.W
    local VALUE = Bot.VALUE
    local white = colour == "w"
    local score = 0
    local attackScale = 0.4 + 0.6 * phase / 256
    local pf, pr, rooks = EV_PF, EV_PR, EV_ROOK
    local ownAt = EV_OWN
    local pawnFiles = EV_FILE
    local foeMin, foeMax = EV_FOE_MIN, EV_FOE_MAX
    local np, nr = 0, 0
    local kingF, kingR = 0, 0
    local bishops = 0

    for f = 1, 8 do
        pawnFiles[f] = 0
        foeMin[f] = 9
        foeMax[f] = 0
    end

    for sq = 1, 64 do
        local piece = board[sq]
        if piece then
            local kind = KIND_OF[piece]
            if IS_WHITE[piece] == white then
                local idx = white and sq or FLIP[sq]
                score = score + (VALUE[kind] or 0)
                local f, r = FILE[sq], RANK[sq]
                if kind == "p" then
                    score = score + PST.p[idx] * W.pst
                    np = np + 1
                    pf[np], pr[np] = f, r
                    pawnFiles[f] = pawnFiles[f] + 1
                    ownAt[f * 9 + r] = true
                    if ekFile then
                        local df = f - ekFile
                        if df < 0 then df = -df end
                        local dr = r - ekRank
                        if dr < 0 then dr = -dr end
                        local d = df > dr and df or dr
                        if d <= 2 then
                            score = score + W.kingAttack * (3 - d) * attackScale
                        end
                    end
                elseif kind == "k" then
                    kingF, kingR = f, r
                else
                    local pst = PST[kind]
                    if pst then score = score + pst[idx] * W.pst end
                    if ekFile then
                        local df, dr = f, r
                        if f < ekFile then df = ekFile - f else df = f - ekFile end
                        if r < ekRank then dr = ekRank - r else dr = r - ekRank end
                        local d = df > dr and df or dr
                        if d <= 2 then
                            local unit = (VALUE[kind] or 0) / 100
                            score = score + W.kingAttack * (3 - d) * unit
                                * attackScale
                        end
                    end
                    if kind == "b" then
                        bishops = bishops + 1
                    elseif kind == "r" then
                        local rel = white and r or (9 - r)
                        if rel == 7 then score = score + W.rook7 end
                        nr = nr + 1
                        rooks[nr] = f
                    end
                end
            elseif kind == "p" then
                local f, r = FILE[sq], RANK[sq]
                if r > foeMax[f] then foeMax[f] = r end
                if r < foeMin[f] then foeMin[f] = r end
            end
        end
    end

    local eg = 1 - phase / 256
    if kingF > 0 then
        local idx = white and
            ((kingR - 1) * 8 + kingF)
            or (((9 - kingR) - 1) * 8 + kingF)
        local k = PST.km[idx] + (PST.ke[idx] - PST.km[idx]) * eg
        score = score + k * W.pst
    end
    if bishops >= 2 then score = score + W.bishopPair end

    for f = 1, 8 do
        local n = pawnFiles[f]
        if n > 1 then score = score + W.doubled * (n - 1) end
    end
    for i = 1, np do
        local f, r = pf[i], pr[i]
        local left = f > 1 and pawnFiles[f - 1] or 0
        local right = f < 8 and pawnFiles[f + 1] or 0
        if left == 0 and right == 0 then score = score + W.isolated end
        local near = false
        if f > 1 then
            local b = (f - 1) * 9
            if ownAt[b + r - 1] or ownAt[b + r] or ownAt[b + r + 1] then
                near = true
            end
        end
        if not near and f < 8 then
            local b = (f + 1) * 9
            if ownAt[b + r - 1] or ownAt[b + r] or ownAt[b + r + 1] then
                near = true
            end
        end
        if near then score = score + W.connected end
        local passed = true
        local f0 = f > 1 and f - 1 or f
        local f1 = f < 8 and f + 1 or f
        if white then
            for file = f0, f1 do
                if foeMax[file] > r then passed = false break end
            end
        else
            for file = f0, f1 do
                if foeMin[file] < r then passed = false break end
            end
        end
        if passed then
            local rel = white and r or (9 - r)
            local bonus = PASSED[rel] * W.passed
            bonus = bonus * (1 + 0.5 * eg)
            score = score + bonus
        end
    end
    for i = 1, nr do
        local f = rooks[i]
        if pawnFiles[f] == 0 then
            if foeMax[f] == 0 then
                score = score + W.rookOpen
            else
                score = score + W.rookSemi
            end
        end
    end
    if kingF > 0 then
        local shield, missing = 0, 0
        local a1 = white and kingR + 1 or kingR - 1
        local a2 = white and kingR + 2 or kingR - 2
        local in1 = a1 >= 1 and a1 <= 8
        local in2 = a2 >= 1 and a2 <= 8
        for df = -1, 1 do
            local f = kingF + df
            local found = false
            if f >= 1 and f <= 8 then
                local b = f * 9
                if (in1 and ownAt[b + a1]) or (in2 and ownAt[b + a2]) then
                    found = true
                end
            end
            if found then shield = shield + 1 else missing = missing + 1 end
        end
        local scale = 0.4 + 0.6 * phase / 256
        score = score + (W.shield * math.min(shield, 3)
            + W.kingOpen * missing) * scale
    end
    for i = 1, np do
        ownAt[pf[i] * 9 + pr[i]] = nil
    end
    return score
end

-- Piece values decide the board phase. Pawns and kings do not count.
local PHASE = {n = 1, b = 1, r = 2, q = 4}

-- Value of a hand when the viewer knows the cards. An ability helps the
-- holder. A curse hurts the holder. A closed hand uses HAND_AVERAGE for
-- each card.
local HAND_AVERAGE = 18
function Bot.handValue(ids)
    local score = 0
    for i = 1, #(ids or {}) do
        local card = Cards.byId[ids[i]]
        if card then
            local worth = HAND_AVERAGE + 6 * (card.tier or 1)
            if card.type == Cards.CURSE then
                score = score - worth
            elseif card.free then
                score = score + worth + 6
            else
                score = score + worth
            end
        end
    end
    return score
end

-- Hand score for `side` as seen by `viewer`. The viewer knows its own hand.
-- It knows the other hand only while that hand's openBook timer runs.
local function seenHandScore(effects, hands, side, viewer)
    local ids = hands and hands[side] or {}
    local e = effects and effects[side]
    if viewer and (viewer == side or (e and (e.openBook or 0) > 0)) then
        return Bot.handValue(ids)
    end
    return HAND_AVERAGE * #ids
end

-- Card effects and hand value score on the same board as the move search.
-- Positive is good for the owner of the effect. The static part does not
-- change with the board. Frozen, shielded and spy values follow the piece
-- on the board, so they stay correct at search leaves.
local function effectStaticScore(e, handScore)
    local score = 0
    if e then
        score = score + 35 * (e.kingSafe or 0)
        score = score - 45 * (e.silence or 0)
        score = score - 10 * (e.narrow or 0)
        if e.pawnOnly then score = score - 25 end
        if e.noCapture then score = score - 35 end
        if e.samePiece then score = score - 12 end
        if e.skipNext then score = score - 180 end
        if e.openBook and e.openBook > 0 then
            score = score - 5 * e.openBook
        end
        if e.noBishop then score = score - 20 end
        if e.noRook then score = score - 20 end
        if e.noQueen then score = score - 20 end
        if e.mustCapture then score = score - 30 end
        for kind, turns in pairs(e.frozenType or {}) do
            score = score - 25 * math.min(turns, 3)
        end
        for kind, turns in pairs(e.typeSafe or {}) do
            score = score + 10 * math.min(turns, 3)
        end
    end
    if handScore then score = score + handScore end
    return score
end

local function effectDynamicScore(board, e)
    local score = 0
    if not e then return 0 end
    for sq, turns in pairs(e.frozen or {}) do
        if board[sq] then
            score = score - (pieceValue(board[sq]) * 0.25 + 30)
                * math.min(turns, 3)
        end
    end
    for sq, turns in pairs(e.shielded or {}) do
        if board[sq] then
            score = score + pieceValue(board[sq]) * 0.08
                * math.min(turns, 3)
        end
    end
    if e.spy and board[e.spy] then
        score = score + pieceValue(board[e.spy]) * 0.3
    end
    return score
end

local function effectSideScore(board, e, handScore)
    return effectStaticScore(e, handScore) + effectDynamicScore(board, e)
end

-- Static evaluation from the point of view of `colour`. When card effects or
-- hands are given, the same score includes both sides' card terms. The move
-- search, card search, draft and scoreMatch all use this one function.
function Bot.evaluate(s, colour, effects, hands)
    if not s or not s.board then return 0 end
    local board = s.board
    local phase = 0
    local wkSq, bkSq = nil, nil
    for sq = 1, 64 do
        local piece = board[sq]
        if piece then
            local kind = KIND_OF[piece]
            phase = phase + (PHASE[kind] or 0)
            if kind == "k" then
                if IS_WHITE[piece] then wkSq = sq else bkSq = sq end
            end
        end
    end
    -- The start position has 24 phase points. `phase` is 0 in the endgame
    -- and 256 in the midgame.
    if phase > 24 then phase = 24 end
    phase = phase * 256 / 24
    local wkFile, wkRank, bkFile, bkRank
    if wkSq then wkFile, wkRank = FILE[wkSq], RANK[wkSq] end
    if bkSq then bkFile, bkRank = FILE[bkSq], RANK[bkSq] end
    local white = sideEval(board, "w", phase, bkFile, bkRank)
    local black = sideEval(board, "b", phase, wkFile, wkRank)
    local score = colour == "w" and white - black or black - white
    if not effects and not hands then return score end
    local wHand = hands and seenHandScore(effects, hands, "w", colour)
    local bHand = hands and seenHandScore(effects, hands, "b", colour)
    local ew = effects and effects.w
    local eb = effects and effects.b
    local wScore = effectSideScore(board, ew, wHand)
    local bScore = effectSideScore(board, eb, bHand)
    if colour == "w" then return score + wScore - bScore end
    return score + bScore - wScore
end

-- Search -----------------------------------------------------------------
Bot.QDEPTH = 7

-- Transposition table with a plain-Lua position key. No bit library is
-- used. The key is two 26-bit sums packed into one exact Lua number.
local TT_SIZE = 16384
local HASH_MOD = 67108864 -- 2^26
local PIECE_ID = {
    wp = 1, wn = 2, wb = 3, wr = 4, wq = 5, wk = 6,
    bp = 7, bn = 8, bb = 9, br = 10, bq = 11, bk = 12,
}
local Z1, Z2, CASTLE1, CASTLE2, EP1, EP2 = {}, {}, {}, {}, {}, {}
local TURN1, TURN2 = 0, 0
do
    local state = 2463534242
    local function nextRand()
        state = (state * 48271) % 2147483647
        return state
    end
    local function z()
        return nextRand() % HASH_MOD
    end
    for i = 1, 12 * 64 do
        Z1[i] = z()
        Z2[i] = z()
    end
    for i = 1, 16 do
        CASTLE1[i] = z()
        CASTLE2[i] = z()
    end
    for i = 1, 64 do
        EP1[i] = z()
        EP2[i] = z()
    end
    TURN1, TURN2 = z(), z()
end

local function positionHash(s)
    local h1, h2 = 0, 0
    local board = s.board
    for sq = 1, 64 do
        local piece = board[sq]
        if piece then
            local id = PIECE_ID[piece]
            if id then
                local k = (id - 1) * 64 + sq
                h1 = (h1 + Z1[k]) % HASH_MOD
                h2 = (h2 + Z2[k]) % HASH_MOD
            end
        end
    end
    if s.turn == "b" then
        h1 = (h1 + TURN1) % HASH_MOD
        h2 = (h2 + TURN2) % HASH_MOD
    end
    local c = s.castling
    if c then
        local mask = (c.wk and 1 or 0) + (c.wq and 2 or 0)
            + (c.bk and 4 or 0) + (c.bq and 8 or 0)
        if mask > 0 then
            h1 = (h1 + CASTLE1[mask]) % HASH_MOD
            h2 = (h2 + CASTLE2[mask]) % HASH_MOD
        end
    end
    if s.ep then
        h1 = (h1 + EP1[s.ep]) % HASH_MOD
        h2 = (h2 + EP2[s.ep]) % HASH_MOD
    end
    return h1 * HASH_MOD + h2
end

-- King attacks ---------------------------------------------------------
local KNIGHT_STEPS = {
    {1, 2}, {2, 1}, {2, -1}, {1, -2},
    {-1, -2}, {-2, -1}, {-2, 1}, {-1, 2},
}
local BISHOP_DIRS = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
local ROOK_DIRS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

local function kingSquare(board, colour)
    local target = colour .. "k"
    for sq = 1, 64 do
        if board[sq] == target then return sq end
    end
    return nil
end

-- True when a piece of `by` attacks square `sq`. No check rule here: any
-- attack on the king square is a threat to win on the next move.
local function squareAttackedBy(board, sq, by)
    local f, r = fileOf(sq), rankOf(sq)
    local pawnRank = r + (by == "w" and -1 or 1)
    if pawnRank >= 1 and pawnRank <= 8 then
        local pawn = by .. "p"
        local row = (pawnRank - 1) * 8
        if f > 1 and board[row + f - 1] == pawn then return true end
        if f < 8 and board[row + f + 1] == pawn then return true end
    end
    local knight = by .. "n"
    for i = 1, #KNIGHT_STEPS do
        local nf = f + KNIGHT_STEPS[i][1]
        local nr = r + KNIGHT_STEPS[i][2]
        if nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8 then
            if board[(nr - 1) * 8 + nf] == knight then return true end
        end
    end
    local enemyKing = by .. "k"
    for df = -1, 1 do
        for dr = -1, 1 do
            if df ~= 0 or dr ~= 0 then
                local nf, nr = f + df, r + dr
                if nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8 then
                    if board[(nr - 1) * 8 + nf] == enemyKing then return true end
                end
            end
        end
    end
    local bishop, rook, queen = by .. "b", by .. "r", by .. "q"
    for i = 1, #BISHOP_DIRS do
        local nf = f + BISHOP_DIRS[i][1]
        local nr = r + BISHOP_DIRS[i][2]
        while nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8 do
            local p = board[(nr - 1) * 8 + nf]
            if p then
                if p == bishop or p == queen then return true end
                break
            end
            nf = nf + BISHOP_DIRS[i][1]
            nr = nr + BISHOP_DIRS[i][2]
        end
    end
    for i = 1, #ROOK_DIRS do
        local nf = f + ROOK_DIRS[i][1]
        local nr = r + ROOK_DIRS[i][2]
        while nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8 do
            local p = board[(nr - 1) * 8 + nf]
            if p then
                if p == rook or p == queen then return true end
                break
            end
            nf = nf + ROOK_DIRS[i][1]
            nr = nr + ROOK_DIRS[i][2]
        end
    end
    return false
end

local function kingAttacked(s, colour)
    local sq = kingSquare(s.board, colour)
    if not sq then return false end
    return squareAttackedBy(s.board, sq, Chess.other(colour))
end

-- Return the effects when any of them change search rules. Silence,
-- open-book and spy do not change which moves are legal, so they are left
-- out. This keeps card-free searches on the fast path.
local function activeEffects(effects)
    if not effects then return nil end
    for _, colour in ipairs({"w", "b"}) do
        local e = effects[colour]
        if e and ((e.kingSafe or 0) > 0 or (e.narrow or 0) > 0
            or (e.pawnTurns or 0) > 0
            or e.pawnOnly or e.noCapture or e.samePiece
            or e.knightOnly or e.kingOnly or e.noPawn or e.lightOnly
            or e.noKnight or e.homeOnly
            or e.noBishop or e.noRook or e.noQueen or e.mustCapture
            or next(e.frozen or {}) or next(e.shielded or {})
            or next(e.typeSafe or {}) or next(e.frozenType or {})) then
            return effects
        end
    end
    return nil
end

local function newCtx(limit, effects, hands, viewer)
    -- Effects stay fixed during one search, so a fresh TT per search is safe
    -- with card rules on. This keeps the TT fast when a card is active.
    local ctx = {
        killer1 = {}, killer2 = {}, history = {}, nullPly = -1,
        nodes = 0, maxNodes = limit or Bot.MAX_NODES or 400000,
        aborted = false, tt = {}, ext = 0,
        effects = effects, restrict = activeEffects(effects), hands = hands,
    }
    if effects or hands then
        local wHand = hands and seenHandScore(effects, hands, "w", viewer)
        local bHand = hands and seenHandScore(effects, hands, "b", viewer)
        local ew = effects and effects.w
        local eb = effects and effects.b
        ctx.staticCardTerm = effectStaticScore(ew, wHand)
            - effectStaticScore(eb, bHand)
        for _, e in ipairs({ew, eb}) do
            if e and (next(e.frozen or {}) or next(e.shielded or {})
                or e.spy) then
                ctx.dynamicCard = true
                break
            end
        end
    end
    return ctx
end

-- One leaf score for board, card effects and hands. The static card term is
-- computed once per search. Only frozen, shielded and spy terms touch the
-- board again at each leaf.
local function evalState(ctx, s, colour)
    local score = Bot.evaluate(s, colour)
    if not ctx.staticCardTerm then return score end
    local term = ctx.staticCardTerm
    if ctx.dynamicCard then
        local board = s.board
        local ew = ctx.effects and ctx.effects.w
        local eb = ctx.effects and ctx.effects.b
        term = term + effectDynamicScore(board, ew)
            - effectDynamicScore(board, eb)
    end
    if colour == "w" then return score + term end
    return score - term
end

-- A move is legal in the search when Match's card effects allow it. Effect
-- timers do not tick during the search, so they count for the whole line.
local function allowedInSearch(ctx, colour, move)
    local effects = ctx and ctx.restrict
    if not effects then return true end
    local mine = effects[colour]
    local foe = effects[Chess.other(colour)]
    if mine then
        if mine.frozen and (mine.frozen[move.from] or 0) > 0 then return false end
        if mine.samePiece and move.from ~= mine.samePiece then return false end
        if mine.narrow and mine.narrow > 0 then
            local file = FILE[move.to]
            if file == 1 or file == 8 then return false end
        end
        if move.capture and mine.noCapture then return false end
        if not move.capture and mine.mustCapture then return false end
        local kind = KIND_OF[move.piece]
        if mine.pawnOnly and kind ~= "p" then return false end
        if mine.pawnTurns and mine.pawnTurns > 0 and kind ~= "p" then
            return false
        end
        if mine.knightOnly and kind ~= "n" then return false end
        if mine.kingOnly and kind ~= "k" then return false end
        if mine.noPawn and kind == "p" then return false end
        if mine.lightOnly and kind ~= "p" and kind ~= "n" and kind ~= "b" then
            return false
        end
        if mine.noKnight and kind == "n" then return false end
        if mine.noBishop and kind == "b" then return false end
        if mine.noRook and kind == "r" then return false end
        if mine.noQueen and kind == "q" then return false end
        if mine.frozenType and (mine.frozenType[kind] or 0) > 0 then
            return false
        end
        if mine.homeOnly then
            local rank = RANK[move.to]
            if colour == "w" and rank > 4 then return false end
            if colour == "b" and rank < 5 then return false end
        end
    end
    if foe and move.capture then
        if KIND_OF[move.capture] == "k" and (foe.kingSafe or 0) > 0 then
            return false
        end
        if foe.shielded and (foe.shielded[move.to] or 0) > 0 then
            return false
        end
        if foe.typeSafe
            and (foe.typeSafe[KIND_OF[move.capture]] or 0) > 0 then
            return false
        end
    end
    return true
end

local function sameMove(a, b)
    return a and b and a.from == b.from and a.to == b.to
        and a.promo == b.promo
end

local function orderKey(ctx, move, ply, ttMove)
    if move.capture and KIND_OF[move.capture] == "k" then
        return 10000000
    end
    if ttMove and sameMove(ttMove, move) then return 2000000 end
    if move.capture then
        local kind = KIND_OF[move.capture]
        local victim = Bot.VALUE[kind] or 0
        local attacker = Bot.VALUE[KIND_OF[move.piece]] or 0
        local bonus = 0
        if ctx and ctx.effects then
            local foe = IS_WHITE[move.piece] and "b" or "w"
            local frozen = ctx.effects[foe] and ctx.effects[foe].frozen
            if frozen and (frozen[move.to] or 0) > 0 then bonus = 50 end
        end
        return 1000000 + victim * 10 - attacker + bonus
    end
    if move.promo then
        return 900000 + (Bot.VALUE[move.promo] or 0)
    end
    if ctx and ctx.effects then
        local mover = IS_WHITE[move.piece] and "w" or "b"
        local mine = ctx.effects[mover]
        if mine and mine.spy == move.from then return 600000 end
    end
    if ctx and ply then
        local k1 = ctx.killer1[ply]
        if sameMove(k1, move) then return 800000 end
        local k2 = ctx.killer2[ply]
        if sameMove(k2, move) then return 700000 end
        local h = ctx.history[move.from * 64 + move.to]
        if h then return h end
    end
    return 0
end

local function moveKeyGreater(a, b)
    return a._key > b._key
end

local function orderMoves(ctx, moves, ply, ttMove)
    for i = 1, #moves do
        local mv = moves[i]
        mv._key = orderKey(ctx, mv, ply, ttMove)
    end
    table.sort(moves, moveKeyGreater)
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
        return evalState(ctx, s, colour)
    end
    ctx.nodes = ctx.nodes + 1
    local stand = evalState(ctx, s, colour)
    if depth <= 0 then return stand end
    if stand >= beta then return stand end
    if stand > alpha then alpha = stand end

    local moves = {}
    for _, move in ipairs(Chess.moves(s)) do
        if (move.capture or move.promo)
            and allowedInSearch(ctx, colour, move) then
            moves[#moves + 1] = move
        end
    end
    orderMoves(ctx, moves, 0)
    for _, move in ipairs(moves) do
        if ctx.aborted then break end
        local skip = false
        if move.capture and not move.promo
            and KIND_OF[move.capture] ~= "k" then
            local gain = Bot.VALUE[KIND_OF[move.capture]] or 0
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
    local white = colour == "w"
    for sq = 1, 64 do
        local piece = s.board[sq]
        if piece and IS_WHITE[piece] == white then
            local kind = KIND_OF[piece]
            if kind ~= "p" and kind ~= "k" then return true end
        end
    end
    return false
end

-- Search with the Stockfish ideas: transposition table, null move pruning,
-- late move reductions, futility pruning and principal variation search.
-- Weak levels still get exact scores for their near-best pools.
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
        return evalState(ctx, s, colour)
    end
    ctx.nodes = ctx.nodes + 1

    if depth <= 0 then
        -- A king can be captured in this game. When the side to move has its
        -- king attacked, a quiet leaf is not safe: look one more ply so the
        -- search sees the threat on the king.
        local safe = ctx.effects and ctx.effects[colour]
            and (ctx.effects[colour].kingSafe or 0) > 0
        if not safe and ctx.ext < 6 and kingAttacked(s, colour) then
            ctx.ext = ctx.ext + 1
            local score = negamax(ctx, s, colour, 1, alpha, beta, ply)
            ctx.ext = ctx.ext - 1
            return score
        end
        return quiesce(ctx, s, colour, alpha, beta, Bot.QDEPTH, ply)
    end

    local key, ttMove = nil, nil
    local origAlpha = alpha
    if ctx.tt then
        key = positionHash(s)
        local entry = ctx.tt[key % TT_SIZE + 1]
        if entry and entry.key == key then
            ttMove = entry.move
            if entry.depth >= depth and ctx.nullPly ~= ply - 1 then
                local score = entry.score
                if score > Bot.WIN - 5000 then score = score - ply
                elseif score < -Bot.WIN + 5000 then score = score + ply end
                if entry.flag == 0 then return score end
                if entry.flag == 2 and score >= beta then return score end
                if entry.flag == 1 and score <= alpha then return score end
            end
        end
    end

    local wide = beta > -Bot.WIN / 2 and beta < Bot.WIN / 2

    -- Null move pruning: let the foe move twice. If the foe still beats
    -- beta, the real best move will do at least as well.
    if depth >= 3 and ply > 0 and ctx.nullPly ~= ply - 1 and wide
        and hasNonPawn(s, colour) then
        local ev = evalState(ctx, s, colour)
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

    local moves = {}
    for _, move in ipairs(Chess.moves(s)) do
        if allowedInSearch(ctx, colour, move) then
            moves[#moves + 1] = move
        end
    end
    if #moves == 0 then return evalState(ctx, s, colour) end
    orderMoves(ctx, moves, ply, ttMove)

    -- At the frontier, a quiet move that is far below alpha cannot help.
    local stand = nil
    if depth == 1 and ctx.ext == 0
        and alpha > -Bot.WIN / 2 and alpha < Bot.WIN / 2 then
        stand = evalState(ctx, s, colour)
    end

    local best = -math.huge
    local bestMove = nil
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
                    if quiet and depth >= 3 and count > 3 and ctx.ext == 0 then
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
                if score > best then
                    best = score
                    bestMove = move
                end
                if best > alpha then alpha = best end
                if ctx.aborted then break end
                if alpha >= beta then
                    if not move.capture then
                        local k1 = ctx.killer1[ply]
                        if not sameMove(k1, move) then
                            ctx.killer2[ply] = k1
                            ctx.killer1[ply] = move
                        end
                        local hkey = move.from * 64 + move.to
                        ctx.history[hkey] = (ctx.history[hkey] or 0)
                            + depth * depth
                    end
                    break
                end
            end
        end
    end

    if ctx.tt and not ctx.aborted and key and bestMove then
        local flag = 0
        if best <= origAlpha then flag = 1
        elseif best >= beta then flag = 2 end
        local stored = best
        if stored > Bot.WIN - 5000 then stored = stored + ply
        elseif stored < -Bot.WIN + 5000 then stored = stored - ply end
        ctx.tt[key % TT_SIZE + 1] = {
            key = key, depth = depth, flag = flag,
            score = stored, move = bestMove,
        }
    end
    return best
end

function Bot.quiesce(s, colour, alpha, beta, depth)
    local ctx = newCtx()
    return quiesce(ctx, s, colour, alpha, beta, depth or Bot.QDEPTH, 0)
end

function Bot.search(s, colour, depth, alpha, beta, ply, effects, hands, viewer)
    local ctx = newCtx(nil, effects, hands, viewer or colour)
    local p = ply or 0
    -- A card search starts with no move order. A short search first fills the
    -- table with a good move, so the deep pass cuts more nodes.
    local d = math.floor(depth)
    if d >= 2 and alpha == -math.huge and beta == math.huge then
        for shallow = 1, d - 1 do
            negamax(ctx, s, colour, shallow, -math.huge, math.huge, p)
            if ctx.aborted then break end
        end
    end
    return negamax(ctx, s, colour, depth, alpha, beta, p)
end

local function withTurn(chess, colour)
    if chess.turn == colour then return chess end
    local copy = Chess.clone(chess)
    copy.turn = colour
    return copy
end

-- Score every legal move with iterative deepening. Returns a list sorted
-- from best to worst: {{move = move, score = n}, ...}.
local function rootSearch(chess, colour, moves, maxDepth, exactAll, effects, hands)
    chess = withTurn(chess, colour)
    local ctx = newCtx(nil, effects, hands, colour)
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
function Bot.chooseMove(chess, colour, moves, elo, effects, hands)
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
    local scored = rootSearch(chess, colour, moves, Bot.depthFor(level), exactAll,
        effects, hands)
    return pickFromScored(scored, level) or moves[1]
end

-- Card play ---------------------------------------------------------------
-- The bot scores a card on the board the same way it scores a move: it tries
-- the card on a copy of the match, looks a few moves ahead and compares the
-- result with its best move. A card that costs the turn must give a clearly
-- better result than the best move. A free card keeps the turn, so it only
-- has to make the position better. A curse hurts the bot that plays it, so
-- its score is lower and the bot keeps the curse in the hand.
-- The bot knows its own hand cards. It reads the other hand only while the
-- open-hand timer runs on that hand (from Peek).

-- Score a whole match state from the point of view of `colour`.
function Bot.scoreMatch(m, colour)
    if m.chess.winner then
        if m.chess.winner == colour then return Bot.WIN end
        return -Bot.WIN
    end
    return Bot.evaluate(m.chess, colour, m.effects, m.hands)
end

-- Card-aware search score. depth is the number of plies to look ahead from
-- the side to move. The leaf score already includes card effects and hands.
local function valueOf(m, colour, depth)
    if m.chess.winner then
        return m.chess.winner == colour and Bot.WIN or -Bot.WIN
    end
    local side = m.chess.turn
    local look = math.max(depth, 0)
    if side == colour then
        return Bot.search(m.chess, colour, look, -math.huge, math.huge,
            1, m.effects, m.hands, colour)
    end
    return -Bot.search(m.chess, side, look, -math.huge, math.huge,
        1, m.effects, m.hands, colour)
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
    elseif id == "swap" then
        pair(ownByValue(false, 5), foeByValue(4))
    elseif id == "trade" then
        -- Trade needs an enemy piece that is not worth more than ours.
        -- Pick low own pieces first and test the two dearest legal foes for
        -- each, so one bad matchup cannot fill the candidate list.
        local own = ranked(m, colour, "ownNonKing", function(sq)
            return -valAt(sq)
        end, 6)
        local foes = foeByValue(12)
        for _, a in ipairs(own) do
            local added = 0
            for _, b in ipairs(foes) do
                if valAt(b) <= valAt(a) then
                    if add({a, b}) then return out end
                    added = added + 1
                    if added >= 2 then break end
                end
            end
        end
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
    local level = type(elo) == "table" and elo or Bot.levelFor(elo)
    -- Low levels use cards at random and rarely.
    if level.elo and level.elo <= 900 and math.random() > 0.35 then
        return nil
    end

    local depth = Bot.depthFor(level)
    local look = math.max(depth - 1, 0)
    local foe = Chess.other(colour)
    local maps = {own = attackMap(m, colour), foe = attackMap(m, foe)}
    local candidates = {}
    for index = 1, #hand do
        local card = Cards.byId[hand[index]]
        if card and card.apply and card.type ~= Cards.CURSE then
            for _, squares in ipairs(cardCandidates(m, colour, card, maps)) do
                local n = tryCard(m, colour, index, squares)
                if n then
                    candidates[#candidates + 1] = {
                        state = n, index = index, squares = squares,
                        static = Bot.scoreMatch(n, colour),
                    }
                end
            end
        end
    end
    if #candidates == 0 then return nil end
    -- Rank the square picks of each hand card with the shared card score.
    -- Deep-search the best pick of each card first, then use the spare tries
    -- on each card's next pick. One card cannot crowd out the other cards.
    table.sort(candidates, function(a, b)
        if a.index ~= b.index then return a.index < b.index end
        if a.static ~= b.static then return a.static > b.static end
        return false
    end)
    local rankAt = {}
    for i = 1, #candidates do
        local c = candidates[i]
        local r = (rankAt[c.index] or 0) + 1
        rankAt[c.index] = r
        c.rank = r
    end
    local distinct = 0
    for _ in pairs(rankAt) do distinct = distinct + 1 end
    table.sort(candidates, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.static ~= b.static then return a.static > b.static end
        if a.index ~= b.index then return a.index < b.index end
        return false
    end)
    local tries = math.min(#candidates, math.max(Bot.CARD_TRIES or 4, distinct))
    local bestState, bestValue, bestIndex, bestSquares
    bestValue = -math.huge
    for i = 1, tries do
        local c = candidates[i]
        local value = valueOf(c.state, colour, look)
        if value > bestValue then
            bestValue = value
            bestState, bestIndex, bestSquares = c.state, c.index, c.squares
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
    local depth = Bot.depthFor(level)
    local chess = withTurn(m.chess, colour)
    local bookMove = Openings.pick(chess, moves)
    if bookMove then
        local scored = rootSearch(chess, colour, {bookMove}, depth, true,
            m.effects, m.hands)
        local value = scored[1] and scored[1].score or 0
        return bookMove, value, true
    end
    local exactAll = (level.choices or 1) > 1 or (level.window or 0) > 0
    local scored = rootSearch(chess, colour, moves, depth, exactAll,
        m.effects, m.hands)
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
        elseif moveValue < -Bot.WIN + 5000 then
            -- Every move loses the king. Use any card that delays the loss.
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

-- Pick a card from an open draw. Score each card by what it can do on
-- this board now, not by tier alone. A weak card that removes a key pawn can
-- beat a strong card that has no target or no lost piece to bring back.
function Bot.chooseDraft(m, elo)
    if not m or not m.pending then return nil end
    local offered = m.pending.cards
    if #offered == 0 then return nil end
    local level = type(elo) == "table" and elo or Bot.levelFor(elo)
    if level.elo and level.elo <= 600 then return math.random(#offered) end
    local colour = m.pending.colour or m.chess.turn
    local foe = Chess.other(colour)

    local base = cloneMatch(m)
    base.pending = nil
    base.chess.turn = colour
    local baseScore = Bot.scoreMatch(base, colour)
    local look = math.max(math.min(Bot.depthFor(level), 2) - 1, 0)
    local maps = {own = attackMap(base, colour), foe = attackMap(base, foe)}

    local bestIndex, bestScore = 1, -math.huge
    for i, id in ipairs(offered) do
        local card = Cards.byId[id]
        local score = -math.huge
        if card then
            if card.type == Cards.CURSE then
                -- A curse is the last resort. Its score must not scale with
                -- the board score: a losing board score once made the bot
                -- draft a curse over an ability.
                score = -1e9 - card.tier * 10
            else
                local test = cloneMatch(base)
                test.cardsOn = false
                test.hands[colour] = copyList(test.hands[colour])
                test.hands[colour][#test.hands[colour] + 1] = id
                local index = #test.hands[colour]
                local bestState, bestDelta = nil, -math.huge
                for _, squares in ipairs(cardCandidates(test, colour, card, maps)) do
                    local n = tryCard(test, colour, index, squares)
                    if n then
                        local delta = Bot.scoreMatch(n, colour) - baseScore
                        if delta > bestDelta then
                            bestDelta, bestState = delta, n
                        end
                    end
                end
                if bestState then
                    -- Use the same card-aware search as move and card play.
                    score = valueOf(bestState, colour, look)
                        + card.tier * Bot.DRAFT_TIER
                        + (card.free and Bot.DRAFT_FREE or 0)
                else
                    -- The card has no use now, but it may become strong later
                    -- (for example Revive before a piece is lost).
                    score = baseScore - 10 + card.tier * Bot.DRAFT_TIER
                        + (card.free and Bot.DRAFT_FREE or 0)
                end
            end
        end
        if score > bestScore then bestIndex, bestScore = i, score end
    end
    return bestIndex
end

return Bot
