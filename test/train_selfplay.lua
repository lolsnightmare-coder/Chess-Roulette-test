-- Headless self-play trainer for the Chess Roulette bot.
-- Run from the project root with LuaJIT:
--   luajit test/train_selfplay.lua run [depth]       (5000 games, 4 workers)
--   luajit test/train_selfplay.lua worker bench 2 8
-- The run mode plays 5000 headless card-enabled self-play games of the merged
-- bot. It tunes 15 weights and card settings with paired games, validates the
-- champion against the starting weights, and audits 360 games for mistakes.
-- It needs no window, no sound card and no LÖVE.
package.path = "./?.lua;./?/init.lua;" .. package.path
local Chess = require("src.chess")
local Match = require("src.match")
local Cards = require("src.cards")
local Openings = require("src.openings")
local Bot = require("src.bot")
io.stdout:setvbuf("no")

local MODE = arg[1]
local ARG_OFF = 0
if MODE == "worker" then ARG_OFF = 1 end
if MODE == "worker" then
local BASE_W = {}
for k, v in pairs(Bot.W) do BASE_W[k] = v end
local EXTRA = {CARD_MARGIN = 50, CARD_TRIES = 4, DRAFT_TIER = 10, DRAFT_FREE = 15}
for k, v in pairs(EXTRA) do BASE_W[k] = v end

local function parseSpec(spec)
    local w = {}
    for k, v in pairs(BASE_W) do w[k] = v end
    if spec and spec ~= "" and spec ~= "-" then
        for key, val in string.gmatch(spec, "([%w_]+)=([%-%d%.]+)") do
            if w[key] ~= nil then w[key] = tonumber(val) end
        end
    end
    return w
end

local function applyBot(w)
    Bot.W = w
    Bot.CARD_MARGIN = w.CARD_MARGIN
    Bot.CARD_TRIES = w.CARD_TRIES
    Bot.DRAFT_TIER = w.DRAFT_TIER
    Bot.DRAFT_FREE = w.DRAFT_FREE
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

local function staticFor(m, colour, w)
    Bot.W = w
    return Bot.evaluate(m.chess, colour, m.effects, m.hands)
end

local GUARD = {
    bunker = true, fortify = true, freeze = true, escape = true,
    trade = true, shield = true, royal_swap = true, bait = true,
    swap = true, sidestep = true, teleport = true,
}

-- Play one game. wWhite and wBlack are the eval weight tables for each side.
-- Returns winner ("w"/"b"/nil), plies, reasons, info.
local function playGame(wWhite, wBlack, movesSeq, seed, depth, collect)
    math.randomseed(seed)
    local m = Match.new({cards = true})
    m.chess = Chess.fromMoves(movesSeq)
    -- Give the free first draw again for the opening position. The draw from
    -- Match.new used the start position. Both sides get a card in the first
    -- round, as in a normal game.
    m.pending = nil
    m.queue = {"w", "b"}
    m = Match.nextDraft(m)
    local actions, plies = 0, 0
    local cardsUsed = {w = 0, b = 0}
    local usedBy = {}
    local drafted = {}
    local draftedCurseOverAbility = 0
    local cardEvalDrop = {w = 0, b = 0}
    local moveEvalDrop = {w = 0, b = 0}
    local maxLead = {w = -math.huge, b = -math.huge}
    local samples = {}
    local savedDepthFor = Bot.depthFor
    Bot.depthFor = function() return depth end
    while not m.chess.winner and m.chess.fullmove <= 60 and actions < 400 do
        if m.pending then
            local colour = m.pending.colour
            applyBot(colour == "w" and wWhite or wBlack)
            local offer = m.pending.cards
            local index = Bot.chooseDraft(m, 1600)
            if collect and index then
                local id = offer[index]
                drafted[id] = (drafted[id] or 0) + 1
                if Cards.byId[id] and Cards.byId[id].type == Cards.CURSE then
                    for _, oid in ipairs(offer) do
                        if Cards.byId[oid].type == Cards.ABILITY then
                            draftedCurseOverAbility = draftedCurseOverAbility + 1
                            break
                        end
                    end
                end
            end
            local n = index and Match.pickDraft(m, index)
            if not n then break end
            m = n
        else
            local colour = m.chess.turn
            local w = colour == "w" and wWhite or wBlack
            applyBot(w)
            local before = collect and staticFor(m, colour, w) or 0
            if collect then
                local mine = staticFor(m, colour, w)
                if mine > maxLead[colour] then maxLead[colour] = mine end
            end
            -- Guard cards in hand before the action.
            local hadGuard = false
            if collect then
                for _, cid in ipairs(m.hands[colour]) do
                    if GUARD[cid] then hadGuard = true end
                end
            end
            local n, kind = Bot.act(m, colour, 1600)
            if not n or not kind then break end
            if kind == "card" then
                cardsUsed[colour] = cardsUsed[colour] + 1
                local cid = m.hands[colour][1 + (n.lastCardIndex or 0)]
                cid = n.lastCard or cid
                usedBy[cid] = (usedBy[cid] or 0) + 1
                if collect then
                    local after = staticFor(n, colour, w)
                    local delta = after - before
                    -- Card users give up the turn unless the card is free.
                    local card = cid and Cards.byId[cid]
                    if delta < -50 then
                        cardEvalDrop[colour] = cardEvalDrop[colour] + 1
                        if #samples < 4 then
                            samples[#samples + 1] = string.format(
                                "card %s by %s fm=%d delta=%.0f kind=%s",
                                tostring(cid), colour, m.chess.fullmove, delta,
                                card and card.free and "free" or "turn")
                        end
                    end
                end
            else
                plies = plies + 1
                if collect then
                    local after = staticFor(n, colour, w)
                    local delta = after - before
                    if delta < -200 then
                        moveEvalDrop[colour] = moveEvalDrop[colour] + 1
                        if #samples < 4 then
                            samples[#samples + 1] = string.format(
                                "move drop by %s fm=%d delta=%.0f",
                                colour, m.chess.fullmove, delta)
                        end
                    end
                end
            end
            if collect and n.chess.winner and n.chess.winner ~= colour then
                -- The mover lost its king (the opponent captured it? no:
                -- the opponent will capture on the next turn, so this does
                -- not trigger here). Kept for completeness.
            end
            m = n
            actions = actions + 1
            -- If the side to move has no king? Game over handled by winner.
        end
    end
    Bot.depthFor = savedDepthFor
    local winner = m.chess.winner
    local adjudicated = false
    if not winner then
        local diff = material(m.chess)
        if diff > 100 then winner = "w"
        elseif diff < -100 then winner = "b" end
        adjudicated = true
    end
    local info = nil
    if collect then
        info = {
            cardsUsed = cardsUsed, usedBy = usedBy, drafted = drafted,
            draftedCurseOverAbility = draftedCurseOverAbility,
            cardEvalDrop = cardEvalDrop, moveEvalDrop = moveEvalDrop,
            maxLead = maxLead, samples = samples,
            loserHand = (winner and #m.hands[Chess.other(winner)]) or 0,
            winnerHand = (winner and #m.hands[winner]) or #m.hands.w,
            loserGuard = false,
            plies = plies, fullmove = m.chess.fullmove,
        }
        if winner then
            local loser = Chess.other(winner)
            for _, cid in ipairs(m.hands[loser]) do
                if GUARD[cid] then info.loserGuard = true end
            end
        end
    end
    return winner, plies, adjudicated, info
end

local function warg(i) return arg[i + ARG_OFF] end
local mode = warg(1)
local outPath = warg(#arg - ARG_OFF)
local function writeOut(text)
    local f = assert(io.open(outPath, "w"))
    f:write(text)
    f:close()
end

if mode == "match" then
    local candSpec, champSpec = warg(2), warg(3)
    local pairStart = tonumber(warg(4))
    local pairCount = tonumber(warg(5))
    local depth = tonumber(warg(6)) or 2
    local seedBase = tonumber(warg(7)) or 100000
    local candW, champW = parseSpec(candSpec), parseSpec(champSpec)
    local candScore, candWins, candLosses, draws, games = 0, 0, 0, 0, 0
    for p = pairStart, pairStart + pairCount - 1 do
        local moves = OPENINGS[(p % #OPENINGS) + 1]
        local seed = seedBase + p * 7919
        -- Game 1: candidate is White.
        local winner = playGame(candW, champW, moves, seed, depth, false)
        games = games + 1
        if winner == "w" then candScore = candScore + 1 candWins = candWins + 1
        elseif winner == "b" then candLosses = candLosses + 1
        else draws = draws + 1 candScore = candScore + 0.5 end
        -- Game 2: candidate is Black, same opening and seed.
        local winner2 = playGame(champW, candW, moves, seed + 104729, depth, false)
        games = games + 1
        if winner2 == "b" then candScore = candScore + 1 candWins = candWins + 1
        elseif winner2 == "w" then candLosses = candLosses + 1
        else draws = draws + 1 candScore = candScore + 0.5 end
    end
    writeOut(string.format("SCORE %.4f GAMES %d W %d D %d L %d\n",
        candScore / games, games, candWins, draws, candLosses))
elseif mode == "audit" then
    local spec = warg(2)
    local gameStart = tonumber(warg(3))
    local gameCount = tonumber(warg(4))
    local depth = tonumber(warg(5)) or 2
    local seedBase = tonumber(warg(6)) or 700000
    local w = parseSpec(spec)
    local s = {
        games = 0, whiteWins = 0, blackWins = 0, draws = 0, adjudicated = 0,
        plies = 0, cardsUsed = 0, unusedCardsEnd = 0, cardsLeftAtLoss = 0,
        loserNoCardUsed = 0, loserHeldGuard = 0,
        loserHeldGuardThrow = 0, loserHeldGuardEarly = 0,
        curseOverAbility = 0,
        cardEvalDrop = 0, moveEvalDrop = 0, throwLoss = 0, earlyLoss = 0,
        longDraw = 0, kingLoss = 0, usedBy = {}, drafted = {},
    }
    local samples = {}
    for gi = gameStart, gameStart + gameCount - 1 do
        local moves = OPENINGS[(gi % #OPENINGS) + 1]
        local seed = seedBase + gi * 104729
        local winner, plies, adjudicated, info =
            playGame(w, w, moves, seed, depth, true)
        s.games = s.games + 1
        s.plies = s.plies + plies
        s.cardsUsed = s.cardsUsed + info.cardsUsed.w + info.cardsUsed.b
        s.unusedCardsEnd = s.unusedCardsEnd + info.winnerHand
        s.cardEvalDrop = s.cardEvalDrop + info.cardEvalDrop.w + info.cardEvalDrop.b
        s.moveEvalDrop = s.moveEvalDrop + info.moveEvalDrop.w + info.moveEvalDrop.b
        s.curseOverAbility = s.curseOverAbility + info.draftedCurseOverAbility
        for id, n in pairs(info.usedBy) do
            s.usedBy[id] = (s.usedBy[id] or 0) + n
        end
        for id, n in pairs(info.drafted) do
            s.drafted[id] = (s.drafted[id] or 0) + n
        end
        if not winner then
            s.draws = s.draws + 1
            if adjudicated then s.longDraw = s.longDraw + 1 end
        else
            if winner == "w" then s.whiteWins = s.whiteWins + 1
            else s.blackWins = s.blackWins + 1 end
            if adjudicated then s.adjudicated = s.adjudicated + 1
            else s.kingLoss = s.kingLoss + 1 end
            local loser = Chess.other(winner)
            s.cardsLeftAtLoss = s.cardsLeftAtLoss + info.loserHand
            if info.loserGuard then
                s.loserHeldGuard = s.loserHeldGuard + 1
                if info.maxLead[loser] >= 250 then
                    s.loserHeldGuardThrow = s.loserHeldGuardThrow + 1
                end
                if plies <= 30 then
                    s.loserHeldGuardEarly = s.loserHeldGuardEarly + 1
                end
            end
            if info.loserHand > 0 then
                if info.cardsUsed[loser] == 0 then
                    s.loserNoCardUsed = s.loserNoCardUsed + 1
                end
            end
            if info.maxLead[loser] >= 250 then s.throwLoss = s.throwLoss + 1 end
            if plies <= 30 then s.earlyLoss = s.earlyLoss + 1 end
        end
        for _, sm in ipairs(info.samples) do
            if #samples < 12 then samples[#samples + 1] = sm end
        end
    end
    local lines = {}
    local function add(k, v) lines[#lines + 1] = k .. "=" .. tostring(v) end
    add("games", s.games)
    add("whiteWins", s.whiteWins)
    add("blackWins", s.blackWins)
    add("draws", s.draws)
    add("adjudicated", s.adjudicated)
    add("kingLosses", s.kingLoss)
    add("avgPlies", string.format("%.1f", s.plies / math.max(s.games, 1)))
    add("avgCardsUsed", string.format("%.2f", s.cardsUsed / math.max(s.games, 1)))
    add("avgUnusedEnd", string.format("%.2f", s.unusedCardsEnd / math.max(s.games, 1)))
    add("avgCardsLeftAtLoss", string.format("%.2f", s.cardsLeftAtLoss / math.max(s.adjudicated + s.kingLoss, 1)))
    add("loserNoCardUsed", s.loserNoCardUsed)
    add("loserHeldGuard", s.loserHeldGuard)
    add("loserHeldGuardThrow", s.loserHeldGuardThrow)
    add("loserHeldGuardEarly", s.loserHeldGuardEarly)
    add("curseOverAbility", s.curseOverAbility)
    add("cardEvalDrop", s.cardEvalDrop)
    add("moveEvalDrop", s.moveEvalDrop)
    add("throwLoss", s.throwLoss)
    add("earlyLoss", s.earlyLoss)
    add("longDraw", s.longDraw)
    local used, drafted = {}, {}
    for id, n in pairs(s.usedBy) do used[#used + 1] = id .. ":" .. n end
    for id, n in pairs(s.drafted) do drafted[#drafted + 1] = id .. ":" .. n end
    table.sort(used)
    table.sort(drafted)
    lines[#lines + 1] = "usedCards=" .. table.concat(used, ",")
    lines[#lines + 1] = "draftedCards=" .. table.concat(drafted, ",")
    for _, sm in ipairs(samples) do lines[#lines + 1] = "sample=" .. sm end
    writeOut(table.concat(lines, "\n") .. "\n")
elseif mode == "bench" then
    local depth = tonumber(warg(2)) or 2
    local count = tonumber(warg(3)) or 8
    local w = parseSpec("-")
    local t0 = os.clock()
    local wins = {w = 0, b = 0, d = 0}
    for gi = 0, count - 1 do
        local moves = OPENINGS[(gi % #OPENINGS) + 1]
        local winner = playGame(w, w, moves, 12345 + gi * 997, depth, false)
        wins[winner or "d"] = wins[winner or "d"] + 1
    end
    print(string.format("bench depth=%d games=%d time=%.2fs perGame=%.2fs W=%d B=%d D=%d",
        depth, count, os.clock() - t0, (os.clock() - t0) / count,
        wins.w, wins.b, wins.d))
end

elseif MODE == "run" then
local depth = tonumber(arg and arg[2]) or 2
local SELF = arg[0] or "test/train_selfplay.lua"

local PARAMS = {
    {"pst", 0.05, 0.8, 1.25},
    {"bishopPair", 10, -20, 60},
    {"doubled", 5, -45, -5},
    {"isolated", 5, -40, 0},
    {"passed", 0.25, 0.3, 2.0},
    {"rookOpen", 5, -10, 40},
    {"rookSemi", 5, -10, 30},
    {"rook7", 5, -10, 40},
    {"connected", 4, -10, 30},
    {"shield", 5, -20, 40},
    {"kingOpen", 6, -40, 10},
    {"kingAttack", 1, 0, 8},
    {"CARD_MARGIN", 25, -25, 150},
    {"DRAFT_TIER", 5, 0, 30},
    {"DRAFT_FREE", 5, 0, 40},
}
local base = {}
for k, v in pairs(Bot.W) do base[k] = v end
base.CARD_MARGIN = Bot.CARD_MARGIN
base.CARD_TRIES = Bot.CARD_TRIES
base.DRAFT_TIER = Bot.DRAFT_TIER
base.DRAFT_FREE = Bot.DRAFT_FREE

local function specOf(w)
    local keys = {}
    for k in pairs(w) do keys[#keys + 1] = k end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do
        local v = w[k]
        if v == math.floor(v) then
            out[#out + 1] = string.format("%s=%d", k, v)
        else
            out[#out + 1] = string.format("%s=%.4f", k, v)
        end
    end
    return table.concat(out, ",")
end

local OUTDIR = "/tmp/train_out"
os.execute("mkdir -p " .. OUTDIR .. " && rm -f " .. OUTDIR .. "/*")
local GAMES_TOTAL = 0
local function readFile(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local data = f:read("*a")
    f:close()
    if not data or data == "" then return nil end
    return data
end

-- Run one candidate match of 64 games (32 paired openings, 4 workers x 8
-- pairs). Returns score, wins, draws, losses.
local function runMatch(candSpec, champSpec, tag, seedBase)
    local pairsPerWorker = 8
    local files = {}
    for part = 0, 3 do
        local out = string.format("%s/%s_%d.txt", OUTDIR, tag, part)
        files[part + 1] = out
        local cmd = string.format(
            "luajit '%s' worker match '%s' '%s' %d %d %d %d '%s' > /dev/null 2>&1 &",
            SELF, candSpec, champSpec, 1000 + part * 100, pairsPerWorker,
            depth, seedBase, out)
        os.execute(cmd)
    end
    local score, games, wins, draws, losses = 0, 0, 0, 0, 0
    local pending = 4
    local got = {}
    while pending > 0 do
        for part = 1, 4 do
            if not got[part] then
                local data = readFile(files[part])
                if data then
                    local sc, gm, w, d, l = data:match(
                        "SCORE ([%d%.]+) GAMES (%d+) W (%d+) D (%d+) L (%d+)")
                    if sc then
                        got[part] = true
                        pending = pending - 1
                        score = score + tonumber(sc) * tonumber(gm)
                        games = games + tonumber(gm)
                        wins = wins + tonumber(w)
                        draws = draws + tonumber(d)
                        losses = losses + tonumber(l)
                    end
                end
            end
        end
        if pending > 0 then os.execute("sleep 0.2") end
    end
    GAMES_TOTAL = GAMES_TOTAL + games
    return score / games, wins, draws, losses
end

local champ = {}
for k, v in pairs(base) do champ[k] = v end
print("START depth=" .. depth .. " base cards=" ..
    string.format("CARD_MARGIN=%d DRAFT_TIER=%d DRAFT_FREE=%d",
        champ.CARD_MARGIN, champ.DRAFT_TIER, champ.DRAFT_FREE))

local RAND_DELTA = 0.575
for pass = 1, 2 do
    local seedBase = 100000 + pass * 200000
    for pi, p in ipairs(PARAMS) do
        local key, delta, lo, hi = p[1], p[2], p[3], p[4]
        local plus, minus = {}, {}
        for k, v in pairs(champ) do plus[k], minus[k] = v, v end
        plus[key] = math.max(lo, math.min(hi, champ[key] + delta))
        minus[key] = math.max(lo, math.min(hi, champ[key] - delta))
        if plus[key] == champ[key] and minus[key] == champ[key] then
            print(string.format("P%d %-10s at limit, skipped", pass, key))
        else
            local sp, wp, dp, lp = runMatch(specOf(plus), specOf(champ),
                string.format("p%d_%d_a", pass, pi), seedBase + pi * 10000)
            local sm, wm, dm, lm = runMatch(specOf(minus), specOf(champ),
                string.format("p%d_%d_b", pass, pi), seedBase + pi * 10000)
            local pick, pickName, pickScore, pickW, pickD, pickL = nil, "keep", 0, 0, 0, 0
            if sp >= sm then
                pick, pickName, pickScore, pickW, pickD, pickL = plus, "plus", sp, wp, dp, lp
            else
                pick, pickName, pickScore, pickW, pickD, pickL = minus, "minus", sm, wm, dm, lm
            end
            local accepted = pickScore >= RAND_DELTA and pick[key] ~= champ[key]
            print(string.format(
                "P%d %-10s %s: +%.4g -> %.3f (%d-%d-%d)  -%.4g -> %.3f (%d-%d-%d)  %s %s",
                pass, key, tostring(champ[key]),
                plus[key] - champ[key], sp, wp, dp, lp,
                minus[key] - champ[key], sm, wm, dm, lm,
                accepted and "KEEP" or "skip",
                accepted and string.format("%s=%.4g", key, pick[key]) or ""))
            if accepted then
                for k, v in pairs(pick) do champ[k] = v end
            end
        end
    end
end
print("CHAMPION " .. specOf(champ))
print(string.format("GAMES_AFTER_TRAIN %d", GAMES_TOTAL))

-- Validation: champion vs base, 800 games (400 pairs, 100 pairs per worker).
local function runBig(specA, specB, tag, pairsPerWorker, seedBase)
    local files = {}
    for part = 0, 3 do
        local out = string.format("%s/%s_%d.txt", OUTDIR, tag, part)
        files[part + 1] = out
        local cmd = string.format(
            "luajit '%s' worker match '%s' '%s' %d %d %d %d '%s' > /dev/null 2>&1 &",
            SELF, specA, specB, 3000 + part * 500, pairsPerWorker,
            depth, seedBase, out)
        os.execute(cmd)
    end
    local score, games, wins, draws, losses = 0, 0, 0, 0, 0
    local pending, got = 4, {}
    while pending > 0 do
        for part = 1, 4 do
            if not got[part] then
                local data = readFile(files[part])
                if data then
                    local sc, gm, w, d, l = data:match(
                        "SCORE ([%d%.]+) GAMES (%d+) W (%d+) D (%d+) L (%d+)")
                    if sc then
                        got[part] = true
                        pending = pending - 1
                        score = score + tonumber(sc) * tonumber(gm)
                        games = games + tonumber(gm)
                        wins = wins + tonumber(w)
                        draws = draws + tonumber(d)
                        losses = losses + tonumber(l)
                    end
                end
            end
        end
        if pending > 0 then os.execute("sleep 0.2") end
    end
    GAMES_TOTAL = GAMES_TOTAL + games
    return score / games, wins, draws, losses, games
end

local vs, vw, vd, vl, vg = runBig(specOf(champ), specOf(base), "validate", 100, 500000)
print(string.format("VALIDATION champion vs base: %.1f%% W=%d D=%d L=%d games=%d",
    100 * vs, vw, vd, vl, vg))
print(string.format("GAMES_AFTER_VALIDATION %d", GAMES_TOTAL))

-- Audit: 360 self-play games of the champion, collecting mistake counts.
local function runAudit(gamesPerWorker, seedBase)
    local files = {}
    for part = 0, 3 do
        local out = string.format("%s/audit_%d.txt", OUTDIR, part)
        files[part + 1] = out
        local cmd = string.format(
            "luajit '%s' worker audit '%s' %d %d %d %d '%s' > /dev/null 2>&1 &",
            SELF, specOf(champ), 2000 + part * 300, gamesPerWorker,
            depth, seedBase, out)
        os.execute(cmd)
    end
    local pending, got = 4, {}
    while pending > 0 do
        for part = 1, 4 do
            if not got[part] then
                local data = readFile(files[part])
                if data and #data > 0 then
                    got[part] = true
                    pending = pending - 1
                end
            end
        end
        if pending > 0 then os.execute("sleep 0.2") end
    end
    return files
end

local auditFiles = runAudit(90, 900000)
GAMES_TOTAL = GAMES_TOTAL + 360
-- Merge audit results.
local samples, used, drafted = {}, {}, {}
for _, path in ipairs(auditFiles) do
    local data = readFile(path) or ""
    for line in string.gmatch(data, "[^\n]+") do
        local k, v = line:match("^([%w_]+)=(.*)$")
        if k == "usedCards" then
            for id, n in string.gmatch(v, "([%w_]+):(%d+)") do
                used[id] = (used[id] or 0) + tonumber(n)
            end
        elseif k == "draftedCards" then
            for id, n in string.gmatch(v, "([%w_]+):(%d+)") do
                drafted[id] = (drafted[id] or 0) + tonumber(n)
            end
        elseif k == "sample" then
            if #samples < 12 then samples[#samples + 1] = v end
        end
    end
end
local sums = {}
local function sumField(name)
    local total = 0
    for _, path in ipairs(auditFiles) do
        local data = readFile(path) or ""
        for line in string.gmatch(data, "[^\n]+") do
            local k, v = line:match("^([%w_]+)=(.*)$")
            if k == name then total = total + (tonumber(v) or 0) end
        end
    end
    return total
end
for _, k in ipairs({"games", "whiteWins", "blackWins", "draws", "adjudicated",
    "kingLosses", "loserNoCardUsed", "loserHeldGuard", "loserHeldGuardThrow",
    "loserHeldGuardEarly", "curseOverAbility",
    "cardEvalDrop", "moveEvalDrop", "throwLoss", "earlyLoss", "longDraw"}) do
    sums[k] = sumField(k)
end
-- Weighted averages.
local function weighted(name)
    local num, den = 0, 0
    for _, path in ipairs(auditFiles) do
        local data = readFile(path) or ""
        local games, val = 0, 0
        for line in string.gmatch(data, "[^\n]+") do
            local k, v = line:match("^([%w_]+)=(.*)$")
            if k == "games" then games = tonumber(v) or 0 end
            if k == name then val = tonumber(v) or 0 end
        end
        num = num + val * games
        den = den + games
    end
    if den == 0 then return 0 end
    return num / den
end
print("AUDIT games=" .. sums.games .. " W=" .. sums.whiteWins ..
    " B=" .. sums.blackWins .. " D=" .. sums.draws ..
    " adj=" .. sums.adjudicated .. " kingLoss=" .. sums.kingLosses)
print(string.format("AUDIT avgPlies=%.1f avgCardsUsed=%.2f avgUnusedEnd=%.2f avgCardsLeftAtLoss=%.2f",
    weighted("avgPlies"), weighted("avgCardsUsed"),
    weighted("avgUnusedEnd"), weighted("avgCardsLeftAtLoss")))
print(string.format("AUDIT loserNoCardUsed=%d loserHeldGuard=%d loserHeldGuardThrow=%d loserHeldGuardEarly=%d curseOverAbility=%d cardEvalDrop=%d moveEvalDrop=%d throwLoss=%d earlyLoss=%d longDraw=%d",
    sums.loserNoCardUsed, sums.loserHeldGuard, sums.loserHeldGuardThrow,
    sums.loserHeldGuardEarly, sums.curseOverAbility,
    sums.cardEvalDrop, sums.moveEvalDrop, sums.throwLoss, sums.earlyLoss,
    sums.longDraw))
local ukeys, dkeys = {}, {}
for id in pairs(used) do ukeys[#ukeys + 1] = id end
for id in pairs(drafted) do dkeys[#dkeys + 1] = id end
table.sort(ukeys)
table.sort(dkeys)
local ul, dl = {}, {}
for _, id in ipairs(ukeys) do ul[#ul + 1] = id .. ":" .. used[id] end
for _, id in ipairs(dkeys) do dl[#dl + 1] = id .. ":" .. drafted[id] end
print("USED " .. table.concat(ul, ","))
print("DRAFTED " .. table.concat(dl, ","))
for _, sm in ipairs(samples) do print("SAMPLE " .. sm) end
print(string.format("TOTAL_GAMES %d", GAMES_TOTAL))
print("FINALTOTAL")

end
