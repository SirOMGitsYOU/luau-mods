-- Villagers, visitors and the other players on the phone's map and the corner one
-- Live Map Icons (https://github.com/Waloze/acnh-live-map-icons, 3.0.3) in Luau. GPL-2.0, as the original.
local acnh = require("@acnh")
local ui = require("@acnh/ui")

local settings = game.settings({
    "Map icons",
    { "villagers", true, name = "Villagers" },
    { "visitors", true, name = "Visitors", info = "Isabelle, Redd and others who do not live there" },
    { "players", true, name = "Other players" },
    { "faces", true, name = "Faces", info = "Instead of pins" },
    { "size", 44, min = 24, max = 80, step = 4, name = "Size of the faces" },
    { "corner", true, name = "On the corner map" },
    { "cornerSize", 28, min = 16, max = 64, step = 4, name = "Size of the faces on the corner map" },
})

local COLORS = { villagers = { 58, 123, 213 }, visitors = { 160, 70, 190 }, players = { 60, 160, 70 } }

local humans = acnh.watch("HumanActor", function(human)
    local body = human.body
    if not body then
        return nil
    end
    if acnh.is(human, "NpcActor") then
        local id = string.match(human.name:text(), "^(%l%l%l%w*)/")
        local kind = if id and string.match(id, "%d%d$") then "villagers" else "visitors"
        return id and { body = body, kind = kind, face = "Layout_NpcIcon_" .. id }
    end
    local isOther = acnh.is(human, "PlayerActor") and not acnh.types.PlayerActor(human):isLocal()
    return isOther and { body = body, kind = "players" }
end)

ui.onMap(function(corner)
    local marks = {}
    if (corner and not settings.corner) or not (settings.villagers or settings.visitors or settings.players) then
        return marks
    end
    local size = if corner then settings.cornerSize else settings.size
    for _, human in humans() do
        local position = settings[human.kind] and human.body.position
        if position and (human.kind == "players" or position ~= vector.zero) then
            local texture = if settings.faces and human.face then ui.texture(human.face) else nil
            table.insert(marks, { position = position, texture = texture, size = size, color = COLORS[human.kind] })
        end
    end
    return marks
end)
