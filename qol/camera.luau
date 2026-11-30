-- The camera can be tilted while swimming: only its lock is left as a reason not to
local types = require("@acnh").types
local settings = require("./settings")

types.Camera.canTilt:after(function(can)
    local camera = settings.swimCameraTilt and not can and types.CameraFlags.instance()
    return if camera and not camera.locked then true else nil
end)
