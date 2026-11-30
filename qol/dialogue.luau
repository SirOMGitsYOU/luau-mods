-- The text of a message shows faster, more so when nobody says it
local acnh = require("@acnh")
local types = acnh.types
local settings = require("./settings")

local own = acnh.store(function(revealer) -- what the game set once
    return { revealer.rate, revealer.fastRate }
end)

local UNSAID = { FTR_WorkingTable = true, SYS_Player = true, SYS_Get_Fish = true, SYS_Get_Insect = true, SYS_Get_DiveFish = true }

local function isUnsaid(message)
    local context = message and message.context
    return context and (context.window == "dialog" or UNSAID[string.match(message.bank:text(), "[^/]*$")])
end

types.MessageText.start:after(function(text)
    local speed = settings.dialogueSpeed
    if isUnsaid(text.message) then
        speed = math.max(speed, settings.unsaidSpeed)
    end
    text.rate *= speed -- set by the game for each message
    text.fastRate *= speed
    for _, revealer in { text.revealer, text.revealer2 } do
        local rates = own[revealer]
        revealer.rate, revealer.fastRate = rates[1] * speed, rates[2] * speed
    end
end)
