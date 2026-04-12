require "ISUI/ISCollapsableWindow"
require "ISUI/ISButton"
require "ISUI/ISScrollingListBox"
require "ISUI/ISTextEntryBox"
require "ISUI/ISComboBox"
require "ISUI/ISTickBox"
require "ISUI/ISLabel"
require "ISUI/ISSelectCursor"

local ZombieSpawnManager = require("ZombieSpawnManager/Shared")

local ZSMPanel = ISCollapsableWindow:derive("ZSMPanel")
ZSMPanel.instance = nil

local Shared = ZombieSpawnManager.Shared
local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small)

local C = {
    DEFAULT_W = 950,
    DEFAULT_H = 700,
    MIN_W = 950,
    MIN_H = 700,
    QUICK_MIN_W = 700,
    QUICK_MIN_H = 540,
    PAD = 12,
    GAP = 10,
    ROW = 24,
    BUTTON_H = 24,
    STATUS_H = 30,
    STATUS_DURATION = 5000,
    SECTION_HEADER = 24,
    LIST_MIN_W = 300,
    COLORS = {
        BORDER = { r = 0.4, g = 0.4, b = 0.4, a = 1 },
        BACKGROUND = { r = 0.1, g = 0.1, b = 0.1, a = 0.8 },
        SECTION = { r = 0.1, g = 0.1, b = 0.1, a = 0.74 },
        SECTIONALT = { r = 0.1, g = 0.1, b = 0.1, a = 0.74 },
        FIELD = { r = 0.15, g = 0.15, b = 0.15, a = 0.82 },
        SECTION_LINE = { r = 1.0, g = 1.0, b = 1.0, a = 0.95 },
        TITLE = { r = 1.0, g = 1.0, b = 1.0, a = 1.0 },
        MUTED = { r = 0.78, g = 0.78, b = 0.78, a = 1.0 },
        POSITIVE = { r = 0.62, g = 0.88, b = 0.60, a = 1.0 },
        INFO = { r = 0.9, g = 0.9, b = 0.9, a = 1.0 },
        WARNING = { r = 0.95, g = 0.76, b = 0.33, a = 1.0 },
        ERROR = { r = 0.96, g = 0.44, b = 0.44, a = 1.0 },
        BUTTON = { r = 0.2, g = 0.2, b = 0.2, a = 0.8 },
        BUTTON_HOVER = { r = 0.3, g = 0.3, b = 0.3, a = 0.8 },
        BUTTON_PRIMARY = { r = 0.3, g = 0.5, b = 0.7, a = 0.8 },
        BUTTON_PRIMARY_HOVER = { r = 0.38, g = 0.58, b = 0.78, a = 0.8 },
        BUTTON_DANGER = { r = 0.8, g = 0.2, b = 0.2, a = 0.8 },
        BUTTON_DANGER_HOVER = { r = 0.9, g = 0.3, b = 0.3, a = 0.8 },
        LIST_ALT = { r = 0.15, g = 0.15, b = 0.15, a = 0.75 },
        LIST_SELECTED = { r = 0.3, g = 0.5, b = 0.7, a = 0.9 },
    },
}

local function copyColor(color)
    return {
        r = color.r,
        g = color.g,
        b = color.b,
        a = color.a,
    }
end

local function measureText(font, text)
    return getTextManager():MeasureStringX(font, tostring(text or ""))
end

local function trimTextToWidth(font, text, maxWidth)
    local input = tostring(text or ""):gsub("[%c]+", " ")
    if input == "" then
        return ""
    end

    if measureText(font, input) <= maxWidth then
        return input
    end

    local ellipsis = "..."
    local trimmed = input
    while #trimmed > 0 and measureText(font, trimmed .. ellipsis) > maxWidth do
        trimmed = trimmed:sub(1, #trimmed - 1)
    end
    return trimmed .. ellipsis
end

local function textMatchesFilter(text, filterText)
    local filter = tostring(filterText or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if filter == "" then
        return true
    end

    return tostring(text or ""):lower():find(filter, 1, true) ~= nil
end

local function collectOutfits()
    local seen = {}
    local list = {}
    local males = getAllOutfits(false)
    local females = getAllOutfits(true)

    for index = 0, males:size() - 1 do
        local outfit = tostring(males:get(index))
        if not seen[outfit] then
            seen[outfit] = true
            list[#list + 1] = outfit
        end
    end

    for index = 0, females:size() - 1 do
        local outfit = tostring(females:get(index))
        if not seen[outfit] then
            seen[outfit] = true
            list[#list + 1] = outfit
        end
    end

    table.sort(list, function(a, b)
        return tostring(a):lower() < tostring(b):lower()
    end)

    return list
end

local function setButtonStyle(button, variant)
    local background = C.COLORS.BUTTON
    local hover = C.COLORS.BUTTON_HOVER

    if variant == "primary" then
        background = C.COLORS.BUTTON_PRIMARY
        hover = C.COLORS.BUTTON_PRIMARY_HOVER
    elseif variant == "danger" then
        background = C.COLORS.BUTTON_DANGER
        hover = C.COLORS.BUTTON_DANGER_HOVER
    end

    button.borderColor = copyColor(C.COLORS.BORDER)
    button.backgroundColor = copyColor(background)
    button.backgroundColorMouseOver = copyColor(hover)
    button.textColor = copyColor(C.COLORS.TITLE)
end

local function setEntryStyle(entry)
    entry.backgroundColor = copyColor(C.COLORS.FIELD)
    entry.borderColor = copyColor(C.COLORS.BORDER)
end

local function setComboStyle(combo)
    combo.backgroundColor = copyColor(C.COLORS.FIELD)
    combo.backgroundColorMouseOver = copyColor(C.COLORS.BUTTON_PRIMARY)
    combo.borderColor = copyColor(C.COLORS.BORDER)
    combo.textColor = copyColor(C.COLORS.TITLE)
end

local function setListStyle(list)
    list.backgroundColor = copyColor(C.COLORS.FIELD)
    list.borderColor = copyColor(C.COLORS.BORDER)
    list.drawBorder = false
    if list.vscroll then
        list.vscroll.backgroundColor = copyColor(C.COLORS.FIELD)
        list.vscroll.borderColor = copyColor(C.COLORS.BORDER)
    end
end

local function createFieldLabel(panel, text, color)
    local labelColor = color or C.COLORS.MUTED
    local label = ISLabel:new(0, 0, FONT_HGT_SMALL, tostring(text or ""), labelColor.r, labelColor.g, labelColor.b,
        labelColor.a, UIFont.Small, true)
    label:initialise()
    label:instantiate()
    panel:addChild(label)
    return label
end

local function setControlTooltip(control, text)
    control.tooltip = tostring(text or "")
end

local function setTooltips(text, controls)
    for index = 1, #controls do
        controls[index].tooltip = tostring(text or "")
    end
end

local function setControlVisible(control, visible)
    control:setVisible(visible)
    if control.setEnable then
        control:setEnable(visible)
    elseif control.setEnabled then
        control:setEnabled(visible)
    end
end

local function setComboSelectedByData(combo, value)
    for index = 1, #combo.options do
        if tostring(combo.options[index].data or "") == tostring(value or "") then
            combo.selected = index
            return
        end
    end
    combo.selected = 1
end

local function getComboData(combo)
    return combo.options[combo.selected].data
end

local function addForgeThreeOptionCombo(combo, option1, option2, option3)
    combo:addOptionWithData(option1[1], option1[2])
    combo:addOptionWithData(option2[1], option2[2])
    combo:addOptionWithData(option3[1], option3[2])
    combo.selected = 2
end

local function addForgeFourOptionCombo(combo, option1, option2, option3, option4, defaultIndex)
    combo:addOptionWithData(option1[1], option1[2])
    combo:addOptionWithData(option2[1], option2[2])
    combo:addOptionWithData(option3[1], option3[2])
    combo:addOptionWithData(option4[1], option4[2])
    combo.selected = defaultIndex or 1
end

local function addForgeMemoryCombo(combo, option1, option2, option3, option4)
    addForgeFourOptionCombo(combo, option1, option2, option3, option4, 2)
end

local function formatTimeStamp(timestamp)
    local value = tonumber(timestamp) or 0
    if value <= 0 then
        return getText("IGUI_ZSM_Never")
    end
    return os.date("%H:%M:%S", value)
end

local function makeRect(x, y, width, height)
    return {
        x = x,
        y = y,
        width = width,
        height = height,
    }
end

local function measureTickBoxHeight(tickBox)
    if not tickBox then
        return C.ROW
    end

    local optionCount = #tickBox.options
    local itemHgt = tonumber(tickBox.itemHgt) or C.ROW
    local totalHgt = optionCount * itemHgt
    if totalHgt < tickBox:getHeight() then
        totalHgt = tickBox:getHeight()
    end
    return totalHgt
end

local function drawSection(panel, rect, title, accentColor, backgroundColor)
    panel:drawRect(rect.x, rect.y, rect.width, rect.height, backgroundColor.a, backgroundColor.r, backgroundColor.g,
        backgroundColor.b)
    panel:drawRectBorder(rect.x, rect.y, rect.width, rect.height, 1, C.COLORS.BORDER.r, C.COLORS.BORDER.g,
        C.COLORS.BORDER.b)
    panel:drawRect(rect.x + 1, rect.y + 1, math.max(0, rect.width - 2), 2, accentColor.a, accentColor.r, accentColor.g,
        accentColor.b)
    panel:drawText(title, rect.x + 8, rect.y + 6, accentColor.r, accentColor.g, accentColor.b, 1, UIFont.Small)
end

function ZSMPanel:new(x, y, width, height, playerObj)
    local o = ISCollapsableWindow.new(self, x, y, width, height)
    setmetatable(o, self)
    self.__index = self

    o.playerObj = playerObj or Shared.GetLocalPlayer()
    o.backgroundColor = C.COLORS.BACKGROUND
    o.borderColor = C.COLORS.BORDER
    o.title = getText("IGUI_ZombieSpawnManager")
    o.minimumWidth = C.MIN_W
    o.minimumHeight = C.MIN_H
    o.currentView = "zones"
    o.payload = {
        zones = {},
        states = {},
    }
    o.statesById = {}
    o.selectedZoneId = nil
    o.layoutDirty = true
    o.lastWidth = 0
    o.lastHeight = 0
    o.lastCollapsed = false
    o.statusMessage = ""
    o.statusLevel = "info"
    o.statusExpireAt = 0
    o.previewMarkers = {}
    o.allOutfits = collectOutfits()
    o.quickSettings = ZombieSpawnManager.ClientQuickSettings or Shared.CreateDefaultQuickSettings(o.playerObj)
    o.zoneListRect = makeRect(0, 0, 0, 0)
    o.detailRect = makeRect(0, 0, 0, 0)
    o.generalRect = makeRect(0, 0, 0, 0)
    o.coordsRect = makeRect(0, 0, 0, 0)
    o.triggerRect = makeRect(0, 0, 0, 0)
    o.spawnRect = makeRect(0, 0, 0, 0)
    o.runtimeRect = makeRect(0, 0, 0, 0)
    o.actionsRect = makeRect(0, 0, 0, 0)
    o.quickRect = makeRect(0, 0, 0, 0)
    o.quickSpawnRect = makeRect(0, 0, 0, 0)
    o.quickActionsRect = makeRect(0, 0, 0, 0)
    o.statusRect = makeRect(0, 0, 0, 0)
    o.moveWithMouse = true
    return o
end

function ZSMPanel:initialise()
    ISCollapsableWindow.initialise(self)
end

function ZSMPanel:markLayoutDirty()
    self.layoutDirty = true
end

function ZSMPanel:getQuickSpawnMinimumHeight()
    local labelOffset = FONT_HGT_SMALL + 4
    local quickFieldStep = labelOffset + C.ROW + 4
    local innerPad = 14
    local tickGap = 10
    local quickTickHeight = measureTickBoxHeight(self.quickFlagsTick)
    local leftContentH = quickFieldStep * 3 + tickGap + quickTickHeight
    local rightContentH = quickFieldStep * 3 + labelOffset + C.ROW
    return C.SECTION_HEADER + innerPad * 2 + math.max(leftContentH, rightContentH)
end

function ZSMPanel:getQuickMinimumHeight()
    local contentTop = 34
    local bodyTop = contentTop + C.BUTTON_H + C.GAP
    local quickInfoH = 104
    local quickActionsH = C.SECTION_HEADER + 8 + C.BUTTON_H + 8
    local statusReserveH = C.STATUS_H + C.PAD + C.GAP
    return math.max(C.QUICK_MIN_H,
        bodyTop + quickInfoH + C.GAP + self:getQuickSpawnMinimumHeight() + C.GAP + quickActionsH + statusReserveH)
end

function ZSMPanel:applyViewMinimums()
    local minW = C.MIN_W
    local minH = C.MIN_H

    if self.currentView ~= "zones" then
        minW = C.QUICK_MIN_W
        minH = self:getQuickMinimumHeight()
    end

    self.minimumWidth = minW
    self.minimumHeight = minH

    if self.width < minW then
        self:setWidth(minW)
    end

    if self.height < minH then
        self:setHeight(minH)
    end
end

function ZSMPanel:createButton(title, internal)
    local button = ISButton:new(0, 0, 80, C.BUTTON_H, title, self, ZSMPanel.onClick)
    button.internal = internal
    button:initialise()
    button:instantiate()
    setButtonStyle(button)
    self:addChild(button)
    return button
end

function ZSMPanel:createEntry(onlyNumbers)
    local entry = ISTextEntryBox:new("", 0, 0, 80, C.ROW)
    entry:initialise()
    entry:instantiate()
    if onlyNumbers then
        entry:setOnlyNumbers(true)
    end
    setEntryStyle(entry)
    self:addChild(entry)
    return entry
end

function ZSMPanel:createCombo()
    local combo = ISComboBox:new(0, 0, 120, C.ROW)
    combo:initialise()
    combo:instantiate()
    setComboStyle(combo)
    self:addChild(combo)
    return combo
end

function ZSMPanel:createList()
    local list = ISScrollingListBox:new(0, 0, 200, 200)
    list:initialise()
    list:instantiate()
    list.itemheight = 36
    list.font = UIFont.Small
    list.doDrawItem = ZSMPanel.drawZoneItem
    list.onMouseDown = ZSMPanel.onZoneListMouseDown
    list.parentPanel = self
    setListStyle(list)
    self:addChild(list)
    return list
end

function ZSMPanel:populateOutfitCombo(combo, filterText, selectedValue)
    combo:clear()
    combo:addOptionWithData(getText("IGUI_ZSM_None"), "")

    for index = 1, #self.allOutfits do
        local outfit = self.allOutfits[index]
        if textMatchesFilter(outfit, filterText) then
            combo:addOptionWithData(outfit, outfit)
        end
    end

    setComboSelectedByData(combo, selectedValue or "")
end

function ZSMPanel:refreshZoneOutfitCombo(selectedValue)
    self:populateOutfitCombo(self.zoneOutfitCombo, self.zoneOutfitFilterEntry:getInternalText(), selectedValue or "")
end

function ZSMPanel:refreshQuickOutfitCombo(selectedValue)
    self:populateOutfitCombo(self.quickOutfitCombo, self.quickOutfitFilterEntry:getInternalText(), selectedValue or "")
end

function ZSMPanel:applyTooltips()
    setControlTooltip(self.viewZonesBtn, getText("IGUI_ZSM_Tip_ViewZones"))
    setControlTooltip(self.viewQuickBtn, getText("IGUI_ZSM_Tip_ViewQuick"))
    setControlTooltip(self.refreshBtn, getText("IGUI_ZSM_Tip_Refresh"))

    setTooltips(getText("IGUI_ZSM_Tip_ZoneName"), {
        self.zoneNameLabel,
        self.zoneNameEntry,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Enabled"), {
        self.zoneEnabledTick,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Shape"), {
        self.zoneShapeLabel,
        self.zoneShapeCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Center"), {
        self.zoneCenterValue,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Corner1"), {
        self.zoneCorner1Value,
        self.pickCorner1Btn,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Corner2"), {
        self.zoneCorner2Value,
        self.pickCorner2Btn,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Radius"), {
        self.zoneRadiusLabel,
        self.zoneRadiusEntry,
    })
    setControlTooltip(self.pickCenterBtn, getText("IGUI_ZSM_Tip_PickCenter"))
    setControlTooltip(self.usePlayerZoneBtn, getText("IGUI_ZSM_Tip_UsePlayerPos"))

    setTooltips(getText("IGUI_ZSM_Tip_TriggerMode"), {
        self.zoneTriggerModeLabel,
        self.zoneTriggerModeCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_SpawnMode"), {
        self.zoneRetriggerLabel,
        self.zoneRetriggerCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Cooldown"), {
        self.zoneCooldownLabel,
        self.zoneCooldownEntry,
    })
    setTooltips(getText("IGUI_ZSM_Tip_KeepSpawning"), {
        self.zoneKeepTick,
    })
    setTooltips(getText("IGUI_ZSM_Tip_SpawnImmediate"), {
        self.zoneImmediateTick,
    })

    setTooltips(getText("IGUI_ZSM_Tip_SpawnCount"), {
        self.zoneWaveSizeLabel,
        self.zoneWaveSizeEntry,
        self.quickCountLabel,
        self.quickCountEntry,
    })
    setTooltips(getText("IGUI_ZSM_Tip_SpawnInterval"), {
        self.zoneWaveIntervalLabel,
        self.zoneWaveIntervalEntry,
    })
    setTooltips(getText("IGUI_ZSM_Tip_OutfitFilter"), {
        self.zoneOutfitFilterLabel,
        self.zoneOutfitFilterEntry,
        self.quickOutfitFilterLabel,
        self.quickOutfitFilterEntry,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Outfit"), {
        self.zoneOutfitLabel,
        self.zoneOutfitCombo,
        self.quickOutfitLabel,
        self.quickOutfitCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Health"), {
        self.zoneHealthLabel,
        self.zoneHealthEntry,
        self.quickHealthLabel,
        self.quickHealthEntry,
    })
    setTooltips(getText("IGUI_ZSM_Tip_ForgeWalkType"), {
        self.zoneForgeWalkTypeLabel,
        self.zoneForgeWalkTypeCombo,
        self.quickForgeWalkTypeLabel,
        self.quickForgeWalkTypeCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_ForgeSight"), {
        self.zoneForgeSightLabel,
        self.zoneForgeSightCombo,
        self.quickForgeSightLabel,
        self.quickForgeSightCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_ForgeHearing"), {
        self.zoneForgeHearingLabel,
        self.zoneForgeHearingCombo,
        self.quickForgeHearingLabel,
        self.quickForgeHearingCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_ForgeMemory"), {
        self.zoneForgeMemoryLabel,
        self.zoneForgeMemoryCombo,
        self.quickForgeMemoryLabel,
        self.quickForgeMemoryCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_ForgeCognition"), {
        self.zoneForgeCognitionLabel,
        self.zoneForgeCognitionCombo,
        self.quickForgeCognitionLabel,
        self.quickForgeCognitionCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_ForgeStrength"), {
        self.zoneForgeStrengthLabel,
        self.zoneForgeStrengthCombo,
        self.quickForgeStrengthLabel,
        self.quickForgeStrengthCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_ForgeToughness"), {
        self.zoneForgeToughnessLabel,
        self.zoneForgeToughnessCombo,
        self.quickForgeToughnessLabel,
        self.quickForgeToughnessCombo,
    })
    setTooltips(getText("IGUI_ZSM_Tip_Flags"), {
        self.zoneFlagsTick,
        self.quickFlagsTick,
    })

    setTooltips(getText("IGUI_ZSM_Tip_RuntimeActive"), {
        self.runtimeActiveLabel,
    })
    setTooltips(getText("IGUI_ZSM_Tip_RuntimePlayers"), {
        self.runtimePlayersLabel,
    })
    setTooltips(getText("IGUI_ZSM_Tip_RuntimeAlive"), {
        self.runtimeAliveLabel,
    })
    setTooltips(getText("IGUI_ZSM_Tip_RuntimeRuns"), {
        self.runtimeRemainingLabel,
    })
    setTooltips(getText("IGUI_ZSM_Tip_RuntimeForge"), {
        self.runtimeSpawnedLabel,
    })
    setTooltips(getText("IGUI_ZSM_Tip_RuntimeTrigger"), {
        self.runtimeTriggerLabel,
    })
    setTooltips(getText("IGUI_ZSM_Tip_RuntimeLastSpawn"), {
        self.runtimeLastSpawnLabel,
    })

    setControlTooltip(self.newZoneBtn, getText("IGUI_ZSM_Tip_NewZone"))
    setControlTooltip(self.saveZoneBtn, getText("IGUI_ZSM_Tip_SaveZone"))
    setControlTooltip(self.duplicateZoneBtn, getText("IGUI_ZSM_Tip_DuplicateZone"))
    setControlTooltip(self.deleteZoneBtn, getText("IGUI_ZSM_Tip_DeleteZone"))
    setControlTooltip(self.triggerZoneBtn, getText("IGUI_ZSM_Tip_TriggerNow"))
    setControlTooltip(self.removeZoneZombiesBtn, getText("IGUI_ZSM_Tip_RemoveZoneZombies"))
    setControlTooltip(self.removeZoneBodiesBtn, getText("IGUI_ZSM_Tip_RemoveZoneBodies"))

    setControlTooltip(self.quickInfoLabel, getText("IGUI_ZSM_Tip_QuickHelp"))
    setControlTooltip(self.quickCoordValue, getText("IGUI_ZSM_Tip_QuickCenter"))
    setTooltips(getText("IGUI_ZSM_Tip_QuickRadius"), {
        self.quickRadiusLabel,
        self.quickRadiusEntry,
    })
    setControlTooltip(self.quickPickBtn, getText("IGUI_ZSM_Tip_PickEpicenter"))
    setControlTooltip(self.quickUsePlayerBtn, getText("IGUI_ZSM_Tip_UsePlayerPos"))
    setControlTooltip(self.quickSpawnBtn, getText("IGUI_ZSM_Tip_SpawnNow"))
    setControlTooltip(self.quickRemoveZombiesBtn, getText("IGUI_ZSM_Tip_RemoveZoneZombies"))
    setControlTooltip(self.quickRemoveBodiesBtn, getText("IGUI_ZSM_Tip_RemoveZoneBodies"))
end

function ZSMPanel:createChildren()
    ISCollapsableWindow.createChildren(self)
    self:setResizable(true)

    self.viewZonesBtn = self:createButton(getText("IGUI_ZSM_ViewZones"), "VIEW_ZONES")
    self.viewQuickBtn = self:createButton(getText("IGUI_ZSM_ViewQuick"), "VIEW_QUICK")
    self.refreshBtn = self:createButton(getText("IGUI_ZSM_Refresh"), "REFRESH")

    self.zoneList = self:createList()

    self.zoneNameLabel = createFieldLabel(self, getText("IGUI_ZSM_ZoneName"))
    self.zoneNameEntry = self:createEntry(false)
    self.zoneEnabledTick = ISTickBox:new(0, 0, 120, C.ROW, "", self, ZSMPanel.onTickChanged)
    self.zoneEnabledTick:initialise()
    self.zoneEnabledTick:addOption(getText("IGUI_ZSM_Enabled"))
    self:addChild(self.zoneEnabledTick)
    self.zoneShapeLabel = createFieldLabel(self, getText("IGUI_ZSM_Shape"))
    self.zoneShapeCombo = self:createCombo()
    self.zoneShapeCombo:addOptionWithData(getText("IGUI_ZSM_ShapeEpicenter"), "radius")
    self.zoneShapeCombo:addOptionWithData(getText("IGUI_ZSM_ShapeRectangle"), "rect")
    self.zoneShapeCombo.selected = 1
    self.zoneShapeCombo.target = self
    self.zoneShapeCombo.onChange = ZSMPanel.onZoneShapeChanged

    self.zoneCenterValue = createFieldLabel(self, "", C.COLORS.INFO)
    self.zoneRadiusLabel = createFieldLabel(self, getText("IGUI_ZSM_Radius"))
    self.zoneRadiusEntry = self:createEntry(true)
    self.zoneRadiusEntry.onTextChange = ZSMPanel.onPreviewInputChanged
    self.pickCenterBtn = self:createButton(getText("IGUI_ZSM_PickCenter"), "PICK_ZONE_CENTER")
    self.pickCorner1Btn = self:createButton(getText("IGUI_ZSM_PickCorner1"), "PICK_ZONE_CORNER1")
    self.pickCorner2Btn = self:createButton(getText("IGUI_ZSM_PickCorner2"), "PICK_ZONE_CORNER2")
    self.usePlayerZoneBtn = self:createButton(getText("IGUI_ZSM_UsePlayerPos"), "ZONE_USE_PLAYER")
    self.zoneCorner1Value = createFieldLabel(self, "", C.COLORS.INFO)
    self.zoneCorner2Value = createFieldLabel(self, "", C.COLORS.INFO)

    self.zoneTriggerModeLabel = createFieldLabel(self, getText("IGUI_ZSM_TriggerMode"))
    self.zoneTriggerModeCombo = self:createCombo()
    self.zoneTriggerModeCombo:addOptionWithData(getText("IGUI_ZSM_TriggerEnter"), Shared.TRIGGER_MODES.ENTER)
    self.zoneTriggerModeCombo:addOptionWithData(getText("IGUI_ZSM_TriggerOccupy"), Shared.TRIGGER_MODES.OCCUPY)
    self.zoneTriggerModeCombo:addOptionWithData(getText("IGUI_ZSM_TriggerEnterOccupy"), Shared.TRIGGER_MODES
        .ENTER_OCCUPY)
    self.zoneTriggerModeCombo.selected = 1
    self.zoneRetriggerLabel = createFieldLabel(self, getText("IGUI_ZSM_SpawnMode"))
    self.zoneRetriggerCombo = self:createCombo()
    self.zoneRetriggerCombo:addOptionWithData(getText("IGUI_ZSM_SpawnOnce"), Shared.SPAWN_MODES.ONCE)
    self.zoneRetriggerCombo:addOptionWithData(getText("IGUI_ZSM_SpawnIntervalMode"), Shared.SPAWN_MODES.INTERVAL)
    self.zoneRetriggerCombo.selected = 1
    self.zoneRetriggerCombo.target = self
    self.zoneRetriggerCombo.onChange = ZSMPanel.onZoneSpawnModeChanged
    self.zoneCooldownLabel = createFieldLabel(self, getText("IGUI_ZSM_CooldownSeconds"))
    self.zoneCooldownEntry = self:createEntry(true)
    self.zoneKeepTick = ISTickBox:new(0, 0, 220, C.ROW, "", self, ZSMPanel.onTickChanged)
    self.zoneKeepTick:initialise()
    self.zoneKeepTick:addOption(getText("IGUI_ZSM_KeepSpawning"))
    self:addChild(self.zoneKeepTick)
    self.zoneImmediateTick = ISTickBox:new(0, 0, 200, C.ROW, "", self, ZSMPanel.onTickChanged)
    self.zoneImmediateTick:initialise()
    self.zoneImmediateTick:addOption(getText("IGUI_ZSM_SpawnImmediate"))
    self:addChild(self.zoneImmediateTick)

    self.zoneWaveSizeLabel = createFieldLabel(self, getText("IGUI_ZSM_SpawnCount"))
    self.zoneWaveSizeEntry = self:createEntry(true)
    self.zoneWaveIntervalLabel = createFieldLabel(self, getText("IGUI_ZSM_SpawnInterval"))
    self.zoneWaveIntervalEntry = self:createEntry(true)
    self.zoneOutfitFilterLabel = createFieldLabel(self, getText("IGUI_ZSM_OutfitFilter"))
    self.zoneOutfitFilterEntry = self:createEntry(false)
    self.zoneOutfitFilterEntry.onTextChange = ZSMPanel.onOutfitFilterChanged
    self.zoneOutfitLabel = createFieldLabel(self, getText("IGUI_ZSM_Outfit"))
    self.zoneOutfitCombo = self:createCombo()
    self:refreshZoneOutfitCombo("")
    self.zoneHealthLabel = createFieldLabel(self, getText("IGUI_ZSM_Health"))
    self.zoneHealthEntry = self:createEntry(false)
    self.zoneForgeWalkTypeLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeWalkType"))
    self.zoneForgeWalkTypeCombo = self:createCombo()
    addForgeFourOptionCombo(self.zoneForgeWalkTypeCombo,
        { getText("IGUI_ZSM_ForgeWalkTypeSprinter"), 1 },
        { getText("IGUI_ZSM_ForgeWalkTypeFastShambler"), 2 },
        { getText("IGUI_ZSM_ForgeWalkTypeShambler"), 3 },
        { getText("IGUI_ZSM_ForgeWalkTypeCrawler"), 4 }, 3)
    self.zoneForgeSightLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeSight"))
    self.zoneForgeSightCombo = self:createCombo()
    addForgeThreeOptionCombo(self.zoneForgeSightCombo,
        { getText("IGUI_ZSM_ForgeSightEagle"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgePoor"), 3 })
    self.zoneForgeHearingLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeHearing"))
    self.zoneForgeHearingCombo = self:createCombo()
    addForgeThreeOptionCombo(self.zoneForgeHearingCombo,
        { getText("IGUI_ZSM_ForgeHearingPinpoint"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgePoor"), 3 })
    self.zoneForgeMemoryLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeMemory"))
    self.zoneForgeMemoryCombo = self:createCombo()
    addForgeMemoryCombo(self.zoneForgeMemoryCombo,
        { getText("IGUI_ZSM_ForgeMemoryLong"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgeMemoryShort"), 3 },
        { getText("IGUI_ZSM_ForgeMemoryNone"), 4 })
    self.zoneForgeCognitionLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeCognition"))
    self.zoneForgeCognitionCombo = self:createCombo()
    addForgeThreeOptionCombo(self.zoneForgeCognitionCombo,
        { getText("IGUI_ZSM_ForgeCognitionDoors"), 1 },
        { getText("IGUI_ZSM_ForgeCognitionNavigate"), 2 },
        { getText("IGUI_ZSM_ForgeCognitionBasic"), 3 })
    self.zoneForgeStrengthLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeStrength"))
    self.zoneForgeStrengthCombo = self:createCombo()
    addForgeThreeOptionCombo(self.zoneForgeStrengthCombo,
        { getText("IGUI_ZSM_ForgeStrengthSuperhuman"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgeStrengthWeak"), 3 })
    self.zoneForgeToughnessLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeToughness"))
    self.zoneForgeToughnessCombo = self:createCombo()
    addForgeThreeOptionCombo(self.zoneForgeToughnessCombo,
        { getText("IGUI_ZSM_ForgeToughnessTough"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgeToughnessFragile"), 3 })
    self.zoneFlagsTick = ISTickBox:new(0, 0, 220, C.ROW, "", self, ZSMPanel.onTickChanged)
    self.zoneFlagsTick:initialise()
    self.zoneFlagsTick:addOption(getText("IGUI_ZSM_Crawler"))
    self.zoneFlagsTick:addOption(getText("IGUI_ZSM_KnockedDown"))
    self.zoneFlagsTick:addOption(getText("IGUI_ZSM_FakeDead"))
    self.zoneFlagsTick:addOption(getText("IGUI_ZSM_FallOnFront"))
    self:addChild(self.zoneFlagsTick)

    self.runtimeActiveLabel = createFieldLabel(self, "", C.COLORS.INFO)
    self.runtimePlayersLabel = createFieldLabel(self, "", C.COLORS.INFO)
    self.runtimeAliveLabel = createFieldLabel(self, "", C.COLORS.INFO)
    self.runtimeRemainingLabel = createFieldLabel(self, "", C.COLORS.INFO)
    self.runtimeSpawnedLabel = createFieldLabel(self, "", C.COLORS.INFO)
    self.runtimeTriggerLabel = createFieldLabel(self, "", C.COLORS.INFO)
    self.runtimeLastSpawnLabel = createFieldLabel(self, "", C.COLORS.INFO)

    self.newZoneBtn = self:createButton(getText("IGUI_ZSM_NewZone"), "NEW_ZONE")
    self.saveZoneBtn = self:createButton(getText("IGUI_ZSM_SaveZone"), "SAVE_ZONE")
    self.duplicateZoneBtn = self:createButton(getText("IGUI_ZSM_DuplicateZone"), "DUPLICATE_ZONE")
    self.deleteZoneBtn = self:createButton(getText("IGUI_ZSM_DeleteZone"), "DELETE_ZONE")
    self.triggerZoneBtn = self:createButton(getText("IGUI_ZSM_TriggerNow"), "TRIGGER_ZONE")
    self.removeZoneZombiesBtn = self:createButton(getText("IGUI_ZSM_RemoveZoneZombies"), "REMOVE_ZONE_ZOMBIES")
    self.removeZoneBodiesBtn = self:createButton(getText("IGUI_ZSM_RemoveZoneBodies"), "REMOVE_ZONE_BODIES")
    setButtonStyle(self.saveZoneBtn, "primary")
    setButtonStyle(self.deleteZoneBtn, "danger")
    setButtonStyle(self.triggerZoneBtn, "primary")

    self.quickInfoLabel = createFieldLabel(self, getText("IGUI_ZSM_QuickHelp"), C.COLORS.INFO)
    self.quickCoordValue = createFieldLabel(self, "", C.COLORS.INFO)
    self.quickRadiusLabel = createFieldLabel(self, getText("IGUI_ZSM_Radius"))
    self.quickRadiusEntry = self:createEntry(true)
    self.quickRadiusEntry.onTextChange = ZSMPanel.onPreviewInputChanged
    self.quickCountLabel = createFieldLabel(self, getText("IGUI_ZSM_QuickCount"))
    self.quickCountEntry = self:createEntry(true)
    self.quickOutfitFilterLabel = createFieldLabel(self, getText("IGUI_ZSM_OutfitFilter"))
    self.quickOutfitFilterEntry = self:createEntry(false)
    self.quickOutfitFilterEntry.onTextChange = ZSMPanel.onOutfitFilterChanged
    self.quickOutfitLabel = createFieldLabel(self, getText("IGUI_ZSM_Outfit"))
    self.quickOutfitCombo = self:createCombo()
    self:refreshQuickOutfitCombo("")
    self.quickHealthLabel = createFieldLabel(self, getText("IGUI_ZSM_Health"))
    self.quickHealthEntry = self:createEntry(false)
    self.quickForgeWalkTypeLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeWalkType"))
    self.quickForgeWalkTypeCombo = self:createCombo()
    addForgeFourOptionCombo(self.quickForgeWalkTypeCombo,
        { getText("IGUI_ZSM_ForgeWalkTypeSprinter"), 1 },
        { getText("IGUI_ZSM_ForgeWalkTypeFastShambler"), 2 },
        { getText("IGUI_ZSM_ForgeWalkTypeShambler"), 3 },
        { getText("IGUI_ZSM_ForgeWalkTypeCrawler"), 4 }, 3)
    self.quickForgeSightLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeSight"))
    self.quickForgeSightCombo = self:createCombo()
    addForgeThreeOptionCombo(self.quickForgeSightCombo,
        { getText("IGUI_ZSM_ForgeSightEagle"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgePoor"), 3 })
    self.quickForgeHearingLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeHearing"))
    self.quickForgeHearingCombo = self:createCombo()
    addForgeThreeOptionCombo(self.quickForgeHearingCombo,
        { getText("IGUI_ZSM_ForgeHearingPinpoint"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgePoor"), 3 })
    self.quickForgeMemoryLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeMemory"))
    self.quickForgeMemoryCombo = self:createCombo()
    addForgeMemoryCombo(self.quickForgeMemoryCombo,
        { getText("IGUI_ZSM_ForgeMemoryLong"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgeMemoryShort"), 3 },
        { getText("IGUI_ZSM_ForgeMemoryNone"), 4 })
    self.quickForgeCognitionLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeCognition"))
    self.quickForgeCognitionCombo = self:createCombo()
    addForgeThreeOptionCombo(self.quickForgeCognitionCombo,
        { getText("IGUI_ZSM_ForgeCognitionDoors"), 1 },
        { getText("IGUI_ZSM_ForgeCognitionNavigate"), 2 },
        { getText("IGUI_ZSM_ForgeCognitionBasic"), 3 })
    self.quickForgeStrengthLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeStrength"))
    self.quickForgeStrengthCombo = self:createCombo()
    addForgeThreeOptionCombo(self.quickForgeStrengthCombo,
        { getText("IGUI_ZSM_ForgeStrengthSuperhuman"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgeStrengthWeak"), 3 })
    self.quickForgeToughnessLabel = createFieldLabel(self, getText("IGUI_ZSM_ForgeToughness"))
    self.quickForgeToughnessCombo = self:createCombo()
    addForgeThreeOptionCombo(self.quickForgeToughnessCombo,
        { getText("IGUI_ZSM_ForgeToughnessTough"), 1 },
        { getText("IGUI_ZSM_ForgeNormal"), 2 },
        { getText("IGUI_ZSM_ForgeToughnessFragile"), 3 })
    self.quickFlagsTick = ISTickBox:new(0, 0, 220, C.ROW, "", self, ZSMPanel.onTickChanged)
    self.quickFlagsTick:initialise()
    self.quickFlagsTick:addOption(getText("IGUI_ZSM_Crawler"))
    self.quickFlagsTick:addOption(getText("IGUI_ZSM_KnockedDown"))
    self.quickFlagsTick:addOption(getText("IGUI_ZSM_FakeDead"))
    self.quickFlagsTick:addOption(getText("IGUI_ZSM_FallOnFront"))
    self:addChild(self.quickFlagsTick)
    self.quickPickBtn = self:createButton(getText("IGUI_ZSM_PickEpicenter"), "PICK_QUICK_CENTER")
    self.quickUsePlayerBtn = self:createButton(getText("IGUI_ZSM_UsePlayerPos"), "QUICK_USE_PLAYER")
    self.quickSpawnBtn = self:createButton(getText("IGUI_ZSM_SpawnNow"), "QUICK_SPAWN")
    self.quickRemoveZombiesBtn = self:createButton(getText("IGUI_ZSM_RemoveZoneZombies"), "QUICK_REMOVE_ZOMBIES")
    self.quickRemoveBodiesBtn = self:createButton(getText("IGUI_ZSM_RemoveZoneBodies"), "QUICK_REMOVE_BODIES")
    setButtonStyle(self.quickSpawnBtn, "primary")

    self:applyTooltips()
    self:applyZoneToEditor(Shared.CreateDefaultZone(self.playerObj))
    self:applyQuickSettings(self.quickSettings)
    self:updateRuntimeLabels(nil)
    self:updateViewVisibility()
end

function ZSMPanel:onSyncState(payload)
    self.payload = payload or {
        zones = {},
        states = {},
    }
    self.statesById = {}
    for index = 1, #(self.payload.states or {}) do
        local state = self.payload.states[index]
        self.statesById[state.id] = state
    end

    self:refreshZoneList()

    if self.selectedZoneId then
        for index = 1, #(self.payload.zones or {}) do
            local zone = self.payload.zones[index]
            if zone.id == self.selectedZoneId then
                self:applyZoneToEditor(zone)
                return
            end
        end
    end

    if #(self.payload.zones or {}) > 0 then
        self.selectedZoneId = self.payload.zones[1].id
        self.zoneList.selected = 1
        self:applyZoneToEditor(self.payload.zones[1])
    end
end

function ZSMPanel:setStatus(message, level, durationMs)
    self.statusMessage = tostring(message or "")
    self.statusLevel = tostring(level or "info")
    if self.statusMessage == "" then
        self.statusExpireAt = 0
        self:markLayoutDirty()
        return
    end

    local duration = tonumber(durationMs)
    if duration == nil then
        duration = C.STATUS_DURATION
    end

    if duration <= 0 then
        self.statusExpireAt = 0
    else
        self.statusExpireAt = getTimestampMs() + duration
    end

    self:markLayoutDirty()
end

function ZSMPanel:refreshZoneList()
    self.zoneList:clear()

    local selectedRow = 0
    for index = 1, #(self.payload.zones or {}) do
        local zone = self.payload.zones[index]
        self.zoneList:addItem(zone.name, zone)
        if zone.id == self.selectedZoneId then
            selectedRow = index
        end
    end

    self.zoneList.selected = selectedRow
end

function ZSMPanel:getSelectedSavedZone()
    for index = 1, #(self.payload.zones or {}) do
        local zone = self.payload.zones[index]
        if zone.id == self.selectedZoneId then
            return zone
        end
    end
    return nil
end

function ZSMPanel:getEditorZone()
    local flags = self.zoneFlagsTick.selected
    return Shared.NormalizeZone({
        id = self.selectedZoneId or Shared.GenerateId("zone"),
        name = self.zoneNameEntry:getInternalText(),
        enabled = self.zoneEnabledTick.selected[1] == true,
        shape = getComboData(self.zoneShapeCombo),
        z = tonumber(self._zoneZ or 0) or 0,
        centerX = tonumber(self._zoneCenterX or 0) or 0,
        centerY = tonumber(self._zoneCenterY or 0) or 0,
        radius = tonumber(self.zoneRadiusEntry:getInternalText()) or 10,
        x1 = tonumber(self._zoneX1 or 0) or 0,
        y1 = tonumber(self._zoneY1 or 0) or 0,
        x2 = tonumber(self._zoneX2 or 0) or 0,
        y2 = tonumber(self._zoneY2 or 0) or 0,
        triggerMode = getComboData(self.zoneTriggerModeCombo),
        spawnMode = getComboData(self.zoneRetriggerCombo),
        keepSpawningWithoutPlayers = self.zoneKeepTick.selected[1] == true,
        spawnImmediate = self.zoneImmediateTick.selected[1] == true,
        cooldownSeconds = tonumber(self.zoneCooldownEntry:getInternalText()) or 30,
        spawnCount = tonumber(self.zoneWaveSizeEntry:getInternalText()) or 8,
        intervalSeconds = tonumber(self.zoneWaveIntervalEntry:getInternalText()) or 15,
        outfit = getComboData(self.zoneOutfitCombo),
        health = tonumber(self.zoneHealthEntry:getInternalText()) or 1.0,
        forgeWalkType = getComboData(self.zoneForgeWalkTypeCombo),
        forgeSight = getComboData(self.zoneForgeSightCombo),
        forgeHearing = getComboData(self.zoneForgeHearingCombo),
        forgeMemory = getComboData(self.zoneForgeMemoryCombo),
        forgeCognition = getComboData(self.zoneForgeCognitionCombo),
        forgeStrength = getComboData(self.zoneForgeStrengthCombo),
        forgeToughness = getComboData(self.zoneForgeToughnessCombo),
        crawler = flags[1] == true,
        knockedDown = flags[2] == true,
        fakeDead = flags[3] == true,
        fallOnFront = flags[4] == true,
    })
end

function ZSMPanel:applyZoneToEditor(zone)
    local normalized = Shared.NormalizeZone(zone or Shared.CreateDefaultZone(self.playerObj))
    self.selectedZoneId = normalized.id
    self.zoneNameEntry:setText(normalized.name)
    self.zoneEnabledTick.selected[1] = normalized.enabled == true
    setComboSelectedByData(self.zoneShapeCombo, normalized.shape)
    self._zoneZ = normalized.z
    self._zoneCenterX = normalized.centerX
    self._zoneCenterY = normalized.centerY
    self._zoneX1 = normalized.x1
    self._zoneY1 = normalized.y1
    self._zoneX2 = normalized.x2
    self._zoneY2 = normalized.y2
    self.zoneRadiusEntry:setText(tostring(normalized.radius))
    setComboSelectedByData(self.zoneTriggerModeCombo, normalized.triggerMode)
    setComboSelectedByData(self.zoneRetriggerCombo, normalized.spawnMode)
    self.zoneCooldownEntry:setText(tostring(normalized.cooldownSeconds))
    self.zoneKeepTick.selected[1] = normalized.keepSpawningWithoutPlayers == true
    self.zoneImmediateTick.selected[1] = normalized.spawnImmediate == true
    self.zoneWaveSizeEntry:setText(tostring(normalized.spawnCount))
    self.zoneWaveIntervalEntry:setText(tostring(normalized.intervalSeconds))
    if normalized.outfit ~= "" and not textMatchesFilter(normalized.outfit, self.zoneOutfitFilterEntry:getInternalText()) then
        self.zoneOutfitFilterEntry:setText("")
    end
    self:refreshZoneOutfitCombo(normalized.outfit)
    self.zoneHealthEntry:setText(string.format("%.2f", normalized.health))
    setComboSelectedByData(self.zoneForgeWalkTypeCombo, normalized.forgeWalkType)
    setComboSelectedByData(self.zoneForgeSightCombo, normalized.forgeSight)
    setComboSelectedByData(self.zoneForgeHearingCombo, normalized.forgeHearing)
    setComboSelectedByData(self.zoneForgeMemoryCombo, normalized.forgeMemory)
    setComboSelectedByData(self.zoneForgeCognitionCombo, normalized.forgeCognition)
    setComboSelectedByData(self.zoneForgeStrengthCombo, normalized.forgeStrength)
    setComboSelectedByData(self.zoneForgeToughnessCombo, normalized.forgeToughness)
    self.zoneFlagsTick.selected[1] = normalized.crawler == true
    self.zoneFlagsTick.selected[2] = normalized.knockedDown == true
    self.zoneFlagsTick.selected[3] = normalized.fakeDead == true
    self.zoneFlagsTick.selected[4] = normalized.fallOnFront == true
    self:updateZoneCoordLabels()
    self:updateZoneModeVisibility()
    self:updateShapeVisibility()
    self:updateRuntimeLabels(self.statesById[normalized.id])
    self:updateMarkers()
end

function ZSMPanel:getQuickSettings()
    local flags = self.quickFlagsTick.selected
    local settings = Shared.CreateDefaultQuickSettings(self.playerObj)
    settings.x = tonumber(self.quickSettings.x or 0) or 0
    settings.y = tonumber(self.quickSettings.y or 0) or 0
    settings.z = tonumber(self.quickSettings.z or 0) or 0
    settings.radius = tonumber(self.quickRadiusEntry:getInternalText()) or 8
    settings.count = tonumber(self.quickCountEntry:getInternalText()) or 10
    settings.outfit = getComboData(self.quickOutfitCombo)
    settings.health = tonumber(self.quickHealthEntry:getInternalText()) or 1.0
    settings.forgeWalkType = getComboData(self.quickForgeWalkTypeCombo)
    settings.forgeSight = getComboData(self.quickForgeSightCombo)
    settings.forgeHearing = getComboData(self.quickForgeHearingCombo)
    settings.forgeMemory = getComboData(self.quickForgeMemoryCombo)
    settings.forgeCognition = getComboData(self.quickForgeCognitionCombo)
    settings.forgeStrength = getComboData(self.quickForgeStrengthCombo)
    settings.forgeToughness = getComboData(self.quickForgeToughnessCombo)
    settings.crawler = flags[1] == true
    settings.knockedDown = flags[2] == true
    settings.fakeDead = flags[3] == true
    settings.fallOnFront = flags[4] == true
    return settings
end

function ZSMPanel:applyQuickSettings(settings)
    local defaults = Shared.CreateDefaultQuickSettings(self.playerObj)
    self.quickSettings = settings or defaults
    self.quickSettings.forgeWalkType = tonumber(self.quickSettings.forgeWalkType) or defaults.forgeWalkType
    self.quickSettings.forgeSight = tonumber(self.quickSettings.forgeSight) or defaults.forgeSight
    self.quickSettings.forgeHearing = tonumber(self.quickSettings.forgeHearing) or defaults.forgeHearing
    self.quickSettings.forgeMemory = tonumber(self.quickSettings.forgeMemory) or defaults.forgeMemory
    self.quickSettings.forgeCognition = tonumber(self.quickSettings.forgeCognition) or defaults.forgeCognition
    self.quickSettings.forgeStrength = tonumber(self.quickSettings.forgeStrength) or defaults.forgeStrength
    self.quickSettings.forgeToughness = tonumber(self.quickSettings.forgeToughness) or defaults.forgeToughness
    self.quickCoordValue.originalX = self.quickCoordValue.x
    self.quickCoordValue:setName(string.format("%s: %d, %d, %d", getText("IGUI_ZSM_Epicenter"),
        self.quickSettings.x or 0, self.quickSettings.y or 0, self.quickSettings.z or 0))
    self.quickRadiusEntry:setText(tostring(self.quickSettings.radius or 8))
    self.quickCountEntry:setText(tostring(self.quickSettings.count or 10))
    if (self.quickSettings.outfit or "") ~= "" and
        not textMatchesFilter(self.quickSettings.outfit, self.quickOutfitFilterEntry:getInternalText()) then
        self.quickOutfitFilterEntry:setText("")
    end
    self:refreshQuickOutfitCombo(self.quickSettings.outfit or "")
    self.quickHealthEntry:setText(string.format("%.2f", tonumber(self.quickSettings.health) or 1.0))
    setComboSelectedByData(self.quickForgeWalkTypeCombo, self.quickSettings.forgeWalkType)
    setComboSelectedByData(self.quickForgeSightCombo, self.quickSettings.forgeSight)
    setComboSelectedByData(self.quickForgeHearingCombo, self.quickSettings.forgeHearing)
    setComboSelectedByData(self.quickForgeMemoryCombo, self.quickSettings.forgeMemory)
    setComboSelectedByData(self.quickForgeCognitionCombo, self.quickSettings.forgeCognition)
    setComboSelectedByData(self.quickForgeStrengthCombo, self.quickSettings.forgeStrength)
    setComboSelectedByData(self.quickForgeToughnessCombo, self.quickSettings.forgeToughness)
    self.quickFlagsTick.selected[1] = self.quickSettings.crawler == true
    self.quickFlagsTick.selected[2] = self.quickSettings.knockedDown == true
    self.quickFlagsTick.selected[3] = self.quickSettings.fakeDead == true
    self.quickFlagsTick.selected[4] = self.quickSettings.fallOnFront == true
    self:markLayoutDirty()
    self:updateMarkers()
end

function ZSMPanel:updateZoneCoordLabels()
    local zone = self:getEditorZone()
    local centerX, centerY, centerZ = Shared.GetZoneCenter(zone)
    self.zoneCenterValue.originalX = self.zoneCenterValue.x
    self.zoneCenterValue:setName(string.format("%s: %d, %d, %d", getText("IGUI_ZSM_Center"), centerX, centerY, centerZ))
    self.zoneCorner1Value.originalX = self.zoneCorner1Value.x
    self.zoneCorner1Value:setName(string.format("%s: %d, %d, %d", getText("IGUI_ZSM_Corner1"), zone.x1, zone.y1, zone.z))
    self.zoneCorner2Value.originalX = self.zoneCorner2Value.x
    self.zoneCorner2Value:setName(string.format("%s: %d, %d, %d", getText("IGUI_ZSM_Corner2"), zone.x2, zone.y2, zone.z))
end

function ZSMPanel:updateRuntimeLabels(state)
    local runtime = state or {
        active = false,
        activationCount = 0,
        activeForgeType = "",
        playersInside = 0,
        aliveManaged = 0,
        lastTriggerAt = 0,
        lastSpawnAt = 0,
    }

    self.runtimeActiveLabel.originalX = self.runtimeActiveLabel.x
    self.runtimeActiveLabel:setName(string.format("%s %s", getText("IGUI_ZSM_RuntimeActive"),
        runtime.active == true and getText("IGUI_ZSM_Yes") or getText("IGUI_ZSM_No")))
    self.runtimePlayersLabel.originalX = self.runtimePlayersLabel.x
    self.runtimePlayersLabel:setName(string.format("%s %d", getText("IGUI_ZSM_RuntimePlayers"),
        runtime.playersInside or 0))
    self.runtimeAliveLabel.originalX = self.runtimeAliveLabel.x
    self.runtimeAliveLabel:setName(string.format("%s %d", getText("IGUI_ZSM_RuntimeAlive"), runtime.aliveManaged or 0))
    self.runtimeRemainingLabel.originalX = self.runtimeRemainingLabel.x
    self.runtimeRemainingLabel:setName(string.format("%s %d", getText("IGUI_ZSM_RuntimeRuns"),
        runtime.activationCount or 0))
    local forgeType = tostring(runtime.activeForgeType or "")
    if forgeType == "" then
        forgeType = getText("IGUI_ZSM_None")
    elseif #forgeType > 24 then
        forgeType = forgeType:sub(1, 24) .. "..."
    end
    self.runtimeSpawnedLabel.originalX = self.runtimeSpawnedLabel.x
    self.runtimeSpawnedLabel:setName(string.format("%s %s", getText("IGUI_ZSM_RuntimeForge"), forgeType))
    self.runtimeTriggerLabel.originalX = self.runtimeTriggerLabel.x
    self.runtimeTriggerLabel:setName(string.format("%s %s", getText("IGUI_ZSM_RuntimeLastTrigger"),
        formatTimeStamp(runtime.lastTriggerAt)))
    self.runtimeLastSpawnLabel.originalX = self.runtimeLastSpawnLabel.x
    self.runtimeLastSpawnLabel:setName(string.format("%s %s", getText("IGUI_ZSM_RuntimeLastSpawn"),
        formatTimeStamp(runtime.lastSpawnAt)))
end

function ZSMPanel:updateZoneModeVisibility()
    local isInterval = self.currentView == "zones" and getComboData(self.zoneRetriggerCombo) == Shared.SPAWN_MODES
        .INTERVAL
    setControlVisible(self.zoneWaveIntervalLabel, isInterval)
    setControlVisible(self.zoneWaveIntervalEntry, isInterval)
    setControlVisible(self.zoneKeepTick, isInterval)
    setControlVisible(self.zoneImmediateTick, isInterval)
end

function ZSMPanel:updateShapeVisibility()
    local showZoneShape = self.currentView == "zones"
    local isRadius = showZoneShape and getComboData(self.zoneShapeCombo) == "radius"
    setControlVisible(self.zoneRadiusLabel, isRadius)
    setControlVisible(self.zoneRadiusEntry, isRadius)
    setControlVisible(self.pickCenterBtn, isRadius)
    setControlVisible(self.zoneCorner1Value, showZoneShape and (not isRadius))
    setControlVisible(self.zoneCorner2Value, showZoneShape and (not isRadius))
    setControlVisible(self.pickCorner1Btn, showZoneShape and (not isRadius))
    setControlVisible(self.pickCorner2Btn, showZoneShape and (not isRadius))
    self:markLayoutDirty()
    self:layoutChildren()
end

function ZSMPanel:updateViewVisibility()
    local isZones = self.currentView == "zones"

    setButtonStyle(self.viewZonesBtn, isZones and "primary" or nil)
    setButtonStyle(self.viewQuickBtn, (not isZones) and "primary" or nil)
    self:applyViewMinimums()

    local zoneControls = {
        self.zoneList,
        self.zoneNameLabel,
        self.zoneNameEntry,
        self.zoneEnabledTick,
        self.zoneShapeLabel,
        self.zoneShapeCombo,
        self.zoneCenterValue,
        self.zoneRadiusLabel,
        self.zoneRadiusEntry,
        self.pickCenterBtn,
        self.pickCorner1Btn,
        self.pickCorner2Btn,
        self.usePlayerZoneBtn,
        self.zoneCorner1Value,
        self.zoneCorner2Value,
        self.zoneTriggerModeLabel,
        self.zoneTriggerModeCombo,
        self.zoneRetriggerLabel,
        self.zoneRetriggerCombo,
        self.zoneCooldownLabel,
        self.zoneCooldownEntry,
        self.zoneKeepTick,
        self.zoneImmediateTick,
        self.zoneWaveSizeLabel,
        self.zoneWaveSizeEntry,
        self.zoneWaveIntervalLabel,
        self.zoneWaveIntervalEntry,
        self.zoneOutfitFilterLabel,
        self.zoneOutfitFilterEntry,
        self.zoneOutfitLabel,
        self.zoneOutfitCombo,
        self.zoneHealthLabel,
        self.zoneHealthEntry,
        self.zoneForgeWalkTypeLabel,
        self.zoneForgeWalkTypeCombo,
        self.zoneForgeSightLabel,
        self.zoneForgeSightCombo,
        self.zoneForgeHearingLabel,
        self.zoneForgeHearingCombo,
        self.zoneForgeMemoryLabel,
        self.zoneForgeMemoryCombo,
        self.zoneForgeCognitionLabel,
        self.zoneForgeCognitionCombo,
        self.zoneForgeStrengthLabel,
        self.zoneForgeStrengthCombo,
        self.zoneForgeToughnessLabel,
        self.zoneForgeToughnessCombo,
        self.zoneFlagsTick,
        self.runtimeActiveLabel,
        self.runtimePlayersLabel,
        self.runtimeAliveLabel,
        self.runtimeRemainingLabel,
        self.runtimeSpawnedLabel,
        self.runtimeTriggerLabel,
        self.runtimeLastSpawnLabel,
        self.newZoneBtn,
        self.saveZoneBtn,
        self.duplicateZoneBtn,
        self.deleteZoneBtn,
        self.triggerZoneBtn,
        self.removeZoneZombiesBtn,
        self.removeZoneBodiesBtn,
    }

    for index = 1, #zoneControls do
        setControlVisible(zoneControls[index], isZones)
    end

    local quickControls = {
        self.quickInfoLabel,
        self.quickCoordValue,
        self.quickRadiusLabel,
        self.quickRadiusEntry,
        self.quickCountLabel,
        self.quickCountEntry,
        self.quickOutfitFilterLabel,
        self.quickOutfitFilterEntry,
        self.quickOutfitLabel,
        self.quickOutfitCombo,
        self.quickHealthLabel,
        self.quickHealthEntry,
        self.quickForgeWalkTypeLabel,
        self.quickForgeWalkTypeCombo,
        self.quickForgeSightLabel,
        self.quickForgeSightCombo,
        self.quickForgeHearingLabel,
        self.quickForgeHearingCombo,
        self.quickForgeMemoryLabel,
        self.quickForgeMemoryCombo,
        self.quickForgeCognitionLabel,
        self.quickForgeCognitionCombo,
        self.quickForgeStrengthLabel,
        self.quickForgeStrengthCombo,
        self.quickForgeToughnessLabel,
        self.quickForgeToughnessCombo,
        self.quickFlagsTick,
        self.quickPickBtn,
        self.quickUsePlayerBtn,
        self.quickSpawnBtn,
        self.quickRemoveZombiesBtn,
        self.quickRemoveBodiesBtn,
    }

    for index = 1, #quickControls do
        setControlVisible(quickControls[index], not isZones)
    end

    self:updateZoneModeVisibility()
    self:updateShapeVisibility()
    self:markLayoutDirty()
    self:layoutChildren()
    self:updateMarkers()
end

function ZSMPanel:addGridMarker(x, y, z, radius, circle)
    local square = getCell():getGridSquare(x, y, z)
    if not square then
        return
    end

    local marker = getWorldMarkers():addGridSquareMarker(square, 0.3, 0.5, 0.7, true, radius or 1)
    if circle then
        marker:setScaleCircleTexture(true)
    end
    self.previewMarkers[#self.previewMarkers + 1] = marker
end

function ZSMPanel:removePreviewMarkers()
    for index = 1, #self.previewMarkers do
        local marker = self.previewMarkers[index]
        if marker then
            marker:remove()
        end
    end
    self.previewMarkers = {}
end

function ZSMPanel:updateMarkers()
    self:removePreviewMarkers()

    if self.currentView == "zones" then
        local zone = self:getEditorZone()
        if zone.shape == "radius" then
            self:addGridMarker(zone.centerX, zone.centerY, zone.z, zone.radius, true)
        end
    else
        local quick = self:getQuickSettings()
        self:addGridMarker(quick.x, quick.y, quick.z, quick.radius, true)
    end
end

function ZSMPanel:highlightSquare(x, y, z)
    local square = getCell():getGridSquare(x, y, z)
    if square and square:getFloor() then
        square:getFloor():setHighlighted(true)
    end
end

function ZSMPanel:highlightRadius(cx, cy, z, radius)
    for x = cx - radius, cx + radius do
        for y = cy - radius, cy + radius do
            local dx = x - cx
            local dy = y - cy
            if (dx * dx) + (dy * dy) <= (radius * radius) then
                self:highlightSquare(x, y, z)
            end
        end
    end
end

function ZSMPanel:highlightRect(zone)
    for x = zone.x1, zone.x2 do
        for y = zone.y1, zone.y2 do
            self:highlightSquare(x, y, zone.z)
        end
    end
end

function ZSMPanel:requestSquarePick(mode)
    self.pickMode = mode
    self.cursor = ISSelectCursor:new(self.playerObj, self, self.onSquareSelected)
    getCell():setDrag(self.cursor, self.playerObj:getPlayerNum())
end

function ZSMPanel:onSquareSelected(square)
    self.cursor = nil
    if not square then
        return
    end

    local x = square:getX()
    local y = square:getY()
    local z = square:getZ()

    if self.pickMode == "zone-center" then
        self._zoneCenterX = x
        self._zoneCenterY = y
        self._zoneZ = z
        self._zoneX1 = x - 5
        self._zoneY1 = y - 5
        self._zoneX2 = x + 5
        self._zoneY2 = y + 5
    elseif self.pickMode == "zone-corner1" then
        self._zoneX1 = x
        self._zoneY1 = y
        self._zoneZ = z
    elseif self.pickMode == "zone-corner2" then
        self._zoneX2 = x
        self._zoneY2 = y
        self._zoneZ = z
    elseif self.pickMode == "quick-center" then
        self.quickSettings.x = x
        self.quickSettings.y = y
        self.quickSettings.z = z
    end

    self.pickMode = nil
    ZombieSpawnManager.ClientQuickSettings = self.quickSettings
    self:updateZoneCoordLabels()
    self:applyQuickSettings(self.quickSettings)
    self:updateMarkers()
end

function ZSMPanel:layoutChildren()
    self:applyViewMinimums()

    local pad = C.PAD
    local gap = C.GAP
    local innerPad = 14
    local sectionHeader = C.SECTION_HEADER
    local contentTop = 34
    local buttonY = contentTop
    local viewBtnW = 110
    local refreshW = 84
    local labelOffset = FONT_HGT_SMALL + 4
    local zoneFieldStep = labelOffset + C.ROW + 4
    local quickFieldStep = labelOffset + C.ROW + 4
    local rowStep = 30
    local runtimeStep = 17
    local tickGap = 10

    local zoneTickHeight = measureTickBoxHeight(self.zoneFlagsTick)
    local quickTickHeight = measureTickBoxHeight(self.quickFlagsTick)
    local zoneSpawnMinH = sectionHeader + innerPad + zoneFieldStep * 6 + labelOffset + C.ROW + 4
    local runtimeMinH = sectionHeader + innerPad + runtimeStep * 3 + FONT_HGT_SMALL + 4

    local function placeField(label, control, x, y, width)
        width = math.max(60, width)
        label:setX(x)
        label:setY(y)
        control:setX(x)
        control:setY(y + labelOffset)
        control:setWidth(width)
    end

    local function placePair(labelA, controlA, labelB, controlB, x, y, width)
        local leftW = math.floor((width - gap) / 2)
        local rightX = x + leftW + gap
        placeField(labelA, controlA, x, y, leftW)
        placeField(labelB, controlB, rightX, y, width - leftW - gap)
    end

    local function placeButtonRow(buttons, x, y, width)
        local count = #buttons
        if count <= 0 then
            return
        end

        local totalGap = gap * (count - 1)
        local buttonW = math.floor((width - totalGap) / count)
        local extra = width - (buttonW * count + totalGap)
        local currentX = x

        for index = 1, count do
            local currentW = buttonW
            if index == count then
                currentW = currentW + extra
            end
            buttons[index]:setX(currentX)
            buttons[index]:setY(y)
            buttons[index]:setWidth(currentW)
            currentX = currentX + currentW + gap
        end
    end

    self.viewZonesBtn:setX(pad)
    self.viewZonesBtn:setY(buttonY)
    self.viewZonesBtn:setWidth(viewBtnW)
    self.viewQuickBtn:setX(self.viewZonesBtn:getRight() + gap)
    self.viewQuickBtn:setY(buttonY)
    self.viewQuickBtn:setWidth(viewBtnW)
    self.refreshBtn:setX(self.width - pad - refreshW)
    self.refreshBtn:setY(buttonY)
    self.refreshBtn:setWidth(refreshW)

    local bodyTop = self.viewZonesBtn:getBottom() + gap
    local footerBottom = self.height - pad
    if not self.isCollapsed then
        self.statusRect = makeRect(pad, self.height - C.STATUS_H - pad, self.width - pad * 2, C.STATUS_H)
        footerBottom = self.statusRect.y - gap
    else
        self.statusRect = makeRect(pad, self.height - pad, self.width - pad * 2, 0)
    end

    local contentHeight = math.max(0, footerBottom - bodyTop)

    if self.currentView == "zones" then
        local totalWidth = self.width - pad * 2
        local listWidth = math.max(C.LIST_MIN_W, math.floor((totalWidth - gap) * 0.31))
        local maxListWidth = math.max(C.LIST_MIN_W, totalWidth - gap - 470)
        if listWidth > maxListWidth then
            listWidth = maxListWidth
        end
        local detailWidth = totalWidth - gap - listWidth

        self.zoneListRect = makeRect(pad, bodyTop, listWidth, contentHeight)
        self.detailRect = makeRect(self.zoneListRect.x + self.zoneListRect.width + gap, bodyTop, detailWidth,
            contentHeight)

        self.zoneList:setX(self.zoneListRect.x + 6)
        self.zoneList:setY(self.zoneListRect.y + sectionHeader + 6)
        self.zoneList:setWidth(self.zoneListRect.width - 12)
        self.zoneList:setHeight(math.max(60, self.zoneListRect.height - sectionHeader - 12))

        local actionsH = 92
        local runtimeH = runtimeMinH
        local leftColumnW = math.floor((self.detailRect.width - gap) * 0.42)
        local rightColumnW = self.detailRect.width - gap - leftColumnW
        local leftX = self.detailRect.x
        local rightX = self.detailRect.x + leftColumnW + gap
        local topHeight = math.max(0, self.detailRect.height - actionsH - gap)
        local generalH = 118
        local coordsH = getComboData(self.zoneShapeCombo) == "radius" and 146 or 176
        local triggerH = topHeight - generalH - coordsH - gap * 2
        if triggerH < 172 then
            triggerH = 172
            coordsH = math.max(140, topHeight - generalH - triggerH - gap * 2)
        end

        local spawnH = topHeight - runtimeH - gap
        if spawnH < zoneSpawnMinH then
            spawnH = zoneSpawnMinH
            runtimeH = math.max(runtimeMinH, topHeight - spawnH - gap)
        end

        self.generalRect = makeRect(leftX, self.detailRect.y, leftColumnW, generalH)
        self.coordsRect = makeRect(leftX, self.generalRect.y + self.generalRect.height + gap, leftColumnW, coordsH)
        self.triggerRect = makeRect(leftX, self.coordsRect.y + self.coordsRect.height + gap, leftColumnW, triggerH)
        self.spawnRect = makeRect(rightX, self.detailRect.y, rightColumnW, spawnH)
        self.runtimeRect = makeRect(rightX, self.spawnRect.y + self.spawnRect.height + gap, rightColumnW, runtimeH)
        self.actionsRect = makeRect(self.detailRect.x, self.detailRect.y + self.detailRect.height - actionsH,
            self.detailRect.width, actionsH)

        local x = self.generalRect.x + innerPad
        local labelW = 76
        local generalY = self.generalRect.y + sectionHeader + innerPad
        self.zoneNameLabel:setX(x)
        self.zoneNameLabel:setY(generalY + 4)
        self.zoneNameEntry:setX(x + labelW)
        self.zoneNameEntry:setY(generalY)
        self.zoneNameEntry:setWidth(math.max(120, self.generalRect.width - labelW - innerPad * 2))
        local shapeY = generalY + rowStep
        self.zoneShapeLabel:setX(x)
        self.zoneShapeLabel:setY(shapeY + 4)
        self.zoneShapeCombo:setX(x + labelW)
        self.zoneShapeCombo:setY(shapeY)
        self.zoneShapeCombo:setWidth(math.max(120, math.min(180, self.generalRect.width - labelW - innerPad * 2)))
        self.zoneEnabledTick:setX(x)
        self.zoneEnabledTick:setY(shapeY + rowStep + 2)
        self.zoneEnabledTick:setWidth(self.generalRect.width - innerPad * 2)

        local coordsX = self.coordsRect.x + innerPad
        local coordsW = self.coordsRect.width - innerPad * 2
        local coordsY = self.coordsRect.y + sectionHeader + innerPad
        local coordButtonW = math.floor((coordsW - gap) / 2)
        self.zoneCenterValue:setX(coordsX)
        self.zoneCenterValue:setY(coordsY)
        self.zoneCorner1Value:setX(coordsX)
        self.zoneCorner1Value:setY(coordsY + 22)
        self.zoneCorner2Value:setX(coordsX)
        self.zoneCorner2Value:setY(coordsY + 44)
        if getComboData(self.zoneShapeCombo) == "radius" then
            placeField(self.zoneRadiusLabel, self.zoneRadiusEntry, coordsX, coordsY + 24, math.min(120, coordsW))
            local radiusButtonY = coordsY + 24 + zoneFieldStep + 4
            self.pickCenterBtn:setX(coordsX)
            self.pickCenterBtn:setY(radiusButtonY)
            self.pickCenterBtn:setWidth(coordButtonW)
            self.usePlayerZoneBtn:setX(self.pickCenterBtn:getRight() + gap)
            self.usePlayerZoneBtn:setY(radiusButtonY)
            self.usePlayerZoneBtn:setWidth(coordButtonW)
        else
            local buttonYRect = coordsY + 76
            self.pickCorner1Btn:setX(coordsX)
            self.pickCorner1Btn:setY(buttonYRect)
            self.pickCorner1Btn:setWidth(coordButtonW)
            self.pickCorner2Btn:setX(self.pickCorner1Btn:getRight() + gap)
            self.pickCorner2Btn:setY(buttonYRect)
            self.pickCorner2Btn:setWidth(coordButtonW)
            self.usePlayerZoneBtn:setX(coordsX)
            self.usePlayerZoneBtn:setY(buttonYRect + C.BUTTON_H + gap)
            self.usePlayerZoneBtn:setWidth(coordsW)
        end

        local triggerX = self.triggerRect.x + innerPad
        local triggerW = self.triggerRect.width - innerPad * 2
        local triggerY = self.triggerRect.y + sectionHeader + innerPad
        placeField(self.zoneTriggerModeLabel, self.zoneTriggerModeCombo, triggerX, triggerY, triggerW)
        placeField(self.zoneRetriggerLabel, self.zoneRetriggerCombo, triggerX, triggerY + zoneFieldStep, triggerW)
        placeField(self.zoneCooldownLabel, self.zoneCooldownEntry, triggerX, triggerY + zoneFieldStep * 2,
            math.min(120, triggerW))
        local triggerTickY = triggerY + zoneFieldStep * 3 + 6
        self.zoneKeepTick:setX(triggerX)
        self.zoneKeepTick:setY(triggerTickY)
        self.zoneKeepTick:setWidth(triggerW)
        self.zoneImmediateTick:setX(triggerX)
        self.zoneImmediateTick:setY(triggerTickY + 22)
        self.zoneImmediateTick:setWidth(triggerW)

        local spawnX = self.spawnRect.x + innerPad
        local spawnW = self.spawnRect.width - innerPad * 2
        local blockY = self.spawnRect.y + sectionHeader + innerPad
        if self.zoneWaveIntervalLabel:getIsVisible() then
            placePair(self.zoneWaveSizeLabel, self.zoneWaveSizeEntry, self.zoneWaveIntervalLabel,
                self.zoneWaveIntervalEntry, spawnX, blockY, spawnW)
        else
            placeField(self.zoneWaveSizeLabel, self.zoneWaveSizeEntry, spawnX, blockY, math.min(120, spawnW))
        end
        blockY = blockY + zoneFieldStep
        placeField(self.zoneOutfitFilterLabel, self.zoneOutfitFilterEntry, spawnX, blockY, spawnW)
        blockY = blockY + zoneFieldStep
        placeField(self.zoneOutfitLabel, self.zoneOutfitCombo, spawnX, blockY, spawnW)
        blockY = blockY + zoneFieldStep
        local zoneFlagsW = math.max(118, math.floor((spawnW - gap) * 0.34))
        local maxZoneFlagsW = spawnW - gap - 168
        if zoneFlagsW > maxZoneFlagsW then
            zoneFlagsW = maxZoneFlagsW
        end
        if zoneFlagsW < 118 then
            zoneFlagsW = 118
        end
        local zoneForgeX = spawnX + zoneFlagsW + gap
        local zoneForgeW = spawnW - zoneFlagsW - gap
        self.zoneFlagsTick:setX(spawnX)
        self.zoneFlagsTick:setY(blockY + 2)
        self.zoneFlagsTick:setWidth(zoneFlagsW)
        self.zoneFlagsTick:setHeight(zoneTickHeight)
        placePair(self.zoneForgeWalkTypeLabel, self.zoneForgeWalkTypeCombo, self.zoneForgeSightLabel,
            self.zoneForgeSightCombo, zoneForgeX, blockY, zoneForgeW)
        blockY = blockY + zoneFieldStep
        placePair(self.zoneForgeHearingLabel, self.zoneForgeHearingCombo, self.zoneForgeMemoryLabel,
            self.zoneForgeMemoryCombo, zoneForgeX, blockY, zoneForgeW)
        blockY = blockY + zoneFieldStep
        placePair(self.zoneForgeCognitionLabel, self.zoneForgeCognitionCombo, self.zoneForgeStrengthLabel,
            self.zoneForgeStrengthCombo, zoneForgeX, blockY, zoneForgeW)
        blockY = blockY + zoneFieldStep
        placePair(self.zoneForgeToughnessLabel, self.zoneForgeToughnessCombo, self.zoneHealthLabel, self.zoneHealthEntry,
            zoneForgeX, blockY, zoneForgeW)

        local runtimeX = self.runtimeRect.x + innerPad
        local runtimeY = self.runtimeRect.y + sectionHeader + innerPad
        local runtimeColW = math.floor((self.runtimeRect.width - innerPad * 2 - gap) / 2)
        local runtimeRightX = runtimeX + runtimeColW + gap
        self.runtimeActiveLabel:setX(runtimeX)
        self.runtimeActiveLabel:setY(runtimeY)
        self.runtimePlayersLabel:setX(runtimeRightX)
        self.runtimePlayersLabel:setY(runtimeY)
        self.runtimeAliveLabel:setX(runtimeX)
        self.runtimeAliveLabel:setY(runtimeY + runtimeStep)
        self.runtimeRemainingLabel:setX(runtimeRightX)
        self.runtimeRemainingLabel:setY(runtimeY + runtimeStep)
        self.runtimeSpawnedLabel:setX(runtimeX)
        self.runtimeSpawnedLabel:setY(runtimeY + runtimeStep * 2)
        self.runtimeTriggerLabel:setX(runtimeRightX)
        self.runtimeTriggerLabel:setY(runtimeY + runtimeStep * 2)
        self.runtimeLastSpawnLabel:setX(runtimeX)
        self.runtimeLastSpawnLabel:setY(runtimeY + runtimeStep * 3)

        local actionX = self.actionsRect.x + innerPad
        local actionW = self.actionsRect.width - innerPad * 2
        local rowA = self.actionsRect.y + sectionHeader + 6
        local rowB = rowA + C.BUTTON_H + 8
        placeButtonRow({
            self.newZoneBtn,
            self.saveZoneBtn,
            self.duplicateZoneBtn,
            self.deleteZoneBtn,
        }, actionX, rowA, actionW)
        placeButtonRow({
            self.triggerZoneBtn,
            self.removeZoneZombiesBtn,
            self.removeZoneBodiesBtn,
        }, actionX, rowB, actionW)
    else
        local quickInfoH = 104
        local quickActionsH = sectionHeader + 8 + C.BUTTON_H + 8
        local quickSpawnMinH = self:getQuickSpawnMinimumHeight()
        self.quickRect = makeRect(pad, bodyTop, self.width - pad * 2, quickInfoH)
        local quickSpawnY = self.quickRect.y + self.quickRect.height + gap
        local quickSpawnH = math.max(quickSpawnMinH, footerBottom - quickSpawnY - gap - quickActionsH)
        self.quickSpawnRect = makeRect(pad, quickSpawnY, self.width - pad * 2, quickSpawnH)
        self.quickActionsRect = makeRect(pad, self.quickSpawnRect.y + self.quickSpawnRect.height + gap,
            self.width - pad * 2, quickActionsH)

        local quickTopX = self.quickRect.x + innerPad
        local quickTopW = self.quickRect.width - innerPad * 2
        local quickButtonW = math.floor((quickTopW - gap) / 2)
        local quickTopY = self.quickRect.y + sectionHeader + 8
        self.quickInfoLabel.originalX = self.quickInfoLabel.x
        self.quickInfoLabel:setName(trimTextToWidth(UIFont.Small, getText("IGUI_ZSM_QuickHelp"), quickTopW))
        self.quickInfoLabel:setX(quickTopX)
        self.quickInfoLabel:setY(quickTopY)
        self.quickCoordValue:setX(quickTopX)
        self.quickCoordValue:setY(quickTopY + 18)
        local quickButtonY = quickTopY + 42
        self.quickPickBtn:setX(quickTopX)
        self.quickPickBtn:setY(quickButtonY)
        self.quickPickBtn:setWidth(quickButtonW)
        self.quickUsePlayerBtn:setX(self.quickPickBtn:getRight() + gap)
        self.quickUsePlayerBtn:setY(quickButtonY)
        self.quickUsePlayerBtn:setWidth(quickButtonW)

        local spawnX = self.quickSpawnRect.x + innerPad
        local spawnW = self.quickSpawnRect.width - innerPad * 2
        local leftColW = math.floor((spawnW - gap) * 0.5)
        local rightColX = spawnX + leftColW + gap
        local rightColW = spawnW - leftColW - gap
        local blockY = self.quickSpawnRect.y + sectionHeader + innerPad
        placePair(self.quickRadiusLabel, self.quickRadiusEntry, self.quickCountLabel, self.quickCountEntry, spawnX,
            blockY,
            leftColW)
        blockY = blockY + quickFieldStep
        placeField(self.quickOutfitFilterLabel, self.quickOutfitFilterEntry, spawnX, blockY, leftColW)
        blockY = blockY + quickFieldStep
        placeField(self.quickOutfitLabel, self.quickOutfitCombo, spawnX, blockY, leftColW)
        self.quickFlagsTick:setX(spawnX)
        self.quickFlagsTick:setY(blockY + quickFieldStep + tickGap)
        self.quickFlagsTick:setWidth(leftColW)
        self.quickFlagsTick:setHeight(quickTickHeight)

        local forgeY = self.quickSpawnRect.y + sectionHeader + innerPad
        placePair(self.quickHealthLabel, self.quickHealthEntry, self.quickForgeWalkTypeLabel,
            self.quickForgeWalkTypeCombo,
            rightColX, forgeY, rightColW)
        forgeY = forgeY + quickFieldStep
        placePair(self.quickForgeSightLabel, self.quickForgeSightCombo, self.quickForgeHearingLabel,
            self.quickForgeHearingCombo, rightColX, forgeY, rightColW)
        forgeY = forgeY + quickFieldStep
        placePair(self.quickForgeMemoryLabel, self.quickForgeMemoryCombo, self.quickForgeCognitionLabel,
            self.quickForgeCognitionCombo, rightColX, forgeY, rightColW)
        forgeY = forgeY + quickFieldStep
        placePair(self.quickForgeStrengthLabel, self.quickForgeStrengthCombo, self.quickForgeToughnessLabel,
            self.quickForgeToughnessCombo, rightColX, forgeY, rightColW)

        placeButtonRow({
                self.quickSpawnBtn,
                self.quickRemoveZombiesBtn,
                self.quickRemoveBodiesBtn,
            }, self.quickActionsRect.x + innerPad, self.quickActionsRect.y + sectionHeader + 8,
            self.quickActionsRect.width - innerPad * 2)
    end

    self.layoutDirty = false
    self.lastWidth = self.width
    self.lastHeight = self.height
    self.lastCollapsed = self.isCollapsed
end

function ZSMPanel:prerender()
    ISCollapsableWindow.prerender(self)

    if self.statusExpireAt > 0 and getTimestampMs() >= self.statusExpireAt then
        self.statusMessage = ""
        self.statusLevel = "info"
        self.statusExpireAt = 0
        self:markLayoutDirty()
    end

    if self.lastCollapsed ~= self.isCollapsed then
        self:markLayoutDirty()
    end

    if self.layoutDirty or self.lastWidth ~= self.width or self.lastHeight ~= self.height then
        self:layoutChildren()
    end

    if self.isCollapsed then
        return
    end

    if self.currentView == "zones" then
        drawSection(self, self.zoneListRect, getText("IGUI_ZSM_Zones"), C.COLORS.INFO, C.COLORS.SECTION)
        drawSection(self, self.generalRect, getText("IGUI_ZSM_General"), C.COLORS.INFO, C.COLORS.SECTION)
        drawSection(self, self.coordsRect, getText("IGUI_ZSM_Coordinates"), C.COLORS.INFO, C.COLORS.SECTIONALT)
        drawSection(self, self.triggerRect, getText("IGUI_ZSM_Behavior"), C.COLORS.INFO, C.COLORS.SECTION)
        drawSection(self, self.spawnRect, getText("IGUI_ZSM_SpawnSetup"), C.COLORS.INFO, C.COLORS.SECTIONALT)
        drawSection(self, self.runtimeRect, getText("IGUI_ZSM_Runtime"), C.COLORS.INFO, C.COLORS.SECTION)
        drawSection(self, self.actionsRect, getText("IGUI_ZSM_Actions"), C.COLORS.INFO, C.COLORS.SECTIONALT)
    else
        drawSection(self, self.quickRect, getText("IGUI_ZSM_QuickView"), C.COLORS.INFO, C.COLORS.SECTION)
        drawSection(self, self.quickSpawnRect, getText("IGUI_ZSM_SpawnSetup"), C.COLORS.INFO, C.COLORS.SECTIONALT)
        drawSection(self, self.quickActionsRect, getText("IGUI_ZSM_Actions"), C.COLORS.INFO, C.COLORS.SECTION)
    end
end

function ZSMPanel:render()
    ISCollapsableWindow.render(self)

    if self.isCollapsed then
        return
    end

    local statusColor = C.COLORS.INFO
    if self.statusLevel == "warning" then
        statusColor = C.COLORS.WARNING
    elseif self.statusLevel == "error" then
        statusColor = C.COLORS.ERROR
    end

    if self.statusRect.height > 0 then
        self:drawRect(self.statusRect.x, self.statusRect.y, self.statusRect.width, self.statusRect.height, 0.94,
            C.COLORS.SECTIONALT.r, C.COLORS.SECTIONALT.g, C.COLORS.SECTIONALT.b)
        self:drawRectBorder(self.statusRect.x, self.statusRect.y, self.statusRect.width, self.statusRect.height, 1,
            C.COLORS.BORDER.r, C.COLORS.BORDER.g, C.COLORS.BORDER.b)
        if (self.statusMessage or "") ~= "" then
            self:drawText(self.statusMessage or "", self.statusRect.x + 10, self.statusRect.y + 7, statusColor.r,
                statusColor.g, statusColor.b, 1, UIFont.Small)
        end
    end

    if self.currentView == "zones" then
        local zone = self:getEditorZone()
        if zone.shape == "rect" then
            self:highlightRect(zone)
        end
    end
end

function ZSMPanel:requestSync(reason)
    Shared.ExecuteCommand("RequestZones", {
        reason = reason or "manual",
    })
end

function ZSMPanel:close()
    self:removePreviewMarkers()
    self:setVisible(false)
    self:removeFromUIManager()
    ZSMPanel.instance = nil
end

function ZSMPanel.onClick(target, button)
    local panel = target
    local action = button.internal

    if action == "VIEW_ZONES" then
        panel.currentView = "zones"
        panel:updateViewVisibility()
    elseif action == "VIEW_QUICK" then
        panel.currentView = "quick"
        panel:updateViewVisibility()
    elseif action == "REFRESH" then
        panel:setStatus(getText("IGUI_ZSM_StatusRefreshing"), "info")
        panel:requestSync("refresh")
    elseif action == "NEW_ZONE" then
        panel.selectedZoneId = nil
        panel.zoneList.selected = 0
        panel:applyZoneToEditor(Shared.CreateDefaultZone(panel.playerObj))
        panel:setStatus(getText("IGUI_ZSM_StatusDraft"), "info")
    elseif action == "SAVE_ZONE" then
        local zone = panel:getEditorZone()
        panel.selectedZoneId = zone.id
        panel:setStatus(getText("IGUI_ZSM_StatusSaving"), "info")
        Shared.ExecuteCommand("SaveZone", {
            zone = zone,
        })
    elseif action == "DUPLICATE_ZONE" then
        local zone = panel:getEditorZone()
        zone.id = Shared.GenerateId("zone")
        zone.name = zone.name .. " Copy"
        panel.selectedZoneId = zone.id
        panel:setStatus(getText("IGUI_ZSM_StatusSaving"), "info")
        Shared.ExecuteCommand("SaveZone", {
            zone = zone,
        })
    elseif action == "DELETE_ZONE" then
        local zone = panel:getSelectedSavedZone()
        if not zone then
            panel:setStatus(getText("IGUI_ZSM_ErrorPickZone"), "error")
            return
        end
        Shared.ExecuteCommand("DeleteZone", {
            id = zone.id,
        })
    elseif action == "TRIGGER_ZONE" then
        local zone = panel:getSelectedSavedZone()
        if not zone then
            panel:setStatus(getText("IGUI_ZSM_ErrorPickZone"), "error")
            return
        end
        Shared.ExecuteCommand("TriggerZone", {
            id = zone.id,
        })
    elseif action == "REMOVE_ZONE_ZOMBIES" then
        local zone = panel:getSelectedSavedZone()
        if not zone then
            panel:setStatus(getText("IGUI_ZSM_ErrorPickZone"), "error")
            return
        end
        Shared.ExecuteCommand("RemoveZoneZombies", {
            id = zone.id,
        })
    elseif action == "REMOVE_ZONE_BODIES" then
        local zone = panel:getSelectedSavedZone()
        if not zone then
            panel:setStatus(getText("IGUI_ZSM_ErrorPickZone"), "error")
            return
        end
        Shared.ExecuteCommand("RemoveZoneBodies", {
            id = zone.id,
        })
    elseif action == "PICK_ZONE_CENTER" then
        panel:requestSquarePick("zone-center")
    elseif action == "PICK_ZONE_CORNER1" then
        panel:requestSquarePick("zone-corner1")
    elseif action == "PICK_ZONE_CORNER2" then
        panel:requestSquarePick("zone-corner2")
    elseif action == "ZONE_USE_PLAYER" then
        local player = Shared.GetLocalPlayer()
        if player then
            local x = math.floor(player:getX())
            local y = math.floor(player:getY())
            local z = math.floor(player:getZ())
            if getComboData(panel.zoneShapeCombo) == "radius" then
                panel._zoneCenterX = x
                panel._zoneCenterY = y
                panel._zoneZ = z
            else
                panel._zoneX1 = x
                panel._zoneY1 = y
                panel._zoneX2 = x + 6
                panel._zoneY2 = y + 6
                panel._zoneZ = z
            end
            panel:updateZoneCoordLabels()
            panel:updateShapeVisibility()
            panel:updateMarkers()
        end
    elseif action == "PICK_QUICK_CENTER" then
        panel:requestSquarePick("quick-center")
    elseif action == "QUICK_USE_PLAYER" then
        local player = Shared.GetLocalPlayer()
        if player then
            panel.quickSettings.x = math.floor(player:getX())
            panel.quickSettings.y = math.floor(player:getY())
            panel.quickSettings.z = math.floor(player:getZ())
            ZombieSpawnManager.ClientQuickSettings = panel.quickSettings
            panel:applyQuickSettings(panel.quickSettings)
        end
    elseif action == "QUICK_SPAWN" then
        local quick = panel:getQuickSettings()
        panel.quickSettings = quick
        ZombieSpawnManager.ClientQuickSettings = quick
        Shared.ExecuteCommand("QuickSpawn", quick)
    elseif action == "QUICK_REMOVE_ZOMBIES" then
        local quick = panel:getQuickSettings()
        panel.quickSettings = quick
        ZombieSpawnManager.ClientQuickSettings = quick
        Shared.ExecuteCommand("RemoveQuickZombies", quick)
    elseif action == "QUICK_REMOVE_BODIES" then
        local quick = panel:getQuickSettings()
        panel.quickSettings = quick
        ZombieSpawnManager.ClientQuickSettings = quick
        Shared.ExecuteCommand("RemoveQuickBodies", quick)
    end
end

function ZSMPanel.drawZoneItem(list, y, item, alt)
    local panel = list.parentPanel
    local zone = item.item
    local state = panel.statesById[zone.id]

    if alt then
        list:drawRect(0, y, list:getWidth(), list.itemheight, C.COLORS.LIST_ALT.a, C.COLORS.LIST_ALT.r,
            C.COLORS.LIST_ALT.g, C.COLORS.LIST_ALT.b)
    end
    if list.selected == item.index then
        list:drawRect(0, y, list:getWidth(), list.itemheight, C.COLORS.LIST_SELECTED.a, C.COLORS.LIST_SELECTED.r,
            C.COLORS.LIST_SELECTED.g, C.COLORS.LIST_SELECTED.b)
    end

    local name = trimTextToWidth(UIFont.Small, zone.name, list:getWidth() - 16)
    local coords = trimTextToWidth(UIFont.Small, Shared.GetZoneCoordText(zone), list:getWidth() - 16)
    local runtimeText = ""
    local runtimeColor = C.COLORS.MUTED
    if state and state.active == true then
        runtimeText = string.format("%s | %d in | %d alive", getText("IGUI_ZSM_Active"), state.playersInside or 0,
            state.aliveManaged or 0)
        runtimeColor = C.COLORS.POSITIVE
    else
        if zone.spawnMode == Shared.SPAWN_MODES.INTERVAL then
            runtimeText = string.format("%s | %ss", getText("IGUI_ZSM_Idle"), tonumber(zone.intervalSeconds) or 0)
        else
            runtimeText = string.format("%s | %s", getText("IGUI_ZSM_Idle"), getText("IGUI_ZSM_SpawnOnce"))
        end
    end

    list:drawText(name, 8, y + 3, 1, 1, 1, 0.98, UIFont.Small)
    list:drawText(coords, 8, y + 17, C.COLORS.INFO.r, C.COLORS.INFO.g, C.COLORS.INFO.b, 0.92, UIFont.Small)
    list:drawTextRight(runtimeText, list:getWidth() - 8, y + 17, runtimeColor.r, runtimeColor.g, runtimeColor.b, 0.92,
        UIFont.Small)
    return y + list.itemheight
end

function ZSMPanel.onZoneListMouseDown(list, x, y)
    local row = list:rowAt(x, y)
    if row < 1 or row > #list.items then
        return true
    end

    list.selected = row
    local panel = list.parentPanel
    local zone = list.items[row].item
    panel.selectedZoneId = zone.id
    panel:applyZoneToEditor(zone)
    return true
end

function ZSMPanel.onZoneShapeChanged(target, _combo)
    local panel = target
    if getComboData(panel.zoneShapeCombo) == "radius" then
        local zone = panel:getEditorZone()
        local cx, cy, cz = Shared.GetZoneCenter(zone)
        panel._zoneCenterX = cx
        panel._zoneCenterY = cy
        panel._zoneZ = cz
    else
        local cx = tonumber(panel._zoneCenterX or 0) or 0
        local cy = tonumber(panel._zoneCenterY or 0) or 0
        panel._zoneX1 = cx - 5
        panel._zoneY1 = cy - 5
        panel._zoneX2 = cx + 5
        panel._zoneY2 = cy + 5
    end
    panel:updateShapeVisibility()
    panel:updateZoneCoordLabels()
    panel:updateMarkers()
end

function ZSMPanel.onZoneSpawnModeChanged(target, _combo)
    local panel = target
    panel:updateZoneModeVisibility()
    panel:markLayoutDirty()
    panel:layoutChildren()
end

function ZSMPanel.onOutfitFilterChanged(entry)
    local panel = entry.parent
    if entry == panel.zoneOutfitFilterEntry then
        panel:refreshZoneOutfitCombo(getComboData(panel.zoneOutfitCombo))
    else
        panel:refreshQuickOutfitCombo(getComboData(panel.quickOutfitCombo))
    end
end

function ZSMPanel.onPreviewInputChanged(entry)
    entry.parent:updateMarkers()
end

function ZSMPanel.onTickChanged(_target, _index, _selected)
end

function ZSMPanel.openPanel()
    if ZSMPanel.instance then
        ZSMPanel.instance:bringToTop()
        ZSMPanel.instance:requestSync("reopen")
        return ZSMPanel.instance
    end

    local player = Shared.GetLocalPlayer()
    local screenWidth = getCore():getScreenWidth()
    local screenHeight = getCore():getScreenHeight()
    local width = math.min(C.DEFAULT_W, math.max(C.MIN_W, screenWidth - 40))
    local height = math.min(C.DEFAULT_H, math.max(C.MIN_H, screenHeight - 40))
    local x = math.max(20, math.floor((screenWidth - width) / 2))
    local y = math.max(20, math.floor((screenHeight - height) / 2))

    local panel = ZSMPanel:new(x, y, width, height, player)
    panel:initialise()
    panel:addToUIManager()
    panel:requestSync("open")
    ZSMPanel.instance = panel
    return panel
end

return ZSMPanel
