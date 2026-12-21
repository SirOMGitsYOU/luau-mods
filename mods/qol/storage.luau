-- X in your house's storage opens the pockets over it
local ui = require("@acnh/ui")
local acnh = require("@acnh")
local types = acnh.types
local settings = require("./settings")

ui.pages.StoragePage.onBuilt(function(page)
    page:takeKey("x", function(storage)
        return if settings.storagePockets and types.House.isPlayersOwn(storage.player) then acnh.message("KeyGuide", "3915") else nil
    end, function(storage)
        storage.changesWall = false -- what X is for while decorating
        if storage:state() ~= "play" or storage:hasRequest() or storage.events ~= 0 then
            return
        end
        local opened = ui.openPockets(page, function(again)
            again.events = 0
            again:requestState("appear") -- to list what was put in it
        end)
        if opened then
            storage.categoryArrows[0].enabled = false -- not the page's input
            storage.categoryArrows[1].enabled = false
        end
    end)
end)
