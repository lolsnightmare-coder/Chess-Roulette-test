-- Draws the player hand and the 3-card draw, and reports mouse hits.
--
-- The hand sits in the right column of the play screen, under the status.
-- The draw takes the whole screen, because it is a decision that stops the
-- game for a moment.

local Cards = require("src.cards")
local Theme = require("src.ui.theme")
local Widgets = require("src.ui.widgets")
local Board = require("src.ui.board")

local Hand = {}

local slots = {}
local draftSlots = {}

local CARD_H = 74
local CARD_GAP = 10

local function inside(rect, x, y)
    return x >= rect.x and x <= rect.x + rect.w
        and y >= rect.y and y <= rect.y + rect.h
end

function Hand.hit(x, y, count)
    for i = 1, math.min(count or #slots, 3) do
        if slots[i] and inside(slots[i], x, y) then return i end
    end
    return nil
end

function Hand.draftHit(x, y)
    for i = 1, 3 do
        if draftSlots[i] and inside(draftSlots[i], x, y) then return i end
    end
    return nil
end

local function drawCardFace(rect, card, highlight)
    local colour = Theme.cardColour(card)
    love.graphics.setColor(highlight and Theme.panelLight or Theme.panel)
    love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 8)
    love.graphics.setColor(colour)
    love.graphics.rectangle("fill", rect.x, rect.y, 4, rect.h, 2)

    love.graphics.setColor(Theme.text)
    love.graphics.setFont(Theme.font)
    love.graphics.print(card.name, rect.x + 18, rect.y + 9)

    love.graphics.setColor(Theme.dim)
    love.graphics.setFont(Theme.small)
    love.graphics.printf(card.desc, rect.x + 18, rect.y + 34, rect.w - 32)

    love.graphics.setColor(colour)
    love.graphics.setFont(Theme.tiny)
    love.graphics.print(string.upper(card.type) .. " - TIER "
        .. card.tier, rect.x + 18, rect.y + rect.h - 28)
end

function Hand.draw(m, highlight, colour, anim)
    local w, h = love.graphics.getDimensions()
    local side = Board.frame(w, h).side
    colour = colour or "w"

    slots = {}
    local y0 = side.y + 128
    for i = 1, 3 do
        slots[i] = {x = side.x, y = y0 + (i - 1) * (CARD_H + CARD_GAP),
                    w = side.w, h = CARD_H}
    end

    Widgets.small("Your hand", side.x, side.y + 100, side.w, Theme.faint)

    local lift = anim and anim > 0 and (anim / 0.35) * 10 or 0
    local mx, my = love.mouse.getPosition()
    for i = 1, 3 do
        local rect = {x = slots[i].x, y = slots[i].y + lift,
                      w = slots[i].w, h = slots[i].h}
        if inside(slots[i], mx, my) then rect.x = rect.x - 3 end
        local card = Cards.byId[m.hands[colour][i]]
        if card then
            drawCardFace(rect, card, highlight == i)
        else
            love.graphics.setColor(Theme.panel[1], Theme.panel[2],
                Theme.panel[3], 0.6)
            love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 8)
            love.graphics.setColor(Theme.faint)
            love.graphics.setFont(Theme.small)
            love.graphics.printf("Empty slot", rect.x, rect.y + rect.h / 2 - 9,
                rect.w, "center")
        end
    end
end

function Hand.drawDraft(pending)
    local w, h = love.graphics.getDimensions()
    local cardW, cardH, gap = 250, 152, 20
    local total = cardW * 3 + gap * 2
    local x0 = math.floor((w - total) / 2)
    local y0 = math.floor((h - cardH) / 2) + 16

    love.graphics.setColor(0, 0, 0, 0.78)
    love.graphics.rectangle("fill", 0, 0, w, h)

    love.graphics.setColor(Theme.text)
    love.graphics.setFont(Theme.big)
    love.graphics.printf("Pick one card", 0, y0 - 96, w, "center")
    love.graphics.setFont(Theme.small)
    love.graphics.setColor(Theme.dim)
    love.graphics.printf("The other two are lost.", 0, y0 - 52, w, "center")

    draftSlots = {}
    local mx, my = love.mouse.getPosition()
    for i = 1, 3 do
        draftSlots[i] = {x = x0 + (i - 1) * (cardW + gap), y = y0,
                         w = cardW, h = cardH}
        local card = Cards.byId[pending.cards[i]]
        if card then
            local rect = draftSlots[i]
            local lift = 0
            if inside(rect, mx, my) then lift = 6 end
            rect = {x = rect.x, y = rect.y - lift, w = rect.w, h = rect.h}
            drawCardFace(rect, card, false)
            if lift > 0 then
                love.graphics.setColor(Theme.brass)
                love.graphics.setLineWidth(2)
                love.graphics.rectangle("line", rect.x + 1, rect.y + 1,
                    rect.w - 2, rect.h - 2, 8)
                love.graphics.setLineWidth(1)
            end
        end
    end
end

local OPEN_H = 24
local OPEN_GAP = 3

local function turnCount(n)
    return n .. (n == 1 and " turn" or " turns")
end

-- Draw the other side's hand below your hand while its open-hand timer runs.
-- Compact cards show the name, the type and the tier.
function Hand.drawOpen(m, viewer)
    local w, h = love.graphics.getDimensions()
    local side = Board.frame(w, h).side
    local foe = viewer == "w" and "b" or "w"
    local e = m.effects and m.effects[foe]
    local turns = e and e.openBook or 0
    if turns <= 0 then return end

    local owner = foe == "b" and "Bot's hand" or "Enemy hand"
    Widgets.small(owner .. " - open for " .. turnCount(turns),
        side.x, side.y + 386, side.w, Theme.brass)

    local y = side.y + 408
    local hand = m.hands[foe]
    if #hand == 0 then
        Widgets.tiny("No cards.", side.x + 18, y + 4, side.w, Theme.faint)
        return
    end
    for i = 1, #hand do
        local card = Cards.byId[hand[i]]
        if card then
            local rect = {x = side.x, y = y + (i - 1) * (OPEN_H + OPEN_GAP),
                          w = side.w, h = OPEN_H}
            local colour = Theme.cardColour(card)
            love.graphics.setColor(Theme.panel)
            love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 6)
            love.graphics.setColor(colour)
            love.graphics.rectangle("fill", rect.x, rect.y, 4, rect.h, 2)
            love.graphics.setColor(Theme.text)
            love.graphics.setFont(Theme.small)
            love.graphics.print(card.name, rect.x + 14, rect.y + 3)
            love.graphics.setColor(colour)
            love.graphics.setFont(Theme.tiny)
            love.graphics.printf(string.upper(card.type) .. " - T"
                .. card.tier, rect.x, rect.y + 6, rect.w - 8, "right")
        end
    end
end

return Hand
