-- User settings. Small values, checked before they are saved.

local Settings = {}

Settings.THEMES = {"Classic", "Forest", "Ocean", "Midnight", "Candy",
    "Sand", "Moss", "Steel", "Plum", "Ember"}

Settings.defaults = {
    volume = 0.7,
    music = 0.4,
    theme = 1,          -- index into Settings.THEMES
    animations = true,
    showHints = true,
    showCoords = true,
    autoSave = true,
    fastBot = false,
}

function Settings.new()
    local s = {}
    for key, value in pairs(Settings.defaults) do s[key] = value end
    return s
end

local function isNumber(value)
    return type(value) == "number" and value == value  -- rejects NaN
end

-- Set one value. Returns true, or false and a reason.
function Settings.set(s, key, value)
    if Settings.defaults[key] == nil then
        return false, "There is no setting called " .. tostring(key) .. "."
    end
    if key == "volume" or key == "music" then
        if not isNumber(value) then return false, "The volume must be a number." end
        if value < 0 or value > 1 then return false, "The volume must be 0 to 1." end
    elseif key == "theme" then
        if not isNumber(value) then return false, "The theme must be a number." end
        if value < 1 or value > #Settings.THEMES then
            return false, "There is no theme " .. tostring(value) .. "."
        end
    elseif key == "animations" or key == "showHints" or key == "showCoords"
        or key == "autoSave" or key == "fastBot" then
        if type(value) ~= "boolean" then
            return false, "This setting must be true or false."
        end
    end
    s[key] = value
    return true
end

function Settings.toggle(s, key)
    if type(s[key]) == "boolean" then
        s[key] = not s[key]
    end
    return s[key]
end

function Settings.cycleTheme(s, step)
    step = step or 1
    local n = #Settings.THEMES
    s.theme = ((s.theme - 1 + step) % n) + 1
    return s.theme
end

function Settings.themeName(s)
    return Settings.THEMES[s.theme] or Settings.THEMES[1]
end

function Settings.toData(s)
    local data = {}
    for key in pairs(Settings.defaults) do data[key] = s[key] end
    return data
end

function Settings.fromData(data)
    local s = Settings.new()
    if type(data) ~= "table" then return s end
    for key, value in pairs(data) do
        Settings.set(s, key, value)  -- bad old values are ignored
    end
    return s
end

return Settings
