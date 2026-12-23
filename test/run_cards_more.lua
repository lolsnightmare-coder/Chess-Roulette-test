-- Tests for the second card pack. Every card gets one test of its effect.
-- Run from the project root:  lua5.1 test/run_cards_more.lua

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

-- Cards are registered and the codex count is right.
local counts = {ability = {0, 0, 0}, curse = {0, 0, 0}}
for _, card in ipairs(Cards.all) do
    counts[card.type][card.tier] = counts[card.type][card.tier] + 1
end
ok("the codex has at least 93 cards", #Cards.all >= 93, #Cards.all)
local newIds = {"push", "swap_own", "burn", "reveal", "knight_hop",
    "pawn_guard", "rally", "retreat", "cleanse", "eject", "knight_bound",
    "second_thoughts", "overworked", "wither", "exposed", "tight_collar",
    "ward", "mirror", "switcheroo", "barricade", "conscript", "convert",
    "bolt", "royal_push", "clogged", "tremble", "glass_king", "winded",
    "locked_hand", "cursed_ground", "blackout", "mass_recall", "crown_swap",
    "stasis", "plunder", "ascend", "collapse", "greed", "lockout",
    "stone_king"}
local allThere = true
for _, id in ipairs(newIds) do
    local card = Cards.byId[id]
    if not card or not card.apply or not card.desc or not card.tier then
        allThere = false
    end
end
ok("all 40 new cards are ready", allThere)
ok("the new pack has 10 tier 1 abilities",
    counts.ability[1] >= 10, counts.ability[1])
ok("the codex has at least 10 tier 1 curses",
    counts.curse[1] >= 10, counts.curse[1])

-- Tier 1 abilities ----------------------------------------------------------
local m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"push"}, b = {}})
local moved, err = Match.useCard(m, 1, {sq("e2"), sq("e3")})
ok("push moves a pawn one square", moved and moved.chess.board[sq("e3")] == "wp", err)
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"push"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e2"), sq("e4")})
ok("push refuses a two-square jump", moved == nil and err ~= nil, err)

m = matchWith("4k3/8/8/8/8/8/8/R3K2R w - - 0 1", {w = {"swap_own"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("a1"), sq("h1")})
ok("switch swaps two own pieces", moved and moved.chess.board[sq("a1")] == "wr"
    and moved.chess.board[sq("h1")] == "wr" and moved.chess.board[sq("e1")] == "wk", err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
    {w = {"burn"}, b = {"shield", "swap"}})
math.randomseed(3)
moved, err = Match.useCard(m, 1, {})
ok("burn removes one enemy card and keeps the turn",
    moved and #moved.hands.b == 1 and moved.chess.turn == "w", err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
    {w = {"reveal"}, b = {"silence"}})
math.randomseed(3)
moved, err = Match.useCard(m, 1, {})
ok("reveal shows an enemy card for three turns",
    moved and moved.effects.b.reveal and moved.effects.b.reveal.id == "silence"
    and moved.effects.b.reveal.turns == 3, err)
ok("reveal shows in the effect text",
    moved and Match.effectsText(moved, "b"):find("shows Silence") ~= nil,
    moved and Match.effectsText(moved, "b"))

m = matchWith("4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", {w = {"knight_hop"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("b1"), sq("d5")})
ok("hop moves a knight to any empty square",
    moved and moved.chess.board[sq("d5")] == "wn"
    and moved.chess.board[sq("b1")] == nil, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"pawn_guard"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e2")})
ok("pawn guard shields the pawn and keeps the turn",
    moved and moved.effects.w.shielded[sq("e2")] == 3
    and moved.chess.turn == "w", err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"rally"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e2"), sq("e4")})
ok("rally moves a pawn two squares", moved and moved.chess.board[sq("e4")] == "wp", err)
m = matchWith("4k3/8/8/8/8/4q3/4P3/4K3 w - - 0 1", {w = {"rally"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e2"), sq("e4")})
ok("rally refuses a blocked path", moved == nil, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K2R w - - 0 1", {w = {"retreat"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("h1"), sq("a2")})
ok("retreat moves a piece to a home square",
    moved and moved.chess.board[sq("a2")] == "wr"
    and moved.chess.board[sq("h1")] == nil, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"cleanse"}, b = {}})
m.effects.w.pawnOnly = true
m.effects.w.narrow = 2
m.effects.w.pawnTurns = 2
moved, err = Match.useCard(m, 1, {})
ok("cleanse clears move curses",
    moved and moved.effects.w.pawnOnly == false and moved.effects.w.narrow == 0
    and moved.effects.w.pawnTurns == 0, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"eject"}, b = {}})
m.lost.w = {{piece = "wr", sq = sq("h1")}}
moved, err = Match.useCard(m, 1, {sq("a2")})
ok("eject trades a pawn for the lost piece",
    moved and moved.chess.board[sq("a2")] == "wr"
    and moved.chess.board[sq("e2")] == nil and #moved.lost.w == 1
    and moved.lost.w[1].piece == "wp" and moved.lost.w[1].sq == sq("e2"), err)
ok("eject does not leave the restored piece in the lost list",
    moved and moved.lost.w[1].piece ~= "wr")

-- Tier 1 curses -------------------------------------------------------------
local function onlyKind(moved, colour, kind)
    for _, mv in ipairs(Match.legalMoves(moved)) do
        if Chess.typeOf(mv.piece) ~= kind then return false end
    end
    return true
end

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"knight_bound"}})
moved, err = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
ok("knight bound allows knight moves only", moved and onlyKind(moved, "b", "n"), err)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"second_thoughts"}})
moved, err = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
ok("second thoughts allows king moves only", moved and onlyKind(moved, "b", "k"), err)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"overworked"}})
moved, err = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
local pawnOk = true
for _, mv in ipairs(Match.legalMoves(moved)) do
    if Chess.typeOf(mv.piece) == "p" then pawnOk = false end
end
ok("overworked blocks pawn moves", moved and pawnOk, err)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"wither"}})
math.randomseed(5)
moved, err = Match.useCard(m, 1, {})
local frozenPawn = 0
for s, turns in pairs(moved and moved.effects.b.frozen or {}) do
    if moved.chess.board[s]:sub(2) == "p" and turns >= 1 then
        frozenPawn = frozenPawn + 1
    end
end
ok("wither freezes one pawn", moved and frozenPawn == 1, err)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"exposed"}})
moved, err = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
moved = Match.playMove(moved, sq("e7"), sq("e5"))
ok("exposed opens the hand for one turn",
    moved and moved.effects.b.openBook == 0 and moved.effects.b.silence == 0, err)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"tight_collar"}})
moved, err = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
local smallOk = true
for _, mv in ipairs(Match.legalMoves(moved)) do
    local kind = Chess.typeOf(mv.piece)
    if kind ~= "p" and kind ~= "n" and kind ~= "b" then smallOk = false end
end
ok("tight collar allows pawns, knights and bishops only", moved and smallOk, err)

-- Tier 2 abilities ----------------------------------------------------------
m = matchWith("4k3/8/8/3q4/8/8/4R3/4K3 w - - 0 1", {w = {"ward"}, b = {"freeze"}})
moved, err = Match.useCard(m, 1, {sq("e2")})
ok("ward marks the piece and keeps the turn",
    moved and moved.effects.w.warded[sq("e2")] == 3
    and moved.chess.turn == "w", err)
local targets = Cards.targetSquares(moved, "b", "enemyNonKing")
local wardedOff = true
for _, s in ipairs(targets) do
    if s == sq("e2") then wardedOff = false end
end
ok("ward blocks enemy card targets", wardedOff)

-- The mirrored move of e7-e5 is e2-e4, so a white pawn sits on e2.
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"mirror"}, b = {}})
m.lastMove = {from = sq("e7"), to = sq("e5"), piece = "bp", colour = "b"}
m.chess.board[sq("e7")] = nil
m.chess.board[sq("e5")] = "bp"
moved, err = Match.useCard(m, 1, {})
ok("mirror plays the same move for white",
    moved and moved.chess.board[sq("e4")] == "wp"
    and moved.chess.board[sq("e2")] == nil, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
    {w = {"switcheroo", "push"}, b = {"shield"}})
moved, err = Match.useCard(m, 1, {})
ok("switcheroo swaps one card each way",
    moved and #moved.hands.w == 1 and #moved.hands.b == 1
    and moved.hands.w[1] == "shield" and moved.hands.b[1] == "push", err)

m = matchWith("4k3/8/8/8/8/8/8/R3K2R w - - 0 1", {w = {"barricade"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("a1"), sq("h1")})
ok("barricade shields two pieces and keeps the turn",
    moved and moved.effects.w.shielded[sq("a1")] == 3
    and moved.effects.w.shielded[sq("h1")] == 3
    and moved.chess.turn == "w", err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"conscript"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e2")})
ok("conscript makes a bishop", moved and moved.chess.board[sq("e2")] == "wb", err)

m = matchWith("4k3/8/8/8/8/8/6n1/4K3 w - - 0 1", {w = {"convert"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("g2")})
ok("convert takes over an enemy knight",
    moved and moved.chess.board[sq("g2")] == "wn", err)

m = matchWith("4k3/8/3n4/3p4/8/8/8/4K3 w - - 0 1", {w = {"bolt"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("d5"), sq("d6")})
ok("bolt freezes the pawn and the knight",
    moved and moved.effects.b.frozen[sq("d5")] == 2
    and moved.effects.b.frozen[sq("d6")] == 2, err)

m = matchWith("4k3/8/8/8/8/8/3Q4/4K3 w - - 0 1", {w = {"royal_push"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("d2"), sq("a5")})
ok("royal push moves the queen anywhere empty",
    moved and moved.chess.board[sq("a5")] == "wq"
    and moved.chess.board[sq("d2")] == nil, err)

-- Tier 2 curses -------------------------------------------------------------
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"clogged"}, b = {}})
moved, err = Match.useCard(m, 1, {})
ok("clogged takes a card slot", moved and Match.handCap(moved, "w") == 2, err)
moved.hands.w = {"swap", "trade", "silence"}
moved.queue = {"w"}
moved.cardsOn = true
moved = Match.nextDraft(moved)
ok("a full hand at the lower cap gets no draw", moved.pending == nil)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"tremble"}})
moved, err = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
ok("tremble forces pawn moves",
    moved and onlyKind(moved, "b", "p"), err)
moved = Match.playMove(moved, sq("e7"), sq("e5"))
moved = Match.playMove(moved, sq("d2"), sq("d4"))
ok("tremble still forces pawn moves on the second turn",
    moved and onlyKind(moved, "b", "p"), err)
moved = Match.playMove(moved, sq("d7"), sq("d5"))
moved = Match.playMove(moved, sq("a2"), sq("a3"))
ok("tremble ends after two moves",
    moved and not onlyKind(moved, "b", "p"), err)

m = matchWith("4k3/8/8/8/8/8/8/4K3 w - - 0 1", {w = {"glass_king"}, b = {}})
math.randomseed(4)
moved, err = Match.useCard(m, 1, {})
ok("glass king jumps to an empty square",
    moved and moved.chess.board[sq("e1")] == nil, err)
local kingCount = 0
for s = 1, 64 do
    if moved.chess.board[s] == "wk" then kingCount = kingCount + 1 end
end
ok("glass king keeps exactly one white king", kingCount == 1)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"winded"}})
moved, err = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
local noKnight = true
for _, mv in ipairs(Match.legalMoves(moved)) do
    if Chess.typeOf(mv.piece) == "n" then noKnight = false end
end
ok("winded blocks knight moves", moved and noKnight, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
    {w = {"locked_hand", "fortify"}, b = {}})
moved = Match.useCard(m, 1, {})
local freeTry, freeErr = Match.useCard(moved, 1, {})
ok("locked hand refuses a free card", freeTry == nil and freeErr ~= nil, freeErr)

m = matchWith("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b - - 0 1",
    {w = {}, b = {"cursed_ground"}})
moved, err = Match.useCard(m, 1, {})
moved = Match.playMove(moved, sq("e2"), sq("e4"))
local homeOk = true
for _, mv in ipairs(Match.legalMoves(moved)) do
    if Chess.rankOf(mv.to) < 5 then homeOk = false end
end
ok("cursed ground keeps moves on the own half", moved and homeOk, err)

-- Tier 3 abilities ----------------------------------------------------------
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"blackout"}, b = {}})
moved, err = Match.useCard(m, 1, {})
ok("blackout silences and opens the enemy hand",
    moved and moved.effects.b.silence == 2 and moved.effects.b.openBook == 3
    and moved.chess.turn == "w", err)

m = matchWith("4k3/8/8/8/8/8/8/4K3 w - - 0 1", {w = {"mass_recall"}, b = {}})
m.lost.w = {{piece = "wr", sq = sq("h1")}, {piece = "wq", sq = sq("d1")}}
moved, err = Match.useCard(m, 1, {sq("a2"), sq("b2")})
ok("mass recall brings back two pieces",
    moved and moved.chess.board[sq("a2")] == "wq"
    and moved.chess.board[sq("b2")] == "wr" and #moved.lost.w == 0, err)

m = matchWith("3qk3/8/8/8/8/8/3Q4/4K3 w - - 0 1", {w = {"crown_swap"}, b = {}})
moved, err = Match.useCard(m, 1, {})
ok("crown swap trades queen squares",
    moved and moved.chess.board[sq("d8")] == "wq"
    and moved.chess.board[sq("d2")] == "bq" and moved.chess.turn == "w", err)

m = matchWith("4k3/8/8/3q4/8/8/4R3/4K3 w - - 0 1", {w = {"stasis"}, b = {}})
moved, err = Match.useCard(m, 1, {})
ok("stasis freezes every enemy piece",
    moved and moved.effects.b.frozen[sq("e8")] == 2
    and moved.effects.b.frozen[sq("d5")] == 2, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
    {w = {"plunder"}, b = {"shield"}})
moved, err = Match.useCard(m, 1, {})
ok("plunder takes an enemy card",
    moved and #moved.hands.b == 0 and #moved.hands.w == 1
    and moved.hands.w[1] == "shield", err)

m = matchWith("4k3/8/8/8/8/4P3/8/4K3 w - - 0 1", {w = {"ascend"}, b = {}})
moved, err = Match.useCard(m, 1, {sq("e3")})
ok("ascend makes a queen on any square",
    moved and moved.chess.board[sq("e3")] == "wq"
    and moved.chess.turn == "w", err)

-- Tier 3 curses -------------------------------------------------------------
m = matchWith("4k3/8/8/8/8/2P1P3/8/4K3 w - - 0 1", {w = {"collapse"}, b = {}})
moved, err = Match.useCard(m, 1, {})
ok("collapse removes two pawns",
    moved and moved.chess.board[sq("c3")] == nil
    and moved.chess.board[sq("e3")] == nil and #moved.lost.w == 2, err)

m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {"greed"}, b = {}})
moved, err = Match.useCard(m, 1, {})
local freeBlack = 0
for _, c in ipairs(moved and moved.queue or {}) do
    if c == "b" then freeBlack = freeBlack + 1 end
end
ok("greed gives the enemy two draws", moved and freeBlack == 2, err)

for seed = 1, 8 do
    for index = 1, 3 do
        local hand = {"swap", "trade"}
        table.insert(hand, index, "lockout")
        m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = hand, b = {}})
        math.randomseed(seed)
        moved, err = Match.useCard(m, index, {})
        local left = moved and moved.hands.w or {}
        ok("lockout silences and removes Lockout plus one card (index "
            .. index .. ", seed " .. seed .. ")",
            moved and moved.effects.w.silence == 1 and #left == 1
            and left[1] ~= "lockout", left[1])
    end
end

m = matchWith("4k3/8/8/8/8/8/8/R3K2R w - - 0 1", {w = {"stone_king"}, b = {}})
moved, err = Match.useCard(m, 1, {})
local frozeKing, frozeRook = false, false
for s, turns in pairs(moved and moved.effects.w.frozen or {}) do
    if moved.chess.board[s] == "wk" and turns == 3 then frozeKing = true end
    if moved.chess.board[s]:sub(2) == "r" and turns == 3 then frozeRook = true end
end
ok("stone king freezes the king and a rook", moved and frozeKing and frozeRook, err)

-- Bot ---------------------------------------------------------------------
m = matchWith("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", {w = {}, b = {}})
m.pending = {colour = "w", cards = {"clogged", "reveal", "collapse"}}
math.randomseed(7)
ok("the bot drafts a new ability over a new curse",
    Bot.chooseDraft(m, 1200) == 2, Bot.chooseDraft(m, 1200))
m = matchWith("4k3/8/8/3q4/8/8/4R3/4K3 w - - 0 1", {w = {"conscript"}, b = {}})
math.randomseed(7)
local actState, actKind = Bot.act(m, "w", 1200)
ok("the bot can use a new card", actState ~= nil and actKind ~= nil, actKind)

print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
