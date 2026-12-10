-- Hold Y to hurry a conversation: the text as with B, and on to the next page. Choices wait
local types = require("@acnh").types
local settings = require("./settings")
local HALTS = require("./halts")

local last -- the message
local halted -- until Y is let go

local function held(message)
    local pad = settings.hurryDialogue and types.Pad.active()
    if not pad then
        return false
    end
    local id = message:id()
    if id ~= last then
        last, halted = id, settings.hurryHalts and HALTS[id]
    end
    halted = halted and pad.held.y
    return pad.held.y and not halted
end

-- The same one again
types.TalkMessage.enterIn:before(function()
    last = nil
end)

types.TalkMessage.updatePlay:before(function(message)
    if held(message) then
        message.text.fast = true
    end
end)

types.TalkMessage.updatePause:before(function(message)
    local progress = message.text.progress
    local choice = message.choiceOpens or message.hasChoices and (progress == "end" or message.endsNow)
    -- A delay is the scene's own
    if held(message) and type(progress) == "string" and not choice and message.delay < 0 then
        message.goOn = true -- the game clears it
    end
end)
