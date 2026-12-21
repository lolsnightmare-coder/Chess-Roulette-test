-- Achievements. Each one looks at the profile and unlocks once.
-- No love.* calls here, so the terminal tests can use this file.

local Achievements = {}

Achievements.XP_REWARD = 25

local function solvedCount(p)
    local n = 0
    for _, done in pairs(p.puzzles or {}) do
        if done then n = n + 1 end
    end
    return n
end

local function campaignBest(p)
    return (p.flags and p.flags.campaignBest) or 0
end

-- id: used in the save file. test gets the profile and returns true or false.
Achievements.list = {
    {id = "first_game", name = "First Steps",
        desc = "Finish one game.",
        test = function(p) return p.games >= 1 end},
    {id = "first_win", name = "First Blood",
        desc = "Win one game.",
        test = function(p) return p.wins >= 1 end},
    {id = "ten_games", name = "Regular",
        desc = "Finish ten games.",
        test = function(p) return p.games >= 10 end},
    {id = "ten_wins", name = "Winner",
        desc = "Win ten games.",
        test = function(p) return p.wins >= 10 end},
    {id = "fifty_wins", name = "Veteran",
        desc = "Win fifty games.",
        test = function(p) return p.wins >= 50 end},
    {id = "hundred_games", name = "Devoted",
        desc = "Finish one hundred games.",
        test = function(p) return p.games >= 100 end},
    {id = "streak_3", name = "On a Roll",
        desc = "Win three games in a row.",
        test = function(p) return p.bestStreak >= 3 end},
    {id = "streak_5", name = "Hot Streak",
        desc = "Win five games in a row.",
        test = function(p) return p.bestStreak >= 5 end},
    {id = "streak_10", name = "Unstoppable",
        desc = "Win ten games in a row.",
        test = function(p) return p.bestStreak >= 10 end},
    {id = "rating_1400", name = "Climbing",
        desc = "Reach a rating of 1400.",
        test = function(p) return p.rating >= 1400 end},
    {id = "rating_1600", name = "Sharp",
        desc = "Reach a rating of 1600.",
        test = function(p) return p.rating >= 1600 end},
    {id = "rating_1800", name = "Dangerous",
        desc = "Reach a rating of 1800.",
        test = function(p) return p.rating >= 1800 end},
    {id = "rating_2000", name = "Elite",
        desc = "Reach a rating of 2000.",
        test = function(p) return p.rating >= 2000 end},
    {id = "beat_2000", name = "Giant Slayer",
        desc = "Beat the 2000 Elo bot.",
        test = function(p) return p.flags and p.flags.beatTwoThousand end},
    {id = "no_cards", name = "Old School",
        desc = "Win a game with no cards.",
        test = function(p) return p.flags and p.flags.wonWithoutCards end},
    {id = "curse_win", name = "Risky Player",
        desc = "Win a game after using a curse.",
        test = function(p) return p.flags and p.flags.wonWithCurse end},
    {id = "fast_win", name = "Fast Hand",
        desc = "Win in 30 moves or less.",
        test = function(p) return p.flags and p.flags.wonFast end},
    {id = "long_game", name = "Marathon",
        desc = "Play a game of 100 moves or more.",
        test = function(p) return p.flags and p.flags.longGame end},
    {id = "cards_50", name = "Card Shark",
        desc = "Use fifty cards in total.",
        test = function(p) return p.cardsUsed >= 50 end},
    {id = "cards_200", name = "Dealer",
        desc = "Use two hundred cards in total.",
        test = function(p) return p.cardsUsed >= 200 end},
    {id = "puzzle_first", name = "Puzzle Solver",
        desc = "Solve one puzzle.",
        test = function(p) return solvedCount(p) >= 1 end},
    {id = "puzzle_all", name = "Puzzle Master",
        desc = "Solve eighteen puzzles.",
        test = function(p) return solvedCount(p) >= 18 end},
    {id = "campaign_half", name = "Rising Star",
        desc = "Win four campaign stages.",
        test = function(p) return campaignBest(p) >= 4 end},
    {id = "campaign_done", name = "Campaign Hero",
        desc = "Win every campaign stage.",
        test = function(p) return campaignBest(p) >= require("src.campaign").count() end},
    {id = "games_250", name = "Club Regular",
        desc = "Finish 250 games.",
        test = function(p) return p.games >= 250 end},
    {id = "games_500", name = "Old Timer",
        desc = "Finish 500 games.",
        test = function(p) return p.games >= 500 end},
    {id = "wins_100", name = "Century",
        desc = "Win 100 games.",
        test = function(p) return p.wins >= 100 end},
    {id = "wins_250", name = "Champion",
        desc = "Win 250 games.",
        test = function(p) return p.wins >= 250 end},
    {id = "streak_20", name = "Legend",
        desc = "Win 20 games in a row.",
        test = function(p) return p.bestStreak >= 20 end},
    {id = "rating_2200", name = "Senior Master",
        desc = "Reach a rating of 2200.",
        test = function(p) return p.rating >= 2200 end},
    {id = "rating_2400", name = "Candidate",
        desc = "Reach a rating of 2400.",
        test = function(p) return p.rating >= 2400 end},
    {id = "rating_2600", name = "Super Grandmaster",
        desc = "Reach a rating of 2600.",
        test = function(p) return p.rating >= 2600 end},
    {id = "beat_2400", name = "Giant Toppler",
        desc = "Beat the 2400 Elo bot.",
        test = function(p) return p.flags and p.flags.beatHigh end},
    {id = "beat_2800", name = "Dream Eater",
        desc = "Beat the 2800 Elo bot.",
        test = function(p) return p.flags and p.flags.beatNightmare end},
    {id = "cards_500", name = "Card House",
        desc = "Use 500 cards in total.",
        test = function(p) return p.cardsUsed >= 500 end},
    {id = "cards_1000", name = "Deck Master",
        desc = "Use 1000 cards in total.",
        test = function(p) return p.cardsUsed >= 1000 end},
    {id = "ability_50", name = "Helper",
        desc = "Use 50 abilities.",
        test = function(p)
            return (p.cardsByType and p.cardsByType.ability or 0) >= 50
        end},
    {id = "ability_250", name = "Blessed",
        desc = "Use 250 abilities.",
        test = function(p)
            return (p.cardsByType and p.cardsByType.ability or 0) >= 250
        end},
    {id = "curse_25", name = "Reckless",
        desc = "Use 25 curses.",
        test = function(p)
            return (p.cardsByType and p.cardsByType.curse or 0) >= 25
        end},
    {id = "curse_100", name = "Doomed",
        desc = "Use 100 curses.",
        test = function(p)
            return (p.cardsByType and p.cardsByType.curse or 0) >= 100
        end},
    {id = "puzzle_10", name = "Puzzle Fan",
        desc = "Solve ten puzzles.",
        test = function(p) return solvedCount(p) >= 10 end},
    {id = "puzzle_15", name = "Puzzle Ace",
        desc = "Solve fifteen puzzles.",
        test = function(p) return solvedCount(p) >= 15 end},
    {id = "campaign_8", name = "Crown Taker",
        desc = "Win eight campaign stages.",
        test = function(p) return campaignBest(p) >= 8 end},
    {id = "campaign_12", name = "Wall Breaker",
        desc = "Win twelve campaign stages.",
        test = function(p) return campaignBest(p) >= 12 end},
    {id = "daily_first", name = "Daily Habit",
        desc = "Finish a daily game.",
        test = function(p) return p.flags and p.flags.dailyDone end},
    {id = "gauntlet_five", name = "Gauntlet Runner",
        desc = "Win five games in one gauntlet run.",
        test = function(p) return p.flags and p.flags.gauntletFive end},
    {id = "black_win", name = "Night Player",
        desc = "Win a game as Black.",
        test = function(p) return p.flags and p.flags.wonAsBlack end},
    {id = "mode_campaign", name = "Student",
        desc = "Play five campaign games.",
        test = function(p)
            return (p.gamesByMode and p.gamesByMode.campaign or 0) >= 5
        end},
    {id = "campaign_20", name = "Crown Keeper",
        desc = "Win twenty campaign stages.",
        test = function(p) return campaignBest(p) >= 20 end},
    {id = "puzzle_30", name = "Puzzle Pro",
        desc = "Solve thirty puzzles.",
        test = function(p) return solvedCount(p) >= 30 end},
    {id = "puzzle_60", name = "Puzzle Legend",
        desc = "Solve sixty puzzles.",
        test = function(p) return solvedCount(p) >= 60 end},
    {id = "cards_1500", name = "Card Collector",
        desc = "Use 1500 cards in total.",
        test = function(p) return p.cardsUsed >= 1500 end},
    {id = "cards_2000", name = "Card Baron",
        desc = "Use 2000 cards in total.",
        test = function(p) return p.cardsUsed >= 2000 end},
    {id = "ability_500", name = "Miracle Worker",
        desc = "Use 500 abilities.",
        test = function(p)
            return (p.cardsByType and p.cardsByType.ability or 0) >= 500
        end},
    {id = "curse_250", name = "Cursed Soul",
        desc = "Use 250 curses.",
        test = function(p)
            return (p.cardsByType and p.cardsByType.curse or 0) >= 250
        end},
    {id = "wins_500", name = "Grand Champion",
        desc = "Win 500 games.",
        test = function(p) return p.wins >= 500 end},
    {id = "games_1000", name = "Eternal Player",
        desc = "Finish 1000 games.",
        test = function(p) return p.games >= 1000 end},
    {id = "streak_30", name = "Unbroken",
        desc = "Win 30 games in a row.",
        test = function(p) return p.bestStreak >= 30 end},
    {id = "rating_2800", name = "Peak Form",
        desc = "Reach a rating of 2800.",
        test = function(p) return p.rating >= 2800 end},
    {id = "seed_5", name = "Seed Runner",
        desc = "Start five seed runs.",
        test = function(p) return (p.seedRuns or 0) >= 5 end},
    {id = "gauntlet_three", name = "Gauntlet Ace",
        desc = "Win three games in one gauntlet run.",
        test = function(p)
            return ((p.gauntlet and p.gauntlet.best) or 0) >= 3
        end},
    {id = "gauntlet_seven", name = "Gauntlet Master",
        desc = "Beat all seven bot levels in one gauntlet run.",
        test = function(p)
            return ((p.gauntlet and p.gauntlet.best) or 0) >= 7
        end},
    {id = "mode_puzzle", name = "Puzzle Addict",
        desc = "Play thirty puzzles.",
        test = function(p)
            return (p.gamesByMode and p.gamesByMode.puzzle or 0) >= 30
        end},
    {id = "mode_daily", name = "Daily Regular",
        desc = "Play ten daily games.",
        test = function(p)
            return (p.gamesByMode and p.gamesByMode.daily or 0) >= 10
        end},
    {id = "mode_gauntlet", name = "Fighter",
        desc = "Play twenty gauntlet games.",
        test = function(p)
            return (p.gamesByMode and p.gamesByMode.gauntlet or 0) >= 20
        end},
}

Achievements.byId = {}
for _, def in ipairs(Achievements.list) do
    Achievements.byId[def.id] = def
end

function Achievements.total()
    return #Achievements.list
end

function Achievements.count(p)
    local n = 0
    for _, def in ipairs(Achievements.list) do
        if p.achievements and p.achievements[def.id] then n = n + 1 end
    end
    return n
end

-- Return a list of achievements that are true now but not saved yet.
-- This also marks them and adds XP to the profile.
function Achievements.check(p)
    local newOnes = {}
    for _, def in ipairs(Achievements.list) do
        if not (p.achievements and p.achievements[def.id]) then
            if def.test(p) then
                p.achievements[def.id] = true
                newOnes[#newOnes + 1] = def
            end
        end
    end
    if #newOnes > 0 then
        p.xp = (p.xp or 0) + #newOnes * Achievements.XP_REWARD
    end
    return newOnes
end

return Achievements
