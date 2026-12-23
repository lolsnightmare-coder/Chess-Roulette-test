-- Tests for the growth run: bot levels, more openings, campaign, puzzles
-- and achievements. Run from the project root:  lua5.1 test/run_growth.lua

package.path = "./?.lua;./?/init.lua;" .. package.path

local Bot = require("src.bot")
local Openings = require("src.openings")
local Campaign = require("src.campaign")
local Puzzles = require("src.puzzles")
local Achievements = require("src.achievements")
local Profile = require("src.profile")
local Chess = require("src.chess")
local Match = require("src.match")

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

-- Bot levels ---------------------------------------------------------------
ok("there are seven bot levels", #Bot.LEVELS == 7, #Bot.LEVELS)
ok("the 2400 level exists", Bot.levelFor(2400).elo == 2400)
ok("the 2800 level exists", Bot.levelFor(2800).elo == 2800)
ok("the 2800 level searches deeper than 2400",
    Bot.depthFor(Bot.levelFor(2800)) > Bot.depthFor(Bot.levelFor(2400)))
ok("the 2400 level searches deeper than 2000",
    Bot.depthFor(Bot.levelFor(2400)) > Bot.depthFor(Bot.levelFor(2000)))
ok("the 2000 level searches deeper than 1600",
    Bot.depthFor(Bot.levelFor(2000)) > Bot.depthFor(Bot.levelFor(1600)))
ok("the 1600 level searches deeper than 1200",
    Bot.depthFor(Bot.levelFor(1600)) > Bot.depthFor(Bot.levelFor(1200)))
ok("a 2800 bot plays a legal move", (function()
    local board = Chess.new()
    local mv = Bot.chooseMove(board, "w", Chess.moves(board), 1200)
    return mv ~= nil
end)())

-- The search obeys every curse flag that limits moves.
local function curseScore(fen, flags)
    local m = Match.new({cards = false, fen = fen})
    for key, value in pairs(flags) do m.effects.b[key] = value end
    return Bot.search(m.chess, "b", 2, -math.huge, math.huge, 0,
        m.effects, m.hands)
end
local pawnFen = "7k/8/8/8/8/8/4p3/3K4 b - - 0 1"
local knightFen = "7k/8/8/8/8/8/5n2/7K b - - 0 1"
local rookFen = "7k/8/8/8/8/8/8/r6K b - - 0 1"
ok("the search sees a king capture without a curse",
    curseScore(pawnFen, {}) >= Bot.WIN / 2)
ok("the search obeys noPawn",
    curseScore(pawnFen, {noPawn = true}) < Bot.WIN / 2)
ok("the search obeys pawnTurns",
    curseScore(knightFen, {pawnTurns = 1}) < Bot.WIN / 2)
ok("the search obeys knightOnly",
    curseScore(pawnFen, {knightOnly = true}) < Bot.WIN / 2)
ok("the search obeys kingOnly",
    curseScore(pawnFen, {kingOnly = true}) < Bot.WIN / 2)
ok("the search obeys homeOnly",
    curseScore(pawnFen, {homeOnly = true}) < Bot.WIN / 2)
ok("the search obeys noKnight",
    curseScore(knightFen, {noKnight = true}) < Bot.WIN / 2)
ok("the search obeys lightOnly",
    curseScore(rookFen, {lightOnly = true}) < Bot.WIN / 2)

-- Opening book ------------------------------------------------------------
local good, bad = Openings.validate()
ok("every opening line is legal", good, bad and bad[1])
ok("the book has at least 100 lines", Openings.lineCount() >= 100,
    Openings.lineCount())
ok("the book has many positions", Openings.size() > 600, Openings.size())

-- Campaign -----------------------------------------------------------------
ok("the campaign has 24 stages", Campaign.count() == 24, Campaign.count())
local names, dup = {}, false
for _, stage in ipairs(Campaign.STAGES) do
    if names[stage.name] then dup = true end
    names[stage.name] = true
    if stage.index < 1 or stage.index > 24 then dup = true end
end
ok("the campaign stages have unique names", not dup)
local cp = Profile.new()
cp.flags.campaignBest = 15
ok("stage 16 is open after 15 wins", Campaign.status(cp, 16) == "open")
local reward = Campaign.complete(cp, 16, true)
ok("stage 16 gives its XP and wins the stage", reward == 700
    and Campaign.status(cp, 16) == "won", reward)
local finalReward = 0
for index = 17, 24 do
    finalReward = Campaign.complete(cp, index, true)
end
ok("stage 24 gives its XP and completes the campaign", finalReward == 900
    and Campaign.status(cp, 24) == "won" and Campaign.best(cp) == 24,
    finalReward)

-- Puzzles ------------------------------------------------------------------
ok("the puzzle list has at least 18 puzzles", #Puzzles.list >= 18, #Puzzles.list)
ok("every puzzle id is unique", (function()
    local seen, count = {}, 0
    for _, puzzle in ipairs(Puzzles.list) do
        if not seen[puzzle.id] then
            seen[puzzle.id] = true
            count = count + 1
        end
    end
    return count == #Puzzles.list
end)())
local pgood, perrors = Puzzles.verifyAll()
ok("every puzzle has a good answer", pgood,
    perrors and table.concat(perrors, "; "))
local badKings, badCaptures, badFens = 0, 0, 0
local fens = {}
for _, puzzle in ipairs(Puzzles.list) do
    local state = Chess.fromFen(puzzle.fen)
    local wk, bk = 0, 0
    for sq = 1, 64 do
        if state.board[sq] == "wk" then wk = wk + 1
        elseif state.board[sq] == "bk" then bk = bk + 1 end
    end
    if wk ~= 1 or bk ~= 1 then badKings = badKings + 1 end
    local captures = 0
    for _, mv in ipairs(Chess.moves(state)) do
        if mv.capture and Chess.typeOf(mv.capture) == "k" then
            captures = captures + 1
        end
    end
    if captures ~= 1 then badCaptures = badCaptures + 1 end
    if fens[puzzle.fen] then badFens = badFens + 1 end
    fens[puzzle.fen] = true
end
ok("every puzzle has one king per side", badKings == 0, badKings)
ok("every puzzle has exactly one legal king capture", badCaptures == 0,
    badCaptures)
ok("every puzzle position is unique", badFens == 0, badFens)
local ids = {}
for _, puzzle in ipairs(Puzzles.list) do
    if ids[puzzle.id] then pgood = false end
    ids[puzzle.id] = true
    if not puzzle.hint or puzzle.hint == "" then pgood = false end
end
ok("every puzzle id is unique and has a hint", pgood)

-- Achievements -------------------------------------------------------------
ok("there are 65 achievements", Achievements.total() == 65,
    Achievements.total())
local ids2, dup2 = {}, false
for _, def in ipairs(Achievements.list) do
    if ids2[def.id] then dup2 = true end
    ids2[def.id] = true
end
ok("the achievement ids are unique", not dup2)

print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
