-- Play the current bot against the old bot (commit 60cd9f8, src/bot.lua).
-- Get the old bot file, then run from the project root:
--   git show 60cd9f8:src/bot.lua > /tmp/old_bot.lua
--   lua5.1 test/new_vs_old.lua pair <start> <count> <depth> <outPath> [oldBotPath] [newBotPath]
-- Each pair plays two games with the same opening and seed, and swaps colours.
-- Both bots search at the same depth. Cards are on and start in round 1.
-- The score is for the current bot. A win is 1, a draw is 0.5.
package.path = "./?.lua;./?/init.lua;" .. package.path
local Chess = require("src.chess")
local Match = require("src.match")
local oldPath = arg[6]
local chunk = assert(loadfile(oldPath or "/tmp/old_bot.lua"))
local OldBot = chunk()
local newPath = arg[7]
local NewBot
if newPath then
    NewBot = assert(loadfile(newPath))()
else
    NewBot = require("src.bot")
end

local OPENINGS = {
    {},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "a7a6"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "d2d4", "e5d4"},
    {"d2d4", "d7d5", "c2c4", "e7e6", "b1c3", "g8f6"},
    {"d2d4", "d7d5", "c2c4", "c7c6", "g1f3", "g8f6"},
    {"d2d4", "d7d5", "c2c4", "d5c4"},
    {"e2e4", "c7c5", "g1f3", "d7d6", "d2d4", "c5d4", "f3d4", "g8f6", "b1c3", "a7a6"},
    {"e2e4", "c7c5", "g1f3", "d7d6", "d2d4", "c5d4", "f3d4", "g8f6", "b1c3", "g7g6"},
    {"e2e4", "e7e6", "d2d4", "d7d5"},
    {"e2e4", "c7c6", "d2d4", "d7d5"},
    {"d2d4", "g8f6", "c2c4", "g7g6", "b1c3", "f8g7"},
    {"c2c4", "e7e5", "b1c3", "g8f6"},
    {"e2e4", "e7e5", "g1f3", "g8f6"},
}

local MATERIAL = {p = 100, n = 320, b = 330, r = 500, q = 900, k = 0}
local function material(chess)
    local total = 0
    for sq = 1, 64 do
        local piece = chess.board[sq]
        if piece then
            local value = MATERIAL[Chess.typeOf(piece)] or 0
            if Chess.colourOf(piece) == "w" then total = total + value
            else total = total - value end
        end
    end
    return total
end

local function playGame(botWhite, botBlack, movesSeq, seed, depth)
    math.randomseed(seed)
    local m = Match.new({cards = true})
    m.chess = Chess.fromMoves(movesSeq)
    -- First-round draw for both sides, after the opening is set up.
    m.pending = nil
    m.queue = {"w", "b"}
    m = Match.nextDraft(m)
    local savedNew, savedOld = NewBot.depthFor, OldBot.depthFor
    NewBot.depthFor = function() return depth end
    OldBot.depthFor = function() return depth end
    local actions, plies = 0, 0
    local cardsUsed = {w = 0, b = 0}
    local firstCard = {w = false, b = false}
    while not m.chess.winner and m.chess.fullmove <= 60 and actions < 400 do
        if m.pending then
            local colour = m.pending.colour
            local bot = colour == "w" and botWhite or botBlack
            local index = bot.chooseDraft(m, 1600)
            local n = index and Match.pickDraft(m, index)
            if not n then break end
            m = n
        else
            local colour = m.chess.turn
            local bot = colour == "w" and botWhite or botBlack
            local n, kind = bot.act(m, colour, 1600)
            if not n or not kind then break end
            if kind == "card" then
                cardsUsed[colour] = cardsUsed[colour] + 1
                if not firstCard[colour] then
                    firstCard[colour] = m.chess.fullmove
                end
            else
                plies = plies + 1
            end
            m = n
            actions = actions + 1
        end
    end
    NewBot.depthFor, OldBot.depthFor = savedNew, savedOld
    local winner = m.chess.winner
    local adjudicated = false
    if not winner then
        local diff = material(m.chess)
        if diff > 100 then winner = "w"
        elseif diff < -100 then winner = "b" end
        adjudicated = true
    end
    return winner, plies, adjudicated, cardsUsed, firstCard, m.chess.fullmove
end

local mode = arg[1]
if mode == "pair" then
    local pairStart = tonumber(arg[2])
    local pairCount = tonumber(arg[3])
    local depth = tonumber(arg[4]) or 2
    local outPath = arg[5]
    local score, wins, draws, losses, games = 0, 0, 0, 0, 0
    local plies, cards = 0, 0
    local round1 = 0
    local lines = {}
    for p = pairStart, pairStart + pairCount - 1 do
        local moves = OPENINGS[(p % #OPENINGS) + 1]
        local seed = 300000 + p * 7919
        -- Game 1: new bot is White.
        local w1, pl1, adj1, cu1, fc1, fm1 =
            playGame(NewBot, OldBot, moves, seed, depth)
        games = games + 1
        plies = plies + pl1
        cards = cards + cu1.w + cu1.b
        if fc1.w and fc1.w <= 6 then round1 = round1 + 1 end
        if w1 == "w" then
            score = score + 1
            wins = wins + 1
        elseif w1 == "b" then
            losses = losses + 1
        else
            score = score + 0.5
            draws = draws + 1
        end
        lines[#lines + 1] = string.format(
            "pair %d game 1 new=w moves=%d rules=%d plies=%d winner=%s adj=%s cards=%d+%d firstCard=%s/%s",
            p, pairCount, #moves, pl1, tostring(w1), tostring(adj1),
            cu1.w, cu1.b, tostring(fc1.w), tostring(fc1.b))
        -- Game 2: new bot is Black.
        local w2, pl2, adj2, cu2, fc2 =
            playGame(OldBot, NewBot, moves, seed + 104729, depth)
        games = games + 1
        plies = plies + pl2
        cards = cards + cu2.w + cu2.b
        if fc2.b and fc2.b <= 6 then round1 = round1 + 1 end
        if w2 == "b" then
            score = score + 1
            wins = wins + 1
        elseif w2 == "w" then
            losses = losses + 1
        else
            score = score + 0.5
            draws = draws + 1
        end
        lines[#lines + 1] = string.format(
            "pair %d game 2 new=b moves=%d rules=%d plies=%d winner=%s adj=%s cards=%d+%d firstCard=%s/%s",
            p, pairCount, #moves, pl2, tostring(w2), tostring(adj2),
            cu2.w, cu2.b, tostring(fc2.w), tostring(fc2.b))
    end
    local summary = string.format(
        "SCORE %.4f GAMES %d W %d D %d L %d avgPlies=%.1f avgCards=%.2f round1Cards=%d/%d\n",
        score / games, games, wins, draws, losses, plies / games,
        cards / games, round1, games)
    if outPath then
        local f = assert(io.open(outPath, "w"))
        f:write(summary)
        for _, line in ipairs(lines) do f:write(line .. "\n") end
        f:close()
    end
    io.write(summary)
end
