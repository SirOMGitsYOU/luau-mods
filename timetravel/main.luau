-- Time Travel: a NookPhone app to move the island's time while you play. "Next day" goes to 5 AM: the game shows its new day
-- once the phone is away, as when you are awake at 4:59. Nothing is kept: a game that starts again is back at the console's
-- time.
local phone = require("@acnh/phone")
local types = require("./types")

local HOUR = 3600
local DAY = 24 * HOUR
local NEW_DAY = 5 * HOUR

local main = types.Main(game.base)

local function nowText()
    local now = main.clock.now
    local hour = (now.hour + 11) % 12 + 1
    return string.format(
        "%04d-%02d-%02d   %d:%02d:%02d %s",
        now.year, now.month, now.day, hour, now.minute, now.second,
        if now.hour < 12 then "AM" else "PM"
    )
end

-- Why the time cannot move now
local function held()
    local sessions = main.sessions
    local session = sessions and sessions.session
    if not session then
        return "Only on your island."
    elseif session.players > 1 then
        return "Not with other players."
    elseif main.clock.locked or main.clock.lockedDemo then
        return "The game holds the time."
    end
    return nil
end

local function travel(time)
    if held() then
        return
    end
    local date, request = os.date("!*t", time), main.clock.request
    request.year, request.month, request.day = date.year, date.month, date.day
    request.hour, request.minute, request.second = date.hour, date.min, date.sec
    main.clock.requested = true
end

local function later(seconds)
    return function()
        travel(main.clock.time + seconds)
    end
end

phone.app({
    name = "Time Travel",
    icon = "Layout_TimeTravel",
    page = function(page)
        local clock = main.clock
        local newDay = false

        page:text("Time Travel", { y = 400 })
        page:text(nowText, { y = 280 })

        page:button("1 hour later", { x = -330, y = 130 }, later(HOUR))
        page:button("6 hours later", { x = 330, y = 130 }, later(6 * HOUR))
        page:button("Next day, 5 AM", { x = -330, y = -40 }, function()
            newDay = not held()
            travel(((clock.time - NEW_DAY) // DAY + 1) * DAY + NEW_DAY)
        end)
        page:button("Real time", { x = 330, y = -40 }, function()
            travel(clock.deviceTime + clock.zone)
        end)
        page:button(function()
            return if clock.speed == "stopped" then "Start the time" else "Stop the time"
        end, { y = -210 }, function()
            if not held() then
                clock.speed = if clock.speed == "stopped" then "normal" else "stopped"
            end
        end)

        page:text(function()
            return held() or if newDay then "Put the phone away for the new day to start." else ""
        end, { y = -360 })
    end,
})
