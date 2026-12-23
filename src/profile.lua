-- Player profile: rating, win record, level and saved flags.
-- No love.* calls here, so the terminal tests can use this file.

local Profile = {}

Profile.START_RATING = 1200
Profile.MIN_RATING = 100

-- Each title needs this much XP. The level is the place in this list.
Profile.TITLES = {
    {xp = 0, name = "Beginner"},
    {xp = 100, name = "Learner"},
    {xp = 250, name = "Club Player"},
    {xp = 500, name = "Tactician"},
    {xp = 900, name = "Strategist"},
    {xp = 1400, name = "Expert"},
    {xp = 2000, name = "Master"},
    {xp = 2800, name = "Grandmaster"},
}

function Profile.new()
    return {
        rating = Profile.START_RATING,
        best = Profile.START_RATING,
        games = 0,
        wins = 0,
        losses = 0,
        draws = 0,
        streak = 0,       -- wins in a row now
        bestStreak = 0,   -- best run of wins
        xp = 0,
        level = 1,
        cardsUsed = 0,    -- cards played over all games
        movesPlayed = 0,  -- chess moves over all games
        kingsTaken = 0,
        flags = {},       -- one-off facts for achievements
        puzzles = {},     -- puzzle id -> true when solved
        achievements = {},-- achievement id -> true
        cardsByType = {ability = 0, curse = 0},
        cardTiers = {0, 0, 0}, -- cards used at tier 1, 2 and 3
        winsByColour = {w = 0, b = 0},
        longestGame = 0,   -- most moves in one game
        fastestWin = 0,    -- fewest moves in a won game, 0 = none yet
        gamesByMode = {},  -- mode name -> game count
        history = {},      -- last 50 games, newest last
        cardsSeen = {},    -- card id -> true when it was shown in a draw
        cardsOwned = {},   -- card id -> true when it was picked in a draw
        replays = {},      -- last saved games for the replay browser
        daily = {},        -- last daily game: date, result, won
        gauntlet = {best = 0},
        seedRuns = 0,
    }
end

-- Keep a finished replay for the replay browser.
function Profile.addReplay(p, replay)
    p.replays = p.replays or {}
    p.replays[#p.replays + 1] = replay
    while #p.replays > 10 do table.remove(p.replays, 1) end
end

-- Record a card that was shown to the player in a draw.
function Profile.seeCard(p, id)
    p.cardsSeen = p.cardsSeen or {}
    p.cardsSeen[id] = true
end

-- Record a card that the player picked in a draw.
function Profile.ownCard(p, id)
    p.cardsSeen = p.cardsSeen or {}
    p.cardsOwned = p.cardsOwned or {}
    p.cardsSeen[id] = true
    p.cardsOwned[id] = true
end

-- True when the player has seen or picked this card.
function Profile.collected(p, id)
    return (p.cardsSeen and p.cardsSeen[id] == true)
        or (p.cardsOwned and p.cardsOwned[id] == true)
end

-- The chance that a player with `my` rating beats a bot with `foe` rating.
function Profile.expected(my, foe)
    if not my or not foe then return 0.5 end
    return 1 / (1 + 10 ^ ((foe - my) / 400))
end

-- A new player moves fast. A high player moves slow.
function Profile.kFactor(p)
    if p.games < 10 then return 40 end
    if p.rating >= 2100 then return 16 end
    if p.rating >= 1600 then return 24 end
    return 32
end

local function round(x)
    if x >= 0 then return math.floor(x + 0.5) end
    return -math.floor(-x + 0.5)
end

-- score is 1 for a win, 0.5 for a draw and 0 for a loss.
function Profile.newRating(p, score, foeElo)
    local delta = Profile.kFactor(p) *
        (score - Profile.expected(p.rating, foeElo or p.rating))
    delta = round(delta)
    local rating = math.max(Profile.MIN_RATING, p.rating + delta)
    return rating, rating - p.rating
end

function Profile.levelFor(xp)
    local level, title = 1, Profile.TITLES[1].name
    for i, row in ipairs(Profile.TITLES) do
        if xp >= row.xp then
            level, title = i, row.name
        end
    end
    return level, title
end

function Profile.xpToNext(p)
    local level = Profile.levelFor(p.xp)
    local nextRow = Profile.TITLES[level + 1]
    if not nextRow then return 0 end
    return math.max(0, nextRow.xp - p.xp)
end

-- Add XP and raise the level when a title needs less XP than we have.
function Profile.addXp(p, amount)
    if not amount or amount <= 0 then return p end
    p.xp = p.xp + amount
    local before = p.level or 1
    p.level = Profile.levelFor(p.xp)
    p.levelUp = p.level > before
    return p
end

function Profile.winRate(p)
    if p.games == 0 then return 0 end
    return p.wins / p.games
end

function Profile.title(p)
    local _, name = Profile.levelFor(p.xp or 0)
    return name
end

-- Record one finished game against the bot.
-- opts = {result = "w"|"b"|"draw", colour = "w"|"b",
--         botElo = number, moves = number, cardsUsed = number,
--         usedCurse = boolean}
-- Returns the profile and a summary table.
function Profile.finishGame(p, opts)
    opts = opts or {}
    local colour = opts.colour or "w"
    local result = opts.result or "draw"
    local score, won, drew = 0, false, false
    if result == "draw" then
        score, drew = 0.5, true
    elseif result == colour then
        score, won = 1, true
    end

    local delta = 0
    if not opts.unrated then
        local rating
        rating, delta = Profile.newRating(p, score, opts.botElo)
        p.rating = rating
        if rating > p.best then p.best = rating end
    end

    p.games = p.games + 1
    if won then
        p.wins = p.wins + 1
        p.streak = p.streak + 1
        if p.streak > p.bestStreak then p.bestStreak = p.streak end
        p.kingsTaken = p.kingsTaken + 1
    elseif drew then
        p.draws = p.draws + 1
        p.streak = 0
    else
        p.losses = p.losses + 1
        p.streak = 0
    end
    p.movesPlayed = p.movesPlayed + (opts.moves or 0)
    p.cardsUsed = p.cardsUsed + (opts.cardsUsed or 0)
    if opts.cardTypes then
        p.cardsByType = p.cardsByType or {ability = 0, curse = 0}
        p.cardsByType.ability = (p.cardsByType.ability or 0)
            + (opts.cardTypes.ability or 0)
        p.cardsByType.curse = (p.cardsByType.curse or 0)
            + (opts.cardTypes.curse or 0)
    end
    if opts.cardTiers then
        p.cardTiers = p.cardTiers or {0, 0, 0}
        for tier = 1, 3 do
            p.cardTiers[tier] = (p.cardTiers[tier] or 0)
                + (opts.cardTiers[tier] or 0)
        end
    end
    local moves = opts.moves or 0
    if moves > (p.longestGame or 0) then p.longestGame = moves end
    if won and moves > 0
        and ((p.fastestWin or 0) == 0 or moves < p.fastestWin) then
        p.fastestWin = moves
    end
    if won then
        p.winsByColour = p.winsByColour or {w = 0, b = 0}
        p.winsByColour[colour] = (p.winsByColour[colour] or 0) + 1
    end
    local mode = opts.mode or "bot"
    p.gamesByMode = p.gamesByMode or {}
    p.gamesByMode[mode] = (p.gamesByMode[mode] or 0) + 1
    p.history = p.history or {}
    p.history[#p.history + 1] = {
        result = result, colour = colour, mode = mode,
        elo = opts.botElo, moves = opts.moves or 0,
        cards = opts.cardsUsed or 0, delta = delta,
        date = opts.date,
    }
    while #p.history > 50 do table.remove(p.history, 1) end

    local xp = 12
    if won then xp = xp + 45 end
    if drew then xp = xp + 18 end
    if won and (opts.moves or 999) <= 30 then xp = xp + 15 end
    if won and (opts.cardsUsed or 0) == 0 then xp = xp + 10 end
    if won and opts.usedCurse then xp = xp + 15 end
    Profile.addXp(p, xp)

    if won then p.flags.wonAsBlack = p.flags.wonAsBlack or (colour == "b") end
    if won and (opts.moves or 999) <= 30 then p.flags.wonFast = true end
    if won and (opts.cardsUsed or 0) == 0 then p.flags.wonWithoutCards = true end
    if won and opts.usedCurse then p.flags.wonWithCurse = true end
    if won and opts.botElo and opts.botElo >= 2000 then
        p.flags.beatTwoThousand = true
    end
    if won and opts.botElo and opts.botElo >= 2400 then
        p.flags.beatHigh = true
    end
    if won and opts.botElo and opts.botElo >= 2800 then
        p.flags.beatNightmare = true
    end
    if won and opts.botElo and opts.botElo >= 600 then
        p.flags.beatAny = true
    end
    if (opts.moves or 0) >= 100 then p.flags.longGame = true end

    return p, {
        won = won, drew = drew, lost = (not won and not drew),
        score = score, delta = delta, oldRating = oldRating,
        rating = p.rating, xp = xp, level = p.level,
        levelName = Profile.title(p),
    }
end

function Profile.toData(p)
    return {
        rating = p.rating, best = p.best,
        games = p.games, wins = p.wins, losses = p.losses, draws = p.draws,
        streak = p.streak, bestStreak = p.bestStreak,
        xp = p.xp, level = p.level,
        cardsUsed = p.cardsUsed, movesPlayed = p.movesPlayed,
        kingsTaken = p.kingsTaken,
        flags = p.flags, puzzles = p.puzzles, achievements = p.achievements,
        cardsByType = p.cardsByType, cardTiers = p.cardTiers,
        winsByColour = p.winsByColour, longestGame = p.longestGame,
        fastestWin = p.fastestWin,
        gamesByMode = p.gamesByMode,
        history = p.history, cardsSeen = p.cardsSeen,
        cardsOwned = p.cardsOwned, replays = p.replays,
        daily = p.daily, gauntlet = p.gauntlet, seedRuns = p.seedRuns,
    }
end

function Profile.fromData(data)
    local p = Profile.new()
    if type(data) ~= "table" then return p end
    for _, key in ipairs({"rating", "best", "games", "wins", "losses",
        "draws", "streak", "bestStreak", "xp", "level", "cardsUsed",
        "movesPlayed", "kingsTaken"}) do
        if type(data[key]) == "number" then p[key] = data[key] end
    end
    for _, key in ipairs({"flags", "puzzles", "achievements",
        "cardsByType", "gamesByMode", "history", "cardsSeen",
        "cardsOwned", "replays", "daily", "gauntlet", "cardTiers",
        "winsByColour"}) do
        if type(data[key]) == "table" then p[key] = data[key] end
    end
    for _, key in ipairs({"seedRuns", "longestGame", "fastestWin"}) do
        if type(data[key]) == "number" then p[key] = data[key] end
    end
    p.cardsByType.ability = p.cardsByType.ability or 0
    p.cardsByType.curse = p.cardsByType.curse or 0
    for tier = 1, 3 do
        p.cardTiers[tier] = p.cardTiers[tier] or 0
    end
    p.winsByColour.w = p.winsByColour.w or 0
    p.winsByColour.b = p.winsByColour.b or 0
    while #p.history > 50 do table.remove(p.history, 1) end
    if p.level < 1 then p.level = 1 end
    return p
end

return Profile
