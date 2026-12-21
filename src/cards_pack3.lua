-- Third card pack for Chess Roulette. src/cards.lua adds this list to the codex.
-- New rules live in match.lua: piece-type locks, piece-type guards and
-- "must capture" moves. This file has no love.* calls.

local Chess = require("src.chess")

local ABILITY = "ability"
local CURSE = "curse"

local function other(colour)
    return Chess.other(colour)
end

local function squaresOf(m, colour, kind)
    local out = {}
    for sq = 1, 64 do
        local piece = m.chess.board[sq]
        if piece and Chess.colourOf(piece) == colour
            and Chess.typeOf(piece) == kind then
            out[#out + 1] = sq
        end
    end
    return out
end

local function randomOf(list)
    return list[math.random(#list)]
end

local function takePiece(m, colour, sq)
    local piece = m.chess.board[sq]
    if not piece then return false, "That square is empty." end
    table.insert(m.lost[other(colour)], {piece = piece, sq = sq})
    m.chess.board[sq] = nil
    return true
end

local list = {
    -- Tier 1 abilities
    {
        id = "step_bishop", name = "Slide", type = ABILITY, tier = 1,
        desc = "Move one of your bishops to any empty square.",
        targets = {"ownBishop", "empty"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[2]] = m.chess.board[sqs[1]]
            m.chess.board[sqs[1]] = nil
            return true
        end,
    },
    {
        id = "tower", name = "Tower", type = ABILITY, tier = 1,
        desc = "Move one of your rooks to any empty square.",
        targets = {"ownRook", "empty"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[2]] = m.chess.board[sqs[1]]
            m.chess.board[sqs[1]] = nil
            return true
        end,
    },
    {
        id = "sunbeam", name = "Sunbeam", type = ABILITY, tier = 1,
        desc = "Put a new pawn on any empty light square.",
        targets = {"emptyLight"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "p"
            return true
        end,
    },
    {
        id = "shade", name = "Shade", type = ABILITY, tier = 1,
        desc = "Put a new knight on any empty dark square.",
        targets = {"emptyDark"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "n"
            return true
        end,
    },
    {
        id = "pawn_swap", name = "Pawn Swap", type = ABILITY, tier = 1,
        free = true,
        desc = "Swap your king with one of your pawns. You still move.",
        targets = {"ownPawn"},
        apply = function(m, colour, sqs)
            local ksq = nil
            for sq = 1, 64 do
                if m.chess.board[sq] == colour .. "k" then ksq = sq break end
            end
            if not ksq then return false, "Your king is not on the board." end
            local psq = sqs[1]
            if not m.chess.board[psq] then
                return false, "There is no pawn there."
            end
            m.chess.board[ksq], m.chess.board[psq] =
                m.chess.board[psq], m.chess.board[ksq]
            return true
        end,
    },
    {
        id = "turncoat", name = "Turncoat", type = ABILITY, tier = 1,
        desc = "One enemy pawn joins your side.",
        targets = {"enemyPawn"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "p"
            return true
        end,
    },
    {
        id = "head_start", name = "Head Start", type = ABILITY, tier = 1,
        free = true,
        desc = "Your next draw comes three moves sooner. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.nextDraw = math.max(1, m.nextDraw - 3)
            return true
        end,
    },
    {
        id = "pawn_call", name = "Pawn Call", type = ABILITY, tier = 1,
        desc = "Bring back one of your lost pawns on a home square.",
        targets = {"emptyHome"},
        apply = function(m, colour, sqs)
            local lost = m.lost[colour]
            local at = nil
            for i = #lost, 1, -1 do
                if Chess.typeOf(lost[i].piece) == "p" then at = i break end
            end
            if not at then return false, "You have no lost pawn." end
            m.chess.board[sqs[1]] = lost[at].piece
            table.remove(lost, at)
            return true
        end,
    },

    -- Tier 1 curses
    {
        id = "stiff_neck", name = "Stiff Neck", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move cannot be a bishop move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].noBishop = true
            return true
        end,
    },
    {
        id = "heavy_hand", name = "Heavy Hand", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move cannot be a rook move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].noRook = true
            return true
        end,
    },
    {
        id = "crown_fear", name = "Crown Fear", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move cannot be a queen move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].noQueen = true
            return true
        end,
    },
    {
        id = "red_mist", name = "Red Mist", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move must take a piece.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].mustCapture = true
            return true
        end,
    },
    {
        id = "slow_start", name = "Slow Start", type = CURSE, tier = 1,
        desc = "Curse yourself: your next draw comes four moves later.",
        targets = {},
        apply = function(m, colour, sqs)
            m.nextDraw = m.nextDraw + 4
            return true
        end,
    },
    {
        id = "tied_hooves", name = "Tied Hooves", type = CURSE, tier = 1,
        desc = "Curse yourself: your knights cannot move for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "n") == 0 then
                return false, "You have no knights."
            end
            m.effects[colour].frozenType.n = 3
            return true
        end,
    },

    -- Tier 2 abilities
    {
        id = "watch_queen", name = "Watch Queen", type = ABILITY, tier = 2,
        free = true,
        desc = "Your queen cannot be taken for 3 turns. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "q") == 0 then
                return false, "You have no queen."
            end
            m.effects[colour].typeSafe.q = 3
            return true
        end,
    },
    {
        id = "watch_rooks", name = "Watch Rooks", type = ABILITY, tier = 2,
        free = true,
        desc = "Your rooks cannot be taken for 3 turns. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "r") == 0 then
                return false, "You have no rooks."
            end
            m.effects[colour].typeSafe.r = 3
            return true
        end,
    },
    {
        id = "guard_small", name = "Guard Small", type = ABILITY, tier = 2,
        desc = "Your knights and bishops cannot be taken for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "n") == 0
                and #squaresOf(m, colour, "b") == 0 then
                return false, "You have no knight or bishop."
            end
            m.effects[colour].typeSafe.n = 3
            m.effects[colour].typeSafe.b = 3
            return true
        end,
    },
    {
        id = "promote_rook", name = "Rook Up", type = ABILITY, tier = 2,
        desc = "Change one of your pawns into a rook.",
        targets = {"ownPawn"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "r"
            return true
        end,
    },
    {
        id = "knighting", name = "Knighting", type = ABILITY, tier = 2,
        desc = "Change one of your pawns into a knight.",
        targets = {"ownPawn"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "n"
            return true
        end,
    },
    {
        id = "demote", name = "Demote", type = ABILITY, tier = 2, free = true,
        desc = "Turn the enemy queen into a rook. You still move.",
        targets = {"enemyQueen"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = other(colour) .. "r"
            return true
        end,
    },
    {
        id = "courier", name = "Courier", type = ABILITY, tier = 2,
        desc = "Move one of your rooks to an empty home square.",
        targets = {"ownRook", "emptyHome"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[2]] = m.chess.board[sqs[1]]
            m.chess.board[sqs[1]] = nil
            return true
        end,
    },
    {
        id = "stone_skin", name = "Stone Skin", type = ABILITY, tier = 2,
        free = true,
        desc = "Your pawns cannot be taken for 2 turns. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "p") == 0 then
                return false, "You have no pawns."
            end
            m.effects[colour].typeSafe.p = 2
            return true
        end,
    },
    {
        id = "sniper_bishop", name = "Bishop Shot", type = ABILITY, tier = 2,
        desc = "Take an enemy bishop from far away.",
        targets = {"enemyBishop"},
        apply = function(m, colour, sqs)
            return takePiece(m, colour, sqs[1])
        end,
    },

    -- Tier 2 curses
    {
        id = "iron_rust", name = "Iron Rust", type = CURSE, tier = 2,
        desc = "Curse yourself: your rooks cannot move for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "r") == 0 then
                return false, "You have no rooks."
            end
            m.effects[colour].frozenType.r = 3
            return true
        end,
    },
    {
        id = "sore_knees", name = "Sore Knees", type = CURSE, tier = 2,
        desc = "Curse yourself: your bishops cannot move for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "b") == 0 then
                return false, "You have no bishops."
            end
            m.effects[colour].frozenType.b = 3
            return true
        end,
    },
    {
        id = "leaden_feet", name = "Leaden Feet", type = CURSE, tier = 2,
        desc = "Curse yourself: your knights cannot move for 3 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "n") == 0 then
                return false, "You have no knights."
            end
            m.effects[colour].frozenType.n = 4
            return true
        end,
    },
    {
        id = "chained_queen", name = "Chained Queen", type = CURSE, tier = 2,
        desc = "Curse yourself: your queen cannot move for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "q") == 0 then
                return false, "You have no queen."
            end
            m.effects[colour].frozenType.q = 3
            return true
        end,
    },
    {
        id = "short_clock", name = "Short Clock", type = CURSE, tier = 2,
        desc = "Curse yourself: your next draw comes five moves later.",
        targets = {},
        apply = function(m, colour, sqs)
            m.nextDraw = m.nextDraw + 5
            return true
        end,
    },
    {
        id = "glass_pawns", name = "Glass Pawns", type = CURSE, tier = 2,
        desc = "Curse yourself: lose one of your pawns at random.",
        targets = {},
        apply = function(m, colour, sqs)
            local pawns = squaresOf(m, colour, "p")
            if #pawns == 0 then return false, "You have no pawns." end
            local pawnSq = randomOf(pawns)
            table.insert(m.lost[colour],
                {piece = m.chess.board[pawnSq], sq = pawnSq})
            m.chess.board[pawnSq] = nil
            return true
        end,
    },
    {
        id = "hunger", name = "Hunger", type = CURSE, tier = 2,
        desc = "Curse yourself: your next move must take a piece.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].mustCapture = true
            return true
        end,
    },

    -- Tier 3 abilities
    {
        id = "royal_guard", name = "Royal Guard", type = ABILITY, tier = 3,
        free = true,
        desc = "Your queen and rooks cannot be taken for 3 turns. You move.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "q") == 0
                and #squaresOf(m, colour, "r") == 0 then
                return false, "You have no queen or rook."
            end
            m.effects[colour].typeSafe.q = 3
            m.effects[colour].typeSafe.r = 3
            return true
        end,
    },
    {
        id = "levy", name = "Levy", type = ABILITY, tier = 3,
        desc = "Put two new pawns on empty home squares.",
        targets = {"emptyHome", "emptyHome"},
        apply = function(m, colour, sqs)
            if sqs[1] == sqs[2] then return false, "Pick two squares." end
            m.chess.board[sqs[1]] = colour .. "p"
            m.chess.board[sqs[2]] = colour .. "p"
            return true
        end,
    },
    {
        id = "call_guard", name = "Call Guard", type = ABILITY, tier = 3,
        desc = "Put a new rook on an empty home square.",
        targets = {"emptyHome"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "r"
            return true
        end,
    },
    {
        id = "queen_call", name = "Queen Call", type = ABILITY, tier = 3,
        desc = "Put a new queen on an empty home square.",
        targets = {"emptyHome"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "q"
            return true
        end,
    },
    {
        id = "time_warp", name = "Time Warp", type = ABILITY, tier = 3,
        free = true,
        desc = "Next draw three moves sooner and one extra draw. You move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.nextDraw = math.max(1, m.nextDraw - 3)
            m.queue[#m.queue + 1] = colour
            return true
        end,
    },
    {
        id = "purge", name = "Purge", type = ABILITY, tier = 3,
        desc = "Take one enemy bishop and one enemy knight.",
        targets = {"enemyBishop", "enemyKnight"},
        apply = function(m, colour, sqs)
            local bsq, nsq = sqs[1], sqs[2]
            local bishop, knight = m.chess.board[bsq], m.chess.board[nsq]
            if not bishop or not knight then
                return false, "Both pieces must be on the board."
            end
            table.insert(m.lost[other(colour)], {piece = bishop, sq = bsq})
            table.insert(m.lost[other(colour)], {piece = knight, sq = nsq})
            m.chess.board[bsq] = nil
            m.chess.board[nsq] = nil
            return true
        end,
    },
    {
        id = "rescue", name = "Rescue", type = ABILITY, tier = 3,
        desc = "Bring back your last lost piece on any empty square.",
        targets = {"empty"},
        apply = function(m, colour, sqs)
            local lost = m.lost[colour]
            local last = lost[#lost]
            if not last then return false, "You have no lost piece." end
            m.chess.board[sqs[1]] = last.piece
            table.remove(lost)
            return true
        end,
    },
    {
        id = "defect", name = "Defect", type = ABILITY, tier = 3,
        desc = "One enemy rook becomes your rook.",
        targets = {"enemyRook"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "r"
            return true
        end,
    },

    -- Tier 3 curses
    {
        id = "twin_rust", name = "Twin Rust", type = CURSE, tier = 3,
        desc = "Curse yourself: your rooks and bishops cannot move 3 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            if #squaresOf(m, colour, "r") == 0
                and #squaresOf(m, colour, "b") == 0 then
                return false, "You have no rook or bishop."
            end
            m.effects[colour].frozenType.r = 4
            m.effects[colour].frozenType.b = 4
            return true
        end,
    },
    {
        id = "lost_voice", name = "Lost Voice", type = CURSE, tier = 3,
        desc = "Curse yourself: you are silent for 3 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].silence = 4
            return true
        end,
    },
    {
        id = "kings_shadow", name = "King's Shadow", type = CURSE, tier = 3,
        desc = "Curse yourself: your king cannot move for 3 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].frozenType.k = 4
            return true
        end,
    },
    {
        id = "open_vault", name = "Open Vault", type = CURSE, tier = 3,
        desc = "Curse yourself: the enemy gets two free draws and sees your hand.",
        targets = {},
        apply = function(m, colour, sqs)
            local foe = other(colour)
            m.queue[#m.queue + 1] = foe
            m.queue[#m.queue + 1] = foe
            m.effects[foe].openBook = 3
            return true
        end,
    },
}

return list
