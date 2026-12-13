-- Small drawing helpers. They keep the screens short.
--
-- One rule for buttons: a brass fill marks the action that starts or
-- confirms something. A plain fill with a thin line is every other button.
-- A brass line and brass text mark a choice that is on.

local Theme = require("src.ui.theme")

local Widgets = {}

function Widgets.contains(rect, x, y)
    return x >= rect.x and x <= rect.x + rect.w
        and y >= rect.y and y <= rect.y + rect.h
end

function Widgets.panel(rect, colour, line)
    love.graphics.setColor(colour or Theme.panel)
    love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 8)
    if line then
        love.graphics.setColor(line)
        love.graphics.setLineWidth(1)
        love.graphics.rectangle("line", rect.x + 0.5, rect.y + 0.5,
            rect.w - 1, rect.h - 1, 8)
    end
end

-- label(text, x, y, w, align, font, colour)
-- A missing width means "run to the right edge". A width of 0 would clip the
-- whole line, which is never what a caller wants.
function Widgets.label(text, x, y, w, align, font, colour)
    love.graphics.setColor(colour or Theme.text)
    love.graphics.setFont(font or Theme.font)
    love.graphics.printf(text, x, y,
        w or (love.graphics.getWidth() - x), align or "left")
end

function Widgets.small(text, x, y, w, colour, align)
    Widgets.label(text, x, y, w, align, Theme.small, colour or Theme.dim)
end

function Widgets.tiny(text, x, y, w, colour, align)
    Widgets.label(text, x, y, w, align, Theme.tiny, colour or Theme.faint)
end

function Widgets.title(text, y)
    local w = love.graphics.getWidth()
    Widgets.label(text, 0, y or 40, w, "center", Theme.big)
end

function Widgets.button(rect, text, active, kind)
    local fill, textColour, line = Theme.panel, Theme.text, Theme.line
    if kind == "primary" or kind == "gold" then
        fill, textColour, line = Theme.brass, Theme.ink, nil
    elseif kind == "danger" then
        fill, textColour = Theme.curse, Theme.text
    elseif active then
        fill, textColour, line = Theme.panelLight, Theme.brass, Theme.brass
    end

    -- A light move under the mouse tells the player the button can be used.
    local mx, my = love.mouse.getPosition()
    if Widgets.contains(rect, mx, my) then
        if fill == Theme.brass then
            fill = Theme.brassLight
        elseif fill == Theme.panel or fill == Theme.panelLight then
            fill = Theme.panelLight
            line = Theme.brassDark
        end
    end
    Widgets.panel(rect, fill, line)
    local font = Theme.font
    if rect.h < 44 then font = Theme.small end
    Widgets.label(text, rect.x, rect.y + (rect.h - font:getHeight()) / 2,
        rect.w, "center", font, textColour)
end

function Widgets.bar(rect, fraction, colour)
    love.graphics.setColor(Theme.panelLight)
    love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, rect.h / 2)
    local fill = math.max(0, math.min(1, fraction or 0))
    if fill <= 0 then return end
    love.graphics.setColor(colour or Theme.brass)
    love.graphics.rectangle("fill", rect.x, rect.y,
        rect.w * fill, rect.h, rect.h / 2)
end

-- A thin rule between two groups of content.
function Widgets.rule(x, y, w, colour)
    love.graphics.setColor(colour or Theme.line)
    love.graphics.rectangle("fill", x, y, w, 1)
end

return Widgets
