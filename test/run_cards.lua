-- Scripted test for the cards, the match state and the bot.
-- Run from the project root:  lua5.1 test/run_cards.lua

package.path = "./?.lua;./?/init.lua;" .. package.path

local Chess = require("src.chess")
local Cards = require("src.cards")
local Match = require("src.match")
local Bot = require("src.bot")
local Openings = require("src.openings")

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
local allKnown = true
for _, id in ipairs(m.pending.cards) do
    if not Cards.byId[id] then allKnown = false end
end
ok("draw cards are known cards", allKnown)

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
ok("crossed wires used", moved ~= nil)
-- black moves, then white may only move the last piece (g1 knight)
moved = Match.playMove(moved, sq("e7"), sq("e5"))
local pawnTry = Match.playMove(moved, sq("e2"), sq("e4"))
local knightTry = Match.playMove(moved, sq("g1"), sq("f3"))
ok("crossed wires blocks other pieces", pawnTry == nil and knightTry ~= nil)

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

-- A draw has 3 different cards at the current tier or lower.
-- The first two cards can be two abilities, two curses, or one of each.
local function offerWithSeed(tier, seed)
    local calls = 0
    return Cards.offer(tier, function(i)
        calls = calls + 1
        return ((seed * 37 + calls * 17) % i) + 1
    end)
end
local distinctOk = true
local kinds = {}
for seed = 1, 200 do
    local ids = offerWithSeed(1, seed)
    local seen, count = {}, 0
    for i = 1, 3 do
        local card = Cards.byId[ids[i]]
        if card and card.tier <= 1 and not seen[ids[i]] then
            seen[ids[i]] = true
            count = count + 1
        end
    end
    if count ~= 3 then distinctOk = false end
    local a, b = Cards.byId[ids[1]], Cards.byId[ids[2]]
    if a and b then kinds[a.type .. "+" .. b.type] = true end
end
ok("a draw has 3 different cards at the tier or lower", distinctOk)
ok("a draw can hold two abilities", kinds["ability+ability"])
ok("a draw can hold two curses", kinds["curse+curse"])
ok("a draw can hold one ability and one curse",
    kinds["ability+curse"] or kinds["curse+ability"])
local offer2 = Cards.offer(2, function(n) return n end)
local tier2Ok = #offer2 == 3
for _, id in ipairs(offer2) do
    local card = Cards.byId[id]
    if not card or card.tier > 2 then tier2Ok = false end
end
ok("a tier 2 offer holds tier 2 cards or lower", tier2Ok)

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
ok("seven Elo levels exist", #Bot.LEVELS == 7)
ok("Elo labels go up", Bot.LEVELS[1].elo < Bot.LEVELS[5].elo)


-- Tier 2 and tier 3 cards ---------------------------------------------------
m = matchWith("4k3/8/8/3q4/8/8/4P3/4K2R w - - 0 1", {w = {"teleport"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2"), sq("e5")})
ok("teleport moves a piece to any empty square", moved and moved.chess.board[sq("e5")] == "wp"
    and moved.chess.board[sq("e2")] == nil)

m = matchWith("4k3/3q4/8/8/8/8/4R3/4K3 w - - 0 1", {w = {"freeze"}, b = {}})
moved = Match.useCard(m, 1, {sq("d7")})
ok("freeze stops the queen moving", moved and moved.effects.b.frozen[sq("d7")] == 3)

m = matchWith("4k3/8/8/8/8/8/4R3/4K3 w - - 0 1", {w = {"shield"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2")})
ok("shield protects a piece", moved and moved.effects.w.shielded[sq("e2")] ~= nil)

m = matchWith("3qk3/8/8/8/8/8/8/4K3 w - - 0 1", {w = {"escape"}, b = {}})
moved = Match.useCard(m, 1, {sq("d4")})
ok("escape moves the king", moved and moved.chess.board[sq("d4")] == "wk"
    and moved.chess.board[sq("e1")] == nil)

m = matchWith("4k3/8/8/8/8/8/8/4K2R w - - 0 1", {w = {"bunker"}, b = {}})
moved = Match.useCard(m, 1, {})
ok("bunker protects the king on the enemy turn", moved and moved.effects.w.kingSafe > 0)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"pocket"}, b = {}})
m.lost.w = {{piece = "wn", sq = sq("d5")}}
moved = Match.useCard(m, 1, {sq("a3")})
ok("pocket drops a lost piece", moved and moved.chess.board[sq("a3")] == "wn")

m = matchWith("4k3/8/8/8/8/8/2p1P3/4K3 w - - 0 1", {w = {"double_step"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e2"), sq("e4"), sq("e5")})
ok("double step moves twice", moved and moved.chess.board[sq("e5")] == "wp", err)
m = matchWith("4k3/8/8/8/4p3/8/4P3/4K3 w - - 0 1", {w = {"double_step"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e2"), sq("e3"), sq("e4")})
ok("double step second move cannot capture", moved == nil and err ~= nil, err)

m = matchWith("4k3/8/8/3p4/4P3/8/8/4K3 b - - 0 1", {w = {"rewind"}, b = {}})
local setupOk = Match.playMove(m, sq("d5"), sq("d4")) ~= nil
ok("rewind setup plays a black move", setupOk)

m = matchWith("4k3/8/8/8/2pP4/8/8/4K3 w - - 0 1", {w = {"rewind"}, b = {}})
-- black just captured on d4 with c5xd4 style: craft lastMove by hand
m.lastMove = {from = sq("c5"), to = sq("d4"), piece = "bp", capture = "wp", colour = "b"}
m.chess.board[sq("d4")] = "bp"
m.chess.board[sq("c5")] = nil
m.lost.w = {{piece = "wp", sq = sq("d4")}}
moved, err = Match.useCard(m, 1, {})
ok("rewind undoes the enemy capture", moved and moved.chess.board[sq("d4")] == "wp"
    and moved.chess.board[sq("c5")] == "bp", err)

m = matchWith("4k3/8/8/3p4/8/8/8/4K3 w - - 0 1", {w = {"bribe"}, b = {}})
moved = Match.useCard(m, 1, {sq("d5")})
ok("bribe turns a pawn yours", moved and moved.chess.board[sq("d5")] == "wp")

m = matchWith("4k3/8/8/8/8/8/8/4K2R w - - 0 1", {w = {"summon"}, b = {}})
moved = Match.useCard(m, 1, {sq("a2")})
ok("summon puts a knight on your ranks", moved and moved.chess.board[sq("a2")] == "wn")

m = matchWith("4k3/8/8/3q4/8/8/4P3/4K3 w - - 0 1", {w = {"demolish"}, b = {}})
moved = Match.useCard(m, 1, {sq("d5")})
ok("demolish removes a piece and a pawn", moved and moved.chess.board[sq("d5")] == nil
    and moved.chess.board[sq("e2")] == nil)

m = matchWith("4k3/8/4P3/8/8/8/8/4K3 w - - 0 1", {w = {"promote"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e6")})
ok("promote makes a queen", moved and moved.chess.board[sq("e6")] == "wq", err)

m = matchWith("4k3/8/8/8/8/8/4R3/4K3 w - - 0 1", {w = {"twin"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2"), sq("e3")})
ok("twin copies a piece next to it", moved and moved.chess.board[sq("e3")] == "wr")

m = matchWith("4k3/8/8/8/8/8/4R3/4K3 w - - 0 1", {w = {"bait"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2")})
ok("bait swaps king and piece", moved and moved.chess.board[sq("e2")] == "wk"
    and moved.chess.board[sq("e1")] == "wr")

m = matchWith("4k3/8/8/4r3/8/8/8/4K2R w - - 0 1", {w = {"spy"}, b = {}})
moved = Match.useCard(m, 1, {sq("e5")})
ok("spy is a free action and arms the rook", moved and moved.chess.turn == "w" and moved.effects.w.spy == sq("e5"))
local moved2, spyErr = Match.playMove(moved, sq("e5"), sq("e3"))
ok("spy move plays the enemy rook", moved2 and moved2.chess.board[sq("e3")] == "br" and moved2.effects.w.spy == nil, spyErr)
ok("spy move passes the turn", moved2 and moved2.chess.turn == "b")

m = matchWith("4k3/8/8/8/3P4/8/8/4K3 w - - 0 1", {w = {"bleed"}, b = {}})
moved = Match.useCard(m, 1, {})
ok("bleed removes a pawn", moved and moved.chess.board[sq("d4")] == nil)

m = matchWith("r3k3/8/8/8/8/8/8/4K2R w - - 0 1", {w = {"rust"}, b = {"rust"}})
m.chess.turn = "b"
local m2 = Match.copy(m); m2.hands.b = {"rust"}
moved, err = Match.useCard(m2, 1, {})
ok("rust freezes a rook", moved and moved.effects.b.frozen[sq("a8")] ~= nil, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"copycat"}, b = {}})
m.lastCard = "silence"; m.lastCardBy = "b"
moved = Match.useCard(m, 1, {})
ok("copycat copies the enemy card", moved and moved.chess.turn == "w")

-- Save and load -------------------------------------------------------------
m = matchWith(Chess.START_FEN, {w = {"swap"}, b = {}})
m = Match.playMove(m, sq("e2"), sq("e4"))
local data = Match.toData(m)
local loaded, lerr = Match.fromData(data)
ok("save and load keeps the board", loaded and loaded.chess.board[sq("e4")] == "wp"
    and loaded.chess.turn == "b", lerr)

-- Bot card use --------------------------------------------------------------
m = matchWith("4k3/4p3/8/3Q4/8/8/8/4K3 b - - 0 1", {w = {}, b = {"demolish"}})
math.randomseed(7)
local afterBot = Bot.tryUseCard(m, "b", 1600)
ok("bot uses demolish to win material", afterBot and afterBot.chess.board[sq("d5")] == nil)

-- A curse hurts the bot, so it keeps the curse and plays a move.
m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1",
    {w = {}, b = {"skip"}})
math.randomseed(11)
local actState, actKind = Bot.act(m, "b", 1600)
ok("bot does not play a curse", actState ~= nil and actKind == "move"
    and actState.lastCard == nil, actKind)
ok("bot try-use keeps a curse in the hand",
    Bot.tryUseCard(m, "b", 1600) == nil)

-- A free card that adds a piece is worth using before the move.
m = matchWith("4k3/8/8/8/8/8/8/4K3 w - - 0 1", {w = {"revive"}, b = {}})
m.lost.w = {{piece = "wq", sq = sq("d5")}}
math.randomseed(7)
afterBot = Bot.tryUseCard(m, "w", 1600)
local revived = afterBot ~= nil
if revived then
    revived = false
    for s = 1, 64 do
        if afterBot.chess.board[s] == "wq" and Chess.fileOf(s) == Chess.fileOf(sq("d5")) then
            revived = true
        end
    end
end
ok("bot uses a free revive to bring back a queen", revived)

-- A card that costs the turn is not used when a move is better.
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"shield"}, b = {}})
math.randomseed(7)
actState, actKind = Bot.act(m, "w", 1200)
ok("bot plays a move when the card costs the turn", actState ~= nil
    and actKind == "move" and #actState.hands.w == 1, actKind)

-- Bot uses a card that stops a king capture, not only a card that adds material.
m = matchWith("r6k/8/8/8/8/8/r7/KN6 w - - 0 1", {w = {"bunker"}, b = {}})
math.randomseed(7)
actState, actKind = Bot.act(m, "w", 1200)
ok("bot uses bunker when every move loses the king",
    actState ~= nil and actKind == "card" and actState.lastCard == "bunker",
    tostring(actKind) .. ":" .. tostring(actState and actState.lastCard))

m = matchWith("r6k/8/8/8/8/8/r7/KN6 w - - 0 1", {w = {"freeze"}, b = {}})
math.randomseed(7)
actState, actKind = Bot.act(m, "w", 1200)
ok("bot uses freeze on the rook that attacks its king",
    actState ~= nil and actKind == "card" and actState.lastCard == "freeze"
    and actState.effects.b.frozen[sq("a2")] ~= nil,
    tostring(actKind) .. ":" .. tostring(actState and actState.lastCard))

m = matchWith("r6k/8/8/8/8/8/r7/KN6 w - - 0 1", {w = {"open_book"}, b = {}})
math.randomseed(7)
actState, actKind = Bot.act(m, "w", 1200)
ok("bot never plays a curse, even when all moves lose",
    actState ~= nil and actKind == "move" and actState.lastCard == nil,
    tostring(actKind) .. ":" .. tostring(actState and actState.lastCard))

-- The move search, card search and draft share one card-aware score.
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"fortify"}, b = {}})
moved = Match.useCard(m, 1, {})
ok("the match score uses card effects", moved ~= nil
    and Bot.scoreMatch(moved, "w") ==
        Bot.evaluate(moved.chess, "w", moved.effects, moved.hands)
    and Bot.scoreMatch(moved, "w") > Bot.evaluate(moved.chess, "w"),
    moved and Bot.scoreMatch(moved, "w") .. " vs "
        .. Bot.evaluate(moved.chess, "w"))
ok("the search leaf includes card effects", moved ~= nil
    and Bot.search(moved.chess, "w", 0, -math.huge, math.huge, 0,
        moved.effects, moved.hands) > Bot.evaluate(moved.chess, "w"))

-- A free card that saves the king is used before the move.
m = matchWith("r6k/8/8/8/8/8/r7/KN6 w - - 0 1", {w = {"fortify"}, b = {}})
math.randomseed(7)
actState, actKind = Bot.act(m, "w", 1200)
ok("bot uses a free fortify to stop a king capture",
    actState ~= nil and actKind == "card" and actState.lastCard == "fortify",
    tostring(actKind) .. ":" .. tostring(actState and actState.lastCard))

-- Trade must find a legal equal-value pair even when the enemy has many
-- pieces worth more than the only pawn that can make the trade.
m = matchWith("r1bq3r/8/8/8/8/1Pk5/Pp6/KP6 w - - 0 1", {w = {"trade"}, b = {}})
math.randomseed(7)
actState, actKind = Bot.act(m, "w", 1200)
ok("bot trades a pawn for the pawn that threatens its king",
    actState ~= nil and actKind == "card" and actState.lastCard == "trade"
    and actState.chess.board[sq("b2")] == nil,
    tostring(actKind) .. ":" .. tostring(actState and actState.lastCard))

-- The draft picks an ability before a curse.
m = Match.new()
m.pending = {colour = "w", cards = {"anchored", "silence", "skip"}}
math.randomseed(7)
ok("bot keeps an ability over a curse in the draft",
    Bot.chooseDraft(m, 1200) == 2, Bot.chooseDraft(m, 1200))


-- Regression tests --------------------------------------------------------
-- Bunker blocks a king capture on the next enemy turn.
m = matchWith("4k3/8/8/8/8/8/4q3/4K2R w - - 0 1", {w = {"bunker"}, b = {}})
moved = Match.useCard(m, 1, {})
local kingSafeOk = true
for _, mv in ipairs(Match.legalMoves(moved)) do
    if mv.to == sq("e1") and mv.capture == "wk" then kingSafeOk = false end
end
ok("bunker blocks the king capture", kingSafeOk and moved.effects.w.kingSafe > 0)

-- Open Book is on for the enemy turn.
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"open_book"}, b = {}})
moved = Match.useCard(m, 1, {})
ok("open book is visible on the enemy turn", moved and moved.effects.w.openBook > 0)

-- Peek opens the other hand for three turns and keeps the turn.
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"peek"}, b = {"swap"}})
moved, err = Match.useCard(m, 1, {})
ok("peek opens the bot hand", moved and moved.effects.b.openBook == 3, err)
ok("peek keeps your own hand closed", moved and moved.effects.w.openBook == 0)
ok("peek is a free action", moved and moved.chess.turn == "w")
ok("effect text lists an open hand",
    moved and Match.effectsText(moved, "b") == "hand open 3",
    moved and Match.effectsText(moved, "b"))
ok("effect text is empty with no effects",
    moved and Match.effectsText(moved, "w") == "",
    moved and Match.effectsText(moved, "w"))

m = matchWith("4k3/8/8/4r3/8/8/8/4K3 w - - 0 1", {w = {"freeze"}, b = {}})
moved = Match.useCard(m, 1, {sq("e5")})
ok("effect text lists a frozen piece",
    moved and Match.effectsText(moved, "b") == "frozen e5 3",
    moved and Match.effectsText(moved, "b"))

m = matchWith("4k3/8/8/8/8/8/4R3/4K3 w - - 0 1", {w = {"shield"}, b = {}})
moved = Match.useCard(m, 1, {sq("e2")})
ok("effect text lists a shielded piece",
    moved and Match.effectsText(moved, "w") == "shield e2 2",
    moved and Match.effectsText(moved, "w"))

-- Rewind after en passant restores both pawns.
m = matchWith("4k3/8/8/8/8/8/8/4K3 b - - 0 1", {w = {}, b = {"rewind"}})
m.chess.board[sq("d6")] = "wp"
m.lastMove = {from = sq("e5"), to = sq("d6"), piece = "wp", capture = "bp", colour = "w", flag = "ep"}
m.lost.b = {{piece = "bp", sq = sq("d5")}}
moved, err = Match.useCard(m, 1, {})
ok("rewind undoes en passant", moved and moved.chess.board[sq("e5")] == "wp"
    and moved.chess.board[sq("d5")] == "bp" and moved.chess.board[sq("d6")] == nil, err)

-- Rewind after castling puts the rook back.
m = matchWith("4k3/8/8/8/8/8/8/5RK1 b - - 0 1", {w = {}, b = {"rewind"}})
m.lastMove = {from = sq("e1"), to = sq("g1"), piece = "wk", colour = "w", flag = "castle"}
moved, err = Match.useCard(m, 1, {})
ok("rewind undoes castling", moved and moved.chess.board[sq("e1")] == "wk"
    and moved.chess.board[sq("h1")] == "wr" and moved.chess.board[sq("g1")] == nil, err)

-- Tax loses the used Tax card plus one other card, from any hand slot.
for seed = 1, 8 do
    for index = 1, 3 do
        local hand = {"swap", "trade"}
        table.insert(hand, index, "tax")
        m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = hand, b = {}})
        math.randomseed(seed)
        moved = Match.useCard(m, index, {})
        local left = moved and moved.hands.w or {}
        ok("tax removes the Tax card and one other (index " .. index
            .. ", seed " .. seed .. ")",
            moved and #left == 1 and left[1] ~= "tax", left[1])
    end
end

-- Crossed Wires refuses when the last moved piece was captured.
m = matchWith("4k3/8/8/4n3/8/8/8/4K3 w - - 0 1", {w = {"crossed_wires"}, b = {}})
m.lastMoved.w = sq("e5")
moved, err = Match.useCard(m, 1, {})
ok("crossed wires refuses an enemy piece on the last square",
    moved == nil and err ~= nil, err)
m = matchWith("4k3/8/3n4/8/4R3/8/8/4K3 b - - 0 1", {w = {}, b = {}})
m.lastMoved.w = sq("e4")
moved, err = Match.playMove(m, sq("d6"), sq("e4"))
ok("a capture clears the last moved square of the taken side",
    moved and moved.lastMoved.w == nil and #moved.lost.w == 1, err)

-- En passant records the square of the taken pawn, and Rewind clears it.
m = matchWith("4k3/3p4/8/4P3/8/8/8/4K3 w - - 0 1", {w = {}, b = {"rewind"}})
m.chess.turn = "b"
m = Match.playMove(m, sq("d7"), sq("d5"))
m = Match.playMove(m, sq("e5"), sq("d6"))
ok("en passant records the pawn square", m ~= nil and #m.lost.b == 1
    and m.lost.b[1].piece == "bp" and m.lost.b[1].sq == sq("d5"),
    m and m.lost.b[1] and Chess.squareName(m.lost.b[1].sq))
moved, err = Match.useCard(m, 1, {})
ok("rewind after en passant clears the lost list",
    moved and moved.chess.board[sq("d5")] == "bp"
    and moved.chess.board[sq("e5")] == "wp"
    and moved.chess.board[sq("d6")] == nil and #moved.lost.b == 0, err)

-- A Spy move that takes the mover's own piece records it in the mover's list.
m = matchWith("4k3/8/8/4r3/4P3/8/8/4K3 w - - 0 1", {w = {"spy"}, b = {}})
moved = Match.useCard(m, 1, {sq("e5")})
moved = Match.playMove(moved, sq("e5"), sq("e4"))
ok("spy capture goes to the mover's lost list",
    moved and #moved.lost.w == 1 and moved.lost.w[1].piece == "wp"
    and #moved.lost.b == 0)
m = matchWith("k7/8/8/4r3/4K3/8/8/8 w - - 0 1", {w = {"spy"}, b = {}})
moved = Match.useCard(m, 1, {sq("e5")})
local spyBad, spyWhy = Match.playMove(moved, sq("e5"), sq("e4"))
ok("spy cannot take the mover's own king", spyBad == nil and spyWhy ~= nil, spyWhy)

-- Card moves promote a pawn on its far rank.
m = matchWith("k7/8/4P3/8/8/8/8/4K3 w - - 0 1", {w = {"double_step"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e6"), sq("e7"), sq("e8")})
ok("double step promotes on the last rank",
    moved and moved.chess.board[sq("e8")] == "wq", err)
m = matchWith("7k/3P4/8/8/8/8/3p4/7K w - - 0 1", {w = {"mirror"}, b = {}})
m.lastMove = {from = sq("d2"), to = sq("d1"), piece = "bp",
    colour = "b", promo = "q"}
moved, err = Match.useCard(m, 1, {})
ok("mirror promotes on the last rank",
    moved and moved.chess.board[sq("d8")] == "wq", err)
m = matchWith("7k/4P3/8/8/8/8/8/7K w - - 0 1", {w = {"push"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e7"), sq("e8")})
ok("push promotes on the last rank",
    moved and moved.chess.board[sq("e8")] == "wq", err)
m = matchWith("7k/8/4P3/8/8/8/8/7K w - - 0 1", {w = {"rally"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e6"), sq("e8")})
ok("rally promotes on the last rank",
    moved and moved.chess.board[sq("e8")] == "wq", err)

-- A card clears en passant and stale castling rights.
m = matchWith("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", {w = {"cleanse"}, b = {}})
moved, err = Match.useCard(m, 1, {})
ok("a card clears the en passant square", moved and moved.chess.ep == nil, err)
m = matchWith("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1", {w = {"bait"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("a1")})
ok("a card that moves the king clears castling rights",
    moved and not moved.chess.castling.wk and not moved.chess.castling.wq, err)

-- A side with no legal move can pass, and the pass ticks its timers.
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"stasis"}, b = {}})
moved = Match.useCard(m, 1, {})
ok("stasis leaves the enemy with no legal move",
    moved and #Match.legalMoves(moved) == 0)
ok("the bot has nothing to do under stasis", moved and Bot.act(moved, "b", 1200) == nil)
local passed, passErr = Match.passTurn(moved)
ok("a side with no legal move can pass",
    passed and passed.chess.turn == "w", passErr)
ok("the pass ticks the stasis timer",
    passed and passed.effects.b.frozen[sq("e8")] == 1,
    passed and passed.effects.b.frozen[sq("e8")])
local afterWhite = Match.playMove(passed, sq("e2"), sq("e4"))
ok("the frozen side still has no move one turn later",
    afterWhite and #Match.legalMoves(afterWhite) == 0)
local passed2, passErr2 = Match.passTurn(afterWhite)
ok("a second pass ends the freeze",
    passed2 and next(passed2.effects.b.frozen) == nil, passErr2)
local afterWhite2 = Match.playMove(passed2, sq("e4"), sq("e5"))
ok("the frozen side can move again",
    afterWhite2 and #Match.legalMoves(afterWhite2) > 0)
m = matchWith("4k3/8/8/8/8/8/8/4K3 w - - 0 1", {w = {}, b = {}})
m.effects.w.pawnOnly = true
ok("a curse with no legal move leaves zero moves", #Match.legalMoves(m) == 0)
local freePass, freeErr = Match.passTurn(m)
ok("the pass clears the move curse",
    freePass and freePass.chess.turn == "b"
    and freePass.effects.w.pawnOnly == false, freeErr)
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {}, b = {}})
ok("there is no pass while a legal move exists", Match.passTurn(m) == nil)

-- Spy clears when the enemy moves the spied piece.
m = matchWith("4k3/8/8/4r3/8/8/8/4K2R w - - 0 1", {w = {"spy"}, b = {}})
moved = Match.useCard(m, 1, {sq("e5")})
moved = Match.playMove(moved, sq("e5"), sq("a5"))
ok("spy clears when the enemy moves the piece", moved and moved.effects.w.spy == nil)

-- Openings and better moves ------------------------------------------------
local bookOk, bookBad = Openings.validate()
ok("every opening line is legal", bookOk, bookBad and bookBad[1])
ok("the opening book has many positions", Openings.size() > 300, Openings.size())

local function replyTo(moveText, elo, seeds)
    local seen, allBook = {}, true
    for seed = 1, seeds do
        math.randomseed(seed)
        local s = Chess.fromMoves({moveText})
        local mv = Bot.chooseMove(s, "b", Chess.moves(s), elo)
        local name = mv and (Chess.squareName(mv.from) .. Chess.squareName(mv.to))
        seen[name] = true
    end
    return seen
end

local e4Replies = replyTo("e2e4", 1200, 24)
local goodE4 = {e7e5 = true, c7c5 = true, e7e6 = true, c7c6 = true,
    g8f6 = true, d7d6 = true, d7d5 = true, g7g6 = true}
local e4Ok, e4List = true, {}
for name in pairs(e4Replies) do
    e4List[#e4List + 1] = tostring(name)
    if not goodE4[name] then e4Ok = false end
end
ok("answers 1.e4 with real openings", e4Ok, table.concat(e4List, ","))

local d4Replies = replyTo("d2d4", 1200, 24)
local goodD4 = {d7d5 = true, g8f6 = true, e7e6 = true, c7c6 = true,
    g7g6 = true, f7f5 = true, c7c5 = true}
local d4Ok, d4List = true, {}
for name in pairs(d4Replies) do
    d4List[#d4List + 1] = tostring(name)
    if not goodD4[name] then d4Ok = false end
end
ok("answers 1.d4 with real openings", d4Ok, table.concat(d4List, ","))

local startBoard = Chess.new()
math.randomseed(3)
local openingMove = Bot.chooseMove(startBoard, "w", Chess.moves(startBoard), 1200)
local openingName = openingMove and
    (Chess.squareName(openingMove.from) .. Chess.squareName(openingMove.to))
local goodWhite = {e2e4 = true, d2d4 = true, g1f3 = true, c2c4 = true}
ok("the bot opens with a real first move", goodWhite[openingName], openingName)

-- A hanging queen is taken even at the weakest level.
local tactic = Chess.fromMoves({"e2e4", "e7e5", "g1f3", "b8c6", "f1c4",
    "f8c5", "d2d3", "d7d6", "c1g5", "d8e7"})
math.randomseed(1)
local tacticMove = Bot.chooseMove(tactic, "w", Chess.moves(tactic), 600)
ok("the weakest bot takes a hanging queen", tacticMove
    and Chess.squareName(tacticMove.from) == "g5"
    and Chess.squareName(tacticMove.to) == "e7",
    tacticMove and (Chess.squareName(tacticMove.from) .. Chess.squareName(tacticMove.to)))

-- The bot does not give up a book move to teleport a piece on move 1.
m = matchWith("rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq - 0 1",
    {w = {}, b = {"teleport"}})
math.randomseed(3)
actState, actKind = Bot.act(m, "b", 1200)
ok("the bot keeps its move on move 1 with a card", actState ~= nil
    and actKind == "move" and actState.lastCard == nil, actKind)
ok("the bot does not teleport on move 1", actState ~= nil
    and actState.chess.board[sq("d8")] == "bq"
    and actState.chess.board[sq("d2")] == nil)

-- A match state keeps no undo snapshots.
m = Match.new({cards = false})
ok("a match state keeps no undo stack", m.prior == nil and m.history == nil)

-- Stockfish-style evaluation and search --------------------------------

-- Rook on the 7th rank scores higher than the same rook on the 1st rank.
local rook7 = Chess.fromFen("4k3/R7/8/8/8/8/8/4K3 w - - 0 1")
local rook1 = Chess.fromFen("4k3/8/8/8/8/8/8/R3K3 w - - 0 1")
ok("a rook on the 7th rank gets a bonus",
    Bot.evaluate(rook7, "w") > Bot.evaluate(rook1, "w"),
    Bot.evaluate(rook7, "w") .. " vs " .. Bot.evaluate(rook1, "w"))

-- Two joined pawns score higher than one pawn plus its material value.
local linked = Chess.fromFen("4k3/8/8/8/8/8/PP6/4K3 w - - 0 1")
local lone = Chess.fromFen("4k3/8/8/8/8/8/P7/4K3 w - - 0 1")
ok("connected pawns get a bonus",
    Bot.evaluate(linked, "w") - Bot.evaluate(lone, "w") > 120,
    Bot.evaluate(linked, "w") - Bot.evaluate(lone, "w"))

-- The search returns a draw score after the game move limit.
local drawBoard = Chess.fromFen("4k3/8/8/8/8/8/8/R3K3 w - - 0 201")
ok("the search sees the move-limit draw",
    Bot.search(drawBoard, "w", 2, -math.huge, math.huge, 0) == 0)

-- The new pruning does not stop the bot from taking a loose rook.
local loose = Chess.fromFen("r3k3/8/8/8/8/8/8/R3K3 w - - 0 1")
math.randomseed(1)
local looseMove = Bot.chooseMove(loose, "w", Chess.moves(loose), 600)
ok("the bot takes a loose rook with the new search", looseMove
    and Chess.squareName(looseMove.from) == "a1"
    and Chess.squareName(looseMove.to) == "a8",
    looseMove and (Chess.squareName(looseMove.from) .. Chess.squareName(looseMove.to)))

-- Regression: at a shallow quiescence the bot once picked 9.Ke2 and gave
-- back a winning knight. 9.c2c3 wins the bishop on b4 or saves the knight.
Bot.QDEPTH = 1
local tactic2 = Chess.fromMoves({"e2e4", "e7e5", "g1f3", "b8c6", "d2d4",
    "e5d4", "f3d4", "g8f6", "d4c6", "b7c6", "b1c3", "d7d5", "e4e5",
    "f6e4", "c3e4", "f8b4"})
local fastMove = Bot.chooseMove(tactic2, "w", Chess.moves(tactic2),
    {depth = 2, choices = 1, window = 0})
Bot.QDEPTH = 4
ok("the bot saves the knight and attacks the bishop", fastMove
    and Chess.squareName(fastMove.from) == "c2"
    and Chess.squareName(fastMove.to) == "c3",
    fastMove and (Chess.squareName(fastMove.from) .. Chess.squareName(fastMove.to)))

-- A queen sacrifice is found: the bot takes f7 with h5f7.
local scholar = Chess.fromFen("r1bqkbnr/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4")
math.randomseed(1)
local scholarMove = Bot.chooseMove(scholar, "w", Chess.moves(scholar), 1200)
ok("the bot finds the scholar's mate queen sacrifice", scholarMove
    and Chess.squareName(scholarMove.from) == "h5"
    and Chess.squareName(scholarMove.to) == "f7",
    scholarMove and (Chess.squareName(scholarMove.from)
        .. Chess.squareName(scholarMove.to)))

-- Merged bot regressions ----------------------------------------------------
-- The old bot saved the knight with c2c3 at depth 4. The new bot once played
-- c1d2 because of an untrained king-safety weight.
local savedDepthFor = Bot.depthFor
Bot.depthFor = function() return 4 end
local knightSave = Bot.chooseMove(tactic2, "w", Chess.moves(tactic2),
    {depth = 4, choices = 1, window = 0})
Bot.depthFor = savedDepthFor
ok("the merged bot saves the knight at depth 4", knightSave
    and Chess.squareName(knightSave.from) == "c2"
    and Chess.squareName(knightSave.to) == "c3",
    knightSave and (Chess.squareName(knightSave.from)
        .. Chess.squareName(knightSave.to)))

-- A curse must never beat an ability in a draw, even when the board score
-- is far below zero. The old check used a fixed -1000 curse score.
m = matchWith("7k/8/8/8/8/8/r7/K7 w - - 0 1", {w = {}, b = {}})
m.pending = {colour = "w", cards = {"anchored", "silence", "skip"}}
math.randomseed(7)
ok("the bot drafts an ability over a curse on a lost board",
    Bot.chooseDraft(m, 1200) == 2, Bot.chooseDraft(m, 1200))

-- Open hand and the bot -----------------------------------------------------
-- The bot knows its own hand cards. It knows the other hand cards only while
-- the open-hand timer runs on that hand.
local handBoard = Chess.fromFen("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")
local plainFx = {w = {}, b = {}}
ok("a known ability hand has a positive value",
    Bot.handValue({"peek"}) > 0, Bot.handValue({"peek"}))
ok("a known curse hand has a negative value",
    Bot.handValue({"anchored"}) < 0, Bot.handValue({"anchored"}))
ok("the bot scores its own abilities above its own curses",
    Bot.evaluate(handBoard, "w", plainFx, {w = {"peek", "peek"}, b = {}})
        > Bot.evaluate(handBoard, "w", plainFx,
            {w = {"anchored", "anchored"}, b = {}}))
ok("a closed enemy hand uses the average card value",
    Bot.evaluate(handBoard, "w", plainFx, {w = {}, b = {"anchored", "anchored"}})
        == Bot.evaluate(handBoard, "w", plainFx,
            {w = {}, b = {"peek", "peek"}}))
local openFx = {w = {}, b = {openBook = 3}}
local curseHands = {w = {}, b = {"anchored", "anchored"}}
ok("an open enemy hand uses the real cards",
    Bot.evaluate(handBoard, "w", openFx, curseHands)
        > Bot.evaluate(handBoard, "w", plainFx, curseHands))
ok("the search uses the open enemy hand",
    Bot.search(handBoard, "w", 1, -math.huge, math.huge, 0, openFx, curseHands)
        > Bot.search(handBoard, "w", 1, -math.huge, math.huge, 0,
            plainFx, curseHands))

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
    {w = {"anchored", "anchored"}, b = {}})
local closedScore = Bot.scoreMatch(m, "b")
m.effects.w.openBook = 3
local peekScore = Bot.scoreMatch(m, "b")
ok("the bot uses the player hand after its Peek", peekScore > closedScore,
    closedScore .. " vs " .. peekScore)

print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
