-- Chess rules for Chess Roulette.
-- No check and no checkmate. A player wins by capturing the enemy king.
-- This file uses no love.* calls, so a plain Lua 5.1 runtime can test it.

local Chess = {}

Chess.START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
Chess.DRAW_MOVE = 200

local KNIGHT = {{1, 2}, {2, 1}, {2, -1}, {1, -2}, {-1, -2}, {-2, -1}, {-2, 1}, {-1, 2}}
local KING = {{1, 1}, {1, 0}, {1, -1}, {0, 1}, {0, -1}, {-1, 1}, {-1, 0}, {-1, -1}}
local BISHOP = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
local ROOK = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
local QUEEN = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}}

local PAWN_STEP = {w = 1, b = -1}
local PAWN_START = {w = 2, b = 7}
local PAWN_LAST = {w = 8, b = 1}

-- Square index: 1..64, a1 = 1, h8 = 64.
local function idx(file, rank)
    return (rank - 1) * 8 + file
end

local function fileOf(sq)
    return (sq - 1) % 8 + 1
end

local function rankOf(sq)
    return math.floor((sq - 1) / 8) + 1
end

local function onBoard(file, rank)
    return file >= 1 and file <= 8 and rank >= 1 and rank <= 8
end

local function other(colour)
    return colour == "w" and "b" or "w"
end

local COLOUR_OF, TYPE_OF = {}, {}
for _, c in ipairs({"w", "b"}) do
    for _, k in ipairs({"p", "n", "b", "r", "q", "k"}) do
        local piece = c .. k
        COLOUR_OF[piece] = c
        TYPE_OF[piece] = k
    end
end

local function colourOf(piece)
    return COLOUR_OF[piece] or piece:sub(1, 1)
end

local function typeOf(piece)
    return TYPE_OF[piece] or piece:sub(2, 2)
end

local function addMove(list, from, to, piece, capture, promo, flag)
    list[#list + 1] = {
        from = from, to = to, piece = piece, capture = capture,
        promo = promo, flag = flag,
    }
end

local function promoFor(colour, rank)
    if rank == PAWN_LAST[colour] then return "q" end
    return nil
end

local function slide(board, list, from, piece, dirs, colour)
    local file, rank = fileOf(from), rankOf(from)
    for _, d in ipairs(dirs) do
        local f, r = file + d[1], rank + d[2]
        while onBoard(f, r) do
            local to = idx(f, r)
            local target = board[to]
            if not target then
                addMove(list, from, to, piece)
            else
                if colourOf(target) ~= colour then
                    addMove(list, from, to, piece, target)
                end
                break
            end
            f, r = f + d[1], r + d[2]
        end
    end
end

local function step(board, list, from, piece, dirs, colour)
    local file, rank = fileOf(from), rankOf(from)
    for _, d in ipairs(dirs) do
        local f, r = file + d[1], rank + d[2]
        if onBoard(f, r) then
            local to = idx(f, r)
            local target = board[to]
            if not target then
                addMove(list, from, to, piece)
            elseif colourOf(target) ~= colour then
                addMove(list, from, to, piece, target)
            end
        end
    end
end

local function pawnMoves(board, list, from, piece, colour, ep)
    local file, rank = fileOf(from), rankOf(from)
    local dir = PAWN_STEP[colour]
    local oneRank = rank + dir
    if onBoard(file, oneRank) and not board[idx(file, oneRank)] then
        addMove(list, from, idx(file, oneRank), piece, nil, promoFor(colour, oneRank))
        local twoRank = rank + 2 * dir
        if rank == PAWN_START[colour] and not board[idx(file, twoRank)] then
            addMove(list, from, idx(file, twoRank), piece)
        end
    end
    for _, df in ipairs({-1, 1}) do
        local f, r = file + df, rank + dir
        if onBoard(f, r) then
            local to = idx(f, r)
            local target = board[to]
            if target and colourOf(target) ~= colour then
                addMove(list, from, to, piece, target, promoFor(colour, r))
            elseif not target and ep == to then
                addMove(list, from, to, piece, board[idx(f, rank)], nil, "ep")
            end
        end
    end
end

local function castleMoves(s, list, from, piece, colour)
    local home = idx(5, colour == "w" and 1 or 8)
    if from ~= home then return end
    local rank = colour == "w" and 1 or 8
    local kingSide = colour == "w" and "wk" or "bk"
    local queenSide = colour == "w" and "wq" or "bq"
    -- No check rule: an attacked square does not block the castle.
    if s.castling[kingSide]
        and not s.board[idx(6, rank)] and not s.board[idx(7, rank)]
        and s.board[idx(8, rank)] == colour .. "r" then
        addMove(list, from, idx(7, rank), piece, nil, nil, "castle")
    end
    if s.castling[queenSide]
        and not s.board[idx(4, rank)] and not s.board[idx(3, rank)] and not s.board[idx(2, rank)]
        and s.board[idx(1, rank)] == colour .. "r" then
        addMove(list, from, idx(3, rank), piece, nil, nil, "castle")
    end
end

function Chess.movesFrom(s, from)
    local list = {}
    local piece = s.board[from]
    if not piece then return list end
    local colour, kind = colourOf(piece), typeOf(piece)
    if kind == "p" then
        pawnMoves(s.board, list, from, piece, colour, s.ep)
    elseif kind == "n" then
        step(s.board, list, from, piece, KNIGHT, colour)
    elseif kind == "k" then
        step(s.board, list, from, piece, KING, colour)
        castleMoves(s, list, from, piece, colour)
    elseif kind == "b" then
        slide(s.board, list, from, piece, BISHOP, colour)
    elseif kind == "r" then
        slide(s.board, list, from, piece, ROOK, colour)
    elseif kind == "q" then
        slide(s.board, list, from, piece, QUEEN, colour)
    end
    return list
end

function Chess.moves(s)
    local list = {}
    for sq = 1, 64 do
        local piece = s.board[sq]
        if piece and colourOf(piece) == s.turn then
            for _, m in ipairs(Chess.movesFrom(s, sq)) do
                list[#list + 1] = m
            end
        end
    end
    return list
end

function Chess.findMove(s, from, to, promo)
    for _, m in ipairs(Chess.movesFrom(s, from)) do
        if m.to == to and (not promo or m.promo == promo) then
            return m
        end
    end
    return nil
end

function Chess.parseSquare(name)
    if type(name) ~= "string" or #name < 2 then return nil end
    local file = name:sub(1, 1):byte() - 96
    local rank = tonumber(name:sub(2, 2))
    if file < 1 or file > 8 or not rank or rank < 1 or rank > 8 then return nil end
    return idx(file, rank)
end

function Chess.squareName(sq)
    return ("abcdefgh"):sub(fileOf(sq), fileOf(sq)) .. rankOf(sq)
end

local ROOK_HOME = {}

local function buildRookHomes()
    ROOK_HOME[idx(8, 1)] = "wk"
    ROOK_HOME[idx(1, 1)] = "wq"
    ROOK_HOME[idx(8, 8)] = "bk"
    ROOK_HOME[idx(1, 8)] = "bq"
end

buildRookHomes()

-- Trusted apply. The caller must pass a move that Chess.movesFrom returns.
function Chess.applyMove(s, move)
    local piece = s.board[move.from]
    if not piece then return nil end
    local colour, kind = colourOf(piece), typeOf(piece)
    local n = {
        board = {},
        turn = other(s.turn),
        castling = {
            wk = s.castling.wk, wq = s.castling.wq,
            bk = s.castling.bk, bq = s.castling.bq,
        },
        ep = nil,
        fullmove = s.fullmove,
        winner = s.winner,
    }
    for sq = 1, 64 do n.board[sq] = s.board[sq] end

    n.board[move.from] = nil
    if move.promo then
        n.board[move.to] = colour .. move.promo
    else
        n.board[move.to] = piece
    end
    if move.flag == "ep" then
        n.board[idx(fileOf(move.to), rankOf(move.from))] = nil
    elseif move.flag == "castle" then
        local rank = rankOf(move.to)
        if fileOf(move.to) == 7 then
            n.board[idx(6, rank)] = n.board[idx(8, rank)]
            n.board[idx(8, rank)] = nil
        else
            n.board[idx(4, rank)] = n.board[idx(1, rank)]
            n.board[idx(1, rank)] = nil
        end
    end

    if kind == "p" and not move.promo
        and math.abs(rankOf(move.to) - rankOf(move.from)) == 2 then
        n.ep = idx(fileOf(move.from), (rankOf(move.from) + rankOf(move.to)) / 2)
    end

    if kind == "k" then
        if colour == "w" then
            n.castling.wk, n.castling.wq = false, false
        else
            n.castling.bk, n.castling.bq = false, false
        end
    end
    if ROOK_HOME[move.from] then n.castling[ROOK_HOME[move.from]] = false end
    if ROOK_HOME[move.to] then n.castling[ROOK_HOME[move.to]] = false end

    if move.capture and typeOf(move.capture) == "k" then
        n.winner = colour
    end

    if s.turn == "b" then n.fullmove = n.fullmove + 1 end
    return n
end

-- Checked apply. An illegal move is refused and the state is not changed.
function Chess.apply(s, move)
    if s.winner then return nil, "the game is over" end
    if type(move) ~= "table" or not move.from or not move.to then
        return nil, "no move"
    end
    local piece = s.board[move.from]
    if not piece then return nil, "there is no piece on that square" end
    if colourOf(piece) ~= s.turn then return nil, "that piece is not yours to move" end
    local legal = Chess.findMove(s, move.from, move.to, move.promo)
    if not legal then return nil, "illegal move" end
    return Chess.applyMove(s, legal)
end

function Chess.winner(s)
    local found = {w = false, b = false}
    for sq = 1, 64 do
        local piece = s.board[sq]
        if piece and typeOf(piece) == "k" then found[colourOf(piece)] = true end
    end
    if not found.w then return "b" end
    if not found.b then return "w" end
    return nil
end

function Chess.result(s)
    local winner = Chess.winner(s)
    if winner then return winner end
    if s.fullmove > Chess.DRAW_MOVE then return "draw" end
    return nil
end

function Chess.fromFen(fen)
    local parts = {}
    for part in fen:gmatch("%S+") do parts[#parts + 1] = part end
    local board = {}
    local rank, file = 8, 1
    local placement = parts[1] or ""
    for i = 1, #placement do
        local c = placement:sub(i, i)
        if c == "/" then
            rank, file = rank - 1, 1
        elseif c:match("%d") then
            file = file + tonumber(c)
        elseif c:match("[a-zA-Z]") then
            board[idx(file, rank)] = (c:upper() == c and "w" or "b") .. c:lower()
            file = file + 1
        end
    end
    local s = {
        board = board,
        turn = parts[2] or "w",
        castling = {wk = false, wq = false, bk = false, bq = false},
        ep = nil,
        fullmove = tonumber(parts[6]) or 1,
        winner = nil,
    }
    local rights = parts[3] or "-"
    s.castling.wk = rights:find("K") ~= nil
    s.castling.wq = rights:find("Q") ~= nil
    s.castling.bk = rights:find("k") ~= nil
    s.castling.bq = rights:find("q") ~= nil
    if parts[4] and parts[4] ~= "-" then s.ep = Chess.parseSquare(parts[4]) end
    return s
end

function Chess.new()
    return Chess.fromFen(Chess.START_FEN)
end

-- Write a position in FEN, so a replay can restore the board and the turn.
function Chess.toFen(s)
    local rows = {}
    for rank = 8, 1, -1 do
        local row, empty = {}, 0
        for file = 1, 8 do
            local piece = s.board[idx(file, rank)]
            if piece then
                if empty > 0 then
                    row[#row + 1] = tostring(empty)
                    empty = 0
                end
                local letter = piece:sub(2, 2)
                row[#row + 1] = piece:sub(1, 1) == "w"
                    and letter:upper() or letter
            else
                empty = empty + 1
            end
        end
        if empty > 0 then row[#row + 1] = tostring(empty) end
        rows[#rows + 1] = table.concat(row)
    end
    local rights = ""
    if s.castling.wk then rights = rights .. "K" end
    if s.castling.wq then rights = rights .. "Q" end
    if s.castling.bk then rights = rights .. "k" end
    if s.castling.bq then rights = rights .. "q" end
    if rights == "" then rights = "-" end
    local ep = s.ep and Chess.squareName(s.ep) or "-"
    return table.concat(rows, "/") .. " " .. (s.turn or "w") .. " "
        .. rights .. " " .. ep .. " 0 " .. tostring(s.fullmove or 1)
end

function Chess.fromMoves(list)
    local s = Chess.new()
    for _, name in ipairs(list) do
        local from = Chess.parseSquare(name:sub(1, 2))
        local to = Chess.parseSquare(name:sub(3, 4))
        local promo = #name > 4 and name:sub(5, 5) or nil
        local move = from and to and Chess.findMove(s, from, to, promo)
        if not move then
            return nil, "bad move: " .. name
        end
        s = Chess.apply(s, move)
    end
    return s
end

function Chess.toAscii(s)
    local rows = {}
    for rank = 8, 1, -1 do
        local cells = {}
        for file = 1, 8 do
            local piece = s.board[idx(file, rank)]
            if piece then
                cells[#cells + 1] = colourOf(piece) == "w"
                    and piece:sub(2):upper() or piece:sub(2)
            else
                cells[#cells + 1] = "."
            end
        end
        rows[#rows + 1] = " " .. rank .. " " .. table.concat(cells, " ")
    end
    rows[#rows + 1] = "   a b c d e f g h"
    rows[#rows + 1] = "   turn=" .. s.turn .. " move=" .. s.fullmove
    return table.concat(rows, "\n")
end

-- Small helpers for the card layer.
Chess.fileOf = fileOf
Chess.rankOf = rankOf
Chess.sqIndex = idx
Chess.colourOf = colourOf
Chess.typeOf = typeOf
Chess.other = other

function Chess.clone(s)
    local n = {
        board = {},
        turn = s.turn,
        castling = {wk = s.castling.wk, wq = s.castling.wq,
                    bk = s.castling.bk, bq = s.castling.bq},
        ep = s.ep,
        fullmove = s.fullmove,
        winner = s.winner,
    }
    for i = 1, 64 do n.board[i] = s.board[i] end
    return n
end

return Chess
