-- Campaign: eight games against stronger bots. Win one to open the next.

local Campaign = {}

Campaign.STAGES = {
    {
        index = 1, name = "The Pawn", elo = 600, cards = false, xp = 60,
        text = "A friendly game. No cards. Learn how the pieces move.",
    },
    {
        index = 2, name = "The Student", elo = 900, cards = false, xp = 80,
        text = "The student likes cheap tricks. Watch your queen.",
    },
    {
        index = 3, name = "The Clerk", elo = 1200, cards = true, xp = 100,
        text = "Cards are on now. Draw early and keep one card safe.",
    },
    {
        index = 4, name = "The Duelist", elo = 1400, cards = true, xp = 120,
        text = "The duelist trades pieces fast. Do not lose your king.",
    },
    {
        index = 5, name = "The Wall", elo = 1600, cards = true, xp = 150,
        text = "The wall defends well. Break it with a plan, not a rush.",
    },
    {
        index = 6, name = "The Hunter", elo = 1800, cards = true, xp = 180,
        text = "The hunter looks for your king from move one.",
    },
    {
        index = 7, name = "The Master", elo = 2000, cards = true, xp = 220,
        text = "The master sees three moves ahead. Take your time.",
    },
    {
        index = 8, name = "The King", elo = 2200, cards = true, xp = 300,
        text = "The last game. Beat the king and win the crown.",
    },
}

function Campaign.stage(index)
    return Campaign.STAGES[index]
end

function Campaign.count()
    return #Campaign.STAGES
end

-- The most stages won in a row from the start.
function Campaign.best(p)
    return (p.flags and p.flags.campaignBest) or 0
end

-- The next stage that can be played.
function Campaign.unlocked(p)
    local best = Campaign.best(p)
    if best >= #Campaign.STAGES then return #Campaign.STAGES end
    return best + 1
end

function Campaign.status(p, index)
    local best = Campaign.best(p)
    if index <= best then return "won" end
    if index == best + 1 then return "open" end
    return "locked"
end

-- Mark a stage. Returns the XP reward the first time, else 0.
function Campaign.complete(p, index, won)
    if not won then return 0 end
    p.flags = p.flags or {}
    p.flags.campaignWins = p.flags.campaignWins or {}
    local firstTime = not p.flags.campaignWins[index]
    p.flags.campaignWins[index] = true
    local best = Campaign.best(p)
    if index == best + 1 then
        p.flags.campaignBest = index
    end
    if firstTime then
        local stage = Campaign.stage(index)
        return stage and stage.xp or 0
    end
    return 0
end

return Campaign
