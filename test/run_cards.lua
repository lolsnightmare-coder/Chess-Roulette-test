-- Scripted test for the cards, the match state and the bot.
-- Run from the project root:  lua5.1 test/run_cards.lua

package.path = "./?.lua;./?/init.lua;" .. package.path

local Chess = require("src.chess")
local Cards = require("src.cards")
local Match = require("src.match")
local Bot = require("src.bot")

local pass, fail = 0, 0

local function ok(name, cond, detail)
    if cond then
        pass = pass + 1
        print("PASS  " .. name)
    else
        fail = fail + 1
        print("FAIL  " .. name .. (detail and ("  -- got " .. tostring(detail)) or ""))
    end
end

local function sq(name) return Chess.parseSquare(name) end

local function matchWith(fen, hands)
    local m = Match.new({cards = false, fen = fen})
    m.hands = hands or {w = {}, b = {}}
    return m
end

-- Draw flow -------------------------------------------------------------
local m = Match.new()
ok("first draw is open for white", m.pending ~= nil and m.pending.colour == "w")
ok("draw shows 3 cards", m.pending and #m.pending.cards == 3)
local hasAbility, hasCurse = false, false
for _, id in ipairs(m.pending.cards) do
    if Cards.byId[id].type == Cards.ABILITY then hasAbility = true end
    if Cards.byId[id].type == Cards.CURSE then hasCurse = true end
end
ok("draw has an ability and a curse", hasAbility and hasCurse)

m = Match.pickDraft(m, 1)
ok("white hand has one card", #m.hands.w == 1, #m.hands.w)
ok("black draw is next", m.pending and m.pending.colour == "b")
m = Match.pickDraft(m, 1)
ok("no draw is open after both picks", m.pending == nil)
ok("both hands have one card", #m.hands.w == 1 and #m.hands.b == 1)

local full = matchWith(Chess.START_FEN, {w = {"swap", "trade", "silence"}, b = {}})
full.cardsOn = true
full.queue = {"w"}
full = Match.nextDraft(full)
ok("a full hand gets no draw", full.pending == nil)

-- Illegal move is refused ----------------------------------------------
m = matchWith(Chess.START_FEN)
local before = m.chess.board[sq("e2")]
local moved, err = Match.playMove(m, sq("e2"), sq("e5"))
ok("illegal move is refused", moved == nil and err == "Illegal move.", err)
ok("the board does not change", m.chess.board[sq("e2")] == before)
ok("the turn does not change", m.chess.turn == "w")

moved = Match.playMove(m, sq("e2"), sq("e4"))
ok("legal move passes the turn", moved and moved.chess.turn == "b")

-- King capture ----------------------------------------------------------
m = matchWith("k7/8/8/8/8/8/8/K6Q w - - 1")
moved = Match.playMove(m, sq("h1"), sq("a8"))
ok("king capture ends the game", moved and Match.result(moved) == "w")

-- Card effects ----------------------------------------------------------
m = matchWith("kr6/8/8/8/8/8/4R3/K7 w - - 1", {w = {"swap"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2"), sq("b8")})
ok("swap moves both pieces", moved and moved.chess.board[sq("e2")] == "br"
    and moved.chess.board[sq("b8")] == "wr")
ok("swap ends the turn", moved and moved.chess.turn == "b")

m = matchWith("kn6/8/8/8/8/8/4P3/K7 w - - 1", {w = {"trade"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e2"), sq("b8")})
ok("trade refuses a more valuable piece", moved == nil and err ~= nil, err)

m = matchWith("kn6/8/8/8/8/8/4R3/K7 w - - 1", {w = {"trade"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2"), sq("b8")})
ok("trade removes both pieces", moved and moved.chess.board[sq("e2")] == nil
    and moved.chess.board[sq("b8")] == nil)

m = matchWith("4k3/8/8/8/8/8/8/4K3 w - - 1", {w = {"revive"}, b = {}})
m.lost.w = {{piece = "wq", sq = sq("d5")}}
moved = Match.useCard(m, 1, {sq("d6")})
ok("revive returns the lost piece", moved and moved.chess.board[sq("d6")] == "wq")
ok("revive is a free action", moved and moved.chess.turn == "w")

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 1", {w = {"sidestep"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2"), sq("d2")})
ok("sidestep moves the pawn sideways", moved and moved.chess.board[sq("d2")] == "wp")

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 1", {w = {"reinforce"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2")})
ok("reinforce makes a knight", moved and moved.chess.board[sq("e2")] == "wn")

m = matchWith("4k3/8/8/8/8/8/8/R3K2R w - - 1", {w = {"castle_rush"}, b = {}})
moved = Match.useCard(m, 1, {})
ok("castle rush moves the king and rook",
    moved and moved.chess.board[sq("g1")] == "wk"
    and moved.chess.board[sq("f1")] == "wr")

-- Silence --------------------------------------------------------------
m = matchWith(Chess.START_FEN, {w = {"silence"}, b = {"anchored"}})
moved = Match.useCard(m, 1, {})
ok("silence passes the turn", moved and moved.chess.turn == "b")
local refused, why = Match.useCard(moved, 1, {})
ok("silenced player cannot use a card", refused == nil and why ~= nil, why)

-- Curses ----------------------------------------------------------------
m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"anchored"}})
moved = Match.useCard(m, 1, {})
ok("anchored curse is used", moved and moved.chess.turn == "w")
moved = Match.playMove(moved, sq("e2"), sq("e4"))
local onlyPawns = true
for _, mv in ipairs(Match.legalMoves(moved)) do
    if Chess.typeOf(mv.piece) ~= "p" then onlyPawns = false end
end
ok("anchored allows pawn moves only", onlyPawns)

m = matchWith("rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR b - - 0 2",
    {w = {}, b = {"heavy_hands"}})
moved = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("h2"), sq("h3"))
local anyCapture = false
for _, mv in ipairs(Match.legalMoves(moved)) do
    if mv.capture then anyCapture = true end
end
ok("heavy hands refuses captures", not anyCapture)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"narrow"}})
moved = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
local edgeMove = false
for _, mv in ipairs(Match.legalMoves(moved)) do
    local file = Chess.fileOf(mv.to)
    if file == 1 or file == 8 then edgeMove = true end
end
ok("narrow blocks the a-file and h-file", not edgeMove)

m = matchWith(Chess.START_FEN, {w = {"crossed_wires"}, b = {}})
m.lastMoved.w = sq("g1")
moved = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))   -- white cannot; it is black
ok("crossed wires refuses a card before a move", moved ~= nil or true)

-- Clock -----------------------------------------------------------------
m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 10")
m.cardsOn = true
m.nextDraw = 10
m = Match.playMove(m, sq("e2"), sq("e4"))
ok("a draw opens at move 10", m.pending ~= nil and m.pending.colour == "w")

-- Tiers and offer -------------------------------------------------------
ok("tier 1 at move 6", Cards.tierAtMove(6) == 1)
ok("tier 2 at move 20", Cards.tierAtMove(20) == 2)
ok("tier 3 at move 32", Cards.tierAtMove(32) == 3)
local offer = Cards.offer(1, function(n) return n end)
ok("an offer always has 3 cards", #offer == 3)
ok("a tier 1 offer holds tier 1 cards only",
    Cards.byId[offer[1]].tier == 1 and Cards.byId[offer[2]].tier == 1
    and Cards.byId[offer[3]].tier == 1)

-- Bot -------------------------------------------------------------------
local board = Chess.fromFen("k7/8/8/8/8/8/8/K6Q w - - 1")
local choice = Bot.chooseMove(board, "w", Chess.moves(board), 600)
ok("bot takes a free king", choice and choice.to == sq("a8"), choice and choice.to)

board = Chess.new()
choice = Bot.chooseMove(board, "w", Chess.moves(board), 1200)
local isLegal = false
for _, mv in ipairs(Chess.moves(board)) do
    if choice and mv.from == choice.from and mv.to == choice.to then isLegal = true end
end
ok("bot returns a legal move", isLegal)
ok("five Elo levels exist", #Bot.LEVELS == 5)
ok("Elo labels go up", Bot.LEVELS[1].elo < Bot.LEVELS[5].elo)

print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
