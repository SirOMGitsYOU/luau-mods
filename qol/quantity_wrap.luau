-- How many to craft or cook: up from the first is the last, with the game's own slide and sound
local acnh = require("@acnh")
local types = acnh.types
local settings = require("./settings")

local PRESS, RELEASE = 0.5, 0.15
local PAUSE = 0.3 -- seconds after a wrap

local bindWorkBenchRows, bindKitchenRows = types.WorkBenchNumSelectSeq.bindRows, types.KitchenNumSelectSeq.bindRows
local holds = acnh.store(function() -- by list
    return { armed = false } -- opening with a held direction does not wrap
end)

-- The lists of numbers loop, from the start
types.ScrollBtnListCtrl.setContent:before(function(list, params)
    local rows, count = list.scrollDelegate, params.itemCount
    local ours = rows:calls(bindWorkBenchRows) or rows:calls(bindKitchenRows)
    if ours and list.lineSize == 1 and list.visibleLines == 1 then
        holds[list] = nil
        if settings.craftingQuantityWrap and count >= 2 and count <= 10 then
            params.loop = true
        end
    end
end)

-- The game puts an item number back in range only once, and there may be more buttons than that
local event = types.ScrollEvent.new()
local function bindRows(original, sequence, request)
    local list = sequence.page.list
    local count, rows, first = list.itemCount, list.slotCount, request.firstItem
    local ours = request.list == list
    local loops = count >= 2 and count <= 10 and list.loops
    if not ours or not loops or (first >= 0 and first + rows <= count * 2) then
        original(sequence, request)
        return
    end

    event[0] = request
    local buttons = list.buttons._address
    list.slotCount = 1
    for row = 0, rows - 1 do
        list.buttons = buttons + row * 8
        event.firstItem = (first + row) % count
        original(sequence, event)
    end
    list.buttons, list.slotCount = buttons, rows
end

local function neutral(input)
    input.heldKeys.up, input.heldKeys.down = false, false
    input.sticks[0] = { 0, 0 }
end

-- The game's own step, over the end
local function wrap(list, up)
    list.moveKind, list.moveDirection, list.moveBy = "line", if up then "up" else "down", if up then -1 else 1
    list.moveAlternate = false
    list:move()
    list.moveKind = "none"
end

local function onInput(page, frame, blocked)
    local list = page.list
    if not list or not settings.craftingQuantityWrap then
        return
    end
    local count, player = list.itemCount, list.player
    local hold = holds[list]
    if not frame or player >= frame.playerCount or list:state() ~= "play" or count < 2 or count > 10 then
        hold.armed, hold.pausedAt = false, nil
        return
    end

    local input = frame.players[player]
    local held, consumed = input.heldKeys, input.consumedKeys
    local x, y = input.sticks[0][0], input.sticks[0][1]
    local upKey, downKey, other = held.up, held.down, held.a or held.b
    local up = upKey or (y > PRESS and y * y > x * x)
    local down = downKey or (y < -PRESS and y * y > x * x)
    local unavailable = blocked or not page.inputRoot or page.inputRoot:isBlocked()

    local fresh = hold.armed
    if not unavailable and not upKey and not downKey and x * x + y * y <= RELEASE * RELEASE then
        hold.armed, hold.pausedAt = true, nil
    elseif unavailable or up or down or math.abs(x) > PRESS or other then
        hold.armed = false
    end

    if hold.pausedAt then
        if os.clock() - hold.pausedAt < PAUSE then
            neutral(input)
        else
            hold.pausedAt = nil
        end
        return
    end
    if up and down then
        neutral(input)
        return
    end
    if up == down or list.focusedLine ~= (if up then 0 else count - 1) then
        return
    end

    local taken = consumed.up or consumed.down or (math.abs(y) > PRESS and input.consumedAnalog.left)
    local loops = list.visibleLines == 1 and list.lineCount == count - 1 and list.loops
    if fresh and not unavailable and not other and not taken and loops then
        wrap(list, up)
        hold.armed, hold.pausedAt = false, os.clock()
    end
    neutral(input)
end

bindWorkBenchRows:replace(bindRows)
bindKitchenRows:replace(bindRows)
types.WorkBenchNumSelectPage.manipulateImpl:before(onInput)
types.KitchenNumSelectPage.manipulateImpl:before(onInput)
