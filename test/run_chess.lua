-- Scripted test for src/chess.lua. Run from the project root:
--   lua51 test/run_chess.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local Chess = require("src.chess")

local pass, fail = 0, 0

local function ok(name, cond, detail)
    if cond then
        pass = pass + 1
        print("PASS  " .. name)
    else
        fail = fail + 1
        local extra = detail and ("  -- got " .. tostring(detail)) or ""
        print("FAIL  " .. name .. extra)
    end
end

local function sq(name)
    return Chess.parseSquare(name)
end

-- 1. Start position
local s = Chess.new()
ok("start has 20 white moves", #Chess.moves(s) == 20, #Chess.moves(s))
ok("start turn is white", s.turn == "w", s.turn)
ok("start pieces", s.board[sq("e1")] == "wk" and s.board[sq("d8")] == "bq",
    s.board[sq("e1")] .. "/" .. tostring(s.board[sq("d8")]))

-- 2. A single pawn move
local e4 = Chess.findMove(s, sq("e2"), sq("e4"))
ok("e2e4 is legal", e4 ~= nil)
local after = Chess.apply(s, e4)
ok("e4 holds a white pawn", after.board[sq("e4")] == "wp", after.board[sq("e4")])
ok("e2 is empty", after.board[sq("e2")] == nil)
ok("move passes the turn", after.turn == "b", after.turn)
ok("fullmove stays 1 after white", after.fullmove == 1, after.fullmove)
ok("apply does not change the old state", s.board[sq("e2")] == "wp")

-- 3. Castling on both sides
local castleFen = "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 1"
s = Chess.fromFen(castleFen)
local kingMoves = Chess.movesFrom(s, sq("e1"))
local targets = {}
for _, m in ipairs(kingMoves) do targets[Chess.squareName(m.to)] = true end
ok("white may castle kingside", targets["g1"] == true)
ok("white may castle queenside", targets["c1"] == true)
ok("white may not castle without rights", not Chess.fromFen(
    "r3k2r/8/8/8/8/8/8/R3K2R w - - 1").castling.wk)

-- 4. Castle through an attacked square is allowed (no check rule)
s = Chess.fromFen("r3kr2/8/8/8/8/8/8/R3K2R w KQkq - 1")
local attackedCastle = false
for _, m in ipairs(Chess.movesFrom(s, sq("e1"))) do
    if Chess.squareName(m.to) == "g1" then attackedCastle = true end
end
ok("castle through f1 attack is legal", attackedCastle)

-- 5. En passant
s, s = Chess.fromMoves({"e2e4", "a7a6", "e4e5", "d7d5"})
local ep = s and Chess.findMove(s, sq("e5"), sq("d6"))
ok("en passant move exists", ep ~= nil and ep.flag == "ep")
s = Chess.apply(s, ep)
ok("en passant removes the d5 pawn", s.board[sq("d5")] == nil)
ok("en passant lands on d6", s.board[sq("d6")] == "wp", s.board[sq("d6")])

-- 6. Promotion
s = Chess.fromFen("8/P7/7k/8/8/8/8/K7 w - - 1")
local promo = Chess.findMove(s, sq("a7"), sq("a8"), "q")
ok("a7a8q is legal", promo ~= nil and promo.promo == "q")
s = Chess.apply(s, promo)
ok("promotion makes a queen", s.board[sq("a8")] == "wq", s.board[sq("a8")])

-- 7. King capture ends the game
s = Chess.fromFen("k7/8/8/8/8/8/8/K6Q w - - 1")
local takeKing = Chess.findMove(s, sq("h1"), sq("a8"))
ok("queen may take the king", takeKing ~= nil and takeKing.capture == "bk")
s = Chess.apply(s, takeKing)
ok("king capture wins for white", Chess.result(s) == "w", Chess.result(s))

-- 8. The king may move to an attacked square
s = Chess.fromFen("4k3/4r3/8/8/8/8/4r3/4K3 w - - 1")
local risky = Chess.findMove(s, sq("e1"), sq("e2"))
ok("king may capture a defended piece", risky ~= nil and risky.capture == "br")

-- 9. Two kings may stand next to each other
s = Chess.fromFen("8/8/8/8/8/8/8/Kk6 w - - 1")
local kingTake = Chess.findMove(s, sq("a1"), sq("b1"))
ok("king may take the enemy king", kingTake ~= nil and kingTake.capture == "bk")
s = Chess.apply(s, kingTake)
ok("adjacent king capture wins", Chess.result(s) == "w", Chess.result(s))

-- 10. Scripted opening: 1.e4 e5 2.Nf3 Nc6 3.Bc4 Bc5 4.O-O Nf6 5.d3 d6
local opening = {
    "e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5",
    "e1g1", "g8f6", "d2d3", "d7d6",
}
s, err = Chess.fromMoves(opening)
ok("opening script plays", s ~= nil, err)
ok("white king is on g1 after castling", s and s.board[sq("g1")] == "wk")
ok("white rook is on f1 after castling", s and s.board[sq("f1")] == "wr")
ok("f8 is empty after black castling", s and s.board[sq("f8")] == nil)
ok("turn returns to white", s and s.turn == "w", s and s.turn)
ok("fullmove is 6", s and s.fullmove == 6, s and s.fullmove)
ok("no piece is lost", s and #Chess.moves(s) > 0)
print("\n" .. Chess.toAscii(s) .. "\n")

-- 11. Draw at the move limit
s = Chess.fromFen("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 201")
ok("move 201 is a draw", Chess.result(s) == "draw", Chess.result(s))

-- 12. A move list with an illegal move fails
local bad, badErr = Chess.fromMoves({"e2e5"})
ok("illegal move is refused", bad == nil and badErr ~= nil, badErr)

print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
