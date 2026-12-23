-- Small puzzles. The goal is to take the enemy king in one move.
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
    {
        id = "rook_rank", name = "Back Rank", piece = "Rook",
        fen = "3k4/8/8/8/8/8/8/3R2K1 w - - 0 1",
        solution = {from = "d1", to = "d8"},
        hint = "The d-file is open all the way up.",
    },
    {
        id = "bishop_corner", name = "Corner Cut", piece = "Bishop",
        fen = "8/8/8/k7/8/2B5/8/7K w - - 0 1",
        solution = {from = "c3", to = "a5"},
        hint = "The bishop moves up and left from c3.",
    },
    {
        id = "knight_rim", name = "Rim Jump", piece = "Knight",
        fen = "8/8/8/8/k7/8/1N6/K7 w - - 0 1",
        solution = {from = "b2", to = "a4"},
        hint = "From b2 the knight jumps two up and one left.",
    },
    {
        id = "queen_rank", name = "First Row", piece = "Queen",
        fen = "7K/8/8/8/8/8/8/k6Q w - - 0 1",
        solution = {from = "h1", to = "a1"},
        hint = "Slide the queen along the first rank.",
    },
    {
        id = "pawn_corner", name = "Corner Pawn", piece = "Pawn",
        fen = "8/8/8/8/8/k7/1P6/K7 w - - 0 1",
        solution = {from = "b2", to = "a3"},
        hint = "A white pawn on b2 takes up and left.",
    },
    {
        id = "black_knight", name = "Night Jump", piece = "Knight",
        fen = "7k/8/8/8/8/8/5n2/7K b - - 0 1",
        solution = {from = "f2", to = "h1"},
        hint = "Black moves now. From f2 the knight reaches h1.",
    },
    {
        id = "black_rook", name = "Black File", piece = "Rook",
        fen = "7k/8/8/8/8/8/8/r6K b - - 0 1",
        solution = {from = "a1", to = "h1"},
        hint = "The first rank is clear for Black.",
    },
    {
        id = "black_bishop", name = "Black Slant", piece = "Bishop",
        fen = "7k/8/8/3b4/8/8/8/7K b - - 0 1",
        solution = {from = "d5", to = "h1"},
        hint = "Black plays now. The bishop looks down to the h1 corner.",
    },
    {
        id = "black_queen", name = "Black Line", piece = "Queen",
        fen = "7k/8/8/8/8/8/8/1q5K b - - 0 1",
        solution = {from = "b1", to = "h1"},
        hint = "The queen slides along the first rank.",
    },
    {
        id = "black_pawn", name = "Black Bite", piece = "Pawn",
        fen = "7k/8/8/8/8/8/5p2/6K1 b - - 0 1",
        solution = {from = "f2", to = "g1"},
        hint = "A black pawn on f2 takes down and right.",
    },
    {
        id = "queen_black_corner", name = "Corner Queen", piece = "Queen",
        fen = "k7/8/8/8/8/8/6Q1/7K w - - 0 1",
        solution = {from = "g2", to = "a8"},
        hint = "The long diagonal runs from g2 to a8.",
    },
    {
        id = "bishop_long", name = "Full Slant", piece = "Bishop",
        fen = "7k/8/8/8/8/8/8/B6K w - - 0 1",
        solution = {from = "a1", to = "h8"},
        hint = "The bishop walks the whole long diagonal.",
    },
    {
        id = "rook_biting", name = "Biting Rook", piece = "Rook",
        fen = "7k/8/8/8/8/8/8/rK6 b - - 0 1",
        solution = {from = "a1", to = "b1"},
        hint = "Black plays now. The rook bites left to right.",
    },
    {
        id = "knight_center", name = "Center Jump", piece = "Knight",
        fen = "8/8/4k3/8/3N4/8/8/K7 w - - 0 1",
        solution = {from = "d4", to = "e6"},
        hint = "From d4 the knight jumps up and right.",
    },
    {
        id = "queen_corner_strike", name = "Corner Strike", piece = "Queen",
        fen = "8/6k1/8/8/8/8/1Q6/K7 w - - 0 1",
        solution = {from = "b2", to = "g7"},
        hint = "The long diagonal runs from b2 to g7.",
    },
    {
        id = "bishop_far_diag", name = "Far Diagonal", piece = "Bishop",
        fen = "k7/8/8/8/4B3/8/8/7K w - - 0 1",
        solution = {from = "e4", to = "a8"},
        hint = "Follow the diagonal up and left from e4.",
    },
    {
        id = "pawn_center_bite", name = "Center Bite", piece = "Pawn",
        fen = "8/8/3k4/4P3/8/8/8/7K w - - 0 1",
        solution = {from = "e5", to = "d6"},
        hint = "The white pawn on e5 takes up and left.",
    },
    {
        id = "black_queen_eighth", name = "Eighth Rank", piece = "Queen",
        fen = "2q3K1/8/8/8/8/8/8/k7 b - - 0 1",
        solution = {from = "c8", to = "g8"},
        hint = "Black plays now. Slide the queen along the top rank.",
    },
    {
        id = "black_knight_mid", name = "Middle Jump", piece = "Knight",
        fen = "8/8/8/1n6/8/2K5/8/7k b - - 0 1",
        solution = {from = "b5", to = "c3"},
        hint = "From b5 the knight lands on c3.",
    },
    {
        id = "black_bishop_line", name = "Long Slant Down", piece = "Bishop",
        fen = "7k/8/5b2/8/8/8/1K6/8 b - - 0 1",
        solution = {from = "f6", to = "b2"},
        hint = "The black bishop walks down to b2.",
    },
    {
        id = "black_pawn_side", name = "Side Bite", piece = "Pawn",
        fen = "7k/8/8/2p5/1K6/8/8/8 b - - 0 1",
        solution = {from = "c5", to = "b4"},
        hint = "A black pawn on c5 takes down and left.",
    },
    {
        id = "black_rook_rank", name = "Black Row", piece = "Rook",
        fen = "k7/8/8/8/3K3r/8/8/8 b - - 0 1",
        solution = {from = "h4", to = "d4"},
        hint = "The fourth rank is clear for the rook.",
    },
    {
        id = "black_knight_corner", name = "Corner Leap", piece = "Knight",
        fen = "k7/8/8/8/7K/8/6n1/8 b - - 0 1",
        solution = {from = "g2", to = "h4"},
        hint = "From g2 the knight jumps up and right.",
    },
    {
        id = "queen_d_file", name = "D File", piece = "Queen",
        fen = "3k4/8/8/8/8/8/8/K2Q4 w - - 0 1",
        solution = {from = "d1", to = "d8"},
        hint = "The d-file is open from bottom to top.",
    },

}

-- Extra puzzle packs live in src/puzzles/packNN.lua. They load in order.
for pack = 1, 64 do
    local ok, list = pcall(require, string.format("src.puzzles.pack%02d", pack))
    if ok and type(list) == "table" then
        for _, puzzle in ipairs(list) do
            Puzzles.list[#Puzzles.list + 1] = puzzle
        end
    end
end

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
-- Every position needs one king per side, one FEN, and exactly one legal move
-- that takes the enemy king. That move must be the listed answer.
function Puzzles.verifyAll()
    local errors = {}
    local seenFen = {}
    for _, puzzle in ipairs(Puzzles.list) do
        local state = Chess.fromFen(puzzle.fen)
        local whiteKings, blackKings = 0, 0
        for sq = 1, 64 do
            if state.board[sq] == "wk" then whiteKings = whiteKings + 1
            elseif state.board[sq] == "bk" then blackKings = blackKings + 1 end
        end
        if whiteKings ~= 1 or blackKings ~= 1 then
            errors[#errors + 1] = puzzle.id .. ": needs one king per side, got "
                .. whiteKings .. " white and " .. blackKings .. " black"
        end
        local captures = 0
        for _, move in ipairs(Chess.moves(state)) do
            if move.capture and Chess.typeOf(move.capture) == "k" then
                captures = captures + 1
            end
        end
        if captures ~= 1 then
            errors[#errors + 1] = puzzle.id .. ": needs one king capture, got "
                .. captures
        end
        local from = Chess.parseSquare(puzzle.solution.from)
        local to = Chess.parseSquare(puzzle.solution.to)
        local move = from and to and Chess.findMove(state, from, to) or nil
        if not move then
            errors[#errors + 1] = puzzle.id .. ": the answer is not a legal move"
        else
            local nextState = Chess.applyMove(state, move)
            if not nextState or not Chess.winner(nextState) then
                errors[#errors + 1] = puzzle.id .. ": the answer does not take the king"
            end
        end
        if seenFen[puzzle.fen] then
            errors[#errors + 1] = puzzle.id .. ": same position as "
                .. seenFen[puzzle.fen]
        else
            seenFen[puzzle.fen] = puzzle.id
        end
    end
    if #errors > 0 then return false, errors end
    return true
end

return Puzzles
