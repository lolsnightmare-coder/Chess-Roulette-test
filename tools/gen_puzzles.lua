-- Generator for the extra puzzle packs. Run from the project root:
--   lua5.1 tools/gen_puzzles.lua [count]
-- Every puzzle is checked: the side to move has exactly one legal move that
-- takes the enemy king. Each puzzle goes into src/puzzles/packNN.lua.
package.path = "./?.lua;" .. package.path
local Chess = require("src.chess")

math.randomseed(20261221)

local target = tonumber(arg[1]) or 6000
local perPack = 200

local KINDS = {"r", "b", "q", "n", "p", "k"}
local KIND_NAME = {r = "Rook", b = "Bishop", q = "Queen", n = "Knight",
    p = "Pawn", k = "King"}
local HINT = {
    r = "The rook has a clear line to %s.",
    b = "The bishop looks along the diagonal to %s.",
    q = "The queen reaches %s along a clear line.",
    n = "The knight jumps to %s to take the king.",
    p = "A pawn takes the king on %s.",
    k = "The kings stand close. Step in to %s.",
}
local ADJ = {"Quick", "Silent", "Sharp", "Last", "Hidden", "Bright",
    "Cold", "Bold", "Late", "Plain", "Old", "New", "Deep", "High",
    "Low", "Dry", "Warm", "Dark", "Gold", "Iron", "Stone", "Green"}
local NOUN = {"Line", "Road", "Jump", "Step", "Cut", "Path", "Gate",
    "Edge", "Corner", "Rank", "File", "Field", "Hall", "Room", "Wall",
    "Bridge", "Angle", "Point", "Mark", "Sign", "Trail", "Thread"}

local function nameOf(sq)
    return Chess.squareName(sq)
end

local function fenOf(board, turn)
    local rows = {}
    for rank = 8, 1, -1 do
        local row, empty = {}, 0
        for file = 1, 8 do
            local piece = board[(rank - 1) * 8 + file]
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
    return table.concat(rows, "/") .. " " .. turn .. " - - 0 1"
end

local function makeState(board, turn)
    return {
        board = board, turn = turn,
        castling = {wk = false, wq = false, bk = false, bq = false},
        ep = nil, fullmove = 1, winner = nil,
    }
end

-- Squares this piece can reach on a board with only the piece, using the
-- real move generator so the shapes always match the game.
local function targetsFrom(kind, colour, from)
    local b = {}
    b[from] = colour .. kind
    local s = makeState(b, colour)
    local out = {}
    for _, mv in ipairs(Chess.movesFrom(s, from)) do
        out[#out + 1] = mv.to
    end
    return out
end

local seen = {}
local puzzles = {}

local function tryBuild(index)
    local turn = (index % 2 == 1) and "w" or "b"
    local foe = Chess.other(turn)
    for _ = 1, 200 do
        local board = {}
        local kind = KINDS[math.random(#KINDS)]
        local from = math.random(64)
        local targets = targetsFrom(kind, turn, from)
        if #targets > 0 then
            board[from] = turn .. kind
            local to = targets[math.random(#targets)]
            board[to] = foe .. "k"
            -- A king attacker is already the side's only king. For any other
            -- piece, the side's king takes a free square away from the foe king.
            local placed = kind == "k"
            if not placed then
                for _ = 1, 40 do
                    local ownK = math.random(64)
                    local f, r = Chess.fileOf(ownK), Chess.rankOf(ownK)
                    local kf, kr = Chess.fileOf(to), Chess.rankOf(to)
                    if not board[ownK]
                        and (math.abs(f - kf) > 1 or math.abs(r - kr) > 1) then
                        board[ownK] = turn .. "k"
                        placed = true
                        break
                    end
                end
            end
            if placed then
                local extras = math.random(0, 4)
                for _ = 1, extras do
                    local sq = math.random(64)
                    if not board[sq] then
                        local c = math.random() < 0.5 and turn or foe
                        local ek = ({"p", "n", "b", "r", "q"})[math.random(5)]
                        local rank = Chess.rankOf(sq)
                        if ek == "p" and (rank == 1 or rank == 8) then
                            ek = "n"
                        end
                        board[sq] = c .. ek
                    end
                end
                local s = makeState(board, turn)
                local captures = {}
                for _, mv in ipairs(Chess.moves(s)) do
                    if mv.capture and Chess.typeOf(mv.capture) == "k" then
                        captures[#captures + 1] = mv
                    end
                end
                if #captures == 1 then
                    local mv = captures[1]
                    local fen = fenOf(board, turn)
                    if not seen[fen] then
                        seen[fen] = true
                        return {
                            id = "p" .. index,
                            name = ADJ[(index % #ADJ) + 1] .. " "
                                .. NOUN[((index * 7) % #NOUN) + 1],
                            piece = KIND_NAME[kind],
                            fen = fen,
                            solution = {from = nameOf(mv.from),
                                to = nameOf(mv.to)},
                            hint = string.format(HINT[kind], nameOf(to)),
                        }
                    end
                end
            end
        end
    end
    return nil
end

local made, tries = 0, 0
while made < target and tries < target * 5 do
    tries = tries + 1
    local p = tryBuild(made + 1)
    if p then
        made = made + 1
        puzzles[#puzzles + 1] = p
    end
end

local dir = "src/puzzles"
os.execute("mkdir -p " .. dir)
local packs = math.ceil(#puzzles / perPack)
for pack = 1, packs do
    local lines = {"-- Puzzle pack " .. pack .. ".",
        "-- The tests check every answer.", "return {"}
    for i = (pack - 1) * perPack + 1, math.min(#puzzles, pack * perPack) do
        local p = puzzles[i]
        lines[#lines + 1] = string.format(
            '    {id = "%s", name = "%s", piece = "%s",\n     fen = "%s",\n     solution = {from = "%s", to = "%s"},\n     hint = "%s"},',
            p.id, p.name, p.piece, p.fen, p.solution.from, p.solution.to,
            p.hint)
    end
    lines[#lines + 1] = "}"
    local path = string.format("%s/pack%02d.lua", dir, pack)
    local f = assert(io.open(path, "w"))
    f:write(table.concat(lines, "\n") .. "\n")
    f:close()
end
print("puzzles", #puzzles, "packs", packs)
