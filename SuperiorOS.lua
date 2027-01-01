-- [[ SUPERIOR ORB V31 - OCTAVIUS DYNAMIC GEOMETRIC COMMAND SYSTEM ]]
-- LocalScript para o teu próprio jogo: StarterPlayer > StarterPlayerScripts.
-- Requer o Script "SuperiorOrbAccess" em ServerScriptService, que decide quem vê o HUD.
-- HUD local, lista e minimapa de jogadores, marcadores com linha de visão e orbe pilotável.

local VERSION = "V31"

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ===== ACESSO: o HUD só arranca se o servidor do jogo autorizar =====
do
    local waited = 0
    while LocalPlayer:GetAttribute("SuperiorOrbAllowed") == nil and waited < 10 do
        waited += task.wait(0.2)
    end
    local allowed = LocalPlayer:GetAttribute("SuperiorOrbAllowed")
    if allowed ~= true then
        if allowed == nil then
            warn("[SUPERIOR ORB] Falta o Script SuperiorOrbAccess em ServerScriptService.")
        end
        return
    end
end

local controlandoBolinha = false
local bolinha, velocityMotor
local velocidadeVoo = 45
local direcaoVertical = 0
local botoesTravados = true

-- Estado partilhado entre secções
local TRACKER_INTERVAL = 0.12
local trackerAccumulator = TRACKER_INTERVAL
local visibleNow = {}
local movementHistory = {}

local RED = Color3.fromRGB(235, 35, 55)
local RED_DARK = Color3.fromRGB(105, 15, 25)
local WHITE = Color3.fromRGB(238, 242, 245)
local MUTED = Color3.fromRGB(145, 150, 158)
local BLACK = Color3.fromRGB(5, 6, 9)
local PANEL = Color3.fromRGB(9, 10, 14)

local cicloCores = {
    Color3.fromRGB(245, 245, 245),
    Color3.fromRGB(235, 35, 55),
    Color3.fromRGB(65, 65, 72)
}

-- ===== ARRANQUE LIMPO: sem duplicar interface, orbe ou conexões =====
local old = PlayerGui:FindFirstChild("OrbeControlHub")
if old then old:Destroy() end
for _, child in ipairs(workspace:GetChildren()) do
    if child.Name == "SuperiorOrb" and child:GetAttribute("SuperiorOrbOwner") == LocalPlayer.UserId then
        child:Destroy()
    end
end

local connections = {}
local function track(signal, callback)
    table.insert(connections, signal:Connect(callback))
end

local gui = Instance.new("ScreenGui")
gui.Name = "OrbeControlHub"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 25
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = PlayerGui

-- SOFT FULL-SCREEN VIGNETTE: low-intensity tint plus continuous edge fades.
-- Separate corner fades overlap the side and horizontal fades to prevent empty gaps.
local screenTint = Instance.new("Frame")
screenTint.Name = "VignetteScreenTint"
screenTint.Size = UDim2.fromScale(1, 1)
screenTint.Position = UDim2.fromScale(0, 0)
screenTint.BackgroundColor3 = Color3.fromRGB(155, 18, 32)
screenTint.BackgroundTransparency = 0.978
screenTint.BorderSizePixel = 0
screenTint.Active = false
screenTint.ZIndex = 2
screenTint.Parent = gui

local VIGNETTE_RED = Color3.fromRGB(175, 20, 38)

local function addFade(name, size, position, rotation, transparencyPoints)
    local edge = Instance.new("Frame")
    edge.Name = name
    edge.Size = size
    edge.Position = position
    edge.BackgroundColor3 = VIGNETTE_RED
    edge.BackgroundTransparency = 0
    edge.BorderSizePixel = 0
    edge.Active = false
    edge.ZIndex = 3
    edge.Parent = gui

    local gradient = Instance.new("UIGradient")
    gradient.Rotation = rotation
    gradient.Color = ColorSequence.new(VIGNETTE_RED, VIGNETTE_RED)
    gradient.Transparency = NumberSequence.new(transparencyPoints)
    gradient.Parent = edge
    return edge
end

local sideFade = {
    NumberSequenceKeypoint.new(0, 0.78),
    NumberSequenceKeypoint.new(0.35, 0.88),
    NumberSequenceKeypoint.new(0.78, 0.97),
    NumberSequenceKeypoint.new(1, 1)
}
local horizontalFade = {
    NumberSequenceKeypoint.new(0, 0.84),
    NumberSequenceKeypoint.new(0.42, 0.93),
    NumberSequenceKeypoint.new(1, 1)
}
local cornerFade = {
    NumberSequenceKeypoint.new(0, 0.80),
    NumberSequenceKeypoint.new(0.45, 0.91),
    NumberSequenceKeypoint.new(1, 1)
}

addFade("VignetteLeft", UDim2.new(0, 285, 1, 0),
    UDim2.new(0, 0, 0, 0), 0, sideFade)
addFade("VignetteRight", UDim2.new(0, 285, 1, 0),
    UDim2.new(1, -285, 0, 0), 180, sideFade)

addFade("VignetteTop", UDim2.new(1, 0, 0, 180),
    UDim2.new(0, 0, 0, 0), 90, horizontalFade)
addFade("VignetteBottom", UDim2.new(1, 0, 0, 180),
    UDim2.new(0, 0, 1, -180), 270, horizontalFade)

-- Diagonal corner coverage: closes the four small gaps where edge fades meet.
addFade("VignetteCornerTL", UDim2.fromOffset(300, 190),
    UDim2.fromOffset(0, 0), 45, cornerFade)
addFade("VignetteCornerTR", UDim2.fromOffset(300, 190),
    UDim2.new(1, -300, 0, 0), 135, cornerFade)
addFade("VignetteCornerBL", UDim2.fromOffset(300, 190),
    UDim2.new(0, 0, 1, -190), -45, cornerFade)
addFade("VignetteCornerBR", UDim2.fromOffset(300, 190),
    UDim2.new(1, -300, 1, -190), -135, cornerFade)

local function corner(obj, scale)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(scale or 0.04, 0)
    c.Parent = obj
    return c
end

local function stroke(obj, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.Parent = obj
    return s
end

local function frame(parent, name, size, pos, color, transparency)
    local f = Instance.new("Frame")
    f.Name = name
    f.Size = size
    f.Position = pos
    f.BackgroundColor3 = color or BLACK
    f.BackgroundTransparency = transparency == nil and 0.22 or transparency
    f.BorderSizePixel = 0
    f.Parent = parent
    return f
end

local function label(parent, name, text, size, pos, textSize, color, font)
    local t = Instance.new("TextLabel")
    t.Name = name
    t.BackgroundTransparency = 1
    t.Size = size
    t.Position = pos
    t.Text = text
    t.TextColor3 = color or WHITE
    t.TextSize = textSize or 13
    t.Font = font or Enum.Font.GothamMedium
    t.TextXAlignment = Enum.TextXAlignment.Left
    t.TextYAlignment = Enum.TextYAlignment.Center
    t.Parent = parent
    return t
end

local function line(parent, name, size, pos, color, rotation, transparency)
    local f = frame(parent, name, size, pos, color or WHITE, transparency or 0)
    f.Rotation = rotation or 0
    return f
end

-- ===== ENTRADA PARTILHADA: um só par de eventos para arrastar, slider e ▲▼ =====
local drag = nil
local movedByDrag = {}
local sliderInput, verticalInput = nil, nil

local function isPress(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function makeDraggable(object, handle, isLocked)
    handle.Active = true
    handle.InputBegan:Connect(function(input)
        if not isPress(input) then return end
        movedByDrag[object] = nil
        if isLocked() then return end
        drag = { Input = input, Object = object, Origin = input.Position, Position = object.Position }
    end)
end

local function buttonsLocked()
    return botoesTravados
end

-- LEFT: system + live player list.
local left = frame(gui, "SystemPanel", UDim2.fromOffset(205, 229), UDim2.new(0, 12, 0.5, 0), PANEL, 0.18)
left.AnchorPoint = Vector2.new(0, 0.5)
corner(left, 0.012)
stroke(left, RED, 1.4, 0.12)
label(left, "Brand", "SUPERIOR // ORB", UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 31), 16, RED, Enum.Font.GothamBold)
label(left, "SystemState", "SYSTEM ACTIVE / LOCAL SCAN", UDim2.new(1, -20, 0, 16), UDim2.fromOffset(10, 58), 8, WHITE)
line(left, "Divider", UDim2.new(1, -20, 0, 1), UDim2.fromOffset(10, 79), RED, 0, 0.25)
label(left, "ScanTitle", "PLAYER TRACKER", UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 86), 10, WHITE, Enum.Font.GothamBold)
local playerCount = label(left, "PlayerCount", "PLAYERS: 0", UDim2.new(1, -20, 0, 15), UDim2.fromOffset(10, 105), 8, MUTED)

local list = Instance.new("ScrollingFrame")
list.Name = "PlayerList"
list.Size = UDim2.new(1, -16, 1, -132)
list.Position = UDim2.fromOffset(8, 125)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 2
list.ScrollBarImageColor3 = RED
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.Parent = left
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 3)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list

local rows = {}
local function makeRow(player)
    if rows[player] then return end
    local row = frame(list, "P_" .. player.UserId, UDim2.new(1, -4, 0, 27), UDim2.new(), BLACK, 0.12)
    corner(row, 0.08)
    local edge = frame(row, "Edge", UDim2.new(0, 3, 1, -6), UDim2.fromOffset(4, 3), RED, 0)
    corner(edge, 1)
    local nm = label(row, "Name", player.DisplayName, UDim2.new(0.58, -8, 1, 0), UDim2.fromOffset(11, 0), 9, WHITE, Enum.Font.GothamBold)
    local dist = label(row, "Distance", "--", UDim2.new(0.38, -5, 1, 0), UDim2.new(0.62, 0, 0, 0), 8, RED)
    rows[player] = {Frame = row, Name = nm, Distance = dist}
end

local function removeRow(player)
    if rows[player] then rows[player].Frame:Destroy() end
    rows[player] = nil
end

-- RIGHT: rectangular mini-map with live player names.
local right = frame(gui, "MiniMapPanel", UDim2.fromOffset(220, 220), UDim2.new(1, -18, 0.5, 0), PANEL, 0.2)
right.AnchorPoint = Vector2.new(1, 0.5)
corner(right, 1)
stroke(right, RED, 1.3, 0.12)
label(right, "MiniMapTitle", "TACTICAL MINI MAP", UDim2.new(1, -18, 0, 22), UDim2.fromOffset(10, 7), 10, WHITE, Enum.Font.GothamBold)

local miniMap = frame(right, "MiniMap", UDim2.fromOffset(174, 174), UDim2.new(0.5, -87, 0, 34), BLACK, 0.28)
corner(miniMap, 1)
miniMap.ClipsDescendants = true
stroke(miniMap, RED, 1.1, 0.22)

-- Circular tactical scope: concentric rings and crosshair.
for i = 1, 3 do
    local diameter = 174 * (i / 3)
    local ring = frame(miniMap, "RangeRing_" .. i,
        UDim2.fromOffset(diameter, diameter),
        UDim2.new(0.5, -diameter / 2, 0.5, -diameter / 2), BLACK, 1)
    corner(ring, 1)
    stroke(ring, i == 3 and RED or WHITE, i == 3 and 1.2 or 0.8, i == 3 and 0.2 or 0.72)
end
line(miniMap, "CrossV", UDim2.new(0, 1, 0.82, 0), UDim2.new(0.5, 0, 0.09, 0), WHITE, 0, 0.72)
line(miniMap, "CrossH", UDim2.new(0.82, 0, 0, 1), UDim2.new(0.09, 0, 0.5, 0), WHITE, 0, 0.72)

local mapCenter = frame(miniMap, "LocalPlayerMarker",
    UDim2.fromOffset(9, 9), UDim2.new(0.5, -4.5, 0.5, -4.5), WHITE, 0)
corner(mapCenter, 1)
stroke(mapCenter, RED, 1.2, 0)

label(right, "MapRange", "RANGE 200 ST", UDim2.new(1, -20, 0, 14),
    UDim2.new(0, 10, 1, -19), 8, MUTED, Enum.Font.GothamMedium)
local radarDots = {}
local RADAR_NAME_LIMIT = 4

-- Both side panels can be dragged by their top strip and collapsed into slim tabs.
local function makePanelMovableAndCollapsible(panel, titleText, expandedSize, collapsedSize)
    local header = frame(panel, "TabHeader", UDim2.new(1, 0, 0, 27), UDim2.fromOffset(0, 0), BLACK, 0.08)
    header.Active = true
    local title = label(header, "TabTitle", titleText, UDim2.new(1, -42, 1, 0), UDim2.fromOffset(9, 0), 9, WHITE, Enum.Font.GothamBold)
    title.TextTruncate = Enum.TextTruncate.AtEnd

    local toggle = Instance.new("TextButton")
    toggle.Name = "CollapseButton"
    toggle.Size = UDim2.fromOffset(25, 23)
    toggle.Position = UDim2.new(1, -27, 0, 2)
    toggle.BackgroundColor3 = RED_DARK
    toggle.BackgroundTransparency = 0.12
    toggle.Text = "−"
    toggle.TextColor3 = WHITE
    toggle.TextSize = 17
    toggle.Font = Enum.Font.GothamBold
    toggle.Parent = header
    corner(toggle, 0.18)
    stroke(toggle, RED, 1, 0.15)

    local expanded = true
    local originalVisible = {}
    for _, child in ipairs(panel:GetChildren()) do
        if child ~= header and child:IsA("GuiObject") then
            originalVisible[child] = child.Visible
        end
    end

    toggle.Activated:Connect(function()
        -- Se o gesto moveu o painel, não interpretar a libertação como um toque de colapso.
        if movedByDrag[panel] then
            movedByDrag[panel] = nil
            return
        end
        expanded = not expanded
        if expanded then
            panel.Size = expandedSize
            title.Text = titleText
            toggle.Text = "−"
            for child, wasVisible in pairs(originalVisible) do
                if child and child.Parent == panel then child.Visible = wasVisible end
            end
        else
            for child in pairs(originalVisible) do
                if child and child.Parent == panel then child.Visible = false end
            end
            panel.Size = collapsedSize
            title.Text = titleText
            toggle.Text = "+"
        end
    end)

    makeDraggable(panel, header, buttonsLocked)
end

makePanelMovableAndCollapsible(left, "PLAYER TRACKER", UDim2.fromOffset(205, 229), UDim2.fromOffset(42, 112))
makePanelMovableAndCollapsible(right, "TACTICAL MINI MAP", UDim2.fromOffset(220, 220), UDim2.fromOffset(42, 112))

-- CENTRAL: circular targeting HUD inspired by the supplied reference.
local center = frame(gui, "CentralHUD", UDim2.fromOffset(330, 330), UDim2.fromScale(0.5, 0.5), BLACK, 1)
center.AnchorPoint = Vector2.new(0.5, 0.5)

-- Concentric red vision bands, kept transparent so gameplay stays visible.
for index, diameter in ipairs({306, 270, 202, 158}) do
    local band = frame(center, "RedVisionBand_" .. index,
        UDim2.fromOffset(diameter, diameter),
        UDim2.new(0.5, -diameter / 2, 0.5, -diameter / 2),
        BLACK, 1)
    band.Active = false
    corner(band, 1)
    stroke(band, RED, index == 1 and 1.5 or 1, index == 1 and 0.28 or 0.52)
end

-- Short red scan spokes around the center ring.
local scanSpokes = {}
for index = 0, 11 do
    local angle = math.rad(index * 30)
    local spoke = line(center, "RedScanSpoke_" .. index,
        UDim2.fromOffset(13, 2),
        UDim2.new(0.5, math.cos(angle) * 112, 0.5, math.sin(angle) * 112),
        RED, index * 30, 0.12)
    spoke.AnchorPoint = Vector2.new(0.5, 0.5)
    spoke.Active = false
    scanSpokes[#scanSpokes + 1] = spoke
end

local outer = frame(center, "OuterRing", UDim2.fromOffset(286, 286), UDim2.new(0.5, -143, 0.5, -143), BLACK, 1)
corner(outer, 1); stroke(outer, WHITE, 1.1, 0.48)
local mid = frame(center, "MainRing", UDim2.fromOffset(236, 236), UDim2.new(0.5, -118, 0.5, -118), BLACK, 1)
corner(mid, 1); stroke(mid, RED, 2, 0.08)
local inner = frame(center, "InnerRing", UDim2.fromOffset(128, 128), UDim2.new(0.5, -64, 0.5, -64), BLACK, 1)
corner(inner, 1); stroke(inner, WHITE, 1.1, 0.28)
local core = frame(center, "Core", UDim2.fromOffset(8, 8), UDim2.new(0.5, -4, 0.5, -4), RED, 0)
corner(core, 1)
-- Four targeting brackets and cardinal guide lines.
line(center, "TopGuide", UDim2.fromOffset(1, 28), UDim2.new(0.5, 0, 0, 0), RED, 0, 0.1)
line(center, "BottomGuide", UDim2.fromOffset(1, 28), UDim2.new(0.5, 0, 1, -28), RED, 0, 0.1)
line(center, "LeftGuide", UDim2.fromOffset(28, 1), UDim2.new(0, 0, 0.5, 0), RED, 0, 0.1)
line(center, "RightGuide", UDim2.fromOffset(28, 1), UDim2.new(1, -28, 0.5, 0), RED, 0, 0.1)

for i = 0, 47 do
    local angle = math.rad(i * 7.5)
    local r1, r2 = 125, (i % 4 == 0) and 137 or 131
    local x1, y1 = 165 + math.cos(angle) * r1, 165 + math.sin(angle) * r1
    local x2, y2 = 165 + math.cos(angle) * r2, 165 + math.sin(angle) * r2
    local dx, dy = x2 - x1, y2 - y1
    local tick = line(center, "Tick_" .. i, UDim2.fromOffset(math.max(1, math.sqrt(dx*dx + dy*dy)), (i % 4 == 0) and 2 or 1), UDim2.fromOffset((x1+x2)/2, (y1+y2)/2), (i % 4 == 0) and RED or WHITE, math.deg(angle), (i % 4 == 0) and 0.05 or 0.45)
    tick.AnchorPoint = Vector2.new(0.5, 0.5)
end

label(center, "TopReadout", "SPECTRUM  //  ACTIVE", UDim2.fromOffset(160, 18), UDim2.new(0.5, -80, 0, 34), 9, WHITE, Enum.Font.GothamBold)
label(center, "BottomReadout", "ORBE LINK  •  LOCAL", UDim2.fromOffset(160, 18), UDim2.new(0.5, -80, 1, -50), 9, MUTED, Enum.Font.GothamMedium)

-- IRON-STYLE GEOMETRIC LANGUAGE: square modules, angular brackets and triangle markers.
local function hudShape(name, size, pos, rotation, color, transparency)
    local shape = frame(center, name, size, pos, color or WHITE, transparency or 0.18)
    shape.Rotation = rotation or 0
    shape.Active = false
    return shape
end

local function hudSquare(name, x, y, size, rotation)
    local square = hudShape(name, UDim2.fromOffset(size, size),
        UDim2.fromOffset(x, y), rotation or 0, BLACK, 1)
    stroke(square, RED, 1, 0.12)
    return square
end

hudSquare("ModuleTopLeft", 48, 82, 12, 0)
hudSquare("ModuleTopRight", 270, 82, 12, 45)
hudSquare("ModuleBottomLeft", 48, 236, 10, 45)
hudSquare("ModuleBottomRight", 272, 236, 10, 0)

for i, spec in ipairs({
    {x = 76, y = 104, r = 0},
    {x = 254, y = 104, r = 90},
    {x = 76, y = 224, r = -90},
    {x = 254, y = 224, r = 180}
}) do
    local bracket = frame(center, "AngularBracket_" .. i,
        UDim2.fromOffset(20, 3), UDim2.fromOffset(spec.x, spec.y), WHITE, 0.12)
    bracket.Rotation = spec.r
    local stem = frame(center, "BracketStem_" .. i,
        UDim2.fromOffset(3, 15), UDim2.fromOffset(spec.x, spec.y), RED, 0.08)
    stem.Rotation = spec.r
end

for i, spec in ipairs({
    {x = 158, y = 58, r = 0},
    {x = 158, y = 260, r = 180},
    {x = 58, y = 158, r = -90},
    {x = 260, y = 158, r = 90}
}) do
    local tri = label(center, "DirectionTriangle_" .. i, "△",
        UDim2.fromOffset(18, 18), UDim2.fromOffset(spec.x, spec.y),
        15, RED, Enum.Font.GothamBold)
    tri.Rotation = spec.r
    tri.TextXAlignment = Enum.TextXAlignment.Center
end

for i = 0, 4 do
    hudShape("TelemetryBarA_" .. i, UDim2.fromOffset(12, 2),
        UDim2.fromOffset(26 + i * 15, 42), -18, i < 3 and RED or WHITE, 0.18)
    hudShape("TelemetryBarB_" .. i, UDim2.fromOffset(12, 2),
        UDim2.fromOffset(222 + i * 15, 286), -18, i < 2 and RED or WHITE, 0.25)
end

local coreTag = label(center, "CoreTag", "CORE // 01",
    UDim2.fromOffset(70, 14), UDim2.new(0.5, -35, 0.5, 28),
    8, MUTED, Enum.Font.GothamBold)
coreTag.TextXAlignment = Enum.TextXAlignment.Center


-- EXPANSION PACK: threat compass, player analysis, motion tracker,
-- system diagnostics, friend link and active scan. Informational only.
-- Compact telemetry panel with its own independent MOVE / LOCK controls.
local infoPanel = frame(gui, "SuperiorTelemetry", UDim2.fromOffset(270, 82),
    UDim2.new(0.5, 0, 1, -16), PANEL, 0.16)
infoPanel.AnchorPoint = Vector2.new(0.5, 1)
corner(infoPanel, 0.08)
stroke(infoPanel, RED, 1.2, 0.12)
local telemetryHeader = frame(infoPanel, "TelemetryDragHeader", UDim2.new(1, -82, 0, 22),
    UDim2.fromOffset(0, 0), BLACK, 0.18)
telemetryHeader.Active = true
label(telemetryHeader, "TelemetryHeader", "SUPERIOR // TELEMETRY", UDim2.new(1, -8, 1, 0),
    UDim2.fromOffset(9, 0), 9, RED, Enum.Font.GothamBold)

local telemetryLock = Instance.new("TextButton")
telemetryLock.Name = "TelemetryLockMove"
telemetryLock.Size = UDim2.fromOffset(38, 18)
telemetryLock.Position = UDim2.new(1, -78, 0, 2)
telemetryLock.BackgroundColor3 = BLACK
telemetryLock.BackgroundTransparency = 0.08
telemetryLock.Text = "LOCK"
telemetryLock.TextColor3 = WHITE
telemetryLock.TextSize = 8
telemetryLock.Font = Enum.Font.GothamBold
telemetryLock.Parent = infoPanel
corner(telemetryLock, 0.2)
local telemetryLockStroke = stroke(telemetryLock, RED, 1, 0.12)

local telemetryMoveHint = label(infoPanel, "TelemetryMoveHint", "DRAG", UDim2.fromOffset(34, 18),
    UDim2.new(1, -38, 0, 2), 7, MUTED, Enum.Font.GothamBold)
telemetryMoveHint.TextXAlignment = Enum.TextXAlignment.Center

line(infoPanel, "TelemetryDivider", UDim2.new(1, -18, 0, 1), UDim2.fromOffset(9, 22), RED, 0, 0.35)
local compassReadout = label(infoPanel, "ThreatCompass", "COMPASS // NO CONTACT", UDim2.new(0.5, -12, 0, 15), UDim2.fromOffset(9, 26), 8, WHITE)
local analysisReadout = label(infoPanel, "PlayerAnalysis", "ANALYSIS // --", UDim2.new(0.5, -12, 0, 15), UDim2.new(0.5, 0, 0, 26), 8, WHITE)
local motionReadout = label(infoPanel, "MotionTracker", "MOTION // --", UDim2.new(0.5, -12, 0, 15), UDim2.fromOffset(9, 44), 8, MUTED)
local friendReadout = label(infoPanel, "FriendLink", "FRIEND // CHECKING", UDim2.new(0.5, -12, 0, 15), UDim2.new(0.5, 0, 0, 44), 8, MUTED)
local diagnosticsReadout = label(infoPanel, "Diagnostics", "FPS --  |  PING --", UDim2.new(1, -18, 0, 14), UDim2.fromOffset(9, 63), 7, MUTED)
for _, readout in ipairs({compassReadout, analysisReadout, motionReadout, friendReadout, diagnosticsReadout}) do
    readout.TextTruncate = Enum.TextTruncate.AtEnd
end

local telemetryLocked = true
local function refreshTelemetryLock()
    telemetryLock.Text = telemetryLocked and "LOCK" or "MOVE"
    telemetryLock.TextColor3 = telemetryLocked and WHITE or RED
    telemetryLockStroke.Color = telemetryLocked and RED or WHITE
    telemetryMoveHint.Text = telemetryLocked and "DRAG" or "MOVE"
end
telemetryLock.Activated:Connect(function()
    telemetryLocked = not telemetryLocked
    refreshTelemetryLock()
end)
refreshTelemetryLock()

makeDraggable(infoPanel, telemetryHeader, function() return telemetryLocked end)

-- Animated sweep line for the active scan display.
-- Rotation gira um objeto pelo centro dele, por isso o centro da linha é reposicionado em órbita.
local scanSweep = frame(miniMap, "ActiveScanSweep", UDim2.fromOffset(72, 1),
    UDim2.new(0.5, 36, 0.5, 0), RED, 0.18)
scanSweep.AnchorPoint = Vector2.new(0.5, 0.5)
scanSweep.ZIndex = 5

-- IsFriendsWithAsync espera pela rede, por isso nunca é chamado dentro do ciclo de desenho.
local friendCache = {}
local function friendStatus(player)
    local userId = player.UserId
    if friendCache[userId] == nil then
        friendCache[userId] = "pending"
        task.spawn(function()
            local ok, result = pcall(function() return LocalPlayer:IsFriendsWithAsync(userId) end)
            if friendCache[userId] ~= "pending" then return end -- o jogador saiu entretanto
            if ok then
                friendCache[userId] = result == true
            else
                friendCache[userId] = "unknown"
                -- Backoff simples: evita repetir pedidos de rede a cada 30 s em ligações fracas.
                task.delay(120, function()
                    if friendCache[userId] == "unknown" then friendCache[userId] = nil end
                end)
            end
        end)
    end
    return friendCache[userId]
end

local function compassDirection(fromPosition, toPosition)
    local delta = toPosition - fromPosition
    local angle = (math.deg(math.atan2(delta.X, -delta.Z)) + 360) % 360
    local directions = {"N", "NE", "E", "SE", "S", "SW", "W", "NW"}
    return directions[(math.floor((angle + 22.5) / 45) % 8) + 1]
end


-- Main pilot control and vertical controls, placed low/right to avoid the center.
local mainBtn = Instance.new("TextButton")
mainBtn.Name = "MainBtn"
mainBtn.Size = UDim2.fromOffset(76, 76)
mainBtn.Position = UDim2.new(1, -105, 1, -190)
mainBtn.BackgroundColor3 = BLACK
mainBtn.BackgroundTransparency = 0.12
mainBtn.Text = "ORBE\nPILOTAR"
mainBtn.TextColor3 = RED
mainBtn.TextSize = 12
mainBtn.Font = Enum.Font.GothamBold
mainBtn.Parent = gui
corner(mainBtn, 1); stroke(mainBtn, RED, 2, 0.05)

-- Os botões começam bloqueados. O utilizador ativa MOVE para os reposicionar.

local function tornarMovel(button)
    makeDraggable(button, button, buttonsLocked)
end

tornarMovel(mainBtn)

local function makeControl(name, text, pos)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.fromOffset(48, 48)
    b.Position = pos
    b.BackgroundColor3 = BLACK
    b.BackgroundTransparency = 0.15
    b.Text = text
    b.TextColor3 = WHITE
    b.TextSize = 18
    b.Font = Enum.Font.GothamBold
    b.Parent = gui
    corner(b, 1); stroke(b, WHITE, 1.4, 0.15)
    tornarMovel(b)
    return b
end

local upBtn = makeControl("UpBtn", "▲", UDim2.new(1, -160, 1, -180))
local downBtn = makeControl("DownBtn", "▼", UDim2.new(1, -160, 1, -122))
upBtn.Visible, downBtn.Visible = false, false

-- Dedicated lock switch: LOCK prevents accidental movement; MOVE enables dragging.
local lockBtn = Instance.new("TextButton")
lockBtn.Name = "OrbButtonsLock"
lockBtn.Size = UDim2.fromOffset(66, 30)
lockBtn.Position = UDim2.new(1, -86, 0, 112)
lockBtn.BackgroundColor3 = BLACK
lockBtn.BackgroundTransparency = 0.12
lockBtn.Text = "LOCK"
lockBtn.TextColor3 = WHITE
lockBtn.TextSize = 11
lockBtn.Font = Enum.Font.GothamBold
lockBtn.Parent = gui
corner(lockBtn, 0.22)
local lockStroke = stroke(lockBtn, RED, 1.5, 0.08)

local function refreshLockButton()
    lockBtn.Text = botoesTravados and "LOCK" or "MOVE"
    lockBtn.TextColor3 = botoesTravados and WHITE or RED
    lockStroke.Color = botoesTravados and RED or WHITE
end

lockBtn.Activated:Connect(function()
    if movedByDrag[lockBtn] then return end -- foi um arrasto, não um toque
    botoesTravados = not botoesTravados
    telemetryLocked = botoesTravados
    refreshTelemetryLock()
    refreshLockButton()
end)
refreshLockButton()

-- Global drag helper: every movable module obeys the same LOCK / MOVE switch.
local function makeObjectDraggable(object, handle)
    makeDraggable(object, handle or object, buttonsLocked)
end

-- The lock control itself can be repositioned while MOVE is active.
makeObjectDraggable(lockBtn)

-- ORB SPEED SLIDER: arraste o marcador para ajustar a velocidade de voo.
local speedPanel = frame(gui, "OrbSpeedPanel", UDim2.fromOffset(184, 42),
    UDim2.new(0.5, 0, 1, -104), BLACK, 0.16) -- acima da telemetria, sem a tapar
speedPanel.AnchorPoint = Vector2.new(0.5, 1)
corner(speedPanel, 0.18)
stroke(speedPanel, RED, 1.1, 0.18)
local speedTitle = label(speedPanel, "OrbSpeedTitle", "ORBE SPEED  //  45",
    UDim2.new(1, -12, 0, 15), UDim2.fromOffset(8, 2), 9, WHITE, Enum.Font.GothamBold)
makeObjectDraggable(speedPanel, speedTitle)
local speedTrack = frame(speedPanel, "SpeedTrack", UDim2.new(1, -24, 0, 5),
    UDim2.fromOffset(12, 27), MUTED, 0.25)
corner(speedTrack, 1)
local speedFill = frame(speedTrack, "SpeedFill", UDim2.new(0, 0, 1, 0),
    UDim2.fromOffset(0, 0), RED, 0)
corner(speedFill, 1)
local speedKnob = Instance.new("TextButton")
speedKnob.Name = "SpeedKnob"
speedKnob.Size = UDim2.fromOffset(15, 15)
speedKnob.AnchorPoint = Vector2.new(0.5, 0.5)
speedKnob.Position = UDim2.new(0, 0, 0.5, 0)
speedKnob.BackgroundColor3 = WHITE
speedKnob.Text = ""
speedKnob.AutoButtonColor = false
speedKnob.Parent = speedTrack
corner(speedKnob, 1)
stroke(speedKnob, RED, 1.2, 0)

local minOrbSpeed, maxOrbSpeed = 15, 120
local function setOrbSpeedFromX(x)
    local width = math.max(speedTrack.AbsoluteSize.X, 1)
    local alpha = math.clamp((x - speedTrack.AbsolutePosition.X) / width, 0, 1)
    velocidadeVoo = math.floor(minOrbSpeed + (maxOrbSpeed - minOrbSpeed) * alpha + 0.5)
    speedFill.Size = UDim2.new(alpha, 0, 1, 0)
    speedKnob.Position = UDim2.new(alpha, 0, 0.5, 0)
    speedTitle.Text = "ORBE SPEED  //  " .. tostring(velocidadeVoo)
end
-- Área de toque maior que a barra (5 px é muito pouco num telemóvel).
local speedHitArea = Instance.new("TextButton")
speedHitArea.Name = "SpeedHitArea"
speedHitArea.Size = UDim2.new(1, -16, 0, 22)
speedHitArea.Position = UDim2.fromOffset(8, 18)
speedHitArea.BackgroundTransparency = 1
speedHitArea.Text = ""
speedHitArea.ZIndex = 3
speedHitArea.Parent = speedPanel
speedHitArea.InputBegan:Connect(function(input)
    if isPress(input) and not sliderInput then
        sliderInput = input
        setOrbSpeedFromX(input.Position.X)
    end
end)
local initialSpeedAlpha = (velocidadeVoo - minOrbSpeed) / (maxOrbSpeed - minOrbSpeed)
speedFill.Size = UDim2.new(initialSpeedAlpha, 0, 1, 0)
speedKnob.Position = UDim2.new(initialSpeedAlpha, 0, 0.5, 0)

local function bindVertical(button, value)
    button.InputBegan:Connect(function(input)
        if isPress(input) and not verticalInput then
            verticalInput = input
            direcaoVertical = value
        end
    end)
end
bindVertical(upBtn, 1)
bindVertical(downBtn, -1)

-- O rato usa um InputObject diferente para mover; o toque mantém o mesmo do início ao fim.
-- Assim o dedo do joystick não arrasta painéis nem mexe no slider.
local function movesPointer(input, held)
    return input == held or (held.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement)
end
local function releasesPointer(input, held)
    return input == nil or input == held or (held.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1)
end
track(UserInputService.InputChanged, function(input)
    if drag and movesPointer(input, drag.Input) then
        local delta = input.Position - drag.Origin
        if delta.Magnitude > 5 then movedByDrag[drag.Object] = true end
        if movedByDrag[drag.Object] then
            local start = drag.Position
            drag.Object.Position = UDim2.new(start.X.Scale, start.X.Offset + delta.X,
                start.Y.Scale, start.Y.Offset + delta.Y)
        end
    end
    if sliderInput and movesPointer(input, sliderInput) then
        setOrbSpeedFromX(input.Position.X)
    end
end)
local function release(input)
    if drag and releasesPointer(input, drag.Input) then drag = nil end
    if sliderInput and releasesPointer(input, sliderInput) then sliderInput = nil end
    if verticalInput and releasesPointer(input, verticalInput) then
        verticalInput = nil
        direcaoVertical = 0
    end
end
track(UserInputService.InputEnded, function(input) release(input) end)
track(UserInputService.WindowFocusReleased, function() release(nil) end)

-- Screen-space player identification rings.
local markers = {}
local function makeMarker(player)
    if markers[player] then return end
    local holder = frame(gui, "Marker_" .. player.UserId, UDim2.fromOffset(116, 62), UDim2.fromOffset(0, 0), BLACK, 1)
    holder.Visible = false
    local ring = frame(holder, "Ring", UDim2.fromOffset(34, 34), UDim2.new(0.5, -17, 0, 16), BLACK, 1)
    corner(ring, 1); stroke(ring, RED, 1.5, 0.05)
    local centerDot = frame(ring, "Dot", UDim2.fromOffset(4, 4), UDim2.new(0.5, -2, 0.5, -2), WHITE, 0)
    corner(centerDot, 1)
    local nm = label(holder, "Name", player.DisplayName, UDim2.new(1, 0, 0, 16), UDim2.new(), 11, WHITE, Enum.Font.GothamBold)
    nm.TextXAlignment = Enum.TextXAlignment.Center
    local ds = label(holder, "Distance", "-- studs", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 1, -13), 9, RED)
    ds.TextXAlignment = Enum.TextXAlignment.Center
    markers[player] = {Frame = holder, Name = nm, Distance = ds}
end

local function removeMarker(player)
    if markers[player] then markers[player].Frame:Destroy() end
    markers[player] = nil
    removeRow(player)
    if radarDots[player] then
        radarDots[player].Dot:Destroy()
        radarDots[player].Name:Destroy()
    end
    radarDots[player] = nil
    visibleNow[player] = nil
    friendCache[player.UserId] = nil
end

local function addPlayer(player)
    if player ~= LocalPlayer then
        makeMarker(player)
        makeRow(player)
    end
end
track(Players.PlayerAdded, addPlayer)
track(Players.PlayerRemoving, removeMarker)
for _, p in ipairs(Players:GetPlayers()) do
    addPlayer(p)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function clearSight(targetCharacter, targetRoot)
    local camera = workspace.CurrentCamera
    if not camera or not targetCharacter or not targetCharacter.Parent or not targetRoot or not targetRoot.Parent then
        return false
    end

    -- Nunca incluir nil nem referências a instâncias já destruídas no filtro.
    local filter = {}
    local localCharacter = LocalPlayer.Character
    if localCharacter and localCharacter.Parent then
        table.insert(filter, localCharacter)
    end
    if targetCharacter.Parent then
        table.insert(filter, targetCharacter)
    end
    if bolinha and bolinha.Parent then
        table.insert(filter, bolinha)
    end
    rayParams.FilterDescendantsInstances = filter

    local direction = targetRoot.Position - camera.CFrame.Position
    return workspace:Raycast(camera.CFrame.Position, direction, rayParams) == nil
end

local function createOrb()
    if bolinha and bolinha.Parent then return end
    bolinha = Instance.new("Part")
    bolinha.Name = "SuperiorOrb"
    bolinha:SetAttribute("SuperiorOrbOwner", LocalPlayer.UserId)
    bolinha.Shape = Enum.PartType.Ball
    bolinha.Size = Vector3.new(1.3, 1.3, 1.3)
    bolinha.Material = Enum.Material.Neon
    bolinha.Color = RED
    bolinha.CanCollide = false
    bolinha.CanQuery = false
    bolinha.CanTouch = false
    bolinha.CastShadow = false
    bolinha.Anchored = false
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then bolinha.CFrame = root.CFrame * CFrame.new(2.5, 2, 2.5) end
    bolinha.Parent = workspace

    local att = Instance.new("Attachment")
    att.Parent = bolinha
    velocityMotor = Instance.new("LinearVelocity")
    velocityMotor.Attachment0 = att
    velocityMotor.MaxForce = 100000
    velocityMotor.RelativeTo = Enum.ActuatorRelativeTo.World
    velocityMotor.Parent = bolinha

    local antiGrav = Instance.new("VectorForce")
    antiGrav.Attachment0 = att
    antiGrav.RelativeTo = Enum.ActuatorRelativeTo.World
    antiGrav.ApplyAtCenterOfMass = true
    antiGrav.Force = Vector3.new(0, bolinha:GetMass() * workspace.Gravity, 0)
    antiGrav.Parent = bolinha
end

-- Chamado sempre que o observador muda (personagem <-> orbe).
local function observerChanged()
    table.clear(movementHistory)
    table.clear(visibleNow)
    trackerAccumulator = TRACKER_INTERVAL -- atualiza radar e lista já no próximo frame
end

local pilotRoot, pilotRootWasAnchored, pilotDied = nil, false, nil

local function stopPilot()
    if not controlandoBolinha then return end
    controlandoBolinha = false
    direcaoVertical, verticalInput = 0, nil
    if pilotDied then pilotDied:Disconnect(); pilotDied = nil end
    if pilotRoot and pilotRoot.Parent then pilotRoot.Anchored = pilotRootWasAnchored end
    pilotRoot = nil
    mainBtn.Text = "ORBE\nPILOTAR"
    mainBtn.TextColor3 = RED
    upBtn.Visible, downBtn.Visible = false, false
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local cam = workspace.CurrentCamera
    if cam and hum then cam.CameraSubject = hum end
    observerChanged()
end

local function startPilot()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 then return end
    createOrb()
    pilotRoot, pilotRootWasAnchored = root, root.Anchored
    root.Anchored = true
    bolinha.CFrame = root.CFrame * CFrame.new(0, 4, -5)
    controlandoBolinha = true
    pilotDied = hum.Died:Connect(stopPilot)
    mainBtn.Text = "RETURN"
    mainBtn.TextColor3 = WHITE
    upBtn.Visible, downBtn.Visible = true, true
    local cam = workspace.CurrentCamera
    if cam then cam.CameraSubject = bolinha end
    observerChanged()
end

local function togglePilot()
    if controlandoBolinha then stopPilot() else startPilot() end
end

mainBtn.Activated:Connect(function()
    if movedByDrag[mainBtn] then return end
    togglePilot()
end)
track(LocalPlayer.CharacterRemoving, function() stopPilot() end)

local function updateRadar(player, targetRoot, observerCFrame)
    local item = radarDots[player]
    if not item then
        local dot = frame(miniMap, "PlayerDot_" .. player.UserId,
            UDim2.fromOffset(6, 6), UDim2.fromOffset(0, 0), RED, 0)
        corner(dot, 1)
        local name = label(miniMap, "PlayerName_" .. player.UserId,
            player.DisplayName, UDim2.fromOffset(66, 14), UDim2.fromOffset(0, 0),
            8, WHITE, Enum.Font.GothamBold)
        name.TextStrokeTransparency = 0.55
        name.TextTruncate = Enum.TextTruncate.AtEnd
        item = {Dot = dot, Name = name, Distance = math.huge}
        radarDots[player] = item
    end

    local relative = observerCFrame:PointToObjectSpace(targetRoot.Position)
    local range = 200
    local x = relative.X / range
    local z = relative.Z / range
    local magnitude = math.sqrt(x * x + z * z)
    local maxRadius = 0.43
    if magnitude > maxRadius then
        x = x / magnitude * maxRadius
        z = z / magnitude * maxRadius
    end
    local px = 0.5 + x
    local py = 0.5 + z

    item.Distance = (targetRoot.Position - observerCFrame.Position).Magnitude
    item.Dot.Position = UDim2.new(px, -3, py, -3)
    item.Name.Position = UDim2.new(px, 5, py, -8)
    item.Name.Text = player.DisplayName
    item.Dot.Visible = true
    item.Name.Visible = true
end


-- [[ V27: AWARENESS CORE / LOCAL MEMORY / GHOST TRACE / HUD PROFILES ]]
local awarenessPanel = frame(gui, "AwarenessCorePanel", UDim2.fromOffset(190, 118),
    UDim2.new(0, 10, 1, -80), PANEL, 0.18)
awarenessPanel.AnchorPoint = Vector2.new(0, 1)
stroke(awarenessPanel, RED, 1, 0.28)
corner(awarenessPanel, 0.08)
label(awarenessPanel, "AwarenessTitle", "SUPERIOR // AWARENESS", UDim2.new(1, -12, 0, 18), UDim2.fromOffset(7, 5), 9, WHITE, Enum.Font.GothamBold)
local awarenessDragHandle = awarenessPanel:FindFirstChild("AwarenessTitle")
if awarenessDragHandle then makeObjectDraggable(awarenessPanel, awarenessDragHandle) end
local awarenessStatus = label(awarenessPanel, "AwarenessStatus", "ENVIRONMENT // INITIALIZING", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(7, 25), 8, MUTED)
local memoryStatus = label(awarenessPanel, "MemoryStatus", "MEMORY // 0 CHECKPOINTS", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(7, 42), 8, MUTED)
local profileStatus = label(awarenessPanel, "ProfileStatus", "PROFILE // STANDARD", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(7, 59), 8, WHITE)
-- Mensagens com tempo mínimo no ecrã (antes eram substituídas no mesmo instante).
local statusHoldUntil = 0
local function setAwareness(text, color, holdSeconds)
    if holdSeconds then
        statusHoldUntil = os.clock() + holdSeconds
    elseif os.clock() < statusHoldUntil then
        return
    end
    awarenessStatus.Text = text
    awarenessStatus.TextColor3 = color
end
local function coreButton(name, text, x, width)
    local b = Instance.new("TextButton")
    b.Name = name; b.Size = UDim2.fromOffset(width, 25); b.Position = UDim2.fromOffset(x, 86)
    b.BackgroundColor3 = BLACK; b.BackgroundTransparency = 0.12; b.BorderSizePixel = 0
    b.Text = text; b.TextColor3 = WHITE; b.TextSize = 8; b.Font = Enum.Font.GothamBold
    b.Parent = awarenessPanel; corner(b, 0.18); stroke(b, RED, 1, 0.3)
    return b
end
local memoryButton = coreButton("SaveCheckpoint", "SAVE", 4, 40)
local recallButton = coreButton("RecallCheckpoint", "RECALL", 50, 40)
local profileButton = coreButton("CycleProfile", "PROFILE", 96, 40)
local traceButton = coreButton("GhostTraceToggle", "TRACE", 142, 40)
local checkpoints = {}
local profileNames = {"STANDARD", "EXPLORER", "COMPACT"}
local profileIndex = 1
local ghostTraceEnabled = false
local ghostDots = {}
local lastCheckpoint = 0
local function updateProfile()
    local name = profileNames[profileIndex]
    profileStatus.Text = "PROFILE // " .. name
    if name == "COMPACT" then
        awarenessPanel.Size = UDim2.fromOffset(190, 106)
        memoryStatus.Visible = false
        memoryButton.Visible = false
        recallButton.Visible = false
        profileButton.Position = UDim2.fromOffset(37, 78)
        traceButton.Position = UDim2.fromOffset(98, 78)
    else
        awarenessPanel.Size = UDim2.fromOffset(190, 118)
        memoryStatus.Visible = true
        memoryButton.Visible = true
        recallButton.Visible = true
        memoryButton.Position = UDim2.fromOffset(4, 86)
        recallButton.Position = UDim2.fromOffset(50, 86)
        profileButton.Position = UDim2.fromOffset(96, 86)
        traceButton.Position = UDim2.fromOffset(142, 86)
    end
end
memoryButton.Activated:Connect(function()
    local ch = LocalPlayer.Character
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    if not root then
        setAwareness("MEMORY // NO CHARACTER", MUTED, 2)
        return
    end
    table.insert(checkpoints, {Position = root.Position, Time = os.clock()})
    if #checkpoints > 20 then table.remove(checkpoints, 1) end
    memoryStatus.Text = "MEMORY // " .. tostring(#checkpoints) .. " CHECKPOINTS"
    setAwareness("MEMORY // POSITION SAVED", WHITE, 2)
end)

recallButton.Activated:Connect(function()
    local checkpoint = checkpoints[#checkpoints]
    if not checkpoint then
        setAwareness("MEMORY // NO CHECKPOINT", MUTED, 2)
        return
    end
    if not controlandoBolinha or not bolinha or not bolinha.Parent then
        setAwareness("MEMORY // PILOT ORB TO RECALL", MUTED, 2)
        return
    end
    bolinha.AssemblyLinearVelocity = Vector3.zero
    bolinha.CFrame = CFrame.new(checkpoint.Position + Vector3.new(0, 3, 0))
    setAwareness("MEMORY // ORB RECALLED", WHITE, 2)
end)

profileButton.Activated:Connect(function()
    profileIndex = profileIndex % #profileNames + 1
    updateProfile()
end)
traceButton.Activated:Connect(function()
    ghostTraceEnabled = not ghostTraceEnabled
    traceButton.Text = ghostTraceEnabled and "TRACE ON" or "TRACE OFF"
    for _, dot in ipairs(ghostDots) do dot.Visible = ghostTraceEnabled end
end)
for i = 1, 12 do
    local dot = frame(gui, "GhostTraceDot" .. i, UDim2.fromOffset(5, 5), UDim2.fromOffset(0, 0), RED, 0.12)
    corner(dot, 1); dot.Visible = false; dot.ZIndex = 30
    ghostDots[i] = dot
end
updateProfile()

-- Global HUD visibility switch: one compact control remains available to reopen it.
local hudHidden = false
local savedHudVisibility = {}
local hudToggle = Instance.new("TextButton")
hudToggle.Name = "HudVisibilityToggle"
hudToggle.Size = UDim2.fromOffset(54, 28)
hudToggle.Position = UDim2.new(1, -64, 0, 76)
hudToggle.BackgroundColor3 = BLACK
hudToggle.BackgroundTransparency = 0.12
hudToggle.BorderSizePixel = 0
hudToggle.Text = "HIDE"
hudToggle.TextColor3 = WHITE
hudToggle.TextSize = 10
hudToggle.Font = Enum.Font.GothamBold
hudToggle.ZIndex = 100
hudToggle.Parent = gui
corner(hudToggle, 0.2)
stroke(hudToggle, RED, 1.2, 0.12)
makeObjectDraggable(hudToggle)
hudToggle.Activated:Connect(function()
    if movedByDrag[hudToggle] then return end
    hudHidden = not hudHidden
    if hudHidden then
        table.clear(savedHudVisibility)
        for _, child in ipairs(gui:GetChildren()) do
            if child:IsA("GuiObject") and child ~= hudToggle then
                savedHudVisibility[child] = child.Visible
                child.Visible = false
            end
        end
    else
        for child, wasVisible in pairs(savedHudVisibility) do
            if child and child.Parent == gui then child.Visible = wasVisible end
        end
        table.clear(savedHudVisibility)
        upBtn.Visible, downBtn.Visible = controlandoBolinha, controlandoBolinha
        trackerAccumulator = TRACKER_INTERVAL
    end
    hudToggle.Text = hudHidden and "SHOW" or "HIDE"
end)


-- SUPERIOR ORB // RADIAL COMMAND MENU (mobile-first, existing red/white/black theme)
local radialOpen = false -- começa fechado; abre no botão ORB
local radialMenu = Instance.new("Frame")
radialMenu.Name = "SuperiorRadialMainMenu"
radialMenu.Size = UDim2.fromOffset(292, 292)
radialMenu.AnchorPoint = Vector2.new(0.5, 0.5)
radialMenu.Position = UDim2.fromScale(0.5, 0.5)
radialMenu.BackgroundTransparency = 1
radialMenu.ZIndex = 80
radialMenu.Visible = radialOpen
radialMenu.Parent = gui

local radialRing = Instance.new("Frame")
radialRing.Name = "RadialEnergyRing"
radialRing.Size = UDim2.fromOffset(238, 238)
radialRing.AnchorPoint = Vector2.new(0.5, 0.5)
radialRing.Position = UDim2.fromScale(0.5, 0.5)
radialRing.BackgroundColor3 = BLACK
radialRing.BackgroundTransparency = 0.52
radialRing.BorderSizePixel = 0
radialRing.ZIndex = 80
radialRing.Parent = radialMenu
corner(radialRing, 1)
stroke(radialRing, RED, 2, 0.18)

local radialCore = Instance.new("TextButton")
radialCore.Name = "RadialCoreToggle"
radialCore.Size = UDim2.fromOffset(82, 82)
radialCore.AnchorPoint = Vector2.new(0.5, 0.5)
radialCore.Position = UDim2.fromScale(0.5, 0.5)
radialCore.BackgroundColor3 = BLACK
radialCore.BackgroundTransparency = 0.08
radialCore.BorderSizePixel = 0
radialCore.Text = "SUPERIOR\nORB"
radialCore.TextColor3 = WHITE
radialCore.TextSize = 11
radialCore.Font = Enum.Font.GothamBold
radialCore.ZIndex = 83
radialCore.Parent = radialMenu
corner(radialCore, 1)
stroke(radialCore, RED, 2.2, 0.05)

local radialDragHandle = Instance.new("TextButton")
radialDragHandle.Name = "RadialMenuDragHandle"
radialDragHandle.Size = UDim2.fromOffset(104, 20)
radialDragHandle.AnchorPoint = Vector2.new(0.5, 0.5)
radialDragHandle.Position = UDim2.new(0.5, 0, 0, 10)
radialDragHandle.BackgroundColor3 = BLACK
radialDragHandle.BackgroundTransparency = 0.18
radialDragHandle.Text = "COMMAND // MOVE"
radialDragHandle.TextColor3 = WHITE
radialDragHandle.TextSize = 8
radialDragHandle.Font = Enum.Font.GothamBold
radialDragHandle.ZIndex = 85
radialDragHandle.Parent = radialMenu
corner(radialDragHandle, 0.35)
stroke(radialDragHandle, RED, 1, 0.15)
makeObjectDraggable(radialMenu, radialDragHandle)

local radialLauncher = Instance.new("TextButton")
radialLauncher.Name = "RadialMenuLauncher"
radialLauncher.Size = UDim2.fromOffset(48, 48)
radialLauncher.Position = UDim2.new(0, 14, 1, -70)
radialLauncher.BackgroundColor3 = BLACK
radialLauncher.BackgroundTransparency = 0.12
radialLauncher.BorderSizePixel = 0
radialLauncher.Text = "ORB"
radialLauncher.TextColor3 = RED
radialLauncher.TextSize = 11
radialLauncher.Font = Enum.Font.GothamBold
radialLauncher.ZIndex = 101
radialLauncher.Parent = gui
corner(radialLauncher, 1)
stroke(radialLauncher, RED, 2, 0.08)

local radialItems = {
    {name = "PILOT", action = togglePilot},
    {name = "RADAR", action = function()
        right.Visible = true
        setAwareness("LOCATION // RADAR ACTIVE", WHITE, 2)
    end},
    {name = "TRACK", action = function() left.Visible = true end},
    {name = "DATA", action = function() infoPanel.Visible = true end},
    {name = "CORE", action = function() awarenessPanel.Visible = true end},
    {name = "TRACE", action = function()
        awarenessPanel.Visible = true
        ghostTraceEnabled = true
        traceButton.Text = "TRACE ON"
        for _, dot in ipairs(ghostDots) do dot.Visible = true end
        setAwareness("TRACE // ACTIVE", RED, 2)
    end},
}

for index, item in ipairs(radialItems) do
    local angle = math.rad(-90 + (index - 1) * 60)
    local radius = 108
    local node = Instance.new("TextButton")
    node.Name = "RadialNode_" .. item.name
    node.Size = UDim2.fromOffset(70, 42)
    node.AnchorPoint = Vector2.new(0.5, 0.5)
    node.Position = UDim2.new(0.5, math.cos(angle) * radius, 0.5, math.sin(angle) * radius)
    node.BackgroundColor3 = BLACK
    node.BackgroundTransparency = 0.08
    node.BorderSizePixel = 0
    node.Text = item.name
    node.TextColor3 = WHITE
    node.TextSize = 10
    node.Font = Enum.Font.GothamBold
    node.ZIndex = 84
    node.Parent = radialMenu
    -- Each command receives a distinct geometric silhouette, all in the HUD palette.
    local shapes = {
        {radius = 1, rotation = 0, stroke = 2.0},       -- PILOT: circle
        {radius = 0.12, rotation = 0, stroke = 1.8},    -- RADAR: square
        {radius = 0.48, rotation = 0, stroke = 1.5},    -- TRACK: rounded capsule
        {radius = 0.08, rotation = 0, stroke = 1.7},    -- DATA: technical square
        {radius = 0.28, rotation = 0, stroke = 2.1},   -- CORE: rounded core
        {radius = 1, rotation = 0, stroke = 1.8},      -- TRACE: circular pulse
    }
    local shape = shapes[index]
    corner(node, shape.radius)
    node.Rotation = shape.rotation
    stroke(node, index == 5 and WHITE or RED, shape.stroke, 0.10)
    if index == 2 then
        node.Text = "◇\nRADAR"
    elseif index == 3 then
        node.Text = "▱\nTRACK"
    elseif index == 4 then
        node.Text = "▦\nDATA"
    elseif index == 5 then
        node.Text = "⬡\nCORE"
    elseif index == 6 then
        node.Text = "◎\nTRACE"
    else
        node.Text = "●\nPILOT"
    end
    node.TextSize = 9
    node.Activated:Connect(item.action)
end

radialCore.Activated:Connect(function()
    radialOpen = false
    radialMenu.Visible = false
end)
radialLauncher.Activated:Connect(function()
    radialOpen = not radialOpen
    radialMenu.Visible = radialOpen
end)

-- ===== ESCALA PARA ECRÃS PEQUENOS (desktop fica igual) =====
do
    local scaled = {}
    for object, minimum in pairs({
        [left] = 0.6, [right] = 0.6, [center] = 0.6, [awarenessPanel] = 0.7,
        [infoPanel] = 0.75, [speedPanel] = 0.8, [radialMenu] = 0.85,
    }) do
        local uiScale = Instance.new("UIScale")
        uiScale.Parent = object
        scaled[uiScale] = minimum
    end
    local compact = false
    local function applyScale()
        local size = gui.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 then return end
        -- Ecrãs baixos (telemóvel deitado): o minimapa sobe e o painel awareness passa para o lado da lista.
        -- Só reposiciona quando muda de tipo de ecrã, para não desfazer o que arrastaste.
        local isCompact = size.Y < 500
        if isCompact ~= compact then
            compact = isCompact
            right.AnchorPoint = Vector2.new(1, compact and 0 or 0.5)
            right.Position = compact and UDim2.new(1, -100, 0, 10) or UDim2.new(1, -18, 0.5, 0)
            awarenessPanel.Position = compact and UDim2.new(0, 150, 1, -80) or UDim2.new(0, 10, 1, -80)
        end
        local factor = math.min(size.X / 1000, size.Y / 640)
        for uiScale, minimum in pairs(scaled) do
            uiScale.Scale = math.clamp(factor, minimum, 1)
        end
    end
    track(gui:GetPropertyChangedSignal("AbsoluteSize"), applyScale)
    applyScale()
end

-- ===== RADAR, LISTA E MARCADORES =====
local fpsSmoothed = 60
local telemetryAccumulator = 0
local cachedPingText = "--"

local function flatDirection(vector, fallback)
    local flat = Vector3.new(vector.X, 0, vector.Z)
    if flat.Magnitude < 0.001 then flat = Vector3.new(fallback.X, 0, fallback.Z) end
    if flat.Magnitude < 0.001 then return Vector3.new(0, 0, -1) end
    return flat.Unit
end

local function truncateName(text, maxChars)
    local cut = utf8.offset(text, maxChars + 1) -- não parte acentos nem emojis a meio
    return cut and string.sub(text, 1, cut - 1) or text
end

local function hideMarkers()
    for _, marker in pairs(markers) do
        marker.Root = nil
        marker.Frame.Visible = false
    end
end

local function placeMarker(camera, marker)
    local root = marker.Root
    if hudHidden or not root or not root.Parent then
        marker.Frame.Visible = false
        return
    end
    local screenPos, onScreen = camera:WorldToViewportPoint(root.Position + Vector3.new(0, 3, 0))
    local visible = onScreen and screenPos.Z > 0
    marker.Frame.Visible = visible
    if visible then
        marker.Frame.Position = UDim2.fromOffset(screenPos.X - 58, screenPos.Y - 31)
    end
end

local function updateTracker(camera, observerCFrame)
    local observerPosition = observerCFrame.Position
    local count, visibleCount = 0, 0
    local nearestPlayer, nearestRoot, nearestHum, nearestDistance
    for player, marker in pairs(markers) do
        local targetChar = player.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        local hum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
        local row = rows[player]

        if targetRoot and hum and hum.Health > 0 then
            count += 1
            local dist = (targetRoot.Position - observerPosition).Magnitude
            if not nearestDistance or dist < nearestDistance then
                nearestPlayer, nearestRoot, nearestHum, nearestDistance = player, targetRoot, hum, dist
            end
            if row then
                row.Distance.Text = string.format("%d st", math.floor(dist + 0.5))
            end

            local screenPos, onScreen = camera:WorldToViewportPoint(targetRoot.Position + Vector3.new(0, 3, 0))
            if onScreen and screenPos.Z > 0 and clearSight(targetChar, targetRoot) then
                visibleCount += 1
                if not visibleNow[player] then
                    setAwareness("ENVIRONMENT // NEW CONTACT", RED, 1.5)
                end
                visibleNow[player] = true
                marker.Root = targetRoot
                marker.Name.Text = player.DisplayName
                marker.Distance.Text = string.format("%d studs", math.floor(dist + 0.5))
            else
                visibleNow[player] = nil
                marker.Root = nil
            end
            updateRadar(player, targetRoot, observerCFrame)
        else
            marker.Root = nil
            visibleNow[player] = nil
            if row then row.Distance.Text = "NO SIGNAL" end
            if radarDots[player] then
                radarDots[player].Dot.Visible = false
                radarDots[player].Name.Visible = false
            end
        end
    end

    -- Keep every radar dot, but show only the four closest labels to prevent overlap.
    local rankedRadar = {}
    for _, item in pairs(radarDots) do
        if item.Dot.Visible then table.insert(rankedRadar, item) end
    end
    table.sort(rankedRadar, function(a, b) return a.Distance < b.Distance end)
    for index, item in ipairs(rankedRadar) do
        item.Name.Visible = index <= RADAR_NAME_LIMIT
    end

    if visibleCount == 0 then
        setAwareness("ENVIRONMENT // CLEAR", MUTED)
    else
        setAwareness("VISIBLE CONTACTS // " .. tostring(visibleCount), RED)
    end
    playerCount.Text = "PLAYERS: " .. tostring(count)

    if nearestPlayer and nearestRoot and nearestHum then
        compassReadout.Text = "COMPASS // " .. compassDirection(observerPosition, nearestRoot.Position)
        analysisReadout.Text = string.format("ANALYSIS // %s %d%%", truncateName(nearestPlayer.DisplayName, 10),
            math.floor((nearestHum.Health / math.max(nearestHum.MaxHealth, 1)) * 100 + 0.5))
        motionReadout.Text = string.format("MOTION // %.1f ST/S", nearestRoot.AssemblyLinearVelocity.Magnitude)
        local status = friendStatus(nearestPlayer)
        friendReadout.Text = "FRIEND // " .. (status == true and "YES" or status == false and "NO"
            or status == "pending" and "CHECKING" or "UNKNOWN")
        friendReadout.TextColor3 = status == true and WHITE or status == false and RED or MUTED
    else
        compassReadout.Text = "COMPASS // NO CONTACT"
        analysisReadout.Text = "ANALYSIS // --"
        motionReadout.Text = "MOTION // --"
        friendReadout.Text = "FRIEND // NO CONTACT"
        friendReadout.TextColor3 = MUTED
    end
end

track(RunService.RenderStepped, function(dt)
    if dt > 0 then fpsSmoothed = fpsSmoothed * 0.9 + (1 / dt) * 0.1 end
    local sweep = math.rad((os.clock() * 95) % 360)
    scanSweep.Position = UDim2.new(0.5, math.cos(sweep) * 36, 0.5, math.sin(sweep) * 36)
    scanSweep.Rotation = math.deg(sweep)
    local scanRotation = (os.clock() * 22) % 360
    for index, spoke in ipairs(scanSpokes) do
        local angle = (index - 1) * 30 + scanRotation
        local radians = math.rad(angle)
        spoke.Position = UDim2.new(0.5, math.cos(radians) * 112, 0.5, math.sin(radians) * 112)
        spoke.Rotation = angle
    end

    local camera = workspace.CurrentCamera
    local char = LocalPlayer.Character
    local myRoot = char and char:FindFirstChild("HumanoidRootPart")

    -- Se a orbe se perder durante a pilotagem, devolve o controlo ao personagem.
    if controlandoBolinha and not (bolinha and bolinha.Parent) then stopPilot() end

    if not camera or not myRoot then
        hideMarkers() -- sem isto os marcadores ficavam parados no ecrã durante o respawn
        for _, dot in ipairs(ghostDots) do dot.Visible = false end
        return
    end

    -- Radar e proximidade usam o observador ativo: a orbe (virada como a câmara) ou o personagem.
    local piloting = controlandoBolinha
    local observerPosition = piloting and bolinha.Position or myRoot.Position
    local heading
    if piloting then
        heading = flatDirection(camera.CFrame.LookVector, camera.CFrame.UpVector)
    else
        heading = flatDirection(myRoot.CFrame.LookVector, myRoot.CFrame.UpVector)
    end
    local observerCFrame = CFrame.lookAt(observerPosition, observerPosition + heading)

    -- Keep a short local movement history for the optional on-screen ghost trace.
    if os.clock() - lastCheckpoint >= 0.22 then
        lastCheckpoint = os.clock()
        table.insert(movementHistory, observerPosition)
        if #movementHistory > 12 then table.remove(movementHistory, 1) end
    end
    for i, dot in ipairs(ghostDots) do
        local pos = ghostTraceEnabled and not hudHidden and movementHistory[i]
        if pos then
            local projected, onScreen = camera:WorldToViewportPoint(pos + Vector3.new(0, 1.5, 0))
            dot.Visible = onScreen and projected.Z > 0
            if dot.Visible then dot.Position = UDim2.fromOffset(projected.X - 2, projected.Y - 2) end
            dot.BackgroundTransparency = 0.15 + (1 - i / 12) * 0.7 -- o ponto mais antigo fica mais apagado
        else
            dot.Visible = false
        end
    end

    trackerAccumulator += dt
    if trackerAccumulator >= TRACKER_INTERVAL then
        trackerAccumulator %= TRACKER_INTERVAL
        updateTracker(camera, observerCFrame)
    end
    -- A posição dos marcadores segue a câmara em todos os frames; só o raycast é espaçado.
    for _, marker in pairs(markers) do
        placeMarker(camera, marker)
    end

    telemetryAccumulator += dt
    if telemetryAccumulator >= 0.75 then
        telemetryAccumulator %= 0.75
        pcall(function()
            local item = Stats.Network.ServerStatsItem["Data Ping"]
            if item then cachedPingText = tostring(math.floor(item:GetValue())) .. " ms" end
        end)
        local fpsValue = math.floor(fpsSmoothed + 0.5)
        local activeMode = controlandoBolinha and "PILOT ACTIVE" or "SCAN ACTIVE"
        diagnosticsReadout.Text = string.format("DIAGNOSTICS  //  FPS %d  |  PING %s  |  %s", fpsValue, cachedPingText, activeMode)
        diagnosticsReadout.TextColor3 = fpsValue < 25 and RED or (fpsValue < 45 and Color3.fromRGB(235, 175, 65) or WHITE)
    end

    if controlandoBolinha and velocityMotor then
        local hum = char:FindFirstChildOfClass("Humanoid")
        local move = hum and hum.MoveDirection or Vector3.zero
        velocityMotor.VectorVelocity = move * velocidadeVoo + Vector3.new(0, direcaoVertical * velocidadeVoo, 0)
    else
        if not bolinha or not bolinha.Parent then createOrb() end
        if bolinha and velocityMotor then
            local targetPos = (myRoot.CFrame * CFrame.new(2.5, 2, 2.5)).Position
            velocityMotor.VectorVelocity = (targetPos - bolinha.Position) * 5
        end
    end

    if bolinha and bolinha.Parent then
        local progress = (os.clock() * 0.7) % #cicloCores
        local i = math.floor(progress) + 1
        local nextI = (i % #cicloCores) + 1
        bolinha.Color = cicloCores[i]:Lerp(cicloCores[nextI], progress % 1)
    end
end)

-- ===== LIMPEZA: corre quando a interface é destruída (reexecução ou remoção) =====
track(gui.Destroying, function()
    stopPilot()
    for _, connection in ipairs(connections) do connection:Disconnect() end
    table.clear(connections)
    if bolinha then bolinha:Destroy() end
end)

print("[SUPERIOR ORB " .. VERSION .. "] pronto")