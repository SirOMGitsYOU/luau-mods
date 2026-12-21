-- Dodo Airlines: a NookPhone app that opens your gate to anyone with the Dodo Code, as Orville does, and shows the code
-- while it is open. It starts Project Horizons' own PH_Online/OpenGate flow, as its "Open my island automatically"
-- setting does (acnh/online.cpp): elsewhere that flow is not there. Close the gate at the airport.
local acnh = require("@acnh")
local phone = require("@acnh/phone")

local FLOW = "PH_Online/OpenGate"
local FLOW_LAUNCHER = 0x37 -- the system flow launcher's actor profile
local DODO_GATE = 4 -- NetSessionManager.gate: anyone with the Dodo Code (main+4851cd8 names them)
local NO_CODE = "XXXXX" -- the code until the gate opens (main+1c4c290)

-- Layouts and addresses: Project Horizons' acnh/types/game.h and acnh/online.cpp, read on 3.0.3
local types
types = acnh.define({
    SystemFlowLauncherParams = {
        size = 0xd8,
        fields = {
            profile = "0x4 u32",
            unk14 = "0x14 f32", -- 1.0
            -- 1: start the flow; with flags bit 0, cCheck first waits for the player and holds them while it runs
            mode = "0x1c u32",
            flags = "0x20 u32",
            flow = "0x30 FixedSafeString<128>", -- "<file>/<entry>"
            unkC8 = "0xc8 u32", -- 7
        },
    },
    ActorMgr = { methods = { spawn = "0x6402e0 u32(SystemFlowLauncherParams* params, u32 unk, u32 unk2)" } },
    NetSingleton = {
        fields = { manager = "0x10 NetSessionManager*", online = "0x80 u32" }, -- online & ~1 is 2 while connected
        lua = {
            instance = function()
                local address = mem.read("u64", game.base + 0x527d558)
                return if address ~= 0 then types.NetSingleton(address) else nil
            end,
        },
    },
    NetSessionManager = {
        fields = {
            phase = "0x3e0 u32", -- 0x10 on someone else's island
            hosting = "0x3e4 u32", -- 1 while the player's gate takes visitors
            gate = "0xaa8 u32",
        },
    },
    GateFlags = {
        fields = { open = "0x8 bit0" }, -- set once OpenVillageGate ran
        lua = {
            instance = function()
                local address = mem.read("u64", game.base + 0x4ac1240)
                return if address ~= 0 then types.GateFlags(address) else nil
            end,
        },
    },
    DodoCode = { fields = { text = "0x8 ptr", capacity = "0x10 s32" } }, -- a sead::WBufferedSafeString at main+526d370
})

local FIXED_STRING_128 = game.base + 0x47fc708 -- sead::FixedSafeString<128>'s vtable

local params -- reused: the spawn copies it

local function launch()
    if not params then
        params = types.SystemFlowLauncherParams.new()
        params.profile, params.unk14, params.mode, params.flags, params.unkC8 = FLOW_LAUNCHER, 1.0, 1, 1, 7
        local name = params.flow
        name.vtable = FIXED_STRING_128
        mem.write("u64", name._address + 8, name.buffer._address)
        name.bufferSize = #name.buffer
        for i = 1, #FLOW do
            name.buffer[i - 1] = string.byte(FLOW, i)
        end
    end
    types.ActorMgr.instance():spawn(params, 0, 1)
end

-- The session, while the player is connected
local function session()
    local net = types.NetSingleton.instance()
    local manager = net and net.manager
    if not manager or bit32.band(net.online, bit32.bnot(1)) ~= 2 then
        return nil
    end
    return manager
end

local function hosting()
    local manager, gate = session(), types.GateFlags.instance()
    return manager ~= nil and manager.hosting == 1 and gate ~= nil and gate.open
end

local function code()
    local manager = session()
    if not hosting() or manager.gate ~= DODO_GATE then
        return nil
    end
    local shown = types.DodoCode(game.base + 0x526d370)
    local text = if shown.text ~= 0 then mem.utf16(shown.text, shown.capacity) else ""
    return if text ~= "" and text ~= NO_CODE then text else nil
end

-- Why the gate cannot open from here now
local function held()
    local manager = session()
    if hosting() then
        return if manager.gate == DODO_GATE then "Close it at the airport." else "Your gate is open to friends."
    elseif manager and manager.phase == 0x10 then
        return "You are on another island."
    elseif acnh.stage() ~= "MainField" then
        return "Only outside on your island."
    end
    return nil
end

phone.app({
    name = "Dodo Airlines",
    icon = "Layout_DalApp",
    color = { 62, 120, 196 },
    page = function(column)
        column:text(function()
            return if hosting() then "Your gate is open." else "Your gate is closed."
        end, { size = 32 })
        column:text(function()
            return code() or ""
        end, { size = 64 })
        column:space(8)
        column:button({
            text = "Open the gate",
            visible = function() return not hosting() end,
            enabled = function() return held() == nil end,
            onPress = function()
                -- The flow waits for the phone to be put away, then logs in and opens the gate. Orville's checks
                -- (travel unlocked, not past 5 AM's day change, no Party Play) end it without a word
                launch()
                phone.close()
            end,
        })
        column:text(function()
            return held() or ""
        end, { size = 28, wrap = true })
    end,
})
