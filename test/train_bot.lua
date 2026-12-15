-- Self-play training for the Chess Roulette bot.
-- Run from the project root with Lua 5.1:
--   lua5.1 test/train_bot.lua [rounds]
--
-- The trainer plays games between the current weights and a changed copy.
-- It keeps a change when the copy scores more than half of the games.
-- It prints the trained weights at the end. Copy them into Bot.W in
-- src/bot.lua. The script needs no LÖVE and writes no files.

package.path = "./?.lua;./?/init.lua;" .. package.path

local Chess = require("src.chess")
local Bot = require("src.bot")
local Openings = require("src.openings")

local rounds = tonumber(arg and arg[1]) or 1
math.randomseed(20261215)
Bot.QDEPTH = 1   -- faster games, the leaf score still drives the moves

local ok, bad = Openings.validate()
if not ok then
    print("Book error: " .. table.concat(bad, ", "))
    os.exit(1)
end

local function copyW(w)
    local out = {}
    for k, v in pairs(w) do out[k] = v end
    return out
end

-- Material only, for a fair adjudication when a game reaches 50 moves.
local MATERIAL = {p = 100, n = 320, b = 330, r = 500, q = 900, k = 0}
local function material(chess)
    local total = 0
    for sq = 1, 64 do
        local piece = chess.board[sq]
        if piece then
            local value = MATERIAL[Chess.typeOf(piece)] or 0
            if Chess.colourOf(piece) == "w" then
                total = total + value
            else
                total = total - value
            end
        end
    end
    return total
end

-- One game between weights `whiteW` and `blackW`. The bot plays both sides
-- with a pure search level so the result depends on the evaluation.
local TRAIN_LEVEL = {depth = 2, choices = 1, window = 0}

local function playGame(whiteW, blackW, seed)
    math.randomseed(seed)
    local s = Chess.new()
    local moves = 0
    while not s.winner and s.fullmove <= 50 and moves < 160 do
        local colour = s.turn
        Bot.W = colour == "w" and whiteW or blackW
        local legal = Chess.moves(s)
        if #legal == 0 then break end
        local move = Bot.chooseMove(s, colour, legal, TRAIN_LEVEL)
        if not move then break end
        s = Chess.applyMove(s, move)
        moves = moves + 1
    end
    if s.winner then
        return s.winner == "w" and 1 or 0
    end
    local diff = material(s)
    if diff > 100 then return 1 end
    if diff < -100 then return 0 end
    return 0.5
end

local base = copyW(Bot.W)

-- Play every seed twice, with the colours swapped.
local function match(candidate, reference, seeds)
    local score = 0
    for _, seed in ipairs(seeds) do
        score = score + playGame(candidate, reference, seed)
        score = score + (1 - playGame(reference, candidate, seed + 500))
    end
    return score / (#seeds * 2)
end

local seeds = {101, 102, 103, 104}
print(string.format("Book: %d lines, %d positions. %d games per test.",
    Openings.lineCount(), Openings.size(), #seeds * 2))

-- Small steps over the positional weights. Material values stay fixed.
local STEPS = {
    {"shield", 5}, {"shield", -5},
    {"bishopPair", 10}, {"bishopPair", -10},
    {"doubled", 5}, {"doubled", -5},
    {"isolated", 5}, {"isolated", -5},
    {"passed", 0.2}, {"passed", -0.2},
    {"rookOpen", 5}, {"rookOpen", -5},
    {"rook7", 5}, {"rook7", -5},
    {"connected", 4}, {"connected", -4},
}

local function fmt(w)
    return string.format(
        "pst=%.2f, bishopPair=%d, doubled=%d, isolated=%d, "
        .. "passed=%.2f, rookOpen=%d, rookSemi=%d, rook7=%d, connected=%d, shield=%d",
        w.pst, w.bishopPair, w.doubled, w.isolated,
        w.passed, w.rookOpen, w.rookSemi, w.rook7, w.connected, w.shield)
end

local champion = copyW(base)
local order = {}
for i = 1, #STEPS do order[i] = i end

for round = 1, rounds do
    -- One pass through the steps. Keep the order fixed for same results.
    for _, index in ipairs(order) do
        local step = STEPS[index]
        local key, delta = step[1], step[2]
        local candidate = copyW(champion)
        candidate[key] = candidate[key] + delta
        -- Keep the signs sane.
        if candidate.pst < 0.6 or candidate.pst > 1.4 then
            candidate = nil
        end
        if candidate and key ~= "passed" and (candidate[key] < -60 or candidate[key] > 60) then
            candidate = nil
        end
        if candidate and key == "passed" and (candidate[key] < 0.2 or candidate[key] > 2.0) then
            candidate = nil
        end
        if candidate then
            local score = match(candidate, champion, seeds)
            local mark = score >= 0.625 and "KEEP" or "skip"
            print(string.format("round %d %-10s %+g -> score %.2f  %s",
                round, key, delta, score, mark))
            if score >= 0.625 then
                champion = candidate
            end
        end
    end
end

Bot.W = base
local baseScore = match(champion, base, {201, 202, 203, 204, 205, 206, 207, 208})
print("")
print("Base:     " .. fmt(base))
print("Trained:  " .. fmt(champion))
print(string.format("Trained against base: %.2f of 16 games (%.0f%%).",
    baseScore * 16, baseScore * 100))
print("")
print("Put this in Bot.W in src/bot.lua:")
print(string.format(
    "pst = %.2f, bishopPair = %d, doubled = %d, isolated = %d, passed = %.2f, "
    .. "rookOpen = %d, rookSemi = %d, rook7 = %d, connected = %d, shield = %d",
    champion.pst, champion.bishopPair, champion.doubled, champion.isolated,
    champion.passed, champion.rookOpen, champion.rookSemi, champion.rook7,
    champion.connected, champion.shield))
