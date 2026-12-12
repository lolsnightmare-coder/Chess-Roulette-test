-- Draws the player hand and the 3-card draw, and reports mouse hits.

local Cards = require("src.cards")
local Theme = require("src.ui.theme")

local Hand = {}

local slots = {}
local draftSlots = {}

local function buildSlots(w, h)
    local cardW, cardH, gap = 200, 78, 12
    if cardW * 3 + gap * 2 > w - 20 then
        cardW = math.floor((w - 20 - gap * 2) / 3)
    end
    local total = cardW * 3 + gap * 2
    local x0 = math.floor((w - total) / 2)
    local y0 = h - cardH - 12
    slots = {}
    for i = 1, 3 do
        slots[i] = {x = x0 + (i - 1) * (cardW + gap), y = y0,
                    w = cardW, h = cardH}
    end
end

local function buildDraftSlots(w, h)
    local cardW, cardH, gap = 240, 330, 16
    if cardW * 3 + gap * 2 > w - 40 then
        cardW = math.floor((w - 40 - gap * 2) / 3)
    end
    local total = cardW * 3 + gap * 2
    local x0 = math.floor((w - total) / 2)
    local y0 = math.floor((h - cardH) / 2) + 20
    draftSlots = {}
    for i = 1, 3 do
        draftSlots[i] = {x = x0 + (i - 1) * (cardW + gap), y = y0,
                         w = cardW, h = cardH}
    end
end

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
    love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 7)
    love.graphics.setColor(colour)
    love.graphics.rectangle("fill", rect.x, rect.y, 7, rect.h, 3)
    love.graphics.setColor(Theme.text)
    love.graphics.setFont(Theme.font)
    love.graphics.print(card.name, rect.x + 16, rect.y + 9)
    love.graphics.setColor(Theme.dim)
    love.graphics.setFont(Theme.small)
    love.graphics.printf(card.desc, rect.x + 16, rect.y + 36, rect.w - 26)
end

function Hand.draw(m, highlight, colour, anim)
    local w, h = love.graphics.getDimensions()
    buildSlots(w, h)
    colour = colour or "w"
    local lift = anim and anim > 0 and (anim / 0.35) * 18 or 0
    local mx, my = love.mouse.getPosition()
    for i = 1, 3 do
        local rect = {x = slots[i].x, y = slots[i].y + lift,
                      w = slots[i].w, h = slots[i].h}
        local hover = mx >= rect.x and mx <= rect.x + rect.w
            and my >= rect.y and my <= rect.y + rect.h
        if hover then rect.y = rect.y - 6 end
        local card = Cards.byId[m.hands[colour][i]]
        if card then
            drawCardFace(rect, card, highlight == i)
        else
            love.graphics.setColor(Theme.panel[1], Theme.panel[2],
                Theme.panel[3], 0.5)
            love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 7)
            love.graphics.setColor(Theme.dim)
            love.graphics.setFont(Theme.small)
            love.graphics.printf("Empty slot", rect.x, rect.y + rect.h / 2 - 8,
                rect.w, "center")
        end
    end
end

function Hand.drawDraft(pending)
    local w, h = love.graphics.getDimensions()
    buildDraftSlots(w, h)
    love.graphics.setColor(0, 0, 0, 0.7)
    love.graphics.rectangle("fill", 0, 0, w, h)

    love.graphics.setColor(Theme.text)
    love.graphics.setFont(Theme.big)
    love.graphics.printf("Roulette draw - pick one card", 0, 46, w, "center")
    love.graphics.setFont(Theme.small)
    love.graphics.setColor(Theme.dim)
    love.graphics.printf("The other two cards are lost.", 0, 92, w, "center")

    for i = 1, 3 do
        local rect = draftSlots[i]
        local card = Cards.byId[pending.cards[i]]
        if card then
            drawCardFace(rect, card, false)
            love.graphics.setColor(Theme.cardColour(card))
            love.graphics.setFont(Theme.small)
            love.graphics.print(string.upper(card.type) .. " - TIER "
                .. card.tier, rect.x + 16, rect.y + rect.h - 26)
        end
    end
end

return Hand
