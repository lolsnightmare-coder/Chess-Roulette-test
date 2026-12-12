-- Colours and fonts for every screen.

local Theme = {}

Theme.light = {0.93, 0.87, 0.74}
Theme.dark = {0.55, 0.42, 0.31}
Theme.select = {0.36, 0.66, 0.42}
Theme.hint = {0.10, 0.10, 0.10, 0.35}
Theme.background = {0.09, 0.09, 0.11}
Theme.panel = {0.16, 0.16, 0.19}
Theme.panelLight = {0.22, 0.22, 0.26}
Theme.text = {0.95, 0.95, 0.92}
Theme.dim = {0.70, 0.70, 0.68}
Theme.ability = {0.26, 0.62, 0.36}
Theme.curse = {0.72, 0.26, 0.26}
Theme.gold = {0.95, 0.78, 0.35}

function Theme.load()
    Theme.font = love.graphics.newFont(20)
    Theme.small = love.graphics.newFont(14)
    Theme.tiny = love.graphics.newFont(12)
    Theme.big = love.graphics.newFont(34)
end

function Theme.cardColour(card)
    return card.type == "ability" and Theme.ability or Theme.curse
end

return Theme
