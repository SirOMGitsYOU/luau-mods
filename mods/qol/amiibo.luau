-- The amiibo scan waits longer than the game's 15 seconds
local types = require("@acnh").types
local settings = require("./settings")

local FPS, OWN_SECONDS = 30, 15

types.AmiiboScan.start:after(function(scan)
    if scan.timeout == OWN_SECONDS * FPS then
        scan.timeout = settings.amiiboSeconds * FPS
    end
end)
