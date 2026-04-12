local ZombieSpawnManager = require("ZombieSpawnManager/Shared")

ZombieSpawnManager.Server = ZombieSpawnManager.Server or {}
ZombieSpawnManager.Server.ServerCommands = ZombieSpawnManager.Server.ServerCommands or {}

local Server = ZombieSpawnManager.Server
local Shared = ZombieSpawnManager.Shared

Server.Runtime = Server.Runtime or {
    zoneZombies = {},
    forgeTypes = {},
    forgeAssignments = {},
    lastProcessMs = 0,
}
Server.Runtime.zoneZombies = Server.Runtime.zoneZombies or {}
Server.Runtime.forgeTypes = Server.Runtime.forgeTypes or {}
Server.Runtime.forgeAssignments = Server.Runtime.forgeAssignments or {}

local function logInfo(message)
    print(string.format("[ZombieSpawnManager] %s", tostring(message)))
end

local function shallowCopy(source)
    local copy = {}
    for key, value in pairs(source or {}) do
        copy[key] = value
    end
    return copy
end

local function findZoneIndex(data, zoneId)
    for index = 1, #data.zones do
        if data.zones[index].id == zoneId then
            return index
        end
    end
    return 0
end

local function getZoneById(data, zoneId)
    local index = findZoneIndex(data, zoneId)
    if index > 0 then
        return data.zones[index], index
    end
    return nil, 0
end

local function ensureZoneState(data, zoneId)
    data.zoneStates[zoneId] = data.zoneStates[zoneId] or Shared.MakeZoneState()
    data.zoneStates[zoneId].insidePlayerIds = data.zoneStates[zoneId].insidePlayerIds or {}
    data.zoneStates[zoneId].activeForgeType = tostring(data.zoneStates[zoneId].activeForgeType or "")
    return data.zoneStates[zoneId]
end

local function countInsidePlayers(state)
    local total = 0
    for _, inside in pairs(state.insidePlayerIds or {}) do
        if inside then
            total = total + 1
        end
    end
    return total
end

local function isZombieAlive(zombie)
    return zombie and zombie:getSquare() and not zombie:isDead() and zombie:getHealth() > 0
end

local function pruneTrackedZombies(zoneId)
    local tracked = Server.Runtime.zoneZombies[zoneId] or {}
    local alive = 0

    for index = #tracked, 1, -1 do
        local zombie = tracked[index]
        if isZombieAlive(zombie) then
            alive = alive + 1
        else
            table.remove(tracked, index)
        end
    end

    Server.Runtime.zoneZombies[zoneId] = tracked
    return alive
end

local function buildPublicState(zone, state)
    return {
        id = zone.id,
        active = state.active == true,
        activationCount = tonumber(state.activationCount) or 0,
        lastTriggerAt = tonumber(state.lastTriggerAt) or 0,
        lastSpawnAt = tonumber(state.lastSpawnAt) or 0,
        activeForgeType = tostring(state.activeForgeType or ""),
        playersInside = countInsidePlayers(state),
        aliveManaged = pruneTrackedZombies(zone.id),
    }
end

local function getZombieOnlineId(zombie)
    local onlineId = tonumber(zombie:getOnlineID()) or -1
    return onlineId
end

local function makeForgeAssignment(zombie, forgeType, batchId)
    local onlineId = getZombieOnlineId(zombie)
    if isServer() and onlineId < 0 then
        return nil
    end

    local now = getTimestamp()
    return {
        assignmentId = Shared.GenerateId("zsmassign"),
        batchId = batchId,
        forgeType = forgeType,
        onlineId = onlineId,
        createdAt = now,
        expiresAt = now + Shared.FORGE_ASSIGNMENT_TTL_SECONDS,
        zombie = zombie,
    }
end

local function copyForgeAssignmentForClient(assignment, includeZombie)
    local copy = {
        assignmentId = tostring(assignment.assignmentId or ""),
        batchId = tostring(assignment.batchId or ""),
        forgeType = tostring(assignment.forgeType or ""),
        onlineId = tonumber(assignment.onlineId) or -1,
        createdAt = tonumber(assignment.createdAt) or 0,
        expiresAt = tonumber(assignment.expiresAt) or 0,
    }

    if includeZombie then
        copy.zombie = assignment.zombie
    end

    return copy
end

local function pruneForgeAssignments(now, removedAssignmentIds)
    local assignments = Server.Runtime.forgeAssignments or {}

    for index = #assignments, 1, -1 do
        local assignment = assignments[index]
        local expired = now >= (tonumber(assignment.expiresAt) or 0)

        if assignment.zombie and isZombieAlive(assignment.zombie) then
            assignment.onlineId = getZombieOnlineId(assignment.zombie)
            assignment.expiresAt = now + Shared.FORGE_ASSIGNMENT_TTL_SECONDS
            if isServer() and assignment.onlineId < 0 then
                if removedAssignmentIds then
                    removedAssignmentIds[#removedAssignmentIds + 1] = tostring(assignment.assignmentId or "")
                end
                table.remove(assignments, index)
            end
        elseif assignment.zombie or expired then
            if removedAssignmentIds then
                removedAssignmentIds[#removedAssignmentIds + 1] = tostring(assignment.assignmentId or "")
            end
            table.remove(assignments, index)
        end
    end

    Server.Runtime.forgeAssignments = assignments
    return assignments
end

local function buildForgeAssignmentsPayload(assignments, includeZombie)
    local payload = {
        forgeTypes = {},
        assignments = {},
    }

    for index = 1, #(assignments or {}) do
        local assignment = assignments[index]
        if assignment then
            payload.assignments[#payload.assignments + 1] = copyForgeAssignmentForClient(assignment, includeZombie)

            local zombieTable = Server.Runtime.forgeTypes[assignment.forgeType]
            if zombieTable then
                payload.forgeTypes[assignment.forgeType] = shallowCopy(zombieTable)
            end
        end
    end

    return payload
end

local function sendForgeAssignmentRemovalsToAll(assignmentIds)
    if not assignmentIds or #assignmentIds == 0 then
        return
    end

    local payload = {
        assignmentIds = assignmentIds,
    }

    if isServer() then
        sendServerCommand(ZombieSpawnManager.MODULE, "ForgeAssignmentRemovals", payload)
    else
        ZombieSpawnManager.Client.ClientCommands.ForgeAssignmentRemovals(payload)
    end
end

local function pruneForgeAssignmentsAndNotify()
    local removedAssignmentIds = {}
    pruneForgeAssignments(getTimestamp(), removedAssignmentIds)
    sendForgeAssignmentRemovalsToAll(removedAssignmentIds)
end

local function sendForgeAssignmentsToAll(assignments)
    if not assignments or #assignments == 0 then
        return
    end

    local payload = buildForgeAssignmentsPayload(assignments, not isServer())
    if isServer() then
        sendServerCommand(ZombieSpawnManager.MODULE, "ForgeAssignments", payload)
    else
        ZombieSpawnManager.Client.ClientCommands.ForgeAssignments(payload)
    end
end

local function buildPayload(data)
    local now = getTimestamp()
    local forgeAssignments = pruneForgeAssignments(now)
    local payload = {
        version = ZombieSpawnManager.VERSION,
        updatedAt = now,
        zones = {},
        states = {},
        forgeTypes = {},
        forgeAssignments = {},
    }

    for index = 1, #data.zones do
        local zone = data.zones[index]
        local state = ensureZoneState(data, zone.id)
        payload.zones[index] = shallowCopy(zone)
        payload.states[index] = buildPublicState(zone, state)
    end

    for forgeType, zombieTable in pairs(Server.Runtime.forgeTypes or {}) do
        payload.forgeTypes[forgeType] = shallowCopy(zombieTable)
    end

    for index = 1, #forgeAssignments do
        payload.forgeAssignments[index] = copyForgeAssignmentForClient(forgeAssignments[index], false)
    end

    return payload
end

local function pushStateToPlayer(player, data)
    pruneForgeAssignmentsAndNotify()
    local payload = buildPayload(data)
    if isServer() then
        sendServerCommand(player, ZombieSpawnManager.MODULE, "SyncState", payload)
    else
        ZombieSpawnManager.Client.ClientCommands.SyncState(payload)
    end
end

local function pushStateToAll(data)
    pruneForgeAssignmentsAndNotify()
    local payload = buildPayload(data)
    if isServer() then
        sendServerCommand(ZombieSpawnManager.MODULE, "SyncState", payload)
    else
        ZombieSpawnManager.Client.ClientCommands.SyncState(payload)
    end
end

local function sendResult(player, message, level)
    local payload = {
        message = tostring(message or ""),
        level = tostring(level or "info"),
    }

    if isServer() then
        sendServerCommand(player, ZombieSpawnManager.MODULE, "CommandResult", payload)
    else
        ZombieSpawnManager.Client.ClientCommands.CommandResult(payload)
    end
end

local function canTrigger(zone, state, now)
    return now >= ((tonumber(state.lastTriggerAt) or 0) + zone.cooldownSeconds)
end

local function pickSpawnSquare(zone)
    if zone.shape == "rect" then
        return ZombRand(zone.x1, zone.x2 + 1), ZombRand(zone.y1, zone.y2 + 1)
    end

    for _ = 1, 16 do
        local x = ZombRand(zone.centerX - zone.radius, zone.centerX + zone.radius + 1)
        local y = ZombRand(zone.centerY - zone.radius, zone.centerY + zone.radius + 1)
        if Shared.IsPointInsideZone(zone, x, y, zone.z) then
            return x, y
        end
    end

    return zone.centerX, zone.centerY
end

local function registerForgeType(forgeType, zombieTable)
    if forgeType == "" then
        return
    end

    Server.Runtime.forgeTypes[forgeType] = shallowCopy(zombieTable)
end

local function spawnConfiguredZombies(settings, trackedZoneId, forgeType)
    local outfit = settings.outfit ~= "" and settings.outfit or nil
    local isCrawler = settings.crawler == true or tonumber(settings.forgeWalkType) == 4
    local x, y = pickSpawnSquare(settings)
    local batchId = Shared.GenerateId("zsmbatch")
    local forgeAssignments = {}
    local zombies = addZombiesInOutfit(
        x,
        y,
        settings.z,
        settings.spawnCount or settings.count or 1,
        outfit,
        nil,
        isCrawler,
        settings.fallOnFront,
        settings.fakeDead,
        settings.knockedDown,
        settings.health)

    local spawned = zombies:size()
    if spawned == 0 then
        return 0
    end

    for index = 0, zombies:size() - 1 do
        local zombie = zombies:get(index)
        if forgeType ~= "" then
            local assignment = makeForgeAssignment(zombie, forgeType, batchId)
            if assignment then
                Server.Runtime.forgeAssignments[#Server.Runtime.forgeAssignments + 1] = assignment
                forgeAssignments[#forgeAssignments + 1] = assignment
            end
        end

        if trackedZoneId then
            Server.Runtime.zoneZombies[trackedZoneId] = Server.Runtime.zoneZombies[trackedZoneId] or {}
            Server.Runtime.zoneZombies[trackedZoneId][#Server.Runtime.zoneZombies[trackedZoneId] + 1] = zombie
        end
    end

    sendForgeAssignmentsToAll(forgeAssignments)
    return spawned
end

local function makeActivationForgeType(zone)
    local forgeType = Shared.GenerateId("zsmforge")
    registerForgeType(forgeType, Shared.MakeForgeZombieTable(zone, zone.name))
    return forgeType
end

local function spawnZonePulse(zone, state)
    local forgeType = makeActivationForgeType(zone)
    state.activeForgeType = forgeType

    local spawned = spawnConfiguredZombies(zone, zone.id, forgeType)
    if spawned > 0 then
        state.lastSpawnAt = getTimestamp()
    end
    return spawned
end

local function activateZone(zone, state)
    local now = getTimestamp()
    state.activationCount = (tonumber(state.activationCount) or 0) + 1
    state.lastTriggerAt = now
    state.activeForgeType = ""
    state.active = zone.spawnMode == Shared.SPAWN_MODES.INTERVAL

    if zone.spawnMode == Shared.SPAWN_MODES.ONCE then
        spawnZonePulse(zone, state)
        state.active = false
    elseif zone.spawnImmediate then
        spawnZonePulse(zone, state)
    else
        state.lastSpawnAt = now
    end
end

local function removeZombiesInZone(zone)
    local removed = 0
    Shared.VisitZoneSquares(zone, function(x, y, z)
        local square = getCell():getGridSquare(x, y, z)
        if square then
            for index = square:getMovingObjects():size(), 1, -1 do
                local zombie = square:getMovingObjects():get(index - 1)
                if instanceof(zombie, "IsoZombie") then
                    zombie:removeFromWorld()
                    zombie:removeFromSquare()
                    removed = removed + 1
                end
            end
        end
    end)
    Server.Runtime.zoneZombies[zone.id] = {}
    return removed
end

local function removeBodiesInZone(zone)
    local removed = 0
    Shared.VisitZoneSquares(zone, function(x, y, z)
        local square = getCell():getGridSquare(x, y, z)
        if square then
            local bodies = {}
            for index = 0, square:getStaticMovingObjects():size() - 1 do
                local body = square:getStaticMovingObjects():get(index)
                if instanceof(body, "IsoDeadBody") then
                    bodies[#bodies + 1] = body
                end
            end

            for index = 1, #bodies do
                square:removeCorpse(bodies[index], false)
                removed = removed + 1
            end
        end
    end)
    return removed
end

local function processZones()
    local nowMs = getTimestampMs()
    if nowMs < (Server.Runtime.lastProcessMs + 1000) then
        return
    end
    Server.Runtime.lastProcessMs = nowMs

    pruneForgeAssignmentsAndNotify()

    local data = Shared.GetModData()
    local onlinePlayers = Shared.GetOnlinePlayers()
    local changed = false

    for index = 1, #data.zones do
        local zone = data.zones[index]
        local state = ensureZoneState(data, zone.id)
        local previousInside = shallowCopy(state.insidePlayerIds)
        local enteredCount = 0
        local insideNow = {}

        for playerIndex = 1, #onlinePlayers do
            local player = onlinePlayers[playerIndex]
            if Shared.IsPlayerInsideZone(player, zone) then
                local playerId = Shared.GetPlayerId(player)
                insideNow[playerId] = true
                if not previousInside[playerId] then
                    enteredCount = enteredCount + 1
                end
            end
        end

        state.insidePlayerIds = insideNow

        local beforeCount = 0
        for _, inside in pairs(previousInside) do
            if inside then
                beforeCount = beforeCount + 1
            end
        end

        local afterCount = countInsidePlayers(state)
        if beforeCount ~= afterCount then
            changed = true
        end

        if not zone.enabled then
            if state.active then
                state.active = false
                changed = true
            end
        else
            local nowSeconds = getTimestamp()
            local hasPlayersInside = afterCount > 0
            local wantsEnterTrigger = zone.triggerMode == Shared.TRIGGER_MODES.ENTER or
                zone.triggerMode == Shared.TRIGGER_MODES.ENTER_OCCUPY
            local wantsOccupyTrigger = zone.triggerMode == Shared.TRIGGER_MODES.OCCUPY or
                zone.triggerMode == Shared.TRIGGER_MODES.ENTER_OCCUPY

            if enteredCount > 0 and wantsEnterTrigger and canTrigger(zone, state, nowSeconds) then
                activateZone(zone, state)
                changed = true
            end

            if hasPlayersInside and wantsOccupyTrigger and (not state.active) and canTrigger(zone, state, nowSeconds) then
                activateZone(zone, state)
                changed = true
            end

            if state.active then
                if zone.spawnMode ~= Shared.SPAWN_MODES.INTERVAL then
                    state.active = false
                    changed = true
                else
                    local canSpawnNow = zone.keepSpawningWithoutPlayers or hasPlayersInside
                    if not canSpawnNow then
                        state.active = false
                        changed = true
                    elseif nowSeconds >= ((tonumber(state.lastSpawnAt) or 0) + zone.intervalSeconds) then
                        local spawned = spawnZonePulse(zone, state)
                        if spawned > 0 then
                            changed = true
                        end
                    end
                end
            end
        end
    end

    if changed then
        pushStateToAll(data)
    end
end

function Server.PushStateToAll()
    pushStateToAll(Shared.GetModData())
end

function Server.PushStateToPlayer(player)
    pushStateToPlayer(player, Shared.GetModData())
end

function Server.ServerCommands.RequestZones(player, _args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    pushStateToPlayer(player, Shared.GetModData())
end

function Server.ServerCommands.SaveZone(player, args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    local data = Shared.GetModData()
    local zone = Shared.NormalizeZone(args.zone or {})
    local existingIndex = findZoneIndex(data, zone.id)

    if existingIndex > 0 then
        data.zones[existingIndex] = zone
    else
        data.zones[#data.zones + 1] = zone
    end

    ensureZoneState(data, zone.id)
    pushStateToAll(data)
    sendResult(player, string.format("Saved zone '%s'.", zone.name), "info")
end

function Server.ServerCommands.DeleteZone(player, args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    local data = Shared.GetModData()
    local zoneId = tostring(args.id or "")
    local zone, index = getZoneById(data, zoneId)
    if not zone or index <= 0 then
        sendResult(player, "Choose a saved zone first.", "error")
        return
    end

    table.remove(data.zones, index)
    data.zoneStates[zoneId] = nil
    Server.Runtime.zoneZombies[zoneId] = nil
    pushStateToAll(data)
    sendResult(player, string.format("Deleted zone '%s'.", zone.name), "info")
end

function Server.ServerCommands.TriggerZone(player, args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    local data = Shared.GetModData()
    local zoneId = tostring(args.id or "")
    local zone = getZoneById(data, zoneId)
    if not zone then
        sendResult(player, "Choose a saved zone first.", "error")
        return
    end

    local state = ensureZoneState(data, zone.id)
    activateZone(zone, state)
    pushStateToAll(data)
    sendResult(player, string.format("Triggered zone '%s'.", zone.name), "info")
end

function Server.ServerCommands.RemoveZoneZombies(player, args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    local data = Shared.GetModData()
    local zoneId = tostring(args.id or "")
    local zone = getZoneById(data, zoneId)
    if not zone then
        sendResult(player, "Choose a saved zone first.", "error")
        return
    end

    local removed = removeZombiesInZone(zone)
    pushStateToAll(data)
    sendResult(player, string.format("Removed %d zombies from '%s'.", removed, zone.name), "info")
end

function Server.ServerCommands.RemoveZoneBodies(player, args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    local zoneId = tostring(args.id or "")
    local zone = getZoneById(Shared.GetModData(), zoneId)
    if not zone then
        sendResult(player, "Choose a saved zone first.", "error")
        return
    end

    local removed = removeBodiesInZone(zone)
    sendResult(player, string.format("Removed %d bodies from '%s'.", removed, zone.name), "info")
end

function Server.ServerCommands.QuickSpawn(player, args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    local quickZone = Shared.NormalizeZone({
        id = Shared.GenerateId("quick"),
        name = "Quick Spawn",
        shape = "radius",
        z = args.z,
        centerX = args.x,
        centerY = args.y,
        radius = args.radius,
        triggerMode = Shared.TRIGGER_MODES.ENTER,
        spawnMode = Shared.SPAWN_MODES.ONCE,
        keepSpawningWithoutPlayers = true,
        spawnImmediate = true,
        cooldownSeconds = 0,
        spawnCount = args.count,
        intervalSeconds = 1,
        outfit = args.outfit,
        health = args.health,
        forgeWalkType = args.forgeWalkType,
        forgeSight = args.forgeSight,
        forgeHearing = args.forgeHearing,
        forgeCognition = args.forgeCognition,
        forgeMemory = args.forgeMemory,
        forgeStrength = args.forgeStrength,
        forgeToughness = args.forgeToughness,
        crawler = args.crawler,
        knockedDown = args.knockedDown,
        fakeDead = args.fakeDead,
        fallOnFront = args.fallOnFront,
    })

    local forgeType = Shared.GenerateId("zsmforge_quick")
    registerForgeType(forgeType, Shared.MakeForgeZombieTable(quickZone, quickZone.name))
    local spawned = spawnConfiguredZombies(quickZone, nil, forgeType)
    pushStateToAll(Shared.GetModData())
    sendResult(player, string.format("Spawned %d zombies at %d, %d, %d.", spawned, quickZone.centerX, quickZone.centerY,
        quickZone.z), "info")
end

function Server.ServerCommands.RemoveQuickZombies(player, args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    local zone = Shared.NormalizeZone({
        id = "quick",
        name = "Quick Spawn",
        shape = "radius",
        z = args.z,
        centerX = args.x,
        centerY = args.y,
        radius = args.radius,
    })

    local removed = removeZombiesInZone(zone)
    sendResult(player, string.format("Removed %d zombies from the quick spawn area.", removed), "info")
end

function Server.ServerCommands.RemoveQuickBodies(player, args)
    if not Shared.CanManage(player) then
        sendResult(player, "Zombie Spawn Manager is admin-only in multiplayer.", "error")
        return
    end

    local zone = Shared.NormalizeZone({
        id = "quick",
        name = "Quick Spawn",
        shape = "radius",
        z = args.z,
        centerX = args.x,
        centerY = args.y,
        radius = args.radius,
    })

    local removed = removeBodiesInZone(zone)
    sendResult(player, string.format("Removed %d bodies from the quick spawn area.", removed), "info")
end

function Server.onClientCommand(module, command, player, args)
    if module ~= ZombieSpawnManager.MODULE then
        return
    end

    local handler = Server.ServerCommands[command]
    if handler then
        handler(player, args or {})
    end
end

Events.OnClientCommand.Add(Server.onClientCommand)
Events.OnTick.Add(processZones)

logInfo("Server runtime loaded")

return ZombieSpawnManager
