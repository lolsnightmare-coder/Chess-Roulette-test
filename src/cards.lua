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

local function kingSquare(m, colour)
    for sq = 1, 64 do
        if m.chess.board[sq] == colour .. "k" then return sq end
    end
    return nil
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

-- True when sq is on the owner's first two ranks.
local function onHomeRanks(colour, sq)
    local rank = Chess.rankOf(sq)
    if colour == "w" then return rank <= 2 end
    return rank >= 7
end

local function randomOf(list)
    return list[math.random(#list)]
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
            place(m.chess.board, sq, last.piece)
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

    -- Tier 1 curses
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
            local piece = sq and m.chess.board[sq]
            if not piece or Chess.colourOf(piece) ~= colour then
                return false, "Your last moved piece is not on the board."
            end
            m.effects[colour].samePiece = sq
            return true
        end,
    },
    {
        id = "narrow", name = "Narrow", type = CURSE, tier = 1,
        desc = "Curse yourself: no a-file or h-file on your next move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].narrow = 2
            return true
        end,
    },

    -- Tier 2 abilities
    {
        id = "revenge", name = "Revenge", type = ABILITY, tier = 2,
        desc = "Take the piece that took your last piece. You lose your turn.",
        targets = {},
        apply = function(m, colour, sqs)
            local lost = m.lost[colour]
            local last = lost[#lost]
            if not last then return false, "You have lost no piece." end
            local victim = m.chess.board[last.sq]
            if not victim then return false, "No enemy piece is on that square." end
            m.chess.board[last.sq] = last.piece
            table.remove(m.lost[colour])
            if Chess.typeOf(victim) == "k" then
                m.chess.winner = colour
            else
                table.insert(m.lost[other(colour)], {piece = victim, sq = last.sq})
            end
            return true
        end,
    },
    {
        id = "teleport", name = "Teleport", type = ABILITY, tier = 2,
        desc = "Move one of your pieces to any empty square.",
        targets = {"ownNonKing", "empty"},
        apply = function(m, colour, sqs)
            local from, to = sqs[1], sqs[2]
            local piece = m.chess.board[from]
            m.chess.board[from] = nil
            place(m.chess.board, to, piece)
            return true
        end,
    },
    {
        id = "shield", name = "Shield", type = ABILITY, tier = 2,
        desc = "The square of one of your pieces is safe from capture for 2 enemy turns.",
        targets = {"ownNonKing"},
        apply = function(m, colour, sqs)
            m.effects[colour].shielded[sqs[1]] = 3
            return true
        end,
    },
    {
        id = "double_step", name = "Double Step", type = ABILITY, tier = 2,
        desc = "Move the same piece twice. The second move cannot capture.",
        targets = {"ownPiece", "any", "empty"},
        apply = function(m, colour, sqs)
            local from, via, to = sqs[1], sqs[2], sqs[3]
            if from == via or via == to or from == to then
                return false, "Each move must go to a new square."
            end
            -- Check moves on a scratch board so a bad second move changes nothing.
            local scratch = {chess = Chess.clone(m.chess)}
            scratch.chess.turn = colour
            local first = Chess.findMove(scratch.chess, from, via)
            if not first then return false, "The first move is illegal." end
            if first.capture and Chess.typeOf(first.capture) == "k" then
                return false, "Double Step cannot capture the king."
            end
            local nextChess = Chess.applyMove(scratch.chess, first)
            nextChess.turn = colour
            local second = Chess.findMove(nextChess, via, to)
            if not second then return false, "The second move is illegal." end
            if second.capture then return false, "The second move cannot capture." end
            if first.capture then
                local victimSq = via
                if first.flag == "ep" then
                    victimSq = Chess.sqIndex(Chess.fileOf(via), Chess.rankOf(from))
                end
                table.insert(m.lost[other(colour)],
                    {piece = m.chess.board[victimSq], sq = victimSq})
            end
            m.chess.board = nextChess.board
            local piece = m.chess.board[via]
            m.chess.board[via] = nil
            place(m.chess.board, to, piece)
            return true
        end,
    },
    {
        id = "freeze", name = "Freeze", type = ABILITY, tier = 2,
        desc = "The square of one enemy piece cannot move for 3 turns.",
        targets = {"enemyNonKing"},
        apply = function(m, colour, sqs)
            m.effects[other(colour)].frozen[sqs[1]] = 3
            return true
        end,
    },
    {
        id = "escape", name = "Escape", type = ABILITY, tier = 2,
        desc = "Move your king to any empty square.",
        targets = {"empty"},
        apply = function(m, colour, sqs)
            local from = kingSquare(m, colour)
            if not from then return false, "Your king is not on the board." end
            m.chess.board[sqs[1]] = colour .. "k"
            m.chess.board[from] = nil
            return true
        end,
    },
    {
        id = "bunker", name = "Bunker", type = ABILITY, tier = 2,
        desc = "Your king cannot be captured on the next enemy turn.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].kingSafe = 2
            return true
        end,
    },
    {
        id = "rewind", name = "Rewind", type = ABILITY, tier = 2,
        desc = "Undo the last enemy move and take the turn.",
        targets = {},
        apply = function(m, colour, sqs)
            local last = m.lastMove
            if not last then return false, "There is no move to undo." end
            if last.colour ~= other(colour) then
                return false, "The last move was not the enemy's."
            end
            if last.capture and Chess.typeOf(last.capture) == "k" then
                return false, "You cannot rewind a king capture."
            end
            m.chess.board[last.from] = last.piece
            if last.flag == "ep" and last.capture then
                local victimSq = Chess.sqIndex(Chess.fileOf(last.to), Chess.rankOf(last.from))
                m.chess.board[victimSq] = last.capture
                m.chess.board[last.to] = nil
                local list = m.lost[colour]
                for i = #list, 1, -1 do
                    if list[i].sq == victimSq and list[i].piece == last.capture then
                        table.remove(list, i)
                        break
                    end
                end
            elseif last.flag == "castle" then
                local rank = Chess.rankOf(last.to)
                m.chess.board[last.to] = nil
                if Chess.fileOf(last.to) == 7 then
                    m.chess.board[Chess.sqIndex(8, rank)] = m.chess.board[Chess.sqIndex(6, rank)]
                    m.chess.board[Chess.sqIndex(6, rank)] = nil
                else
                    m.chess.board[Chess.sqIndex(1, rank)] = m.chess.board[Chess.sqIndex(4, rank)]
                    m.chess.board[Chess.sqIndex(4, rank)] = nil
                end
            elseif last.capture then
                m.chess.board[last.to] = last.capture
                local list = m.lost[colour]
                for i = #list, 1, -1 do
                    if list[i].sq == last.to and list[i].piece == last.capture then
                        table.remove(list, i)
                        break
                    end
                end
            else
                m.chess.board[last.to] = nil
            end
            m.lastMove = nil
            m.lastMoved[other(colour)] = nil
            m.chess.turn = colour
            return true
        end,
    },
    {
        id = "copycat", name = "Copycat", type = ABILITY, tier = 2, free = true,
        desc = "Copy the last card the enemy used. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            if not m.lastCardBy or m.lastCardBy == colour then
                return false, "The enemy must use a card first."
            end
            local cap = math.max(1, 3 - (m.effects[colour].lostSlot or 0))
            if #m.hands[colour] < cap then
                m.hands[colour][#m.hands[colour] + 1] = m.lastCard
                m.lastCardBy = colour
            end
            return true
        end,
    },
    {
        id = "pocket", name = "Pocket", type = ABILITY, tier = 2,
        desc = "Drop a lost piece on any empty square.",
        targets = {"empty"},
        apply = function(m, colour, sqs)
            local lost = m.lost[colour]
            local last = lost[#lost]
            if not last then return false, "You have no lost piece." end
            place(m.chess.board, sqs[1], last.piece)
            table.remove(lost)
            return true
        end,
    },

    -- Tier 2 curses
    {
        id = "rust", name = "Rust", type = CURSE, tier = 2,
        desc = "One of your rooks cannot move for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            local sqs2 = squaresOf(m, colour, "r")
            if #sqs2 == 0 then return false, "You have no rooks." end
            m.effects[colour].frozen[randomOf(sqs2)] = 3
            return true
        end,
    },
    {
        id = "meltdown", name = "Meltdown", type = CURSE, tier = 2,
        desc = "One of your knights cannot move for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            local sqs2 = squaresOf(m, colour, "n")
            if #sqs2 == 0 then return false, "You have no knights." end
            m.effects[colour].frozen[randomOf(sqs2)] = 3
            return true
        end,
    },
    {
        id = "open_book", name = "Open Book", type = CURSE, tier = 2,
        desc = "The enemy sees your hand for one turn.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].openBook = 2
            return true
        end,
    },
    {
        id = "frozen_king", name = "Frozen King", type = CURSE, tier = 2,
        desc = "Your king cannot move on your next turn.",
        targets = {},
        apply = function(m, colour, sqs)
            local ksq = kingSquare(m, colour)
            if not ksq then return false, "Your king is not on the board." end
            m.effects[colour].frozen[ksq] = 2
            return true
        end,
    },
    {
        id = "blind_spot", name = "Blind Spot", type = CURSE, tier = 2,
        desc = "One of your pieces is hidden and frozen for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            local list = {}
            for sq = 1, 64 do
                local piece = m.chess.board[sq]
                if piece and Chess.colourOf(piece) == colour
                    and Chess.typeOf(piece) ~= "k" then
                    list[#list + 1] = sq
                end
            end
            if #list == 0 then return false, "You have no pieces to hide." end
            m.effects[colour].frozen[randomOf(list)] = 3
            return true
        end,
    },

    -- Tier 3 abilities
    {
        id = "spy", name = "Spy", type = ABILITY, tier = 3, free = true,
        desc = "Use one enemy piece for one move.",
        targets = {"enemyNonKing"},
        -- Sets effects[colour].spy = sq. Match lets that one piece move as
        -- if it were yours for one move. See match.lua.
        apply = function(m, colour, sqs)
            m.effects[colour].spy = sqs[1]
            return true
        end,
    },
    {
        id = "bribe", name = "Bribe", type = ABILITY, tier = 3,
        desc = "One enemy pawn becomes your pawn.",
        targets = {"enemyPawn"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "p"
            return true
        end,
    },
    {
        id = "summon", name = "Summon", type = ABILITY, tier = 3,
        desc = "Put a new knight on your first two ranks.",
        targets = {"emptyHome"},
        apply = function(m, colour, sqs)
            if not onHomeRanks(colour, sqs[1]) then
                return false, "Pick a square on your first two ranks."
            end
            m.chess.board[sqs[1]] = colour .. "n"
            return true
        end,
    },
    {
        id = "demolish", name = "Demolish", type = ABILITY, tier = 3,
        desc = "Remove an enemy piece. You lose a pawn.",
        targets = {"enemyNonKing"},
        apply = function(m, colour, sqs)
            local pawns = squaresOf(m, colour, "p")
            if #pawns == 0 then return false, "You have no pawn to lose." end
            local victim = m.chess.board[sqs[1]]
            m.chess.board[sqs[1]] = nil
            table.insert(m.lost[other(colour)], {piece = victim, sq = sqs[1]})
            local pawnSq = pawns[1]
            table.insert(m.lost[colour],
                {piece = m.chess.board[pawnSq], sq = pawnSq})
            m.chess.board[pawnSq] = nil
            return true
        end,
    },
    {
        id = "promote", name = "Promote", type = ABILITY, tier = 3,
        desc = "Promote a pawn on the fifth rank or higher to a queen.",
        targets = {"ownPawnHigh"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "q"
            return true
        end,
    },
    {
        id = "twin", name = "Twin", type = ABILITY, tier = 3,
        desc = "Copy one of your pieces next to it.",
        targets = {"ownNonKing", "emptyNext"},
        apply = function(m, colour, sqs)
            local from, to = sqs[1], sqs[2]
            local df = math.abs(Chess.fileOf(from) - Chess.fileOf(to))
            local dr = math.abs(Chess.rankOf(from) - Chess.rankOf(to))
            if math.max(df, dr) ~= 1 then
                return false, "Pick an empty square next to the piece."
            end
            place(m.chess.board, to, m.chess.board[from])
            return true
        end,
    },
    {
        id = "bait", name = "Bait", type = ABILITY, tier = 3,
        desc = "Swap the squares of your king and another piece.",
        targets = {"ownNonKing"},
        apply = function(m, colour, sqs)
            local ksq = kingSquare(m, colour)
            if not ksq then return false, "Your king is not on the board." end
            m.chess.board[ksq], m.chess.board[sqs[1]] =
                m.chess.board[sqs[1]], m.chess.board[ksq]
            return true
        end,
    },

    -- Tier 3 curses
    {
        id = "skip", name = "Skip", type = CURSE, tier = 3,
        desc = "You lose your next turn.",
        targets = {},
        -- Sets effects[colour].skipNext. Match passes the turn. See match.lua.
        apply = function(m, colour, sqs)
            m.effects[colour].skipNext = true
            return true
        end,
    },
    {
        id = "mute", name = "Mute", type = CURSE, tier = 3,
        desc = "You cannot use cards for 2 turns.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].silence = 3
            return true
        end,
    },
    {
        id = "bleed", name = "Bleed", type = CURSE, tier = 3,
        desc = "Lose one of your pawns.",
        targets = {},
        apply = function(m, colour, sqs)
            local pawns = squaresOf(m, colour, "p")
            if #pawns == 0 then return false, "You have no pawns." end
            local pawnSq = pawns[1]
            table.insert(m.lost[colour],
                {piece = m.chess.board[pawnSq], sq = pawnSq})
            m.chess.board[pawnSq] = nil
            return true
        end,
    },
    {
        id = "shuffle", name = "Shuffle", type = CURSE, tier = 3,
        desc = "One of your pieces jumps to a random empty square.",
        targets = {},
        apply = function(m, colour, sqs)
            local list = {}
            for sq = 1, 64 do
                local piece = m.chess.board[sq]
                if piece and Chess.colourOf(piece) == colour
                    and Chess.typeOf(piece) ~= "k" then
                    list[#list + 1] = sq
                end
            end
            local empty = Cards.targetSquares(m, colour, "empty")
            if #list == 0 or #empty == 0 then return false, "No piece can jump." end
            local from = randomOf(list)
            local to = randomOf(empty)
            local piece = m.chess.board[from]
            m.chess.board[from] = nil
            place(m.chess.board, to, piece)
            return true
        end,
    },
    {
        id = "tax", name = "Tax", type = CURSE, tier = 3,
        desc = "Lose one card from your hand at random.",
        targets = {},
        apply = function(m, colour, sqs)
            -- Match.useCard removed the used Tax card before this runs.
            local hand = m.hands[colour]
            if #hand < 1 then return false, "You have no other card to lose." end
            table.remove(hand, math.random(#hand))
            return true
        end,
    },
    {
        id = "bounty", name = "Bounty", type = CURSE, tier = 3,
        desc = "The enemy gets one free draw.",
        targets = {},
        apply = function(m, colour, sqs)
            m.queue[#m.queue + 1] = other(colour)
            return true
        end,
    },
    -- More tier 1 abilities
    {
        id = "sniper", name = "Sniper", type = ABILITY, tier = 1,
        desc = "Take an enemy pawn from far away.",
        targets = {"enemyPawn"},
        apply = function(m, colour, sqs)
            local sq = sqs[1]
            local piece = m.chess.board[sq]
            if not piece then return false, "That square is empty." end
            table.insert(m.lost[other(colour)], {piece = piece, sq = sq})
            m.chess.board[sq] = nil
            return true
        end,
    },
    {
        id = "fortify", name = "Fortify", type = ABILITY, tier = 1, free = true,
        desc = "Your king cannot be taken for two turns. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].kingSafe = 3
            return true
        end,
    },
    {
        id = "peek", name = "Peek", type = ABILITY, tier = 1, free = true,
        desc = "See the enemy hand for three turns. You still move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[other(colour)].openBook = 3
            return true
        end,
    },
    -- More tier 2 abilities
    {
        id = "bodyguard", name = "Bodyguard", type = ABILITY, tier = 2,
        desc = "Put a new pawn on an empty home square.",
        targets = {"emptyHome"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "p"
            return true
        end,
    },
    {
        id = "ambush", name = "Ambush", type = ABILITY, tier = 2,
        desc = "Put a new knight on an empty home square.",
        targets = {"emptyHome"},
        apply = function(m, colour, sqs)
            m.chess.board[sqs[1]] = colour .. "n"
            return true
        end,
    },
    -- More tier 3 abilities
    {
        id = "storm", name = "Storm", type = ABILITY, tier = 3,
        desc = "Remove two enemy pawns from the board.",
        targets = {"enemyPawn", "enemyPawn"},
        apply = function(m, colour, sqs)
            if sqs[1] == sqs[2] then return false, "Pick two different pawns." end
            for _, sq in ipairs(sqs) do
                local piece = m.chess.board[sq]
                if piece then
                    table.insert(m.lost[other(colour)], {piece = piece, sq = sq})
                    m.chess.board[sq] = nil
                end
            end
            return true
        end,
    },
    {
        id = "royal_swap", name = "Royal Swap", type = ABILITY, tier = 3, free = true,
        desc = "Swap your king with one of your pieces. You still move.",
        targets = {"ownNonKing"},
        apply = function(m, colour, sqs)
            local ksq = kingSquare(m, colour)
            local psq = sqs[1]
            if not ksq or not m.chess.board[psq] then
                return false, "There is no piece there."
            end
            m.chess.board[ksq], m.chess.board[psq] =
                m.chess.board[psq], m.chess.board[ksq]
            return true
        end,
    },
    {
        id = "second_wind", name = "Second Wind", type = ABILITY, tier = 3,
        desc = "Bring back your last lost piece on a home square.",
        targets = {"emptyHome"},
        apply = function(m, colour, sqs)
            local lost = m.lost[colour]
            local last = lost[#lost]
            if not last then return false, "You have no lost piece." end
            place(m.chess.board, sqs[1], last.piece)
            table.remove(lost)
            return true
        end,
    },
    {
        id = "time_gift", name = "Time Gift", type = ABILITY, tier = 3,
        desc = "Draw an extra card at once.",
        targets = {},
        apply = function(m, colour, sqs)
            m.queue[#m.queue + 1] = colour
            return true
        end,
    },
    -- More curses
    {
        id = "stumble", name = "Stumble", type = CURSE, tier = 1,
        desc = "Your next move must be a pawn move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].pawnOnly = true
            return true
        end,
    },
    {
        id = "hesitate", name = "Hesitate", type = CURSE, tier = 1,
        desc = "Your next move cannot take a piece.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].noCapture = true
            return true
        end,
    },
    {
        id = "blind", name = "Blind", type = CURSE, tier = 2,
        desc = "You cannot move to the edge files on your next move.",
        targets = {},
        apply = function(m, colour, sqs)
            m.effects[colour].narrow = 2
            return true
        end,
    },
    {
        id = "misfire", name = "Misfire", type = CURSE, tier = 2,
        desc = "Lose one of your pieces at random.",
        targets = {},
        apply = function(m, colour, sqs)
            local list = {}
            for sq = 1, 64 do
                local piece = m.chess.board[sq]
                if piece and Chess.colourOf(piece) == colour
                    and Chess.typeOf(piece) ~= "k" then
                    list[#list + 1] = sq
                end
            end
            if #list == 0 then return false, "You have no piece to lose." end
            local sq = randomOf(list)
            table.insert(m.lost[colour], {piece = m.chess.board[sq], sq = sq})
            m.chess.board[sq] = nil
            return true
        end,
    },
    {
        id = "debt", name = "Debt", type = CURSE, tier = 2,
        desc = "The enemy gets one free draw.",
        targets = {},
        apply = function(m, colour, sqs)
            m.queue[#m.queue + 1] = other(colour)
            return true
        end,
    },
}

-- More cards live in their own files, so the main list stays short.
for _, file in ipairs({"src.cards_more", "src.cards_pack3"}) do
    for _, card in ipairs(require(file)) do
        list[#list + 1] = card
    end
end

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

-- Tier 1 opens at move 1, tier 2 at move 20, tier 3 at move 32.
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
        elseif kind == "enemyPawn" then
            ok = piece and Chess.colourOf(piece) == foe
                and Chess.typeOf(piece) == "p"
        elseif kind == "ownKnight" then
            ok = piece and Chess.colourOf(piece) == colour
                and Chess.typeOf(piece) == "n"
        elseif kind == "ownQueen" then
            ok = piece and Chess.colourOf(piece) == colour
                and Chess.typeOf(piece) == "q"
        elseif kind == "enemyKnight" then
            ok = piece and Chess.colourOf(piece) == foe
                and Chess.typeOf(piece) == "n"
        elseif kind == "ownBishop" then
            ok = piece and Chess.colourOf(piece) == colour
                and Chess.typeOf(piece) == "b"
        elseif kind == "ownRook" then
            ok = piece and Chess.colourOf(piece) == colour
                and Chess.typeOf(piece) == "r"
        elseif kind == "enemyBishop" then
            ok = piece and Chess.colourOf(piece) == foe
                and Chess.typeOf(piece) == "b"
        elseif kind == "enemyRook" then
            ok = piece and Chess.colourOf(piece) == foe
                and Chess.typeOf(piece) == "r"
        elseif kind == "enemyQueen" then
            ok = piece and Chess.colourOf(piece) == foe
                and Chess.typeOf(piece) == "q"
        elseif kind == "emptyLight" then
            ok = piece == nil
                and (Chess.fileOf(sq) + Chess.rankOf(sq)) % 2 == 1
        elseif kind == "emptyDark" then
            ok = piece == nil
                and (Chess.fileOf(sq) + Chess.rankOf(sq)) % 2 == 0
        elseif kind == "emptyHome" then
            ok = piece == nil and onHomeRanks(colour, sq)
        elseif kind == "ownPawnHigh" then
            if colour == "w" then
                ok = piece and Chess.colourOf(piece) == colour
                    and Chess.typeOf(piece) == "p" and Chess.rankOf(sq) >= 5
            else
                ok = piece and Chess.colourOf(piece) == colour
                    and Chess.typeOf(piece) == "p" and Chess.rankOf(sq) <= 4
            end
        elseif kind == "emptyNext" then
            -- Any empty square; apply() checks it is next to the first pick.
            ok = piece == nil
        end
        -- A warded enemy piece cannot be picked by a card.
        if ok and piece and Chess.colourOf(piece) == foe
            and m.effects and m.effects[foe]
            and m.effects[foe].warded
            and (m.effects[foe].warded[sq] or 0) > 0 then
            ok = false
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

-- A draw shows two cards that can be both abilities, both curses,
-- or one ability and one curse, and a third random card.
function Cards.offer(tier, rand)
    rand = rand or math.random
    tier = math.max(1, tier or 1)
    local pool = {}
    for _, card in ipairs(Cards.ready) do
        if card.tier <= tier then pool[#pool + 1] = card end
    end
    if #pool < 3 then return {} end

    for i = #pool, 2, -1 do
        local j = rand(i)
        pool[i], pool[j] = pool[j], pool[i]
    end
    return {pool[1].id, pool[2].id, pool[3].id}
end

return Cards
