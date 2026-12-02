-- Time Travel: a NookPhone app to move the island's time while you play. "Next day" goes to 5 AM and puts the phone away:
-- the game then shows its new day, as when you are awake at 4:59. Nothing is kept: a game that starts again is back at the
-- console's time.
local phone = require("@acnh/phone")
local types = require("@acnh").types

local HOUR = 3600
local DAY = 24 * HOUR
local NEW_DAY = 5 * HOUR

-- The game's clock, read where it is used
local function clock()
    return assert(types.GameClock.instance(), "no clock yet")
end

local function nowAs(format)
    return function()
        local now = clock().now
        local text = os.date("!" .. format, os.time({
            year = now.year, month = now.month, day = now.day, hour = now.hour, min = now.minute, sec = now.second,
        }))
        return (string.gsub(text, "^0", ""))
    end
end

-- Why the time cannot move now
local function held()
    local sessions = types.SessionMgr.instance()
    local session = sessions and sessions.session
    if not session then
        return "Only on your island."
    elseif session.players > 1 then
        return "Not with other players."
    elseif clock().locked or clock().lockedDemo then
        return "The game holds the time."
    end
    return nil
end

local function isFree()
    return held() == nil
end

local function travel(time)
    local date, request = os.date("!*t", time), clock().request
    request.year, request.month, request.day = date.year, date.month, date.day
    request.hour, request.minute, request.second = date.hour, date.min, date.sec
    clock().requested = true
end

phone.app({
    name = "Time Travel",
    icon = "Layout_TimeTravel",
    color = { 120, 110, 220 },
    page = function(column)
        column:text(nowAs("%I:%M:%S %p"), { size = 64 })
        column:text(nowAs("%A, %B %d, %Y"), { size = 28 })
        column:space(8)

        local function button(line, text, f)
            line:button({ text = text, onPress = f, enabled = isFree })
        end

        local line = column:row({ gap = 12 })
        button(line, "+1 hour", function() travel(clock().time + HOUR) end)
        button(line, "+6 hours", function() travel(clock().time + 6 * HOUR) end)
        line = column:row({ gap = 12 })
        button(line, "Next day", function()
            travel(((clock().time - NEW_DAY) // DAY + 1) * DAY + NEW_DAY)
            phone.close()
        end)
        button(line, "Real time", function() travel(clock().deviceTime + clock().zone) end)
        column:toggle("Stop the time", function()
            return clock().speed == "stopped"
        end, function(on)
            clock().speed = if on then "stopped" else "normal"
        end, { enabled = isFree })

        column:text(function() return held() or "" end, { size = 28 })
    end,
})
