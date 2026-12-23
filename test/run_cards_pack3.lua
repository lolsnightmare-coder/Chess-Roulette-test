-- Tests for the third card pack and its new match rules.
-- Run from the project root:  lua5.1 test/run_cards_pack3.lua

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

local function hasMove(moves, from, to)
    for _, mv in ipairs(moves) do
        if mv.from == from and mv.to == to then return true end
    end
    return false
end

local function pieceMoves(moves, colour, kind)
    for _, mv in ipairs(moves) do
        if Chess.colourOf(mv.piece) == colour
            and Chess.typeOf(mv.piece) == kind then
            return true
        end
    end
    return false
end

local KINGS = "4k3/8/8/8/8/8/8/4K3 w - - 0 1"

-- Codex -------------------------------------------------------------------
ok("the codex has 135 cards", #Cards.all == 135, #Cards.all)
local packIds = {}
for _, card in ipairs(require("src.cards_pack3")) do
    packIds[#packIds + 1] = card.id
end
ok("the third pack has 42 cards", #packIds == 42, #packIds)
local ready, unique = true, true
local seen = {}
for _, id in ipairs(packIds) do
    local card = Cards.byId[id]
    if not card or not card.apply or not card.desc or not card.tier
        or not card.name or not card.type then
        ready = false
    end
    if seen[id] then unique = false end
    seen[id] = true
end
ok("all third-pack cards are ready with full data", ready)
ok("the third-pack ids are unique", unique)
local ids = {}
local dup = false
for _, card in ipairs(Cards.all) do
    if ids[card.id] then dup = true end
    ids[card.id] = true
end
ok("every codex id is unique", not dup)

-- Tier 1 abilities --------------------------------------------------------
local m = matchWith("4k3/8/8/8/8/8/2B5/4K3 w - - 0 1", {w = {"step_bishop"}})
local moved, err = Match.useCard(m, 1, {sq("c2"), sq("h7")})
ok("slide moves a bishop to an empty square",
    moved and moved.chess.board[sq("h7")] == "wb"
    and moved.chess.board[sq("c2")] == nil, err)

m = matchWith("4k3/8/8/8/8/8/R7/4K3 w - - 0 1", {w = {"tower"}})
moved, err = Match.useCard(m, 1, {sq("a2"), sq("a7")})
ok("tower moves a rook to an empty square",
    moved and moved.chess.board[sq("a7")] == "wr"
    and moved.chess.board[sq("a2")] == nil, err)

m = matchWith(KINGS, {w = {"sunbeam"}})
moved, err = Match.useCard(m, 1, {sq("h1")})
ok("sunbeam puts a pawn on a light square",
    moved and moved.chess.board[sq("h1")] == "wp", err)
m = matchWith(KINGS, {w = {"sunbeam"}})
moved, err = Match.useCard(m, 1, {sq("a1")})
ok("sunbeam refuses a dark square", moved == nil and err ~= nil, err)

m = matchWith(KINGS, {w = {"shade"}})
moved, err = Match.useCard(m, 1, {sq("a1")})
ok("shade puts a knight on a dark square",
    moved and moved.chess.board[sq("a1")] == "wn", err)
m = matchWith(KINGS, {w = {"shade"}})
moved, err = Match.useCard(m, 1, {sq("h1")})
ok("shade refuses a light square", moved == nil and err ~= nil, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"pawn_swap"}})
moved, err = Match.useCard(m, 1, {sq("e2")})
ok("pawn swap trades king and pawn and keeps the turn",
    moved and moved.chess.board[sq("e2")] == "wk"
    and moved.chess.board[sq("e1")] == "wp"
    and moved.chess.turn == "w", err)

m = matchWith("4k3/8/8/4p3/8/8/8/4K3 w - - 0 1", {w = {"turncoat"}})
moved, err = Match.useCard(m, 1, {sq("e5")})
ok("turncoat turns an enemy pawn into your pawn",
    moved and moved.chess.board[sq("e5")] == "wp", err)

m = matchWith(KINGS, {w = {"head_start"}})
m.nextDraw = 14
moved, err = Match.useCard(m, 1, {})
ok("head start moves the next draw three moves sooner and is free",
    moved and moved.nextDraw == 11 and moved.chess.turn == "w", err)

m = matchWith(KINGS, {w = {"pawn_call"}})
m.lost.w = {{piece = "wr", sq = sq("a1")}, {piece = "wp", sq = sq("b2")}}
moved, err = Match.useCard(m, 1, {sq("d2")})
ok("pawn call brings back a lost pawn",
    moved and moved.chess.board[sq("d2")] == "wp"
    and #moved.lost.w == 1 and moved.lost.w[1].piece == "wr", err)
m = matchWith(KINGS, {w = {"pawn_call"}})
m.lost.w = {{piece = "wr", sq = sq("a1")}}
moved, err = Match.useCard(m, 1, {sq("d2")})
ok("pawn call fails with no lost pawn", moved == nil and err ~= nil, err)

-- Tier 1 curses -----------------------------------------------------------
m = matchWith("4k3/8/8/8/8/8/8/2B1K3 w - - 0 1", {w = {"stiff_neck"}})
moved, err = Match.useCard(m, 1, {})
ok("stiff neck sets the no-bishop flag",
    moved and moved.effects.w.noBishop == true and moved.chess.turn == "b", err)
m = matchWith("4k3/8/8/8/8/8/8/2B1K3 w - - 0 1")
m.effects.w.noBishop = true
local moves = Match.legalMoves(m)
ok("stiff neck blocks bishop moves", not pieceMoves(moves, "w", "b")
    and #moves > 0, #moves)
m = matchWith("4k3/8/8/8/8/8/8/2B1K3 w - - 0 1")
ok("a bishop can move without the curse", pieceMoves(Match.legalMoves(m), "w", "b"))
local curseBuilt = Match.useCard(
    matchWith("4k3/8/8/8/8/8/8/2B1K3 w - - 0 1", {w = {"stiff_neck"}}), 1, {})
curseBuilt.chess.turn = "w"
curseBuilt = Match.playMove(curseBuilt, sq("e1"), sq("d1"))
ok("a real move clears the no-bishop flag",
    curseBuilt and curseBuilt.effects.w.noBishop == false, curseBuilt and curseBuilt.effects.w.noBishop)

m = matchWith("4k3/8/8/8/8/8/8/R3K3 w - - 0 1", {w = {"heavy_hand"}})
moved, err = Match.useCard(m, 1, {})
ok("heavy hand sets the no-rook flag",
    moved and moved.effects.w.noRook == true, err)
m = matchWith("4k3/8/8/8/8/8/8/R3K3 w - - 0 1")
m.effects.w.noRook = true
ok("heavy hand blocks rook moves", not pieceMoves(Match.legalMoves(m), "w", "r"))
ok("the king can still move under heavy hand", pieceMoves(Match.legalMoves(m), "w", "k"))

m = matchWith("4k3/8/8/8/8/8/8/3QK3 w - - 0 1", {w = {"crown_fear"}})
moved, err = Match.useCard(m, 1, {})
ok("crown fear sets the no-queen flag",
    moved and moved.effects.w.noQueen == true, err)
m = matchWith("4k3/8/8/8/8/8/8/3QK3 w - - 0 1")
m.effects.w.noQueen = true
ok("crown fear blocks queen moves", not pieceMoves(Match.legalMoves(m), "w", "q"))

m = matchWith("4k3/8/8/p7/8/8/8/R3K3 w - - 0 1", {w = {"red_mist"}})
moved, err = Match.useCard(m, 1, {})
ok("red mist sets the must-capture flag",
    moved and moved.effects.w.mustCapture == true, err)
m = matchWith("4k3/8/8/p7/8/8/8/R3K3 w - - 0 1")
m.effects.w.mustCapture = true
moves = Match.legalMoves(m)
local quiet = false
for _, mv in ipairs(moves) do
    if not mv.capture then quiet = true end
end
ok("red mist leaves only captures", not quiet and hasMove(moves, sq("a1"), sq("a5"))
    and #moves == 1, #moves)

m = matchWith(KINGS, {w = {"slow_start"}})
m.nextDraw = 10
moved, err = Match.useCard(m, 1, {})
ok("slow start pushes the next draw four moves later",
    moved and moved.nextDraw == 14, err)

m = matchWith("4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", {w = {"tied_hooves"}})
moved, err = Match.useCard(m, 1, {})
ok("tied hooves freezes the knights",
    moved and moved.effects.w.frozenType.n == 2, err)
m = matchWith("4k3/8/8/8/8/8/8/1N2K3 w - - 0 1")
m.effects.w.frozenType.n = 2
ok("frozen knights cannot move", not pieceMoves(Match.legalMoves(m), "w", "n"))
m = matchWith(KINGS, {w = {"tied_hooves"}})
moved, err = Match.useCard(m, 1, {})
ok("tied hooves fails with no knights", moved == nil and err ~= nil, err)

-- Tier 2 abilities --------------------------------------------------------
m = matchWith("3QK3/8/8/8/8/8/8/4k3 w - - 0 1", {w = {"watch_queen"}})
moved, err = Match.useCard(m, 1, {})
ok("watch queen guards the queen and keeps the turn",
    moved and moved.effects.w.typeSafe.q == 3 and moved.chess.turn == "w", err)
m = matchWith(KINGS, {w = {"watch_queen"}})
moved, err = Match.useCard(m, 1, {})
ok("watch queen fails with no queen", moved == nil and err ~= nil, err)

m = matchWith("3rk3/8/8/8/8/8/8/3QK3 b - - 0 1")
local takeQueen = Chess.findMove(m.chess, sq("d8"), sq("d1"))
ok("the rook can take the queen without a guard",
    takeQueen ~= nil and takeQueen.capture == "wq")
m.effects.w.typeSafe.q = 3
ok("a guarded queen cannot be taken", not Match.moveAllowed(m, takeQueen))
m = matchWith("3rk3/8/8/8/8/8/8/3QK3 b - - 0 1")
m.effects.w.typeSafe.r = 3
ok("a rook guard does not block a queen guard rule",
    Match.moveAllowed(m, takeQueen) == true)

m = matchWith("4k3/8/8/8/8/8/8/R3K3 w - - 0 1", {w = {"watch_rooks"}})
moved, err = Match.useCard(m, 1, {})
ok("watch rooks guards the rooks",
    moved and moved.effects.w.typeSafe.r == 3, err)

m = matchWith("4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", {w = {"guard_small"}})
moved, err = Match.useCard(m, 1, {})
ok("guard small guards knights and bishops",
    moved and moved.effects.w.typeSafe.n == 2
    and moved.effects.w.typeSafe.b == 2, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"promote_rook"}})
moved, err = Match.useCard(m, 1, {sq("e2")})
ok("rook up turns a pawn into a rook",
    moved and moved.chess.board[sq("e2")] == "wr", err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"knighting"}})
moved, err = Match.useCard(m, 1, {sq("e2")})
ok("knighting turns a pawn into a knight",
    moved and moved.chess.board[sq("e2")] == "wn", err)

m = matchWith("3qk3/8/8/8/8/8/8/4K3 w - - 0 1", {w = {"demote"}})
moved, err = Match.useCard(m, 1, {sq("d8")})
ok("demote turns the enemy queen into a rook and is free",
    moved and moved.chess.board[sq("d8")] == "br"
    and moved.chess.turn == "w", err)

m = matchWith("4k3/8/8/8/8/8/8/R3K3 w - - 0 1", {w = {"courier"}})
moved, err = Match.useCard(m, 1, {sq("a1"), sq("d1")})
ok("courier moves a rook to a home square",
    moved and moved.chess.board[sq("d1")] == "wr"
    and moved.chess.board[sq("a1")] == nil, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"stone_skin"}})
moved, err = Match.useCard(m, 1, {})
ok("stone skin guards the pawns and keeps the turn",
    moved and moved.effects.w.typeSafe.p == 2 and moved.chess.turn == "w", err)
m = matchWith(KINGS, {w = {"stone_skin"}})
moved, err = Match.useCard(m, 1, {})
ok("stone skin fails with no pawns", moved == nil and err ~= nil, err)

m = matchWith("4k3/8/8/3b4/8/8/8/4K3 w - - 0 1", {w = {"sniper_bishop"}})
moved, err = Match.useCard(m, 1, {sq("d5")})
ok("bishop shot takes an enemy bishop",
    moved and moved.chess.board[sq("d5")] == nil and #moved.lost.b == 1
    and moved.lost.b[1].piece == "bb", err)

-- Tier 2 curses -----------------------------------------------------------
m = matchWith("4k3/8/8/8/8/8/8/R3K3 w - - 0 1", {w = {"iron_rust"}})
moved, err = Match.useCard(m, 1, {})
ok("iron rust freezes the rooks", moved and moved.effects.w.frozenType.r == 2, err)
m = matchWith("4k3/8/8/8/8/8/8/2B1K3 w - - 0 1", {w = {"sore_knees"}})
moved, err = Match.useCard(m, 1, {})
ok("sore knees freezes the bishops",
    moved and moved.effects.w.frozenType.b == 2, err)
m = matchWith("4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", {w = {"leaden_feet"}})
moved, err = Match.useCard(m, 1, {})
ok("leaden feet freezes the knights for three turns",
    moved and moved.effects.w.frozenType.n == 3, err)
m = matchWith("4k3/8/8/8/8/8/8/3QK3 w - - 0 1", {w = {"chained_queen"}})
moved, err = Match.useCard(m, 1, {})
ok("chained queen freezes the queen",
    moved and moved.effects.w.frozenType.q == 2, err)
m = matchWith(KINGS, {w = {"short_clock"}})
m.nextDraw = 10
moved, err = Match.useCard(m, 1, {})
ok("short clock pushes the next draw five moves later",
    moved and moved.nextDraw == 15, err)
m = matchWith("4k3/8/8/8/8/8/PPPPPPPP/4K3 w - - 0 1", {w = {"glass_pawns"}})
math.randomseed(7)
moved, err = Match.useCard(m, 1, {})
local pawnsLeft = 0
for sqi = 1, 64 do
    if moved and moved.chess.board[sqi] == "wp" then pawnsLeft = pawnsLeft + 1 end
end
ok("glass pawns loses one pawn", moved and pawnsLeft == 7
    and #moved.lost.w == 1 and moved.lost.w[1].piece == "wp", err)
m = matchWith("4k3/8/8/p7/8/8/8/R3K3 w - - 0 1", {w = {"hunger"}})
moved, err = Match.useCard(m, 1, {})
ok("hunger sets the must-capture flag",
    moved and moved.effects.w.mustCapture == true, err)

-- Tier 3 abilities --------------------------------------------------------
m = matchWith("3QK3/8/8/8/8/8/8/R3k3 w - - 0 1", {w = {"royal_guard"}})
moved, err = Match.useCard(m, 1, {})
ok("royal guard protects queen and rooks and is free",
    moved and moved.effects.w.typeSafe.q == 3
    and moved.effects.w.typeSafe.r == 3 and moved.chess.turn == "w", err)

m = matchWith(KINGS, {w = {"levy"}})
moved, err = Match.useCard(m, 1, {sq("a1"), sq("b1")})
ok("levy puts two pawns on home squares and costs the turn",
    moved and moved.chess.board[sq("a1")] == "wp"
    and moved.chess.board[sq("b1")] == "wp" and moved.chess.turn == "b", err)
m = matchWith(KINGS, {w = {"levy"}})
moved, err = Match.useCard(m, 1, {sq("a1"), sq("a1")})
ok("levy refuses the same square twice", moved == nil and err ~= nil, err)

m = matchWith(KINGS, {w = {"call_guard"}})
moved, err = Match.useCard(m, 1, {sq("a1")})
ok("call guard puts a rook on a home square",
    moved and moved.chess.board[sq("a1")] == "wr", err)

m = matchWith(KINGS, {w = {"queen_call"}})
moved, err = Match.useCard(m, 1, {sq("a1")})
ok("queen call puts a queen on a home square",
    moved and moved.chess.board[sq("a1")] == "wq", err)

m = matchWith(KINGS, {w = {"time_warp"}})
m.nextDraw = 14
moved, err = Match.useCard(m, 1, {})
ok("time warp speeds the draw and adds a draw, free",
    moved and moved.nextDraw == 11 and #moved.queue == 1
    and moved.queue[1] == "w" and moved.chess.turn == "w", err)

m = matchWith("4k3/8/4n3/3b4/8/8/8/4K3 w - - 0 1", {w = {"purge"}})
moved, err = Match.useCard(m, 1, {sq("d5"), sq("e6")})
ok("purge takes an enemy bishop and knight",
    moved and moved.chess.board[sq("d5")] == nil
    and moved.chess.board[sq("e6")] == nil and #moved.lost.b == 2, err)

m = matchWith(KINGS, {w = {"rescue"}})
m.lost.w = {{piece = "wr", sq = sq("a1")}}
moved, err = Match.useCard(m, 1, {sq("a3")})
ok("rescue returns the last lost piece on any empty square",
    moved and moved.chess.board[sq("a3")] == "wr" and #moved.lost.w == 0, err)

m = matchWith("r3k3/8/8/8/8/8/8/4K3 w - - 0 1", {w = {"defect"}})
moved, err = Match.useCard(m, 1, {sq("a8")})
ok("defect turns an enemy rook into your rook",
    moved and moved.chess.board[sq("a8")] == "wr", err)

-- Tier 3 curses -----------------------------------------------------------
m = matchWith("4k3/8/8/8/8/8/8/R3K2R w - - 0 1", {w = {"twin_rust"}})
moved, err = Match.useCard(m, 1, {})
ok("twin rust freezes rooks and bishops",
    moved and moved.effects.w.frozenType.r == 3
    and moved.effects.w.frozenType.b == 3, err)
m = matchWith(KINGS, {w = {"lost_voice"}})
moved, err = Match.useCard(m, 1, {})
ok("lost voice silences the player for three turns",
    moved and moved.effects.w.silence == 3, err)
m = matchWith("4k3/8/8/8/8/8/8/R3K3 w - - 0 1", {w = {"kings_shadow"}})
moved, err = Match.useCard(m, 1, {})
ok("king's shadow freezes the king",
    moved and moved.effects.w.frozenType.k == 3, err)
m = matchWith("4k3/8/8/8/8/8/8/R3K3 w - - 0 1")
m.effects.w.frozenType.k = 3
moves = Match.legalMoves(m)
ok("a frozen king cannot move but rooks still move",
    not pieceMoves(moves, "w", "k") and pieceMoves(moves, "w", "r"))

m = matchWith(KINGS, {w = {"open_vault"}})
moved, err = Match.useCard(m, 1, {})
ok("open vault gives two enemy draws and opens the hand",
    moved and #moved.queue == 2 and moved.queue[1] == "b"
    and moved.queue[2] == "b" and moved.effects.b.openBook == 3, err)

-- Rules that touch several modules ----------------------------------------
m = matchWith(KINGS)
m.effects.w.typeSafe.q = 2
m.effects.w.frozenType.r = 1
m.effects.w.noBishop = true
m.effects.w.mustCapture = true
Match.finishTurn(m, "w", true)
ok("turn end ticks guards and piece locks",
    m.effects.w.typeSafe.q == 1 and m.effects.w.frozenType.r == nil)
ok("turn end clears move curses",
    m.effects.w.noBishop == false and m.effects.w.mustCapture == false)

m = matchWith("4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", {w = {"cleanse"}})
local e = m.effects.w
e.noBishop, e.noRook, e.noQueen, e.mustCapture = true, true, true, true
e.frozenType.n = 3
moved, err = Match.useCard(m, 1, {})
ok("cleanse clears the new locks and keeps the turn",
    moved and not moved.effects.w.noBishop and not moved.effects.w.noRook
    and not moved.effects.w.noQueen and not moved.effects.w.mustCapture
    and next(moved.effects.w.frozenType) == nil
    and moved.chess.turn == "w", err)

m = matchWith(KINGS)
m.effects.w.noQueen = true
m.effects.w.mustCapture = true
m.effects.w.typeSafe.q = 2
m.effects.w.frozenType.n = 3
local text = Match.effectsText(m, "w")
ok("effects text names the new rules",
    text:find("no queen moves", 1, true) ~= nil
    and text:find("must capture", 1, true) ~= nil
    and text:find("guards queen 2", 1, true) ~= nil
    and text:find("knights frozen 3", 1, true) ~= nil, text)

m = matchWith(KINGS)
m.effects.w.typeSafe.q = 2
m.effects.w.frozenType = {r = 2, b = 1}
m.effects.w.noBishop = true
local loaded = Match.fromData(Match.toData(m))
ok("the new effect fields survive a save",
    loaded.effects.w.typeSafe.q == 2 and loaded.effects.w.frozenType.r == 2
    and loaded.effects.w.noBishop == true)

local old = Match.fromData(Match.toData(Match.new({cards = false})))
ok("old saves get the new effect tables", type(old.effects.w.typeSafe) == "table"
    and type(old.effects.w.frozenType) == "table"
    and old.effects.w.mustCapture == false)

-- An active new effect still lets the bot pick a legal move.
m = Match.new({cards = false, fen = "4k3/8/8/8/8/8/8/R3K3 b - - 0 1"})
m.effects.b.frozenType.r = 2
m.effects.w.typeSafe.q = 2
local nextState = Bot.act(m, "b", 1200)
ok("the bot plays a legal move under the new rules", nextState ~= nil)

print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
