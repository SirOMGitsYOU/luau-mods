-- Crafting and cooking speed up by themselves, without mashing A
local types = require("@acnh").types
local settings = require("./settings")

local RAMP_FRAMES = 60
local PRESSES = 2 -- enough for the game to raise the rate, when it would

-- From 1 to 3 over 60 frames, fast at first; other maximums scale what is gained
local function rateAt(frame)
    local rate = 1 + 2 * math.log10(1 + 9 * math.min(frame / RAMP_FRAMES, 1))
    return 1 + (rate - 1) * (settings.craftingSpeed - 1) / 2
end

local function speedUp(update, presses, rate)
    update:replace(function(original, player)
        if settings.craftingSpeed == 0 or not player:isLocal() then
            original(player)
            return
        end

        -- The game raises the rate for presses, but not when the recipe is not ready
        local own, frame = player[presses], player.stateFrames
        player[presses] = PRESSES
        original(player)
        local faster = player[rate] > 1
        player[presses] = own + player[presses] - PRESSES

        if faster then
            player[rate] = rateAt(frame)
            local anim = player.look and player.look.anim
            if anim then
                anim:setRate(player[rate])
            end
        end
    end)
end

speedUp(types.PlayerActor.updateFtrWorkbenchMaking, "craftPresses", "craftRate")
speedUp(types.PlayerActor.updateCooking, "cookPresses", "cookRate")
