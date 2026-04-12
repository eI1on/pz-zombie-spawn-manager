require "ISUI/AdminPanel/ISAdminPanelUI"
require "DebugUIs/DebugMenu/ISDebugMenu"

local ZombieSpawnManager = require("ZombieSpawnManager/Shared")
local ZomboidForge = require("ZomboidForge_module")
require "ZomboidForge_tools"
require "ZomboidForge_stats"
local ZSMPanel = require("ZombieSpawnManager/ZSMPanel")

ZombieSpawnManager.Client = ZombieSpawnManager.Client or {}
ZombieSpawnManager.Client.ClientCommands = ZombieSpawnManager.Client.ClientCommands or {}

local Client = ZombieSpawnManager.Client
local Shared = ZombieSpawnManager.Shared

Client.ForgeTypes = Client.ForgeTypes or {}
Client.ForgeAssignments = Client.ForgeAssignments or {}
Client.ForgeAssignmentsByAssignmentId = Client.ForgeAssignmentsByAssignmentId or {}
Client.ForgeAssignmentsByOnlineId = Client.ForgeAssignmentsByOnlineId or {}
Client.ForgeAssignmentsByTrueId = Client.ForgeAssignmentsByTrueId or {}
Client.ForgeAssignmentsByZombie = Client.ForgeAssignmentsByZombie or {}

local function shallowCopy(source)
    local copy = {}
    for key, value in pairs(source or {}) do
        copy[key] = value
    end
    return copy
end

local function registerForgeType(forgeType, zombieTable)
    if forgeType == "" then
        return
    end

    local copy = shallowCopy(zombieTable)
    Client.ForgeTypes[forgeType] = copy
    ZomboidForge.ZTypes[forgeType] = copy
end

local function syncForgeTypes(forgeTypes)
    for forgeType, zombieTable in pairs(forgeTypes or {}) do
        registerForgeType(forgeType, zombieTable)
    end
end

local function isZombieAlive(zombie)
    return zombie and zombie:getSquare() and not zombie:isDead() and zombie:getHealth() > 0
end

local function getZombieOnlineId(zombie)
    return tonumber(zombie:getOnlineID()) or -1
end

local function clearForgeTrueId(assignment)
    local trueID = assignment.trueID
    if not trueID then
        return
    end

    if Client.ForgeAssignmentsByTrueId[trueID] == assignment then
        Client.ForgeAssignmentsByTrueId[trueID] = nil
    end

    local forgeData = ZomboidForge.NonPersistentZData[trueID]
    if forgeData and forgeData.ZType == assignment.forgeType then
        forgeData.ZType = nil
    end
    if forgeData and forgeData[ZombieSpawnManager.MODULE] then
        forgeData[ZombieSpawnManager.MODULE] = nil
    end

    assignment.trueID = nil
end

local function clearForgeAssignment(assignment)
    if not assignment then
        return
    end

    assignment.active = false
    clearForgeTrueId(assignment)

    local assignmentId = tostring(assignment.assignmentId or "")
    if assignmentId ~= "" and Client.ForgeAssignmentsByAssignmentId[assignmentId] == assignment then
        Client.ForgeAssignmentsByAssignmentId[assignmentId] = nil
    end

    local onlineId = tonumber(assignment.onlineId) or -1
    if onlineId >= 0 and Client.ForgeAssignmentsByOnlineId[onlineId] == assignment then
        Client.ForgeAssignmentsByOnlineId[onlineId] = nil
    end

    if assignment.zombie and Client.ForgeAssignmentsByZombie[assignment.zombie] == assignment then
        Client.ForgeAssignmentsByZombie[assignment.zombie] = nil
    end
end

local function zombieMatchesAssignment(zombie, assignment, now)
    if not assignment or assignment.active == false or not isZombieAlive(zombie) then
        return false
    end

    if now >= (tonumber(assignment.expiresAt) or 0) and not assignment.applied then
        return false
    end

    local onlineId = tonumber(assignment.onlineId) or -1
    if onlineId >= 0 and getZombieOnlineId(zombie) ~= onlineId then
        return false
    end

    if onlineId < 0 and assignment.zombie and assignment.zombie ~= zombie then
        return false
    end

    if onlineId < 0 and not assignment.zombie then
        return false
    end

    return true
end

local function applyForgeAssignmentToZombie(zombie, assignment, forceUpdate)
    local now = getTimestamp()
    if not zombieMatchesAssignment(zombie, assignment, now) then
        return false
    end

    local zombieTable = Client.ForgeTypes[assignment.forgeType]
    if not zombieTable then
        return false
    end

    ZomboidForge.ZTypes[assignment.forgeType] = zombieTable

    local trueID = ZomboidForge.pID(zombie)
    if assignment.trueID and assignment.trueID ~= trueID then
        clearForgeAssignment(assignment)
        return false
    end

    local forgeData = ZomboidForge.NonPersistentZData[trueID]
    if not forgeData or forgeData.ZType ~= assignment.forgeType then
        ZomboidForge.SetZType(trueID, assignment.forgeType)
        forceUpdate = true
    end

    local zsmForgeData = ZomboidForge.GetNonPersistentZData(trueID, ZombieSpawnManager.MODULE)
    if tostring(zsmForgeData.assignmentId or "") ~= assignment.assignmentId then
        zsmForgeData.assignmentId = assignment.assignmentId
        zsmForgeData.forgeType = assignment.forgeType
        forceUpdate = true
    end

    if not assignment.applied or forceUpdate then
        ZomboidForge.UpdateZombieStats(zombie, assignment.forgeType, zombieTable, true)
    end

    assignment.trueID = trueID
    assignment.applied = true
    assignment.lastSeenAt = now
    Client.ForgeAssignmentsByTrueId[trueID] = assignment
    return true
end

local function registerForgeAssignment(source)
    if not source then
        return
    end

    local forgeType = tostring(source.forgeType or "")
    if forgeType == "" then
        return
    end

    local zombieTable = source.zombieTable or Client.ForgeTypes[forgeType]
    if not zombieTable then
        return
    end

    registerForgeType(forgeType, zombieTable)

    local assignmentId = tostring(source.assignmentId or Shared.GenerateId("zsmassign_client"))
    local onlineId = tonumber(source.onlineId) or -1
    local existing = Client.ForgeAssignmentsByAssignmentId[assignmentId]
    if existing then
        local oldOnlineId = tonumber(existing.onlineId) or -1
        if oldOnlineId >= 0 and oldOnlineId ~= onlineId and Client.ForgeAssignmentsByOnlineId[oldOnlineId] == existing then
            Client.ForgeAssignmentsByOnlineId[oldOnlineId] = nil
        end

        existing.forgeType = forgeType
        existing.onlineId = onlineId
        existing.createdAt = tonumber(source.createdAt) or existing.createdAt
        existing.expiresAt = tonumber(source.expiresAt) or existing.expiresAt
        existing.active = true

        if source.zombie then
            existing.zombie = source.zombie
            Client.ForgeAssignmentsByZombie[source.zombie] = existing
        end
        if onlineId >= 0 then
            Client.ForgeAssignmentsByOnlineId[onlineId] = existing
        end
        if existing.zombie then
            applyForgeAssignmentToZombie(existing.zombie, existing, false)
        end
        return
    end

    if onlineId >= 0 and Client.ForgeAssignmentsByOnlineId[onlineId] then
        clearForgeAssignment(Client.ForgeAssignmentsByOnlineId[onlineId])
    end

    local now = getTimestamp()
    local assignment = {
        assignmentId = assignmentId,
        batchId = tostring(source.batchId or ""),
        forgeType = forgeType,
        onlineId = onlineId,
        createdAt = tonumber(source.createdAt) or now,
        expiresAt = tonumber(source.expiresAt) or (now + Shared.FORGE_ASSIGNMENT_TTL_SECONDS),
        zombie = source.zombie,
        active = true,
        applied = false,
        lastSeenAt = 0,
    }

    Client.ForgeAssignments[#Client.ForgeAssignments + 1] = assignment
    if assignment.assignmentId ~= "" then
        Client.ForgeAssignmentsByAssignmentId[assignment.assignmentId] = assignment
    end
    if onlineId >= 0 then
        Client.ForgeAssignmentsByOnlineId[onlineId] = assignment
    end
    if assignment.zombie then
        Client.ForgeAssignmentsByZombie[assignment.zombie] = assignment
        applyForgeAssignmentToZombie(assignment.zombie, assignment, true)
    end
end

local function removeInactiveForgeAssignments()
    local activeAssignments = {}
    for index = 1, #Client.ForgeAssignments do
        local assignment = Client.ForgeAssignments[index]
        if assignment and assignment.active ~= false then
            activeAssignments[#activeAssignments + 1] = assignment
        end
    end

    Client.ForgeAssignments = activeAssignments
end

local function syncForgeAssignments(assignments, replaceExisting)
    local seenAssignmentIds = {}
    for index = 1, #(assignments or {}) do
        local incoming = assignments[index]
        if incoming then
            local assignmentId = tostring(incoming.assignmentId or "")
            if assignmentId ~= "" then
                seenAssignmentIds[assignmentId] = true
            end
            registerForgeAssignment(incoming)
        end
    end

    if replaceExisting then
        for index = 1, #Client.ForgeAssignments do
            local assignment = Client.ForgeAssignments[index]
            local assignmentId = tostring((assignment or {}).assignmentId or "")
            if assignmentId ~= "" and not seenAssignmentIds[assignmentId] then
                clearForgeAssignment(assignment)
            end
        end
        removeInactiveForgeAssignments()
    end
end

local function removeForgeAssignmentsByIds(assignmentIds)
    for index = 1, #(assignmentIds or {}) do
        local assignmentId = tostring(assignmentIds[index] or "")
        if assignmentId ~= "" then
            clearForgeAssignment(Client.ForgeAssignmentsByAssignmentId[assignmentId])
        end
    end

    removeInactiveForgeAssignments()
end

local function applyAssignmentForZombie(zombie, forceUpdate)
    if not isZombieAlive(zombie) then
        return false
    end

    local assignment = Client.ForgeAssignmentsByZombie[zombie]
    if assignment and applyForgeAssignmentToZombie(zombie, assignment, forceUpdate) then
        return true
    end

    local onlineId = getZombieOnlineId(zombie)
    if onlineId >= 0 then
        assignment = Client.ForgeAssignmentsByOnlineId[onlineId]
        if assignment then
            return applyForgeAssignmentToZombie(zombie, assignment, forceUpdate)
        end
    end

    return false
end

function Client.onZombieUpdate(zombie)
    applyAssignmentForZombie(zombie, false)
end

function Client.onZombieDead(zombie)
    local assignment = Client.ForgeAssignmentsByZombie[zombie]
    if not assignment then
        local onlineId = getZombieOnlineId(zombie)
        if onlineId >= 0 then
            assignment = Client.ForgeAssignmentsByOnlineId[onlineId]
        end
    end

    if assignment then
        clearForgeAssignment(assignment)
    end
end

function Client.processForgeAssignments(tick)
    if tick and tick % 20 ~= 0 then
        return
    end

    local now = getTimestamp()
    local player = Shared.GetLocalPlayer()
    if player then
        local zombieList = player:getCell():getZombieList()
        if zombieList then
            for index = 0, zombieList:size() - 1 do
                applyAssignmentForZombie(zombieList:get(index), false)
            end
        end
    end

    local activeAssignments = {}
    for index = 1, #Client.ForgeAssignments do
        local assignment = Client.ForgeAssignments[index]
        if assignment and assignment.active ~= false then
            if assignment.zombie then
                applyForgeAssignmentToZombie(assignment.zombie, assignment, false)
            end

            local expired = now >= (tonumber(assignment.expiresAt) or 0)
            if expired and not assignment.applied then
                clearForgeAssignment(assignment)
            else
                activeAssignments[#activeAssignments + 1] = assignment
            end
        end
    end

    Client.ForgeAssignments = activeAssignments
end

local function canOpenPanel()
    return Shared.CanManage(nil)
end

function Client.ClientCommands.SyncState(args)
    ZombieSpawnManager.ClientState = args or {
        zones = {},
        states = {},
        forgeTypes = {},
        forgeAssignments = {},
    }
    syncForgeTypes(ZombieSpawnManager.ClientState.forgeTypes)
    syncForgeAssignments(ZombieSpawnManager.ClientState.forgeAssignments, true)

    if ZSMPanel.instance then
        ZSMPanel.instance:onSyncState(ZombieSpawnManager.ClientState)
    end
end

function Client.ClientCommands.ForgeAssignments(args)
    local payload = args or {}
    syncForgeTypes(payload.forgeTypes)
    syncForgeAssignments(payload.assignments, false)
end

function Client.ClientCommands.ForgeAssignmentRemovals(args)
    removeForgeAssignmentsByIds((args or {}).assignmentIds)
end

function Client.ClientCommands.CommandResult(args)
    if ZSMPanel.instance then
        ZSMPanel.instance:setStatus(args.message or "", args.level or "info")
    end
end

function Client.onServerCommand(module, command, args)
    if module ~= ZombieSpawnManager.MODULE then
        return
    end

    local handler = Client.ClientCommands[command]
    if handler then
        handler(args or {})
    end
end

Events.OnServerCommand.Add(Client.onServerCommand)
Events.OnZombieUpdate.Add(Client.onZombieUpdate)
Events.OnZombieDead.Add(Client.onZombieDead)
Events.OnTick.Add(Client.processForgeAssignments)

local MenuDock = require("ElyonLib/UI/MenuDock/MenuDock")

MenuDock.registerButton({
    id = "zombie_spawn_manager",
    title = getText("IGUI_ZombieSpawnManager"),
    icon = "media/ui/ui_icon_zombie_spawn_manager.png",
    minimumAccessLevel = "Admin",
    allowSinglePlayer = true,
    onClick = function(playerNum, entry)
        if canOpenPanel() then
            ZSMPanel.openPanel()
        end
    end,
})

return ZombieSpawnManager
