-- Swimming without A: the stick sets the speed, arm strokes boost it
local acnh = require("@acnh")
local types = acnh.types
local settings = require("./settings")

local Player = types.PlayerActor

local DEAD_ZONE = 0.15
local QUIET_SCALE = 0.8 -- the game's, of foot kicks
local BOOST = 0.625
local STROKE_INTERVAL, BOOST_DELAY, BOOST_TIME = 2, 0.5, 1.5 -- seconds
local SESSION_GAP = 0.5
local KICK_FRAMES = 31 -- A held for so long is a foot kick

local swimmers = acnh.store(function()
    return { lastStroke = -math.huge, lastUpdate = -math.huge, cruise = 0 }
end) -- by player
local scope = game.scope() -- the player whose update runs, its state and what it asks for

local function throttleOf(stick)
    local reach = vector.magnitude(stick)
    return if reach > DEAD_ZONE and reach <= math.sqrt(2) then math.min((reach - DEAD_ZONE) / (1 - DEAD_ZONE), 1) else 0
end

-- What the player does now: { active, pulse, arms, boost }
local function stroke(state, now, underwater, entry, throttle, manual, transition)
    if state.underwater ~= underwater or now - state.lastUpdate > SESSION_GAP then
        state.cruise, state.moving, state.pending, state.manual, state.arms = 0, false, false, false, false
    end
    state.underwater, state.lastUpdate = underwater, now

    local moving = throttle > 0
    if not scope:get() and not entry then
        if not moving and not state.manual then
            state.pending = false
        end
        local ready = now - state.lastStroke >= STROKE_INTERVAL
        if ready and (manual or (moving and not state.moving)) then
            state.pending, state.manual = true, manual
        end
        state.moving = moving
    end
    if transition then -- diving, surfacing, catching
        state.pending, state.manual = false, false
    end

    local arms = entry and state.pending
    if entry then
        state.arms = arms
        if arms then
            state.pending, state.manual, state.lastStroke = false, false, now
        end
    end

    -- The boost starts with the arms' push and fades
    local elapsed = now - state.lastStroke
    local boosting = elapsed < BOOST_DELAY + BOOST_TIME
    return {
        active = not transition and (moving or state.pending or boosting),
        pulse = not entry and state.pending and not transition,
        arms = arms,
        boost = if boosting and elapsed >= BOOST_DELAY then 1 - (elapsed - BOOST_DELAY) / BOOST_TIME else 0,
    }
end

local function update(method, underwater, entry)
    method:replace(function(original, player, ...)
        if not settings.autoSwim or not player:isLocal() or not player.stickEnabled or player.inputLocked or player.index > 7 then
            original(player, ...)
            return
        end

        local state = swimmers[player]
        local held, pressed = player.heldActions, player.pressedActions
        local actHeld, actPressed, frames = held.act, pressed.act, player.actFrames
        local throttle = throttleOf(player.stick)
        local now = stroke(state, os.clock(), underwater, entry, throttle, actHeld or actPressed, pressed.pickUp)

        -- The game sees our A while it updates
        held.act, pressed.act = now.active, now.pulse
        player.actFrames = if now.arms or state.pending then 0 else KICK_FRAMES
        scope:with({ player = player, state = state, throttle = throttle, boost = now.boost }, original, player, ...)
        held.act, pressed.act, player.actFrames = actHeld, actPressed, frames
    end)
end

local function scoped(player)
    local now = scope:get()
    return if now and now.player == player then now else nil
end

-- The stick's speed and the stroke's boost, instead of the animation's
local function propel(player, now)
    local boost = if settings.swimStrokeBoost then BOOST * now.boost else 0
    local speed = now.state.cruise * (now.throttle + boost)
    player.speed, player.targetSpeed = speed, speed
end

update(Player.updateSwimWait, false, false)
update(Player.updateSwim, false, false)
update(Player.enterSwim, false, true)
update(Player.updateDiveWait, true, false)
update(Player.updateDiveMove, true, false)
update(Player.enterDiveMove, true, true)

Player.swimDrift:after(function(player)
    local now = scoped(player)
    if now then
        propel(player, now)
    end
end)
Player.swimStroke:after(function(player, params)
    local now = scoped(player)
    if not now then
        return nil
    end
    -- The full speed is the first parameter; foot kicks have it scaled
    local state, full = now.state, params[0]
    if full > 0 and full < 10 then
        state.cruise = full * if state.arms then QUIET_SCALE else 1
    end
    propel(player, now)
    return if state.pending then 0 else nil -- a stroke interrupts the animation
end)
