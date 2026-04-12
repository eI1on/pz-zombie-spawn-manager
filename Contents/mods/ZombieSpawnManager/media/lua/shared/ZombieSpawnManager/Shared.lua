local ZombieSpawnManager = {}

ZombieSpawnManager.Shared = ZombieSpawnManager.Shared or {}
ZombieSpawnManager.Client = ZombieSpawnManager.Client or {}
ZombieSpawnManager.Client.ClientCommands = ZombieSpawnManager.Client.ClientCommands or {}
ZombieSpawnManager.Server = ZombieSpawnManager.Server or {}
ZombieSpawnManager.Server.ServerCommands = ZombieSpawnManager.Server.ServerCommands or {}
ZombieSpawnManager.MODULE = "ZombieSpawnManager"
ZombieSpawnManager.VERSION = "1.0.0"

ZombieSpawnManager.Client.ClientCommands.SyncState = ZombieSpawnManager.Client.ClientCommands.SyncState or
    function(_args)
    end
ZombieSpawnManager.Client.ClientCommands.CommandResult = ZombieSpawnManager.Client.ClientCommands.CommandResult or
    function(_args)
    end
ZombieSpawnManager.Client.ClientCommands.ForgeAssignments = ZombieSpawnManager.Client.ClientCommands.ForgeAssignments or
    function(_args)
    end
ZombieSpawnManager.Client.ClientCommands.ForgeAssignmentRemovals = ZombieSpawnManager.Client.ClientCommands.ForgeAssignmentRemovals or
    function(_args)
    end

local Shared = ZombieSpawnManager.Shared

Shared.TRIGGER_MODES = {
    ENTER = "enter",
    OCCUPY = "occupy",
    ENTER_OCCUPY = "enter_occupy",
}

Shared.SPAWN_MODES = {
    ONCE = "once",
    INTERVAL = "interval",
}

Shared.FORGE_DEFAULTS = {
    walktype = 3,
    sight = 2,
    hearing = 2,
    cognition = 2,
    memory = 2,
    strength = 2,
    toughness = 2,
}

Shared.FORGE_ASSIGNMENT_TTL_SECONDS = 21600

local function clampNumber(value, minValue, maxValue, defaultValue)
    local numberValue = tonumber(value)
    if not numberValue then
        numberValue = defaultValue
    end
    if numberValue < minValue then
        numberValue = minValue
    end
    if numberValue > maxValue then
        numberValue = maxValue
    end
    return numberValue
end

local function clampInteger(value, minValue, maxValue, defaultValue)
    return math.floor(clampNumber(value, minValue, maxValue, defaultValue))
end

local function cleanString(value, defaultValue)
    local result = tostring(value or defaultValue or "")
    result = result:gsub("[%c]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if result == "" then
        result = tostring(defaultValue or "")
    end
    return result
end

local function shallowCopy(source)
    local copy = {}
    for key, value in pairs(source or {}) do
        copy[key] = value
    end
    return copy
end

function Shared.CopyArray(list)
    local copy = {}
    for index = 1, #(list or {}) do
        copy[index] = list[index]
    end
    return copy
end

function Shared.CloneTable(source)
    return shallowCopy(source)
end

function Shared.GetLocalPlayer()
    local player = getPlayer()
    if player then
        return player
    end

    return getSpecificPlayer(0)
end

function Shared.GetPlayerId(player)
    if not player then
        return nil
    end

    local username = player:getUsername()
    if username and username ~= "" then
        return username
    end

    local onlineId = player:getOnlineID()
    if onlineId and tonumber(onlineId) and tonumber(onlineId) >= 0 then
        return "online-" .. tostring(onlineId)
    end

    return "player-" .. tostring(player:getPlayerNum())
end

function Shared.GetPlayerDisplayName(player)
    if not player then
        return "Unknown"
    end

    local displayName = player:getDisplayName()
    if displayName and displayName ~= "" then
        return displayName
    end

    local username = player:getUsername()
    if username and username ~= "" then
        return username
    end

    return Shared.GetPlayerId(player) or "Unknown"
end

function Shared.GetOnlinePlayers()
    local players = {}
    local onlinePlayers = nil

    if isClient() or isServer() then
        onlinePlayers = getOnlinePlayers()
    end

    if onlinePlayers then
        for index = 0, onlinePlayers:size() - 1 do
            players[#players + 1] = onlinePlayers:get(index)
        end
    else
        local player = Shared.GetLocalPlayer()
        if player then
            players[1] = player
        end
    end

    table.sort(players, function(a, b)
        return tostring(Shared.GetPlayerDisplayName(a)):lower() < tostring(Shared.GetPlayerDisplayName(b)):lower()
    end)

    return players
end

function Shared.CanManage(player)
    if not isClient() and not isServer() then
        return true
    end

    if player then
        local accessLevel = player:getAccessLevel() or ""
        return accessLevel ~= "" and accessLevel ~= "None"
    end

    local accessLevel = getAccessLevel() or ""
    return isAdmin() or (accessLevel ~= "" and accessLevel ~= "None")
end

function Shared.GenerateId(prefix)
    return string.format("%s_%d_%d", tostring(prefix or "zsm"), getTimestamp(), ZombRand(100000, 999999))
end

function Shared.GetModData()
    local data = ModData.getOrCreate(ZombieSpawnManager.MODULE)
    data.version = ZombieSpawnManager.VERSION
    data.zones = data.zones or {}
    data.zoneStates = data.zoneStates or {}
    return data
end

function Shared.MakeZoneState()
    return {
        active = false,
        activationCount = 0,
        lastTriggerAt = 0,
        lastSpawnAt = 0,
        activeForgeType = "",
        insidePlayerIds = {},
    }
end

function Shared.NormalizeZone(zone)
    local normalized = {}
    local shape = tostring(zone.shape or "radius")
    local triggerMode = tostring(zone.triggerMode or Shared.TRIGGER_MODES.ENTER)
    local spawnMode = tostring(zone.spawnMode or Shared.SPAWN_MODES.ONCE)

    normalized.id = cleanString(zone.id, Shared.GenerateId("zone"))
    if normalized.id == "" then
        normalized.id = Shared.GenerateId("zone")
    end

    normalized.name = cleanString(zone.name, "New Zone")
    normalized.enabled = zone.enabled ~= false
    normalized.shape = shape == "rect" and "rect" or "radius"
    normalized.z = clampInteger(zone.z, 0, 8, 0)

    normalized.centerX = clampInteger(zone.centerX or zone.x, 0, 50000, 0)
    normalized.centerY = clampInteger(zone.centerY or zone.y, 0, 50000, 0)
    normalized.radius = clampInteger(zone.radius, 1, 512, 10)

    normalized.x1 = clampInteger(zone.x1, 0, 50000, normalized.centerX)
    normalized.y1 = clampInteger(zone.y1, 0, 50000, normalized.centerY)
    normalized.x2 = clampInteger(zone.x2, 0, 50000, normalized.centerX)
    normalized.y2 = clampInteger(zone.y2, 0, 50000, normalized.centerY)

    if normalized.x1 > normalized.x2 then
        normalized.x1, normalized.x2 = normalized.x2, normalized.x1
    end
    if normalized.y1 > normalized.y2 then
        normalized.y1, normalized.y2 = normalized.y2, normalized.y1
    end

    if triggerMode ~= Shared.TRIGGER_MODES.OCCUPY and triggerMode ~= Shared.TRIGGER_MODES.ENTER_OCCUPY then
        triggerMode = Shared.TRIGGER_MODES.ENTER
    end
    normalized.triggerMode = triggerMode

    if spawnMode ~= Shared.SPAWN_MODES.INTERVAL then
        spawnMode = Shared.SPAWN_MODES.ONCE
    end
    normalized.spawnMode = spawnMode

    normalized.keepSpawningWithoutPlayers = zone.keepSpawningWithoutPlayers == true
    normalized.spawnImmediate = zone.spawnImmediate ~= false
    normalized.cooldownSeconds = clampInteger(zone.cooldownSeconds, 0, 86400, 30)
    normalized.spawnCount = clampInteger(zone.spawnCount or zone.waveSize, 1, 500, 8)
    normalized.intervalSeconds = clampInteger(zone.intervalSeconds or zone.waveIntervalSeconds, 1, 3600, 15)
    normalized.outfit = cleanString(zone.outfit, "")
    if normalized.outfit == getText("IGUI_ZSM_None") then
        normalized.outfit = ""
    end
    normalized.health = clampNumber(zone.health, 0.1, 2.0, 1.0)
    normalized.forgeWalkType = clampInteger(zone.forgeWalkType or zone.walktype, 1, 4, Shared.FORGE_DEFAULTS.walktype)
    normalized.forgeSight = clampInteger(zone.forgeSight, 1, 3, Shared.FORGE_DEFAULTS.sight)
    normalized.forgeHearing = clampInteger(zone.forgeHearing, 1, 3, Shared.FORGE_DEFAULTS.hearing)
    normalized.forgeCognition = clampInteger(zone.forgeCognition, 1, 3, Shared.FORGE_DEFAULTS.cognition)
    normalized.forgeMemory = clampInteger(zone.forgeMemory, 1, 4, Shared.FORGE_DEFAULTS.memory)
    normalized.forgeStrength = clampInteger(zone.forgeStrength, 1, 3, Shared.FORGE_DEFAULTS.strength)
    normalized.forgeToughness = clampInteger(zone.forgeToughness, 1, 3, Shared.FORGE_DEFAULTS.toughness)

    normalized.crawler = zone.crawler == true
    normalized.knockedDown = zone.knockedDown == true
    normalized.fakeDead = zone.fakeDead == true
    normalized.fallOnFront = zone.fallOnFront == true

    return normalized
end

function Shared.CreateDefaultZone(player)
    local localPlayer = player or Shared.GetLocalPlayer()
    local x = 0
    local y = 0
    local z = 0

    if localPlayer then
        x = math.floor(localPlayer:getX())
        y = math.floor(localPlayer:getY())
        z = math.floor(localPlayer:getZ())
    end

    return Shared.NormalizeZone({
        id = Shared.GenerateId("zone"),
        name = "New Zone",
        enabled = true,
        shape = "radius",
        z = z,
        centerX = x,
        centerY = y,
        radius = 10,
        x1 = x - 5,
        y1 = y - 5,
        x2 = x + 5,
        y2 = y + 5,
        triggerMode = Shared.TRIGGER_MODES.ENTER,
        spawnMode = Shared.SPAWN_MODES.ONCE,
        keepSpawningWithoutPlayers = true,
        spawnImmediate = true,
        cooldownSeconds = 30,
        spawnCount = 8,
        intervalSeconds = 15,
        outfit = "",
        health = 1.0,
        forgeWalkType = Shared.FORGE_DEFAULTS.walktype,
        forgeSight = Shared.FORGE_DEFAULTS.sight,
        forgeHearing = Shared.FORGE_DEFAULTS.hearing,
        forgeCognition = Shared.FORGE_DEFAULTS.cognition,
        forgeMemory = Shared.FORGE_DEFAULTS.memory,
        forgeStrength = Shared.FORGE_DEFAULTS.strength,
        forgeToughness = Shared.FORGE_DEFAULTS.toughness,
        crawler = false,
        knockedDown = false,
        fakeDead = false,
        fallOnFront = false,
    })
end

function Shared.CreateDefaultQuickSettings(player)
    local localPlayer = player or Shared.GetLocalPlayer()
    local x = 0
    local y = 0
    local z = 0

    if localPlayer then
        x = math.floor(localPlayer:getX())
        y = math.floor(localPlayer:getY())
        z = math.floor(localPlayer:getZ())
    end

    return {
        x = x,
        y = y,
        z = z,
        radius = 8,
        count = 10,
        outfit = "",
        health = 1.0,
        forgeWalkType = Shared.FORGE_DEFAULTS.walktype,
        forgeSight = Shared.FORGE_DEFAULTS.sight,
        forgeHearing = Shared.FORGE_DEFAULTS.hearing,
        forgeCognition = Shared.FORGE_DEFAULTS.cognition,
        forgeMemory = Shared.FORGE_DEFAULTS.memory,
        forgeStrength = Shared.FORGE_DEFAULTS.strength,
        forgeToughness = Shared.FORGE_DEFAULTS.toughness,
        crawler = false,
        knockedDown = false,
        fakeDead = false,
        fallOnFront = false,
    }
end

function Shared.MakeForgeZombieTable(settings, displayName)
    local zombieTable = {
        chance = 0,
        name = cleanString(displayName, "Zombie Spawn"),
        walktype = clampInteger(settings.forgeWalkType, 1, 4, Shared.FORGE_DEFAULTS.walktype),
        sight = clampInteger(settings.forgeSight, 1, 3, Shared.FORGE_DEFAULTS.sight),
        hearing = clampInteger(settings.forgeHearing, 1, 3, Shared.FORGE_DEFAULTS.hearing),
        cognition = clampInteger(settings.forgeCognition, 1, 3, Shared.FORGE_DEFAULTS.cognition),
        memory = clampInteger(settings.forgeMemory, 1, 4, Shared.FORGE_DEFAULTS.memory),
        strength = clampInteger(settings.forgeStrength, 1, 3, Shared.FORGE_DEFAULTS.strength),
        toughness = clampInteger(settings.forgeToughness, 1, 3, Shared.FORGE_DEFAULTS.toughness),
    }

    return zombieTable
end

function Shared.GetZoneCenter(zone)
    if zone.shape == "rect" then
        return math.floor((zone.x1 + zone.x2) / 2), math.floor((zone.y1 + zone.y2) / 2), zone.z
    end

    return zone.centerX, zone.centerY, zone.z
end

function Shared.GetZoneCoordText(zone)
    if zone.shape == "rect" then
        return string.format("[%d] (%d, %d) -> (%d, %d)", zone.z, zone.x1, zone.y1, zone.x2, zone.y2)
    end

    return string.format("[%d] %d, %d r=%d", zone.z, zone.centerX, zone.centerY, zone.radius)
end

function Shared.IsPointInsideZone(zone, x, y, z)
    if not zone then
        return false
    end

    local pointX = math.floor(tonumber(x) or 0)
    local pointY = math.floor(tonumber(y) or 0)
    local pointZ = math.floor(tonumber(z) or 0)

    if pointZ ~= zone.z then
        return false
    end

    if zone.shape == "rect" then
        return pointX >= zone.x1 and pointX <= zone.x2 and pointY >= zone.y1 and pointY <= zone.y2
    end

    local dx = pointX - zone.centerX
    local dy = pointY - zone.centerY
    return (dx * dx) + (dy * dy) <= (zone.radius * zone.radius)
end

function Shared.IsPlayerInsideZone(player, zone)
    if not player or not zone then
        return false
    end

    return Shared.IsPointInsideZone(zone, player:getX(), player:getY(), player:getZ())
end

function Shared.VisitZoneSquares(zone, visitor)
    if zone.shape == "rect" then
        for x = zone.x1, zone.x2 do
            for y = zone.y1, zone.y2 do
                visitor(x, y, zone.z)
            end
        end
        return
    end

    for x = zone.centerX - zone.radius, zone.centerX + zone.radius do
        for y = zone.centerY - zone.radius, zone.centerY + zone.radius do
            local dx = x - zone.centerX
            local dy = y - zone.centerY
            if (dx * dx) + (dy * dy) <= (zone.radius * zone.radius) then
                visitor(x, y, zone.z)
            end
        end
    end
end

function Shared.BuildZoneListLabel(zone, state)
    local status = state and state.active == true and "ACTIVE" or "IDLE"
    return string.format("%s | %s | %s", cleanString(zone.name, "Zone"), Shared.GetZoneCoordText(zone), status)
end

function Shared.ExecuteCommand(command, args)
    local payload = args or {}

    if isClient() and not isServer() then
        sendClientCommand(getPlayer(), ZombieSpawnManager.MODULE, command, payload)
        return true
    end

    local serverModule = require("ZombieSpawnManager/Server")
    serverModule.Server.ServerCommands[command](Shared.GetLocalPlayer(), payload)
    return true
end

return ZombieSpawnManager
