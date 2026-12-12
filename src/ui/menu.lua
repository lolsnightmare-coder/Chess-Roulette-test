-- Title screen: pick a bot level and start the game.

local Theme = require("src.ui.theme")

local Menu = {}

local buttons = {}

local ELO = {600, 900, 1200, 1600, 2000}

local function build(w, h)
    buttons = {}
    local buttonW, buttonH, gap = 112, 54, 12
    local total = #ELO * buttonW + (#ELO - 1) * gap
    local x0 = math.floor((w - total) / 2)
    for i, elo in ipairs(ELO) do
        buttons[#buttons + 1] = {
            kind = "elo", value = elo,
            x = x0 + (i - 1) * (buttonW + gap), y = 260,
            w = buttonW, h = buttonH,
        }
    end
    buttons[#buttons + 1] = {
        kind = "cards", x = math.floor(w / 2) - 120, y = 344,
        w = 240, h = 46,
    }
    buttons[#buttons + 1] = {
        kind = "start", x = math.floor(w / 2) - 140, y = 446,
        w = 280, h = 60,
    }
    buttons[#buttons + 1] = {
        kind = "mode", x = math.floor(w / 2) - 120, y = 396,
        w = 240, h = 40,
    }
    buttons[#buttons + 1] = {
        kind = "load", x = math.floor(w / 2) - 140, y = 518,
        w = 280, h = 44,
    }
end

function Menu.hit(x, y)
    for _, b in ipairs(buttons) do
        if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
            return b
        end
    end
    return nil
end

local function button(rect, label, active)
    love.graphics.setColor(active and Theme.select or Theme.panelLight)
    love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 8)
    love.graphics.setColor(Theme.text)
    love.graphics.setFont(Theme.font)
    love.graphics.printf(label, rect.x, rect.y + (rect.h - 24) / 2,
        rect.w, "center")
end

function Menu.draw(elo, cardsOn, twoPlayer)
    local w, h = love.graphics.getDimensions()
    build(w, h)

    love.graphics.setColor(Theme.text)
    love.graphics.setFont(Theme.big)
    love.graphics.printf("CHESS ROULETTE", 0, 120, w, "center")
    love.graphics.setFont(Theme.small)
    love.graphics.setColor(Theme.dim)
    love.graphics.printf("Normal chess. Hidden cards. Take the king.",
        0, 172, w, "center")

    love.graphics.setColor(Theme.text)
    love.graphics.setFont(Theme.font)
    love.graphics.printf("Bot level", 0, 218, w, "center")

    for _, b in ipairs(buttons) do
        if b.kind == "elo" then
            button(b, tostring(b.value), b.value == elo)
        elseif b.kind == "cards" then
            button(b, cardsOn and "Cards: ON" or "Cards: OFF", cardsOn)
        elseif b.kind == "mode" then
            button(b, twoPlayer and "Mode: 2 players" or "Mode: vs bot", true)
        elseif b.kind == "load" then
            button(b, "LOAD GAME", false)
        elseif b.kind == "start" then
            love.graphics.setColor(Theme.ability)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 10)
            love.graphics.setColor(Theme.text)
            love.graphics.setFont(Theme.font)
            love.graphics.printf("START GAME", b.x, b.y + 18, b.w, "center")
        end
    end

    love.graphics.setColor(Theme.dim)
    love.graphics.setFont(Theme.small)
    love.graphics.printf("You play White. R restarts. Esc quits.", 0, h - 46,
        w, "center")
end

return Menu
