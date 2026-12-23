-- More cards for Chess Roulette. src/cards.lua adds this list to the codex.
-- This file has no love.* calls, so the terminal tests can run it.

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

local function flipSquare(sq)
    local f = Chess.fileOf(sq)
    local r = Chess.rankOf(sq)
    return Chess.sqIndex(f, 9 - r)
end

local function pawnDir(colour)
    return colour == "w" and 1 or -1
end

-- Put a piece on a square. A pawn that reaches its far rank becomes a queen.
local function place(board, sq, piece)
    if piece and Chess.typeOf(piece) == "p" then
        local rank = Chess.rankOf(sq)
        if (Chess.colourOf(piece) == "w" and rank == 8)
            or (Chess.colourOf(piece) == "b" and rank == 1) then
            piece = Chess.colourOf(piece) .. "q"
        end
    end
    board[sq] = piece
    return piece
end

local list = {
    -- Tier 1 abilities
    {
        id = "push", name = "Push", type = ABILITY, tier = 1,
        desc = "Move one of your pawns one square forward.",
        targets = {"ownPawn", "empty"},
        apply = function(m, colour, sqs)
            local from, to = sqs[1], sqs[2]
            if Chess.rankOf(to) ~= Chess.rankOf(from) + pawnDir(colour)
                or Chess.fileOf(to) ~= Chess.fileOf(from) then
                return false, "Pick the square in front of the pawn."
            end
            local piece = m.chess.board[from]
            m.chess.board[from] = nil
            place(m.chess.board, to, piece)
            return true
        end,
    },
    {
        id = "swap_own", name = "Switch", type = ABILITY, tier = 1,
        desc = "Swap two of your own pieces.",
        targets = {"ownNonKing", "ownNonKing"},
        apply = function(m, colour, sqs)
            if sqs[1] == sqs[2] then return false, "Pick two pieces." end
            m.chess.board[sqs[1]], m.chess.board[sqs[2]] =
                m.chess.board[sqs[2]], m.chess.board[sqs[1]]
            return true
        end,
    },
    {
        id = "burn", name = "Burn", type = ABILITY, tier = 1, free = true,
        desc = "Burn one random card from the enemy hand. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            local hand = m.hands[other(colour)]
            if #hand == 0 then return false, "The enemy has no cards." end
            table.remove(hand, math.random(#hand))
            return true
        end,
    },
    {
        id = "reveal", name = "Reveal", type = ABILITY, tier = 1, free = true,
        desc = "Show one random enemy hand card for 3 turns. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            local hand = m.hands[other(colour)]
            if #hand == 0 then return false, "The enemy has no cards." end
            m.effects[other(colour)].reveal = {
                id = randomOf(hand), turns = 3,
            }
            return true
        end,
    },
    {
        id = "knight_hop", name = "Hop", type = ABILITY, tier = 1,
        desc = "Move one of your knights to any empty square.",
        targets = {"ownKnight", "empty"},
        apply = function(m, colour, sqs)
            local piece = m.chess.board[sqs[1]]
            m.chess.board[sqs[1]] = nil
            place(m.chess.board, sqs[2], piece)
            return true
        end,
    },
    {
        id = "pawn_guard", name = "Pawn Guard", type = ABILITY, tier = 1,
        free = true,
        desc = "The square of one of your pawns is safe from capture for 2 enemy turns. You still move.",
        targets = {"ownPawn"},
        apply = function(m, colour, sqs)
            m.effects[colour].shielded[sqs[1]] = 3
            return true
        end,
    },
    {
        id = "rally", name = "Rally", type = ABILITY, tier = 1,
        desc = "Move one of your pawns two squares forward.",
        targets = {"ownPawn", "empty"},
        apply = function(m, colour, sqs)
            local from, to = sqs[1], sqs[2]
            local dir = pawnDir(colour)
            if Chess.fileOf(to) ~= Chess.fileOf(from)
                or Chess.rankOf(to) ~= Chess.rankOf(from) + 2 * dir then
                return false, "Pick the square two steps ahead of the pawn."
            end
            local skip = Chess.sqIndex(Chess.fileOf(from),
                Chess.rankOf(from) + dir)
            if m.chess.board[skip] then
                return false, "The square in front of the pawn must be empty."
            end
            local piece = m.chess.board[from]
            m.chess.board[from] = nil
            place(m.chess.board, to, piece)
            return true
        end,
    },
    {
        id = "retreat", name = "Retreat", type = ABILITY, tier = 1,
        desc = "Move one of your pieces to an empty home square.",
        targets = {"ownNonKing", "emptyHome"},
        apply = function(m, colour, sqs)
            local piece = m.chess.board[sqs[1]]
            m.chess.board[sqs[1]] = nil
            place(m.chess.board, sqs[2], piece)
            return true
        end,
    },
    {
        id = "cleanse", name = "Cleanse", type = ABILITY, tier = 1, free = true,
        desc = "Clear your move curses, edge block and piece locks. You move.",
        targets = {},
        apply = function(m, colour, sqs)
            local e = m.effects[colour]
            e.pawnOnly, e.noCapture, e.samePiece = false, false, nil
            e.narrow, e.pawnTurns = 0, 0
            e.knightOnly, e.kingOnly = false, false
            e.noPawn, e.lightOnly, e.noKnight, e.homeOnly = false, false, false, false
            e.noBishop, e.noRook, e.noQueen = false, false, false
            e.mustCapture, e.frozenType = false, {}
            return true
        end,
    },
    {
        id = "eject", name = "Eject", type = ABILITY, tier = 1,
        desc = "Drop one pawn to bring your last lost piece to a home square.",
        targets = {"emptyHome"},
        apply = function(m, colour, sqs)
            local lost = m.lost[colour]
            local last = lost[#lost]
            if not last then return false, "You have no lost piece." end
            local pawns = squaresOf(m, colour, "p")
            if #pawns == 0 then return false, "You have no pawn to drop." end
            local pawnSq = pawns[1]
            -- Take the restored piece off the lost list first, then record
            -- the dropped pawn as the new last lost piece.
            table.remove(lost)
            m.chess.board[pawnSq] = nil
            table.insert(lost, {piece = colour .. "p", sq = pawnSq})
            place(m.chess.board, sqs[1], last.piece)
            return true
        end,
    },

    -- Tier 1 curses
    {
        id = "knight_bound", name = "Knight Bound", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move must be a knight move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].knightOnly = true
            return true
        end,
    },
    {
        id = "second_thoughts", name = "Second Thoughts", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move must be a king move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].kingOnly = true
            return true
        end,
    },
    {
        id = "overworked", name = "Overworked", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move cannot be a pawn move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].noPawn = true
            return true
        end,
    },
    {
        id = "wither", name = "Wither", type = CURSE, tier = 1,
        desc = "Curse yourself: one of your pawns cannot move on your next turn.",
        targets = {},
        apply = function(m, colour, sqs)
            local pawns = squaresOf(m, colour, "p")
            if #pawns == 0 then return false, "You have no pawns." end
            m.effects[colour].frozen[randomOf(pawns)] = 2
            return true
        end,
    },
    {
        id = "exposed", name = "Exposed", type = CURSE, tier = 1,
        desc = "Curse yourself: the enemy sees your hand for one turn.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].openBook = 1
            return true
        end,
    },
    {
        id = "tight_collar", name = "Tight Collar", type = CURSE, tier = 1,
        desc = "Curse yourself: your next move must use a pawn, knight or bishop.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].lightOnly = true
            return true
        end,
    },

    -- Tier 2 abilities
    {
        id = "ward", name = "Ward", type = ABILITY, tier = 2, free = true,
        desc = "One of your squares cannot be picked by enemy cards for 2 enemy turns. You still move.",
        targets = {"ownNonKing"},
        apply = function(m, colour, sqs)
            m.effects[colour].warded[sqs[1]] = 3
            return true
        end,
    },
    {
        id = "mirror", name = "Mirror", type = ABILITY, tier = 2,
        desc = "Copy the enemy last move with your own piece, top to bottom.",
        targets = {},
        apply = function(m, colour, sqs)
            local last = m.lastMove
            if not last then return false, "There is no move to mirror." end
            if last.colour ~= other(colour) then
                return false, "The last move was not the enemy's."
            end
            if last.flag == "castle" or last.flag == "ep" then
                return false, "That move cannot be mirrored."
            end
            local from = flipSquare(last.from)
            local to = flipSquare(last.to)
            local piece = m.chess.board[from]
            if not piece or Chess.colourOf(piece) ~= colour
                or Chess.typeOf(piece) ~= Chess.typeOf(last.piece) then
                return false, "No matching piece on the mirror square."
            end
            local scratch = Chess.clone(m.chess)
            scratch.turn = colour
            local move = Chess.findMove(scratch, from, to, last.promo)
            if not move then return false, "The mirrored move is not legal." end
            m.chess.board[from] = nil
            if move.capture and Chess.typeOf(move.capture) == "k" then
                m.chess.winner = colour
                m.chess.board[to] = piece
                return true
            end
            if move.promo then piece = colour .. move.promo end
            place(m.chess.board, to, piece)
            if move.capture then
                table.insert(m.lost[other(colour)],
                    {piece = move.capture, sq = to})
            end
            return true
        end,
    },
    {
        id = "switcheroo", name = "Switcheroo", type = ABILITY, tier = 2,
        desc = "Swap one of your other cards with a random enemy card.",
        targets = {},
        apply = function(m, colour, sqs)
            local foe = other(colour)
            local mine, theirs = m.hands[colour], m.hands[foe]
            -- Match.useCard removed the used Switch card before this runs.
            if #mine < 1 then
                return false, "You need another card to swap."
            end
            if #theirs == 0 then return false, "The enemy hand is empty." end
            local i = math.random(#mine)
            local j = math.random(#theirs)
            mine[i], theirs[j] = theirs[j], mine[i]
            return true
        end,
    },
    {
        id = "barricade", name = "Barricade", type = ABILITY, tier = 2,
        free = true,
        desc = "Two of your squares cannot be captured for 2 enemy turns. You still move.",
        targets = {"ownNonKing", "ownNonKing"},
        apply = function(m, colour, sqs)
            if sqs[1] == sqs[2] then return false, "Pick two pieces." end
            m.effects[colour].shielded[sqs[1]] = 3
            m.effects[colour].shielded[sqs[2]] = 3
            return true
        end,
    },
    {
        id = "conscript", name = "Conscript", type = ABILITY, tier = 2,
        desc = "Change one of your pawns into a bishop.",
        targets = {"ownPawn"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "b"
            return true
        end,
    },
    {
        id = "convert", name = "Convert", type = ABILITY, tier = 2,
        desc = "One enemy knight becomes your knight.",
        targets = {"enemyKnight"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "n"
            return true
        end,
    },
    {
        id = "bolt", name = "Bolt", type = ABILITY, tier = 2,
        desc = "Freeze one enemy pawn and one enemy knight for 2 turns.",
        targets = {"enemyPawn", "enemyKnight"},
        apply = function(m, colour, sqs)
            local e = m.effects[other(colour)]
            e.frozen[sqs[1]] = 2
            e.frozen[sqs[2]] = 2
            return true
        end,
    },
    {
        id = "royal_push", name = "Royal Push", type = ABILITY, tier = 2,
        desc = "Move your queen to any empty square.",
        targets = {"ownQueen", "empty"},
        apply = function(m, colour, sqs)
            local piece = m.chess.board[sqs[1]]
            m.chess.board[sqs[1]] = nil
            place(m.chess.board, sqs[2], piece)
            return true
        end,
    },

    -- Tier 2 curses
    {
        id = "clogged", name = "Clogged", type = CURSE, tier = 2,
        desc = "Curse yourself: you lose one card slot for the rest of the game.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].lostSlot = 1
            return true
        end,
    },
    {
        id = "tremble", name = "Tremble", type = CURSE, tier = 2,
        desc = "Curse yourself: your next two moves must be pawn moves.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].pawnTurns = 2
            return true
        end,
    },
    {
        id = "glass_king", name = "Glass King", type = CURSE, tier = 2,
        desc = "Curse yourself: your king jumps to a random empty square.",
        targets = {},
        apply = function(m, colour, sqs)
            local ksq = nil
            local empty = {}
            for sq = 1, 64 do
                local piece = m.chess.board[sq]
                if not piece then
                    empty[#empty + 1] = sq
                elseif piece == colour .. "k" then
                    ksq = sq
                end
            end
            if not ksq then return false, "Your king is not on the board." end
            if #empty == 0 then return false, "There is no empty square." end
            local to = randomOf(empty)
            m.chess.board[to] = m.chess.board[ksq]
            m.chess.board[ksq] = nil
            return true
        end,
    },
    {
        id = "winded", name = "Winded", type = CURSE, tier = 2,
        desc = "Curse yourself: your next move cannot be a knight move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].noKnight = true
            return true
        end,
    },
    {
        id = "locked_hand", name = "Locked Hand", type = CURSE, tier = 2,
        desc = "Curse yourself: you cannot use free cards for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].noFreeTurns = 3
            return true
        end,
    },
    {
        id = "cursed_ground", name = "Cursed Ground", type = CURSE, tier = 2,
        desc = "Curse yourself: your next move must land on your own half.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].homeOnly = true
            return true
        end,
    },

    -- Tier 3 abilities
    {
        id = "blackout", name = "Blackout", type = ABILITY, tier = 3, free = true,
        desc = "The enemy is silent for 2 turns and you see their hand.",
        targets = {},
        apply = function(m, colour, sqs)
            local foe = other(colour)
            m.effects[foe].silence = 2
            m.effects[foe].openBook = 3
            return true
        end,
    },
    {
        id = "mass_recall", name = "Mass Recall", type = ABILITY, tier = 3,
        desc = "Bring back your last two lost pieces on home squares.",
        targets = {"emptyHome", "emptyHome"},
        apply = function(m, colour, sqs)
            if sqs[1] == sqs[2] then return false, "Pick two squares." end
            local lost = m.lost[colour]
            if #lost == 0 then return false, "You have no lost piece." end
            for _, sq in ipairs(sqs) do
                local last = lost[#lost]
                if not last then break end
                place(m.chess.board, sq, last.piece)
                table.remove(lost)
            end
            return true
        end,
    },
    {
        id = "crown_swap", name = "Crown Swap", type = ABILITY, tier = 3,
        free = true,
        desc = "Swap your queen with the enemy queen. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            local mine = squaresOf(m, colour, "q")
            local theirs = squaresOf(m, other(colour), "q")
            if #mine == 0 then return false, "You have no queen." end
            if #theirs == 0 then return false, "The enemy has no queen." end
            local a, b = mine[1], theirs[1]
            m.chess.board[a], m.chess.board[b] =
                m.chess.board[b], m.chess.board[a]
            return true
        end,
    },
    {
        id = "stasis", name = "Stasis", type = ABILITY, tier = 3,
        desc = "All enemy pieces cannot move for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            local foe = other(colour)
            local e = m.effects[foe]
            local any = false
            for sq = 1, 64 do
                local piece = m.chess.board[sq]
                if piece and Chess.colourOf(piece) == foe then
                    e.frozen[sq] = 2
                    any = true
                end
            end
            if not any then return false, "The enemy has no pieces." end
            return true
        end,
    },
    {
        id = "plunder", name = "Plunder", type = ABILITY, tier = 3,
        desc = "Take a random card from the enemy hand and keep it.",
        targets = {},
        apply = function(m, colour, sqs)
            local foe = other(colour)
            local theirs = m.hands[foe]
            if #theirs == 0 then return false, "The enemy hand is empty." end
            local cap = math.max(1, 3 - (m.effects[colour].lostSlot or 0))
            if #m.hands[colour] >= cap then
                return false, "Your hand is full."
            end
            local idx = math.random(#theirs)
            local id = table.remove(theirs, idx)
            m.hands[colour][#m.hands[colour] + 1] = id
            return true
        end,
    },
    {
        id = "ascend", name = "Ascend", type = ABILITY, tier = 3, free = true,
        desc = "Change one of your pawns into a queen on any square.",
        targets = {"ownPawn"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "q"
            return true
        end,
    },

    -- Tier 3 curses
    {
        id = "collapse", name = "Collapse", type = CURSE, tier = 3,
        desc = "Curse yourself: lose two of your pawns.",
        targets = {},
        apply = function(m, colour, sqs)
            local pawns = squaresOf(m, colour, "p")
            if #pawns < 2 then return false, "You have fewer than two pawns." end
            for i = 1, 2 do
                local pawnSq = pawns[i]
                table.insert(m.lost[colour],
                    {piece = m.chess.board[pawnSq], sq = pawnSq})
                m.chess.board[pawnSq] = nil
            end
            return true
        end,
    },
    {
        id = "greed", name = "Greed", type = CURSE, tier = 3,
        desc = "Curse yourself: the enemy gets two free draws.",
        targets = {},
        apply = function(m, colour, sqs)
            m.queue[#m.queue + 1] = other(colour)
            m.queue[#m.queue + 1] = other(colour)
            return true
        end,
    },
    {
        id = "lockout", name = "Lockout", type = CURSE, tier = 3,
        desc = "Curse yourself: you are silent for 2 turns and lose a card.",
        targets = {},
        apply = function(m, colour, sqs)
            -- Match.useCard removed the used Lockout card before this runs.
            local hand = m.hands[colour]
            if #hand < 1 then return false, "You have no other card to lose." end
            m.effects[colour].silence = 2
            table.remove(hand, math.random(#hand))
            return true
        end,
    },
    {
        id = "stone_king", name = "Stone King", type = CURSE, tier = 3,
        desc = "Curse yourself: your king and one rook cannot move for 3 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            local ksq = nil
            for sq = 1, 64 do
                if m.chess.board[sq] == colour .. "k" then ksq = sq break end
            end
            if not ksq then return false, "Your king is not on the board." end
            local e = m.effects[colour]
            e.frozen[ksq] = 4
            local rooks = squaresOf(m, colour, "r")
            if #rooks > 0 then e.frozen[randomOf(rooks)] = 4 end
            return true
        end,
    },
}

return list
