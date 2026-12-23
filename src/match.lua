-- Match state for Chess Roulette: board, hands, card effects and the clock.
-- This file has no love.* calls, so the terminal tests can run it.

local Chess = require("src.chess")
local Cards = require("src.cards")

local Match = {}

Match.MAX_HAND = 3
Match.DRAW_EVERY = 5
Match.FIRST_DRAW_MOVE = 10

local function deepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do
        copy[key] = deepCopy(item)
    end
    return copy
end

local function newEffects()
    return {
        silence = 0,      -- turns left with no card use
        pawnOnly = false, -- next move must be a pawn move
        noCapture = false,
        samePiece = nil,
        narrow = 0,
        frozen = {},
        shielded = {},
        kingSafe = 0,
        openBook = 0,     -- turns left with the hand open
        skipNext = false, -- lose the next turn (Skip)
        spy = nil,        -- square of an enemy piece you may move once (Spy)
        warded = {},      -- square -> turns it cannot be picked by a card
        reveal = nil,     -- {id = card id, turns = n} shown to the enemy
        lostSlot = 0,     -- card slots lost for the game (Clogged)
        knightOnly = false,
        kingOnly = false,
        noPawn = false,
        lightOnly = false,
        noKnight = false,
        pawnTurns = 0,    -- moves left that must be pawn moves (Tremble)
        homeOnly = false,
        noFreeTurns = 0,  -- turns left with no free cards (Locked Hand)
        noBishop = false, -- next move cannot be a bishop move
        noRook = false,   -- next move cannot be a rook move
        noQueen = false,  -- next move cannot be a queen move
        mustCapture = false, -- next move must take a piece
        typeSafe = {},    -- piece type -> turns it cannot be taken
        frozenType = {},  -- piece type -> turns it cannot move
    }
end

local TYPE_WORD = {p = "pawns", n = "knights", b = "bishops",
    r = "rooks", q = "queen", k = "king"}

-- A full hand size for one side. Clogged takes one slot away.
function Match.handCap(m, colour)
    return math.max(1, Match.MAX_HAND - (m.effects[colour].lostSlot or 0))
end

-- A new match state with its own tables, so a change cannot touch the old one.
function Match.copy(m)
    return deepCopy(m)
end

function Match.new(opts)
    opts = opts or {}
    local m = {
        chess = opts.fen and Chess.fromFen(opts.fen) or Chess.new(),
        hands = {w = {}, b = {}},
        effects = {w = newEffects(), b = newEffects()},
        lost = {w = {}, b = {}},   -- pieces of that colour that were taken
        lastMoved = {},
        lastMove = nil,
        lastCard = nil,
        lastCardBy = nil,
        pending = nil,             -- the open draw: {colour=, cards={ids}}
        queue = {},
        nextDraw = Match.FIRST_DRAW_MOVE,
        cardsOn = opts.cards ~= false,
        message = nil,
        -- A seeded match uses its own small random numbers, so two matches
        -- with the same seed offer the same cards.
        seed = opts.seed,
        randState = opts.seed and (math.floor(opts.seed) % 65537) or nil,
    }
    if m.cardsOn then
        m.queue = {"w", "b"}       -- free first draw for both players
        m = Match.nextDraft(m)
    end
    return m
end

-- One random number from 1 to n. Seeded matches use a small count-up
-- generator; normal matches use the global random.
function Match.rand(m, n)
    if not m.randState then return math.random(n) end
    m.randState = (m.randState * 75 + 74) % 65537
    return (m.randState % n) + 1
end

-- Open the next draw in the queue. A full hand gets no draw.
function Match.nextDraft(m)
    m.pending = nil
    if not m.cardsOn then return m end
    while #m.queue > 0 do
        local colour = table.remove(m.queue, 1)
        if #m.hands[colour] < Match.handCap(m, colour) then
            local rand = nil
            if m.randState then
                rand = function(n) return Match.rand(m, n) end
            end
            m.pending = {
                colour = colour,
                cards = Cards.offer(Cards.tierAtMove(m.chess.fullmove), rand),
            }
            return m
        end
    end
    return m
end

function Match.result(m)
    return Chess.result(m.chess)
end

local function effectParts(e)
    local parts = {}
    if e.kingSafe > 0 then parts[#parts + 1] = "king safe " .. e.kingSafe end
    if e.silence > 0 then parts[#parts + 1] = "silent " .. e.silence end
    if e.openBook > 0 then parts[#parts + 1] = "hand open " .. e.openBook end
    if e.narrow > 0 then parts[#parts + 1] = "edges blocked " .. e.narrow end
    if e.pawnOnly then parts[#parts + 1] = "pawns only" end
    if e.noCapture then parts[#parts + 1] = "no captures" end
    if e.samePiece then
        parts[#parts + 1] = "one piece " .. Chess.squareName(e.samePiece)
    end
    if e.skipNext then parts[#parts + 1] = "loses next turn" end
    if e.spy then parts[#parts + 1] = "spy " .. Chess.squareName(e.spy) end
    if e.pawnTurns and e.pawnTurns > 0 then
        parts[#parts + 1] = "pawns only " .. e.pawnTurns
    end
    if e.knightOnly then parts[#parts + 1] = "knights only" end
    if e.kingOnly then parts[#parts + 1] = "king move only" end
    if e.noPawn then parts[#parts + 1] = "no pawn moves" end
    if e.lightOnly then parts[#parts + 1] = "small pieces only" end
    if e.noKnight then parts[#parts + 1] = "no knight moves" end
    if e.homeOnly then parts[#parts + 1] = "own half only" end
    if e.noFreeTurns and e.noFreeTurns > 0 then
        parts[#parts + 1] = "no free cards " .. e.noFreeTurns
    end
    if e.noBishop then parts[#parts + 1] = "no bishop moves" end
    if e.noRook then parts[#parts + 1] = "no rook moves" end
    if e.noQueen then parts[#parts + 1] = "no queen moves" end
    if e.mustCapture then parts[#parts + 1] = "must capture" end
    for _, key in ipairs({"typeSafe", "frozenType"}) do
        local kinds = {}
        for kind, turns in pairs(e[key] or {}) do
            if turns > 0 then kinds[#kinds + 1] = kind end
        end
        table.sort(kinds)
        for _, kind in ipairs(kinds) do
            local word = TYPE_WORD[kind] or kind
            if key == "typeSafe" then
                parts[#parts + 1] = "guards " .. word .. " " .. e[key][kind]
            else
                parts[#parts + 1] = word .. " frozen " .. e[key][kind]
            end
        end
    end
    if e.reveal and e.reveal.id then
        local shown = Cards.byId[e.reveal.id]
        parts[#parts + 1] = "shows "
            .. (shown and shown.name or e.reveal.id) .. " " .. e.reveal.turns
    end
    for _, key in ipairs({"frozen", "shielded", "warded"}) do
        local word = key == "frozen" and "frozen "
            or key == "warded" and "ward " or "shield "
        local squares = {}
        for sq, turns in pairs(e[key] or {}) do
            if turns > 0 then squares[#squares + 1] = sq end
        end
        table.sort(squares)
        for _, sq in ipairs(squares) do
            parts[#parts + 1] = word .. Chess.squareName(sq) .. " "
                .. e[key][sq]
        end
    end
    return parts
end

-- Short text for the active effects of one side, for the play screen.
function Match.effectsText(m, colour)
    local e = m.effects and m.effects[colour]
    if not e then return "" end
    return table.concat(effectParts(e), ", ")
end

function Match.moveAllowed(m, move)
    local colour = Chess.colourOf(move.piece)
    local mine = m.effects[colour]
    local foe = m.effects[Chess.other(colour)]

    -- A Spy move may not take the mover's own king.
    if move.spy and move.capture
        and Chess.colourOf(move.capture) == m.chess.turn
        and Chess.typeOf(move.capture) == "k" then
        return false
    end
    if mine.frozen[move.from] and mine.frozen[move.from] > 0 then
        return false
    end
    if move.capture then
        if Chess.typeOf(move.capture) == "k" and foe.kingSafe > 0 then
            return false
        end
        if foe.shielded[move.to] and foe.shielded[move.to] > 0 then
            return false
        end
        if (foe.typeSafe[Chess.typeOf(move.capture)] or 0) > 0 then
            return false
        end
        if mine.noCapture then return false end
    elseif mine.mustCapture then
        return false
    end
    local kind = Chess.typeOf(move.piece)
    if mine.pawnOnly and kind ~= "p" then return false end
    if mine.pawnTurns and mine.pawnTurns > 0 and kind ~= "p" then
        return false
    end
    if mine.knightOnly and kind ~= "n" then return false end
    if mine.kingOnly and kind ~= "k" then return false end
    if mine.noPawn and kind == "p" then return false end
    if mine.lightOnly and kind ~= "p" and kind ~= "n" and kind ~= "b" then
        return false
    end
    if mine.noKnight and kind == "n" then return false end
    if mine.noBishop and kind == "b" then return false end
    if mine.noRook and kind == "r" then return false end
    if mine.noQueen and kind == "q" then return false end
    if (mine.frozenType[kind] or 0) > 0 then return false end
    if mine.homeOnly then
        local rank = Chess.rankOf(move.to)
        if colour == "w" and rank > 4 then return false end
        if colour == "b" and rank < 5 then return false end
    end
    if mine.samePiece and move.from ~= mine.samePiece then return false end
    if mine.narrow > 0 then
        local file = Chess.fileOf(move.to)
        if file == 1 or file == 8 then return false end
    end
    return true
end

function Match.legalMoves(m)
    local out = {}
    if m.chess.winner or m.pending then return out end
    for _, move in ipairs(Chess.moves(m.chess)) do
        if Match.moveAllowed(m, move) then out[#out + 1] = move end
    end
    -- Spy: the player to move may also move the spied enemy piece once.
    local spySq = m.effects[m.chess.turn].spy
    if spySq then
        local scratch = Chess.clone(m.chess)
        scratch.turn = m.chess.turn
        for _, move in ipairs(Chess.movesFrom(scratch, spySq)) do
            move.spy = true
            if Match.moveAllowed(m, move) then out[#out + 1] = move end
        end
    end
    return out
end

-- A "next move" curse stops after the player makes a real move.
local function clearMoveFlags(effects)
    effects.pawnOnly = false
    effects.noCapture = false
    effects.samePiece = nil
    effects.knightOnly = false
    effects.kingOnly = false
    effects.noPawn = false
    effects.lightOnly = false
    effects.noKnight = false
    effects.homeOnly = false
    effects.noBishop = false
    effects.noRook = false
    effects.noQueen = false
    effects.mustCapture = false
    if (effects.pawnTurns or 0) > 0 then
        effects.pawnTurns = effects.pawnTurns - 1
        if effects.pawnTurns > 0 then effects.pawnOnly = true end
    end
end

-- Timers count down at the end of each turn of the owner.
local function tickEffects(effects)
    if effects.narrow > 0 then effects.narrow = effects.narrow - 1 end
    if effects.silence > 0 then effects.silence = effects.silence - 1 end
    if effects.kingSafe > 0 then effects.kingSafe = effects.kingSafe - 1 end
    if effects.openBook and effects.openBook > 0 then effects.openBook = effects.openBook - 1 end
    if (effects.noFreeTurns or 0) > 0 then
        effects.noFreeTurns = effects.noFreeTurns - 1
    end
    if effects.reveal then
        effects.reveal.turns = effects.reveal.turns - 1
        if effects.reveal.turns <= 0 then effects.reveal = nil end
    end
    for sq, turns in pairs(effects.warded or {}) do
        if turns <= 1 then effects.warded[sq] = nil
        else effects.warded[sq] = turns - 1 end
    end
    for sq, turns in pairs(effects.frozen) do
        if turns <= 1 then effects.frozen[sq] = nil
        else effects.frozen[sq] = turns - 1 end
    end
    for sq, turns in pairs(effects.shielded) do
        if turns <= 1 then effects.shielded[sq] = nil
        else effects.shielded[sq] = turns - 1 end
    end
    for _, key in ipairs({"typeSafe", "frozenType"}) do
        for kind, turns in pairs(effects[key] or {}) do
            if turns <= 1 then effects[key][kind] = nil
            else effects[key][kind] = turns - 1 end
        end
    end
end

-- If the player to move must skip, pass the turn again. Recursive once.
local function applySkip(m)
    if m.chess.winner or m.pending then return m end
    local toMove = m.chess.turn
    if m.effects[toMove].skipNext then
        m.effects[toMove].skipNext = false
        m.chess.turn = Chess.other(toMove)
        tickEffects(m.effects[toMove])
    end
    return m
end

function Match.finishTurn(m, colour, madeMove)
    if madeMove then clearMoveFlags(m.effects[colour]) end
    tickEffects(m.effects[colour])
    m = applySkip(m)
    if m.cardsOn and not m.chess.winner and m.chess.fullmove >= m.nextDraw then
        m.nextDraw = m.nextDraw + Match.DRAW_EVERY
        if #m.hands.w < Match.handCap(m, "w") then m.queue[#m.queue + 1] = "w" end
        if #m.hands.b < Match.handCap(m, "b") then m.queue[#m.queue + 1] = "b" end
    end
    return Match.nextDraft(m)
end

-- Play a normal chess move. An illegal move is refused and the state is kept.
function Match.playMove(m, from, to, promo)
    if m.chess.winner then return nil, "The game is over." end
    if m.pending then return nil, "Pick a card first." end
    local chosen
    for _, move in ipairs(Match.legalMoves(m)) do
        if move.from == from and move.to == to
            and (not promo or move.promo == promo) then
            chosen = move
            break
        end
    end
    if not chosen then return nil, "Illegal move." end

    local colour = m.chess.turn
    local n = Match.copy(m)
    n.chess = Chess.applyMove(n.chess, chosen)
    if chosen.capture then
        local lostSq = chosen.to
        if chosen.flag == "ep" then
            lostSq = Chess.sqIndex(Chess.fileOf(chosen.to),
                Chess.rankOf(chosen.from))
        end
        -- A Spy move uses an enemy piece, so the lost list follows the
        -- colour of the piece that was taken, not the side that moved.
        local victimColour = Chess.colourOf(chosen.capture)
        n.lost[victimColour][#n.lost[victimColour] + 1] =
            {piece = chosen.capture, sq = lostSq}
        if n.lastMoved[victimColour] == lostSq then
            n.lastMoved[victimColour] = nil
        end
    end
    if chosen.spy then n.effects[colour].spy = nil end
    -- Spy ends if the enemy moves or loses the spied piece.
    local foeSpy = n.effects[Chess.other(colour)].spy
    if foeSpy then
        if chosen.from == foeSpy or chosen.to == foeSpy then
            n.effects[Chess.other(colour)].spy = nil
        end
    end
    n.lastMoved[colour] = chosen.to
    n.lastMove = {
        from = chosen.from, to = chosen.to, piece = chosen.piece,
        capture = chosen.capture, colour = colour, flag = chosen.flag,
        promo = chosen.promo,
    }
    n.message = nil
    return Match.finishTurn(n, colour, true)
end

-- Pass the turn when the side to move has no legal move. The pass counts as
-- a turn for timers and move curses, so a freeze can wear off.
function Match.passTurn(m)
    if m.chess.winner then return nil, "The game is over." end
    if m.pending then return nil, "Pick a card first." end
    local colour = m.chess.turn
    if #Match.legalMoves(m) > 0 then return nil, "There is a legal move." end
    local n = Match.copy(m)
    n.chess.turn = Chess.other(colour)
    n.lastMove = nil
    n.message = "No legal move. Pass."
    return Match.finishTurn(n, colour, true)
end

function Match.canUseCards(m, colour)
    if m.pending then return false, "Pick a card first." end
    if m.effects[colour].silence > 0 then
        return false, "You are silenced."
    end
    return true
end

-- Use a card from your hand. squares are the board clicks the card needs.
function Match.useCard(m, index, squares)
    local colour = m.chess.turn
    if m.chess.winner then return nil, "The game is over." end
    local ok, why = Match.canUseCards(m, colour)
    if not ok then return nil, why end
    local id = m.hands[colour][index]
    if not id then return nil, "There is no card there." end
    local card = Cards.byId[id]
    if not card.apply then return nil, "This card is not ready in this build." end
    if card.free and (m.effects[colour].noFreeTurns or 0) > 0 then
        return nil, "Free cards are locked."
    end

    local n = Match.copy(m)
    -- Remove the used card first, so cards that change the hand (Tax,
    -- Lockout, Switch, Copycat) see the hand that is left.
    table.remove(n.hands[colour], index)
    ok, why = Cards.checkTargets(n, colour, card, squares or {})
    if not ok then return nil, why end
    ok, why = card.apply(n, colour, squares or {})
    if not ok then return nil, why end

    -- A card is not a chess move. There is no en passant chance on the next
    -- move, and castling rights must follow the pieces on the board.
    n.chess.ep = nil
    local board = n.chess.board
    local c = n.chess.castling
    if board[Chess.sqIndex(5, 1)] ~= "wk" then c.wk, c.wq = false, false end
    if board[Chess.sqIndex(8, 1)] ~= "wr" then c.wk = false end
    if board[Chess.sqIndex(1, 1)] ~= "wr" then c.wq = false end
    if board[Chess.sqIndex(5, 8)] ~= "bk" then c.bk, c.bq = false, false end
    if board[Chess.sqIndex(8, 8)] ~= "br" then c.bk = false end
    if board[Chess.sqIndex(1, 8)] ~= "br" then c.bq = false end

    n.lastCard, n.lastCardBy = id, colour
    n.message = card.name
    if card.free then return n end
    -- A card that costs the turn passes the turn, but it is not a chess move.
    n.chess.turn = Chess.other(colour)
    return Match.finishTurn(n, colour, false)
end

function Match.pickDraft(m, index)
    if not m.pending then return nil, "There is no draw to pick." end
    local n = Match.copy(m)
    local id = n.pending.cards[index]
    if not id then return nil, "There is no card there." end
    local colour = n.pending.colour
    if #n.hands[colour] < Match.handCap(n, colour) then
        n.hands[colour][#n.hands[colour] + 1] = id
    end
    n.pending = nil
    return Match.nextDraft(n)
end

-- Card text for the hand, used by the screen.
function Match.cardInfo(m, colour, index)
    local id = m.hands[colour][index]
    return id and Cards.byId[id] or nil
end

-- Save/load as a chunk of data (no love.* calls). UI writes it to disk.
function Match.toData(m)
    return {
        board = m.chess.board,
        turn = m.chess.turn,
        castling = m.chess.castling,
        ep = m.chess.ep,
        fullmove = m.chess.fullmove,
        winner = m.chess.winner,
        hands = m.hands,
        effects = m.effects,
        lost = m.lost,
        lastMoved = m.lastMoved,
        lastMove = m.lastMove,
        lastCard = m.lastCard,
        lastCardBy = m.lastCardBy,
        queue = m.queue,
        nextDraw = m.nextDraw,
        cardsOn = m.cardsOn,
        pendingColour = m.pending and m.pending.colour or nil,
        pendingCards = m.pending and m.pending.cards or nil,
        seed = m.seed,
        randState = m.randState,
    }
end

function Match.fromData(data)
    if type(data) ~= "table" or type(data.board) ~= "table" then
        return nil, "Bad save data."
    end
    local m = Match.new({cards = false})
    m.chess.board = data.board
    m.chess.turn = data.turn or "w"
    m.chess.castling = data.castling or {wk=false,wq=false,bk=false,bq=false}
    m.chess.ep = data.ep
    m.chess.fullmove = data.fullmove or 1
    m.chess.winner = data.winner
    m.hands = data.hands or {w = {}, b = {}}
    m.effects = data.effects or {w = newEffects(), b = newEffects()}
    -- Fill any missing effect fields from older saves.
    for _, c in ipairs({"w", "b"}) do
        local fresh = newEffects()
        for k, v in pairs(fresh) do
            if m.effects[c][k] == nil then m.effects[c][k] = v end
        end
    end
    m.lost = data.lost or {w = {}, b = {}}
    m.lastMoved = data.lastMoved or {}
    m.lastMove = data.lastMove
    m.lastCard = data.lastCard
    m.lastCardBy = data.lastCardBy
    m.queue = data.queue or {}
    m.nextDraw = data.nextDraw or Match.FIRST_DRAW_MOVE
    m.cardsOn = data.cardsOn ~= false
    if data.pendingColour and data.pendingCards then
        m.pending = {colour = data.pendingColour, cards = data.pendingCards}
    end
    m.seed = data.seed
    m.randState = data.randState
    return m
end

return Match
