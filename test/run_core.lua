-- Tests for the new data modules: profile, settings, achievements,
-- replay, campaign and puzzles.
-- Run from the project root:  lua5.1 test/run_core.lua

package.path = "./?.lua;./?/init.lua;" .. package.path

local Chess = require("src.chess")
local Profile = require("src.profile")
local Settings = require("src.settings")
local Achievements = require("src.achievements")
local Replay = require("src.replay")
local Campaign = require("src.campaign")
local Puzzles = require("src.puzzles")
local Cards = require("src.cards")
local Match = require("src.match")
local Hint = require("src.hint")

local pass, fail = 0, 0

local function ok(name, cond, detail)
    if cond then
        pass = pass + 1
        print("PASS  " .. name)
    else
        fail = fail + 1
        print("FAIL  " .. name ..
            (detail and ("  -- got " .. tostring(detail)) or ""))
    end
end

-- Settings ---------------------------------------------------------------
local s = Settings.new()
ok("settings start with the default volume", s.volume == 0.7, s.volume)
ok("settings reject a bad volume", Settings.set(s, "volume", 2) == false)
ok("settings accept a good volume", Settings.set(s, "volume", 0.3))
ok("settings reject an unknown key", Settings.set(s, "nope", true) == false)
ok("settings toggle a switch", Settings.toggle(s, "animations") == false)
ok("settings cycle the theme", Settings.cycleTheme(s) == 2, s.theme)
ok("settings keep values through a save", Settings.fromData(Settings.toData(s)).volume == 0.3)
local badSave = Settings.fromData({volume = 99, theme = 42})
ok("settings ignore bad saved values", badSave.volume == 0.7 and badSave.theme == 1)
ok("there are sixteen board themes", #Settings.THEMES == 16, #Settings.THEMES)
ok("there are six piece styles", #Settings.STYLES == 6, #Settings.STYLES)
ok("there are four animation speeds", #Settings.SPEEDS == 4, #Settings.SPEEDS)
ok("settings reject a bad style", Settings.set(s, "style", 99) == false)
ok("settings reject a bad speed", Settings.set(s, "speed", 0) == false)
ok("settings cycle the piece style", Settings.cycleStyle(s) == 2, s.style)
ok("the piece style has a name", Settings.styleName(s) == Settings.STYLES[2])
ok("settings cycle the speed", Settings.cycleSpeed(s) == 3, s.speed)
ok("fast speed has factor 0.5", Settings.speedFactor(s) == 0.5,
    Settings.speedFactor(s))
Settings.set(s, "speed", 2)
ok("normal speed has factor 1", Settings.speedFactor(s) == 1,
    Settings.speedFactor(s))
Settings.set(s, "speed", 4)
ok("instant speed has factor 0", Settings.speedFactor(s) == 0)
Settings.set(s, "speed", 1)
ok("slow speed has factor 2", Settings.speedFactor(s) == 2)
ok("sound switches toggle", Settings.toggle(s, "soundOn") == false
    and Settings.toggle(s, "clickSounds") == false)
local sSaved = Settings.fromData(Settings.toData(s))
ok("the new settings survive a save", sSaved.style == 2 and sSaved.speed == 1
    and sSaved.soundOn == false and sSaved.clickSounds == false)

-- Profile ----------------------------------------------------------------
local p = Profile.new()
ok("a new profile is 1200", p.rating == 1200)
ok("a new profile has stat tables", type(p.cardsByType) == "table"
    and type(p.gamesByMode) == "table" and type(p.history) == "table")
Profile.seeCard(p, "shield")
ok("a seen card is collected", Profile.collected(p, "shield")
    and not Profile.collected(p, "swap"))
Profile.ownCard(p, "push")
ok("an owned card is collected and seen", Profile.collected(p, "push") and p.cardsSeen.push)
local statProfile = Profile.new()
Profile.finishGame(statProfile, {
    result = "w", colour = "w", botElo = 2800, moves = 20, cardsUsed = 3,
    usedCurse = true, mode = "daily", cardTypes = {ability = 2, curse = 1},
    date = "2026.12.21",
})
ok("card types are counted", statProfile.cardsByType.ability == 2
    and statProfile.cardsByType.curse == 1)
ok("games per mode are counted", statProfile.gamesByMode.daily == 1)
ok("history keeps the game", #statProfile.history == 1
    and statProfile.history[1].mode == "daily"
    and statProfile.history[1].date == "2026.12.21")
ok("a win over 2800 sets both high flags", statProfile.flags.beatHigh
    and statProfile.flags.beatNightmare)
local savedStats = Profile.fromData(Profile.toData(statProfile))
ok("profile stats survive a save", savedStats.cardsByType.ability == 2
    and savedStats.gamesByMode.daily == 1 and #savedStats.history == 1)
ok("even players have a 50% chance",
    math.abs(Profile.expected(1200, 1200) - 0.5) < 1e-9)
ok("stronger players win more often",
    Profile.expected(1600, 1200) > Profile.expected(1200, 1600))

local rating, delta = Profile.newRating(p, 1, 1200)
ok("a win adds rating", delta > 0, delta)
local unrated = Profile.new()
local _, unratedSum = Profile.finishGame(unrated, {
    result = "w", colour = "w", botElo = 1200, moves = 1,
    mode = "puzzle", unrated = true,
})
ok("an unrated puzzle win keeps the rating",
    unrated.rating == 1200 and unratedSum.delta == 0, unrated.rating)
ok("an unrated puzzle win still counts the puzzle game",
    unrated.gamesByMode.puzzle == 1)
ok("a loss takes rating", select(2, Profile.newRating(p, 0, 1200)) < 0)
ok("the rating has a floor", Profile.newRating(
    {rating = 100, games = 20}, 0, 2400) >= 100)

local q = Profile.new()
local _, summary = Profile.finishGame(q, {
    result = "w", colour = "w", botElo = 1200,
    moves = 24, cardsUsed = 0,
})
ok("a win makes one win", q.wins == 1 and q.games == 1)
ok("a win makes a streak", q.streak == 1)
ok("a win adds XP", q.xp > 0, q.xp)
ok("a quick clean win is a flag", q.flags.wonFast and q.flags.wonWithoutCards)
ok("the summary says the player won", summary.won == true)

Profile.finishGame(q, {result = "b", colour = "w", botElo = 1200})
ok("a loss clears the streak", q.streak == 0)

local xpProfile = Profile.new()
Profile.addXp(xpProfile, 260)
ok("XP gives a new level", xpProfile.level == 3, xpProfile.level)
ok("the title matches the level", Profile.title(xpProfile) == "Club Player")

local saved = Profile.fromData(Profile.toData(q))
ok("a profile saves and loads", saved.wins == q.wins and saved.xp == q.xp)
ok("the best streak is kept", saved.bestStreak == 1)

-- Achievements -----------------------------------------------------------
local a = Profile.new()
Profile.finishGame(a, {result = "w", colour = "w", botElo = 900, moves = 40})
local newOnes = Achievements.check(a)
local ids = {}
for _, def in ipairs(newOnes) do ids[def.id] = true end
ok("the first win unlocks the first win", ids.first_win == true)
ok("the first game unlocks too", ids.first_game == true)
ok("the achievements are saved", a.achievements.first_win == true)
ok("a second check finds nothing new", #Achievements.check(a) == 0)
ok("the count matches the saves",
    Achievements.count(a) == 3, Achievements.count(a))
ok("achievements give XP", a.xp > 100)

local all = Profile.new()
all.games, all.wins = 1000, 500
all.rating, all.bestStreak = 2900, 30
all.cardsUsed = 2000
all.seedRuns = 5
all.gauntlet = {best = 7}
all.cardsByType = {ability = 500, curse = 250}
all.gamesByMode = {campaign = 5, daily = 10, puzzle = 30, gauntlet = 20}
all.flags.campaignBest = Campaign.count()
all.flags.beatTwoThousand = true
all.flags.beatHigh = true
all.flags.beatNightmare = true
all.flags.wonAsBlack = true
all.flags.dailyDone = true
all.flags.gauntletFive = true
all.flags.wonWithoutCards = true
all.flags.wonWithCurse = true
all.flags.wonFast = true
all.flags.longGame = true
for _, puzzle in ipairs(Puzzles.list) do all.puzzles[puzzle.id] = true end
local totalNew = Achievements.check(all)
ok("all achievements can unlock", #totalNew == Achievements.total(), #totalNew)

-- Replay -----------------------------------------------------------------
local r = Replay.new({white = "You", black = "Bot 900", result = "1-0"})
Replay.addDraft(r, "w", "shield")
Replay.addCard(r, "w", "Shield")
Replay.addMove(r, {
    colour = "w", fullmove = 1, piece = "p",
    from = Chess.parseSquare("e2"), to = Chess.parseSquare("e4"),
})
Replay.addMove(r, {
    colour = "b", fullmove = 1, piece = "k",
    from = Chess.parseSquare("e8"), to = Chess.parseSquare("g8"),
})
ok("replay counts moves", Replay.countMoves(r) == 2, Replay.countMoves(r))
ok("replay counts cards", Replay.countCards(r) == 1)
ok("replay writes SAN", Replay.san(r.entries[3]) == "e4")
ok("replay writes castling", Replay.san(r.entries[4]) == "O-O")
-- The app passes the full piece code ("wr"), not the type letter alone.
local capture = {kind = "move", colour = "w", fullmove = 1, piece = "wr",
    from = Chess.parseSquare("a1"), to = Chess.parseSquare("a8"),
    capture = "bk"}
ok("replay names a full piece code", Replay.san(capture) == "Rxa8",
    Replay.san(capture))
local pgn = Replay.toPgn(r)
ok("PGN has a result header", pgn:find('%[Result "1%-0"%]') ~= nil)
ok("PGN has the move text", pgn:find("1. e4") ~= nil)
ok("PGN has the card comment", pgn:find("{Shield}") ~= nil)
local lines = Replay.pgnLines(r)
ok("the PGN text splits into lines", #lines > 5 and lines[1]:find("Event") ~= nil)
local simple = Replay.new({white = "You", black = "Bot 900", result = "*"})
for _, spec in ipairs({
    {"w", 1, "p", "e2", "e4"}, {"b", 1, "p", "e7", "e5"},
}) do
    Replay.addMove(simple, {
        colour = spec[1], fullmove = spec[2], piece = spec[3],
        from = Chess.parseSquare(spec[4]), to = Chess.parseSquare(spec[5]),
    })
end
local simpleBack, simpleErr = Replay.fromPgn(Replay.toPgn(simple))
ok("a PGN reads back into a replay", simpleBack ~= nil, simpleErr)
ok("the read replay has the same moves", simpleBack
    and Replay.countMoves(simpleBack) == 2)
local back, pgnErr = Replay.fromPgn(pgn)
ok("a synthetic castling line from move 1 is refused", back == nil
    and pgnErr ~= nil, pgnErr)

-- A full round trip with captures, a draft and a card.
local rt = Replay.new({
    white = "You", black = "Bot 900", result = "1-0",
    date = "2026.12.21", whiteElo = 1200, blackElo = 900,
    mode = "bot", seed = 42, event = "Chess Roulette",
    round = "1", timeControl = "-", variant = "Chess Roulette",
})
local function addReal(fullmove, colour, fromName, toName)
    local name = fromName .. toName
    local state = Chess.fromMoves({})
    -- Build the board up to this move from the entries already added.
    for _, entry in ipairs(rt.entries) do
        if entry.kind == "move" then
            local mv = Chess.findMove(state, entry.from, entry.to, entry.promo)
            state = Chess.applyMove(state, mv)
        end
    end
    local from, to = Chess.parseSquare(fromName), Chess.parseSquare(toName)
    local mv = Chess.findMove(state, from, to)
    Replay.addMove(rt, {
        colour = colour, fullmove = fullmove,
        piece = Chess.typeOf(mv.piece), from = from, to = to,
        capture = mv.capture, promo = mv.promo,
    })
end
Replay.addDraft(rt, "w", "shield")
addReal(1, "w", "e2", "e4")
Replay.addCard(rt, "w", "Shield")
addReal(1, "b", "d7", "d5")
addReal(2, "w", "e4", "d5")
addReal(2, "b", "d8", "d5")
local rstats = Replay.stats(rt)
ok("replay stats count moves and captures", rstats.moves == 4
    and rstats.captures == 2 and rstats.cards == 1 and rstats.drafts == 1,
    rstats.moves)
ok("replay stats count each colour", rstats.byColour.w == 2
    and rstats.byColour.b == 2)
local rtPgn = Replay.toPgn(rt)
local rtBack, rtErr = Replay.fromPgn(rtPgn)
ok("the full PGN reads back", rtBack ~= nil, rtErr)
ok("the round trip gives the same PGN text", rtBack
    and Replay.toPgn(rtBack) == rtPgn)
local badBack, badWhy = Replay.fromPgn("[Event \"x\"]\n\n1. e4 Qz9")
ok("a bad move is refused with a reason", badBack == nil and badWhy ~= nil)

-- A real game with Skip and a piece-moving card reads back too.
local rt2 = Replay.new({white = "You", black = "Bot 900", result = "0-1"})
local sim = Match.new({cards = false})
sim.hands = {w = {}, b = {"skip"}}
local function simMove(fromName, toName)
    local before = sim
    local after, why = Match.playMove(before,
        Chess.parseSquare(fromName), Chess.parseSquare(toName))
    assert(after, why)
    local lm = after.lastMove
    Replay.addMove(rt2, {
        colour = lm.colour, fullmove = before.chess.fullmove,
        piece = Chess.typeOf(lm.piece), from = lm.from, to = lm.to,
        capture = lm.capture, promo = lm.promo,
        fen = Chess.toFen(before.chess),
    })
    sim = after
end
simMove("e2", "e4")
Replay.addCard(rt2, "b", "Skip")
sim = assert(Match.useCard(sim, 1, {}))
simMove("d2", "d4")
simMove("g1", "f3")
sim.hands.b = {"knight_hop"}
Replay.addCard(rt2, "b", "Hop")
sim = assert(Match.useCard(sim, 1,
    {Chess.parseSquare("g8"), Chess.parseSquare("h6")}))
simMove("e4", "e5")
simMove("d7", "d5")
local rt2Pgn = Replay.toPgn(rt2)
local rt2Back, rt2Err = Replay.fromPgn(rt2Pgn)
ok("a PGN with Skip and Hop reads back", rt2Back ~= nil, rt2Err)
ok("the Skip and Hop PGN round trips",
    rt2Back and Replay.toPgn(rt2Back) == rt2Pgn)
ok("the read replay keeps both cards and the moves",
    rt2Back and Replay.countCards(rt2Back) == 2
    and Replay.countMoves(rt2Back) == 5)
local fenText = "r3k2r/pppq1ppp/2npbn2/8/8/2NPBN2/PPPQ1PPP/R3K2R w KQkq - 0 9"
ok("a FEN round trips through toFen", Chess.toFen(Chess.fromFen(fenText)) == fenText,
    Chess.toFen(Chess.fromFen(fenText)))
local emptyBack, emptyWhy = Replay.fromPgn("[Event \"x\"]\n\n*")
ok("a PGN with no moves is refused", emptyBack == nil and emptyWhy ~= nil)

-- Profile extra stats ------------------------------------------------------
local st = Profile.new()
Profile.finishGame(st, {
    result = "w", colour = "w", botElo = 1200, moves = 34,
    cardsUsed = 4, cardTiers = {1, 2, 3},
})
ok("card tiers are counted", st.cardTiers[1] == 1 and st.cardTiers[2] == 2
    and st.cardTiers[3] == 3, st.cardTiers[1])
ok("wins by colour are counted", st.winsByColour.w == 1 and st.winsByColour.b == 0)
ok("the longest game is kept", st.longestGame == 34, st.longestGame)
ok("the fastest win is kept", st.fastestWin == 34, st.fastestWin)
Profile.finishGame(st, {
    result = "b", colour = "b", botElo = 1200, moves = 22,
})
ok("a faster win replaces the fastest win", st.fastestWin == 22, st.fastestWin)
ok("a longer game does not change the longest", st.longestGame == 34)
ok("a black win is counted", st.winsByColour.b == 1)
local stSaved = Profile.fromData(Profile.toData(st))
ok("the extra stats survive a save", stSaved.longestGame == 34
    and stSaved.fastestWin == 22 and stSaved.cardTiers[3] == 3
    and stSaved.winsByColour.b == 1)

-- Campaign ---------------------------------------------------------------
ok("the campaign has twenty-four stages", Campaign.count() == 24, Campaign.count())
local c = Profile.new()
ok("stage one is open", Campaign.status(c, 1) == "open")
ok("stage two is locked", Campaign.status(c, 2) == "locked")
local reward = Campaign.complete(c, 1, true)
ok("a win gives stage XP", reward == 60, reward)
ok("stage two is open after a win", Campaign.status(c, 2) == "open")
ok("a second win gives no XP again", Campaign.complete(c, 1, true) == 0)
ok("a loss does not open a stage", Campaign.complete(c, 2, false) == 0)
ok("the unlocked stage moves", Campaign.unlocked(c) == 2, Campaign.unlocked(c))

-- Puzzles ----------------------------------------------------------------
local good, errors = Puzzles.verifyAll()
ok("every puzzle has a good answer", good, errors and table.concat(errors, "; "))

local puzzle = Puzzles.byId.rook_ladder
local solved = Puzzles.check(puzzle, "a1", "a8")
ok("the rook puzzle is solved", solved == true)
local wrong = Puzzles.check(puzzle, "a1", "a2")
ok("a wrong move does not solve", wrong == false)
Puzzles.markSolved(c, "rook_ladder")
ok("a solved puzzle is saved", Puzzles.solved(c, "rook_ladder"))
ok("the solved count is right", Puzzles.solvedCount(c) == 1)

local fenState = Chess.fromFen(puzzle.fen)
ok("a puzzle FEN loads", fenState.turn == "w" and fenState.board[Chess.parseSquare("a8")] == "bk")

-- New cards --------------------------------------------------------------
ok("the card codex has every card", #Cards.all >= 93, #Cards.all)
local named = true
for _, card in ipairs(Cards.all) do
    if not card.id or not card.name or not card.desc or not card.tier
        or not card.type or not card.apply then
        named = false
    end
end
ok("every card has the full data", named)
ok("Sniper is ready", Cards.byId.sniper ~= nil)
ok("Fortify is ready", Cards.byId.fortify ~= nil)
ok("Storm is ready", Cards.byId.storm ~= nil)
ok("Misfire is ready", Cards.byId.misfire ~= nil)

local function cardMatch(fen, hands)
    local m = Match.new({cards = false, fen = fen})
    m.hands = hands
    return m
end

local sniper = cardMatch("4k3/8/8/8/8/8/4p3/4K3 w - - 0 1", {w = {"sniper"}, b = {}})
local sniperState = Match.useCard(sniper, 1, {Chess.parseSquare("e2")})
ok("Sniper takes the pawn", sniperState ~= nil
    and sniperState.chess.board[Chess.parseSquare("e2")] == nil)
ok("Sniper goes to the enemy lost list", sniperState ~= nil
    and #sniperState.lost.b == 1)

local guard = cardMatch("4k3/8/8/8/8/8/8/4K3 w - - 0 1", {w = {"bodyguard"}, b = {}})
local guardState = Match.useCard(guard, 1, {Chess.parseSquare("d2")})
ok("Bodyguard puts a pawn down", guardState ~= nil
    and guardState.chess.board[Chess.parseSquare("d2")] == "wp")

local storm = cardMatch("4k3/8/8/8/4p3/3p4/8/4K3 w - - 0 1", {w = {"storm"}, b = {}})
local stormState = Match.useCard(storm, 1,
    {Chess.parseSquare("d3"), Chess.parseSquare("e4")})
ok("Storm takes two pawns", stormState ~= nil
    and stormState.chess.board[Chess.parseSquare("d3")] == nil
    and stormState.chess.board[Chess.parseSquare("e4")] == nil)

local swap = cardMatch("4k3/8/8/8/8/8/8/4K2R w - - 0 1", {w = {"royal_swap"}, b = {}})
local swapState = Match.useCard(swap, 1, {Chess.parseSquare("h1")})
ok("Royal Swap moves the king", swapState ~= nil
    and swapState.chess.board[Chess.parseSquare("h1")] == "wk"
    and swapState.chess.board[Chess.parseSquare("e1")] == "wr")

-- Hint -------------------------------------------------------------------
local startMatch = Match.new({cards = false})
local hintMove = Hint.suggest(startMatch)
ok("a hint finds a move", hintMove ~= nil)
local hintLegal = false
for _, move in ipairs(Match.legalMoves(startMatch)) do
    if hintMove and move.from == hintMove.from and move.to == hintMove.to then
        hintLegal = true
    end
end
ok("the hint is a legal move", hintLegal)
ok("the hint has a name", Hint.describe(hintMove) ~= nil)

print("")
print("pass " .. pass .. ", fail " .. fail)
if fail > 0 then os.exit(1) end
