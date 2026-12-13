-- Six small puzzles. The goal is to take the enemy king in one move.
-- The tests check every puzzle, so a bad FEN gives a failed test.

local Chess = require("src.chess")

local Puzzles = {}

Puzzles.list = {
    {
        id = "rook_ladder", name = "Open File", piece = "Rook",
        fen = "k7/8/8/8/8/8/8/R6K w - - 0 1",
        solution = {from = "a1", to = "a8"},
        hint = "The a-file is empty. Move the rook up.",
    },
    {
        id = "bishop_diagonal", name = "Long Road", piece = "Bishop",
        fen = "k7/8/8/8/8/8/8/K6B w - - 0 1",
        solution = {from = "h1", to = "a8"},
        hint = "Follow the long diagonal from h1.",
    },
    {
        id = "knight_jump", name = "Small Jump", piece = "Knight",
        fen = "k7/2N5/8/8/8/8/8/K7 w - - 0 1",
        solution = {from = "c7", to = "a8"},
        hint = "A knight on c7 covers a8.",
    },
    {
        id = "queen_path", name = "Queen Line", piece = "Queen",
        fen = "k7/8/8/8/8/8/8/K6Q w - - 0 1",
        solution = {from = "h1", to = "a8"},
        hint = "The queen moves like a bishop and a rook.",
    },
    {
        id = "pawn_take", name = "Pawn Bite", piece = "Pawn",
        fen = "8/8/8/8/8/1k6/P7/K7 w - - 0 1",
        solution = {from = "a2", to = "b3"},
        hint = "A white pawn on a2 takes to b3.",
    },
    {
        id = "black_reply", name = "Black to Move", piece = "Queen",
        fen = "7k/8/8/8/8/8/6q1/7K b - - 0 1",
        solution = {from = "g2", to = "h1"},
        hint = "Black plays now. The white king is on h1.",
    },
}

Puzzles.byId = {}
for _, puzzle in ipairs(Puzzles.list) do
    Puzzles.byId[puzzle.id] = puzzle
end

function Puzzles.startFen(puzzle)
    return puzzle.fen
end

-- Check one move from the player. True when the move takes the king.
function Puzzles.check(puzzle, fromName, toName)
    if not puzzle then return false, "No puzzle." end
    local state = Chess.fromFen(puzzle.fen)
    local from = Chess.parseSquare(fromName)
    local to = Chess.parseSquare(toName)
    if not from or not to then return false, "Bad square." end
    local move = Chess.findMove(state, from, to)
    if not move then return false, "That move is not legal." end
    local nextState = Chess.applyMove(state, move)
    if not nextState then return false, "That move is not legal." end
    if Chess.winner(nextState) then return true end
    return false, "The king is still on the board."
end

function Puzzles.markSolved(p, id)
    p.puzzles = p.puzzles or {}
    p.puzzles[id] = true
end

function Puzzles.solved(p, id)
    return p.puzzles and p.puzzles[id] == true
end

function Puzzles.solvedCount(p)
    local n = 0
    for _, puzzle in ipairs(Puzzles.list) do
        if Puzzles.solved(p, puzzle.id) then n = n + 1 end
    end
    return n
end

-- Check each puzzle and its answer. Returns true, or false and a list of errors.
function Puzzles.verifyAll()
    local errors = {}
    for _, puzzle in ipairs(Puzzles.list) do
        local state = Chess.fromFen(puzzle.fen)
        local from = Chess.parseSquare(puzzle.solution.from)
        local to = Chess.parseSquare(puzzle.solution.to)
        local move = Chess.findMove(state, from, to)
        if not move then
            errors[#errors + 1] = puzzle.id .. ": the answer is not a legal move"
        else
            local nextState = Chess.applyMove(state, move)
            if not nextState or not Chess.winner(nextState) then
                errors[#errors + 1] = puzzle.id .. ": the answer does not take the king"
            end
        end
    end
    if #errors > 0 then return false, errors end
    return true
end

return Puzzles
