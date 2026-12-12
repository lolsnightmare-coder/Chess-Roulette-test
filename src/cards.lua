-- Card data and card effects for Chess Roulette.
-- This file has no love.* calls, so the terminal tests can run it.

local Chess = require("src.chess")

local Cards = {}

local ABILITY = "ability"
local CURSE = "curse"

Cards.ABILITY = ABILITY
Cards.CURSE = CURSE

local VALUE = {p = 1, n = 3, b = 3, r = 5, q = 9}

local function other(colour)
    return Chess.other(colour)
end

local function occupied(m, sq)
    return m.chess.board[sq] ~= nil
end

local list = {
    -- Tier 1 abilities ------------------------------------------------------
    {
        id = "revive", name = "Revive", type = ABILITY, tier = 1, free = true,
        desc = "Bring back your last lost piece on its file. You still move.",
        targets = {"empty"},
        apply = function(m, colour, sqs)
            local lost = m.lost[colour]
            local last = lost[#lost]
            if not last then return false, "You have no lost piece." end
            local sq = sqs[1]
            if Chess.fileOf(sq) ~= Chess.fileOf(last.sq) then
                return false, "Pick a square on the same file."
            end
            m.chess.board[sq] = last.piece
            table.remove(lost)
            return true
        end,
    },
    {
        id = "swap", name = "Swap", type = ABILITY, tier = 1,
        desc = "Swap one of your pieces with one enemy piece.",
        targets = {"ownNonKing", "enemyNonKing"},
        apply = function(m, colour, sqs)
            local a, b = sqs[1], sqs[2]
            m.chess.board[a], m.chess.board[b] = m.chess.board[b], m.chess.board[a]
            return true
        end,
    },
    {
        id = "trade", name = "Trade", type = ABILITY, tier = 1,
        desc = "Remove your piece and a same or lower value enemy piece.",
        targets = {"ownNonKing", "enemyNonKing"},
        apply = function(m, colour, sqs)
            local mine = m.chess.board[sqs[1]]
            local theirs = m.chess.board[sqs[2]]
            if VALUE[Chess.typeOf(theirs)] > VALUE[Chess.typeOf(mine)] then
                return false, "The enemy piece is worth more."
            end
            m.chess.board[sqs[1]] = nil
            m.chess.board[sqs[2]] = nil
            return true
        end,
    },
    {
        id = "castle_rush", name = "Castle Rush", type = ABILITY, tier = 1,
        desc = "Castle, even if your king or rook has moved.",
        targets = {},
        apply = function(m, colour, sqs)
            local rank = colour == "w" and 1 or 8
            local kingSq = Chess.sqIndex(5, rank)
            if m.chess.board[kingSq] ~= colour .. "k" then
                return false, "Your king must stand on its home square."
            end
            local function empty(file)
                return not occupied(m, Chess.sqIndex(file, rank))
            end
            local rookK, rookQ = Chess.sqIndex(8, rank), Chess.sqIndex(1, rank)
            if m.chess.board[rookK] == colour .. "r" and empty(6) and empty(7) then
                m.chess.board[kingSq], m.chess.board[rookK] = nil, nil
                m.chess.board[Chess.sqIndex(7, rank)] = colour .. "k"
                m.chess.board[Chess.sqIndex(6, rank)] = colour .. "r"
            elseif m.chess.board[rookQ] == colour .. "r"
                and empty(4) and empty(3) and empty(2) then
                m.chess.board[kingSq], m.chess.board[rookQ] = nil, nil
                m.chess.board[Chess.sqIndex(3, rank)] = colour .. "k"
                m.chess.board[Chess.sqIndex(4, rank)] = colour .. "r"
            else
                return false, "No rook with a clear path on the home rank."
            end
            if colour == "w" then
                m.chess.castling.wk, m.chess.castling.wq = false, false
            else
                m.chess.castling.bk, m.chess.castling.bq = false, false
            end
            return true
        end,
    },
    {
        id = "sidestep", name = "Sidestep", type = ABILITY, tier = 1,
        desc = "Move one of your pawns one square sideways.",
        targets = {"ownPawn", "empty"},
        apply = function(m, colour, sqs)
            local from, to = sqs[1], sqs[2]
            if Chess.rankOf(from) ~= Chess.rankOf(to)
                or math.abs(Chess.fileOf(from) - Chess.fileOf(to)) ~= 1 then
                return false, "Pick a square next to the pawn."
            end
            m.chess.board[to] = m.chess.board[from]
            m.chess.board[from] = nil
            return true
        end,
    },
    {
        id = "reinforce", name = "Reinforce", type = ABILITY, tier = 1,
        desc = "Change one of your pawns into a knight.",
        targets = {"ownPawn"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "n"
            return true
        end,
    },
    {
        id = "silence", name = "Silence", type = ABILITY, tier = 1,
        desc = "The enemy cannot use cards on their next 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[other(colour)].silence = 2
            return true
        end,
    },

    -- Tier 1 curses ---------------------------------------------------------
    {
        id = "anchored", name = "Anchored", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move must be a pawn move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].pawnOnly = true
            return true
        end,
    },
    {
        id = "heavy_hands", name = "Heavy Hands", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move cannot capture.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].noCapture = true
            return true
        end,
    },
    {
        id = "crossed_wires", name = "Crossed Wires", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move must use your last piece.",
        targets = {},
        apply = function(m, colour, sqs)
            local sq = m.lastMoved[colour]
            if not sq or not m.chess.board[sq] then
                return false, "You have not moved a piece yet."
            end
            m.effects[colour].samePiece = sq
            return true
        end,
    },
    {
        id = "narrow", name = "Narrow", type = CURSE, tier = 1,
        desc = "Curse yourself: no a-file or h-file for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].narrow = 2
            return true
        end,
    },

    -- Tier 2 and 3 are designed but not coded yet. They are not offered.
    {id = "revenge", name = "Revenge", type = ABILITY, tier = 2,
     desc = "Take the piece that took yours. You lose your turn.", targets = {}},
    {id = "teleport", name = "Teleport", type = ABILITY, tier = 2,
     desc = "Move one of your pieces to any empty square.",
     targets = {"ownNonKing", "empty"}},
    {id = "shield", name = "Shield", type = ABILITY, tier = 2,
     desc = "One of your pieces cannot be captured for 3 turns.",
     targets = {"ownNonKing"}},
    {id = "double_step", name = "Double Step", type = ABILITY, tier = 2,
     desc = "Move the same piece twice. The second move cannot capture.",
     targets = {"ownPiece", "any", "empty"}},
    {id = "freeze", name = "Freeze", type = ABILITY, tier = 2,
     desc = "One enemy piece cannot move for 3 turns.",
     targets = {"enemyNonKing"}},
    {id = "escape", name = "Escape", type = ABILITY, tier = 2,
     desc = "Move your king to any empty square.", targets = {"empty"}},
    {id = "bunker", name = "Bunker", type = ABILITY, tier = 2,
     desc = "Your king cannot be captured for 1 turn.", targets = {}},
    {id = "rewind", name = "Rewind", type = ABILITY, tier = 2,
     desc = "Undo the last enemy move.", targets = {}},
    {id = "copycat", name = "Copycat", type = ABILITY, tier = 2,
     desc = "Copy the last card the enemy used.", targets = {}},
    {id = "pocket", name = "Pocket", type = ABILITY, tier = 2,
     desc = "Drop a lost piece on your first two ranks.", targets = {"empty"}},

    {id = "rust", name = "Rust", type = CURSE, tier = 2,
     desc = "One of your rooks cannot move for 3 turns.", targets = {}},
    {id = "meltdown", name = "Meltdown", type = CURSE, tier = 2,
     desc = "One of your knights cannot move for 3 turns.", targets = {}},
    {id = "open_book", name = "Open Book", type = CURSE, tier = 2,
     desc = "The enemy sees your hand for one turn.", targets = {}},
    {id = "frozen_king", name = "Frozen King", type = CURSE, tier = 2,
     desc = "Your king cannot move for 2 turns.", targets = {}},
    {id = "blind_spot", name = "Blind Spot", type = CURSE, tier = 2,
     desc = "One of your pieces is hidden and frozen for 3 turns.", targets = {}},

    {id = "spy", name = "Spy", type = ABILITY, tier = 3,
     desc = "Use one enemy piece for one move.", targets = {}},
    {id = "bribe", name = "Bribe", type = ABILITY, tier = 3,
     desc = "One enemy pawn becomes your pawn.", targets = {"enemyNonKing"}},
    {id = "summon", name = "Summon", type = ABILITY, tier = 3,
     desc = "Put a new knight on your first two ranks.", targets = {"empty"}},
    {id = "demolish", name = "Demolish", type = ABILITY, tier = 3,
     desc = "Remove an enemy piece. You lose a pawn.", targets = {"enemyNonKing"}},
    {id = "promote", name = "Promote", type = ABILITY, tier = 3,
     desc = "Promote a pawn on the fifth rank or higher.", targets = {"ownPawn"}},
    {id = "twin", name = "Twin", type = ABILITY, tier = 3,
     desc = "Copy one of your pieces next to it.", targets = {"ownNonKing", "empty"}},
    {id = "bait", name = "Bait", type = ABILITY, tier = 3,
     desc = "Swap the squares of your king and another piece.",
     targets = {"ownNonKing"}},

    {id = "skip", name = "Skip", type = CURSE, tier = 3,
     desc = "You lose your next turn.", targets = {}},
    {id = "mute", name = "Mute", type = CURSE, tier = 3,
     desc = "You cannot use cards for 3 turns.", targets = {}},
    {id = "bleed", name = "Bleed", type = CURSE, tier = 3,
     desc = "Lose one of your pawns.", targets = {}},
    {id = "shuffle", name = "Shuffle", type = CURSE, tier = 3,
     desc = "One of your pieces jumps to a random empty square.", targets = {}},
    {id = "tax", name = "Tax", type = CURSE, tier = 3,
     desc = "Lose one card from your hand at random.", targets = {}},
    {id = "bounty", name = "Bounty", type = CURSE, tier = 3,
     desc = "The enemy gets one free draw.", targets = {}},
}

Cards.byId = {}
Cards.ready = {}

for _, card in ipairs(list) do
    Cards.byId[card.id] = card
    if card.apply then
        card.free = card.free or false
        Cards.ready[#Cards.ready + 1] = card
    end
end

Cards.all = list

-- Tier 1 opens at move 6, tier 2 at move 20, tier 3 at move 32.
function Cards.tierAtMove(fullmove)
    if fullmove >= 32 then return 3 end
    if fullmove >= 20 then return 2 end
    return 1
end

function Cards.targetSquares(m, colour, kind)
    local out = {}
    local foe = other(colour)
    for sq = 1, 64 do
        local piece = m.chess.board[sq]
        local ok = false
        if kind == "empty" then
            ok = piece == nil
        elseif kind == "any" then
            ok = true
        elseif kind == "ownPiece" then
            ok = piece and Chess.colourOf(piece) == colour
        elseif kind == "ownNonKing" then
            ok = piece and Chess.colourOf(piece) == colour
                and Chess.typeOf(piece) ~= "k"
        elseif kind == "ownPawn" then
            ok = piece and Chess.colourOf(piece) == colour
                and Chess.typeOf(piece) == "p"
        elseif kind == "enemyNonKing" then
            ok = piece and Chess.colourOf(piece) == foe
                and Chess.typeOf(piece) ~= "k"
        end
        if ok then out[#out + 1] = sq end
    end
    return out
end

function Cards.checkTargets(m, colour, card, sqs)
    if #sqs ~= #card.targets then
        return false, "This card needs " .. #card.targets .. " clicks."
    end
    for i, kind in ipairs(card.targets) do
        local ok = false
        for _, sq in ipairs(Cards.targetSquares(m, colour, kind)) do
            if sq == sqs[i] then ok = true break end
        end
        if not ok then return false, "That square does not fit the card." end
    end
    return true
end

-- A draw shows 1 ability, 1 curse and 1 free choice.
function Cards.offer(tier, rand)
    rand = rand or math.random
    tier = math.max(1, tier or 1)
    local abilities, curses = {}, {}
    for _, card in ipairs(Cards.ready) do
        if card.tier <= tier then
            if card.type == ABILITY then
                abilities[#abilities + 1] = card
            else
                curses[#curses + 1] = card
            end
        end
    end
    if #abilities == 0 or #curses == 0 then return {} end

    local a = abilities[rand(#abilities)]
    local c = curses[rand(#curses)]
    local picked = {a.id, c.id}

    local pool = {}
    for _, card in ipairs(Cards.ready) do
        if card.tier <= tier and card ~= a and card ~= c then
            pool[#pool + 1] = card
        end
    end
    picked[3] = pool[rand(#pool)].id

    for i = #picked, 2, -1 do
        local j = rand(i)
        picked[i], picked[j] = picked[j], picked[i]
    end
    return picked
end

return Cards
