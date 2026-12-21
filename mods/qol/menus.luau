-- The popup of a menu that only has one choice is not shown
local acnh = require("@acnh")
local ui = require("@acnh/ui")
local types = acnh.types
local settings = require("./settings")

local claimed -- the recycle box whose item was taken

-- The only command, when the menu is ready(menu, state) to do without its popup
local function quick(class, setting, ready)
    ui.onCommands(class, function(menu, commands)
        local does = settings[setting] and #commands == 1 and ready(menu, menu:state())
        return if does then commands[1] else nil
    end)
end

quick("StorageSeq", "quickStorage", function(menu, state)
    return menu.mode == 0 and (state == "commandSelect1st" or state == "commandSelect2nd")
end)
quick("PostSeq", "quickMail", function(_, state)
    return state == "unpack"
end)
quick("LostListSeq", "quickRecycling", function(menu, state)
    claimed = state == "commandSelect" and menu
    return claimed
end)

-- The popup would have closed the name of what is gone now
types.LostListSeq.enterPlay:after(function(menu)
    local name = menu.itemName
    if claimed == menu and name then
        name.isClosing = true
        name:requestDisappear()
    end
    claimed = nil
end)
types.LostListSeq.enterErrorWindow:before(function()
    claimed = nil
end)
