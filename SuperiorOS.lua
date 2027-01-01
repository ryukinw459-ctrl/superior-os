-- [[ SUPERIOR ORB V31.1 - INITIALIZATION DIAGNOSTICS ]]
-- Visual local HUD + player visibility markers + companion/pilot orb.
-- Markers only appear for players on-screen with clear line of sight.

if not game:IsLoaded() then game.Loaded:Wait() end

print("[SUPERIOR ORB] Boot iniciado; verificando inicialização do HUD.")
local __superiorInitOk, __superiorInitError = xpcall(function()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local controlandoBolinha = false
local bolinha, velocityMotor
local velocidadeVoo = 45
local direcaoVertical = 0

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

local old = PlayerGui:FindFirstChild("OrbeControlHub")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "OrbeControlHub"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 25
gui.Parent = PlayerGui

-- V29 RESPONSIVE PRESENTATION LAYER (visual-only).
-- Fit the HUD to the tighter viewport dimension so portrait and landscape phones
-- do not inherit oversized desktop-sized panels. UIScale belongs under GuiObject.
local hudScales = {}
local function updateHudScale()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local viewport = camera.ViewportSize
    local widthScale = viewport.X / 780
    local heightScale = viewport.Y / 520
    local scaleValue = math.clamp(math.min(widthScale, heightScale), 0.84, 1.08)
    for _, child in ipairs(gui:GetChildren()) do
        if child:IsA("GuiObject") and not child.Name:match("^Vignette") then
            local scaler = hudScales[child]
            if not scaler or scaler.Parent ~= child then
                scaler = Instance.new("UIScale")
                scaler.Name = "SuperiorResponsiveScale"
                scaler.Parent = child
                hudScales[child] = scaler
            end
            scaler.Scale = scaleValue
        end
    end
end

updateHudScale()
gui.ChildAdded:Connect(function(child)
    if child:IsA("GuiObject") then task.defer(updateHudScale) end
end)
if workspace.CurrentCamera then
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateHudScale)
end

-- HUD position memory: retain manually moved controls across HIDE/SHOW.
local hudPositionMemory = {}
local function rememberHudPosition(obj)
    if obj and obj.Parent and obj:IsA("GuiObject") then hudPositionMemory[obj] = obj.Position end
end
local function restoreHudPosition(obj)
    local saved = hudPositionMemory[obj]
    if saved and obj and obj.Parent then obj.Position = saved end
end

-- SOFT EDGE VIGNETTE: four subtle fades, no stacked corner overlays.
-- The inner edge fades to fully transparent, while the screen edge stays gently tinted.
local screenTint = Instance.new("Frame")
screenTint.Name = "VignetteScreenTint"
screenTint.Size = UDim2.fromScale(1, 1)
screenTint.Position = UDim2.fromScale(0, 0)
screenTint.BackgroundColor3 = Color3.fromRGB(155, 18, 32)
screenTint.BackgroundTransparency = 1
screenTint.BorderSizePixel = 0
screenTint.Active = false
screenTint.ZIndex = 2
screenTint.Parent = gui

local VIGNETTE_RED = Color3.fromRGB(175, 20, 38)
local function addEdgeFade(name, size, position, rotation, reverse)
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

    local points
    if reverse then
        points = {
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(1, 0.86)
        }
    else
        points = {
            NumberSequenceKeypoint.new(0, 0.86),
            NumberSequenceKeypoint.new(1, 1)
        }
    end
    local gradient = Instance.new("UIGradient")
    gradient.Rotation = rotation
    gradient.Color = ColorSequence.new(VIGNETTE_RED, VIGNETTE_RED)
    gradient.Transparency = NumberSequence.new(points)
    gradient.Parent = edge
    return edge
end

addEdgeFade("VignetteLeft", UDim2.new(0.16, 0, 1, 0),
    UDim2.new(0, 0, 0, 0), 0, false)
addEdgeFade("VignetteRight", UDim2.new(0.22, 0, 1, 0),
    UDim2.new(0.84, 0, 0, 0), 0, true)
addEdgeFade("VignetteTop", UDim2.new(1, 0, 0.16, 0),
    UDim2.new(0, 0, 0, 0), 90, false)
addEdgeFade("VignetteBottom", UDim2.new(1, 0, 0.20, 0),
    UDim2.new(0, 0, 0.84, 0), 90, true)

-- V29.5: living vignette with independently breathing edges and drifting gradient shapes.
local vignetteEdges = {
    {Object = gui:FindFirstChild("VignetteLeft"), Side = "Left", Base = 0.16, Phase = 0},
    {Object = gui:FindFirstChild("VignetteRight"), Side = "Right", Base = 0.22, Phase = 1.7},
    {Object = gui:FindFirstChild("VignetteTop"), Side = "Top", Base = 0.16, Phase = 3.1},
    {Object = gui:FindFirstChild("VignetteBottom"), Side = "Bottom", Base = 0.20, Phase = 4.6}
}
local vignetteClock = 0
local function animateVignette(dt)
    vignetteClock += dt
    local t = vignetteClock
    for _, item in ipairs(vignetteEdges) do
        local edge = item.Object
        if edge and edge.Parent then
            local waveA = math.sin(t * 0.72 + item.Phase)
            local waveB = math.sin(t * 0.39 + item.Phase * 1.8)
            local width = item.Base + waveA * 0.018 + waveB * 0.009
            local gradient = edge:FindFirstChildOfClass("UIGradient")
            if item.Side == "Left" then
                edge.Size = UDim2.new(width, 0, 1, 0)
                edge.Position = UDim2.new(0, 0, 0, 0)
            elseif item.Side == "Right" then
                edge.Size = UDim2.new(width, 0, 1, 0)
                edge.Position = UDim2.new(1 - width, 0, 0, 0)
            elseif item.Side == "Top" then
                edge.Size = UDim2.new(1, 0, width, 0)
                edge.Position = UDim2.new(0, 0, 0, 0)
            else
                edge.Size = UDim2.new(1, 0, width, 0)
                edge.Position = UDim2.new(0, 0, 1 - width, 0)
            end
            if gradient then
                gradient.Offset = Vector2.new(waveB * 0.12, waveA * 0.055)
                local baseRotation = (item.Side == "Left" or item.Side == "Right") and 0 or 90
                gradient.Rotation = baseRotation + waveB * 5
            end
        end
    end
end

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

-- ANIMATION SYSTEM: consistent holographic transitions for every feature.
local animationsEnabled = true
local animationTokens = {}
local activeTweens = {}
local animationStates = {}

local function playAnimationTween(target, info, goals)
    if activeTweens[target] then
        activeTweens[target]:Cancel()
        activeTweens[target] = nil
    end
    local tween = TweenService:Create(target, info, goals)
    activeTweens[target] = tween
    tween.Completed:Connect(function()
        if activeTweens[target] == tween then activeTweens[target] = nil end
    end)
    tween:Play()
    return tween
end

local function getVisualParts(root)
    local parts = {root}
    for _, descendant in ipairs(root:GetDescendants()) do
        if descendant:IsA("GuiObject") or descendant:IsA("UIStroke") then
            table.insert(parts, descendant)
        end
    end
    return parts
end

local function cacheVisualState(part)
    if part:IsA("GuiObject") then
        if part:GetAttribute("AnimBaseBackground") == nil then
            part:SetAttribute("AnimBaseBackground", part.BackgroundTransparency)
        end
        if part:IsA("TextLabel") or part:IsA("TextButton") or part:IsA("TextBox") then
            if part:GetAttribute("AnimBaseText") == nil then
                part:SetAttribute("AnimBaseText", part.TextTransparency)
            end
        end
        if part:IsA("ImageLabel") or part:IsA("ImageButton") then
            if part:GetAttribute("AnimBaseImage") == nil then
                part:SetAttribute("AnimBaseImage", part.ImageTransparency)
            end
        end
    elseif part:IsA("UIStroke") and part:GetAttribute("AnimBaseStroke") == nil then
        part:SetAttribute("AnimBaseStroke", part.Transparency)
    end
end

local function setVisualTree(root, entering, duration)
    local info = TweenInfo.new(duration, Enum.EasingStyle.Quad,
        entering and Enum.EasingDirection.Out or Enum.EasingDirection.In)
    for _, part in ipairs(getVisualParts(root)) do
        cacheVisualState(part)
        local goals = {}
        if part:IsA("GuiObject") then
            if entering then
                goals.BackgroundTransparency = part:GetAttribute("AnimBaseBackground")
            else
                goals.BackgroundTransparency = 1
            end
            if part:IsA("TextLabel") or part:IsA("TextButton") or part:IsA("TextBox") then
                if entering then goals.TextTransparency = part:GetAttribute("AnimBaseText")
                else goals.TextTransparency = 1 end
            end
            if part:IsA("ImageLabel") or part:IsA("ImageButton") then
                if entering then goals.ImageTransparency = part:GetAttribute("AnimBaseImage")
                else goals.ImageTransparency = 1 end
            end
        elseif part:IsA("UIStroke") then
            if entering then goals.Transparency = part:GetAttribute("AnimBaseStroke")
            else goals.Transparency = 1 end
        end

        if entering then
            for property in pairs(goals) do part[property] = 1 end
        end
        playAnimationTween(part, info, goals)
    end
end

local function nextAnimationToken(obj)
    animationTokens[obj] = (animationTokens[obj] or 0) + 1
    return animationTokens[obj]
end

local function restoreVisualTree(root)
    for _, part in ipairs(getVisualParts(root)) do
        cacheVisualState(part)
        if part:IsA("GuiObject") then
            part.BackgroundTransparency = part:GetAttribute("AnimBaseBackground")
            if part:IsA("TextLabel") or part:IsA("TextButton") or part:IsA("TextBox") then
                part.TextTransparency = part:GetAttribute("AnimBaseText")
            end
            if part:IsA("ImageLabel") or part:IsA("ImageButton") then
                part.ImageTransparency = part:GetAttribute("AnimBaseImage")
            end
        elseif part:IsA("UIStroke") then
            part.Transparency = part:GetAttribute("AnimBaseStroke")
        end
    end
end

local function animateIn(obj, duration)
    if not obj or not obj.Parent then return end
    -- Reuse the last known resting position if an earlier transition was interrupted.
    local previousState = animationStates[obj]
    local targetPosition = hudPositionMemory[obj] or (previousState and previousState.Position) or obj.Position
    nextAnimationToken(obj)
    obj.Visible = true
    if not animationsEnabled then
        restoreVisualTree(obj)
        return
    end
    local scale = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
    scale.Parent = obj
    animationStates[obj] = {Position = targetPosition, Scale = scale}
    scale.Scale = 0.92
    obj.Position = targetPosition + UDim2.fromOffset(0, 18)
    local speed = duration or 0.34
    local info = TweenInfo.new(speed, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    playAnimationTween(obj, info, {Position = targetPosition})
    playAnimationTween(scale, info, {Scale = 1})
    setVisualTree(obj, true, speed)
end

local function animateToggle(obj)
    if not obj or not obj.Parent then return end
    if obj.Visible then
        if not animationsEnabled then
            nextAnimationToken(obj)
            obj.Visible = false
            return
        end
        local previousState = animationStates[obj]
        local targetPosition = hudPositionMemory[obj] or (previousState and previousState.Position) or obj.Position
        local token = nextAnimationToken(obj)
        local scale = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
        scale.Parent = obj
        animationStates[obj] = {Position = targetPosition, Scale = scale}
        local duration = 0.22
        local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        playAnimationTween(obj, info, {Position = targetPosition + UDim2.fromOffset(0, -14)})
        playAnimationTween(scale, info, {Scale = 0.96})
        setVisualTree(obj, false, duration)
        task.delay(duration + 0.03, function()
            if obj and obj.Parent and animationTokens[obj] == token then
                obj.Visible = false
                obj.Position = targetPosition
                scale.Scale = 1
                animationStates[obj] = nil
            end
        end)
    else
        animateIn(obj, 0.34)
    end
end

local function setAnimationsEnabled(enabled)
    animationsEnabled = enabled
    if enabled then return end
    for target, tween in pairs(activeTweens) do
        tween:Cancel()
        activeTweens[target] = nil
    end
    for obj, state in pairs(animationStates) do
        if obj and obj.Parent then
            nextAnimationToken(obj)
            obj.Position = state.Position
            if state.Scale and state.Scale.Parent then state.Scale.Scale = 1 end
            restoreVisualTree(obj)
        end
        animationStates[obj] = nil
    end
end

-- LEFT: system + live player list.
local left = frame(gui, "SystemPanel", UDim2.fromOffset(205, 205), UDim2.new(0, 12, 0.5, -102), PANEL, 0.18)
corner(left, 0.012)
stroke(left, RED, 1.4, 0.12)
label(left, "Brand", "SUPERIOR // ORB", UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 7), 16, RED, Enum.Font.GothamBold)
label(left, "SystemState", "SYSTEM ACTIVE / LOCAL SCAN", UDim2.new(1, -20, 0, 16), UDim2.fromOffset(10, 34), 8, WHITE)
line(left, "Divider", UDim2.new(1, -20, 0, 1), UDim2.fromOffset(10, 55), RED, 0, 0.25)
label(left, "ScanTitle", "PLAYER TRACKER", UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 62), 10, WHITE, Enum.Font.GothamBold)
local playerCount = label(left, "PlayerCount", "PLAYERS: 0", UDim2.new(1, -20, 0, 15), UDim2.fromOffset(10, 81), 8, MUTED)

local list = Instance.new("ScrollingFrame")
list.Name = "PlayerList"
list.Size = UDim2.new(1, -16, 1, -108)
list.Position = UDim2.fromOffset(8, 101)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 2
list.ScrollBarImageColor3 = RED
list.CanvasSize = UDim2.new()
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
local right = frame(gui, "MiniMapPanel", UDim2.fromOffset(220, 220), UDim2.new(1, -238, 0.5, -110), PANEL, 0.2)
corner(right, 0.09)
stroke(right, RED, 1.3, 0.12)
label(right, "MiniMapTitle", "TACTICAL MINI MAP", UDim2.new(1, -18, 0, 22), UDim2.fromOffset(10, 7), 10, WHITE, Enum.Font.GothamBold)

local miniMap = frame(right, "MiniMap", UDim2.fromOffset(174, 174), UDim2.new(0.5, -87, 0, 34), BLACK, 0.28)
local miniMapAspect = Instance.new("UIAspectRatioConstraint")
miniMapAspect.AspectRatio = 1
miniMapAspect.DominantAxis = Enum.DominantAxis.Width
miniMapAspect.Parent = miniMap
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

local mapRangeLabel = label(right, "MapRange", "RANGE 200 ST", UDim2.new(1, -20, 0, 14),
    UDim2.new(0, 10, 1, -19), 8, MUTED, Enum.Font.GothamMedium)
local radarDots = {}
local RADAR_NAME_LIMIT = 4

-- Both side panels can be dragged by their top strip and collapsed into slim tabs.
local function makePanelMovableAndCollapsible(panel, titleText, expandedSize, collapsedSize)
    local header = frame(panel, "TabHeader", UDim2.new(1, 0, 0, 27), UDim2.fromOffset(0, 0), BLACK, 0.08)
    header.Active = true
    header.ClipsDescendants = true
    local headerRound = Instance.new("UICorner")
    headerRound.CornerRadius = UDim.new(0, 9)
    headerRound.Parent = header
    local headerAccent = frame(header, "HeaderAccent", UDim2.new(1, -16, 0, 1),
        UDim2.fromOffset(8, 25), RED, 0.22)
    headerAccent.Active = false
    local title = label(header, "TabTitle", titleText, UDim2.new(0.58, -8, 1, 0), UDim2.fromOffset(9, 0), 9, WHITE, Enum.Font.GothamBold)
    title.TextTruncate = Enum.TextTruncate.AtEnd
    local fpsLabel = label(header, "HeaderFPS", "FPS --", UDim2.new(0.24, -4, 1, 0),
        UDim2.new(0.66, 0, 0, 0), 8, RED, Enum.Font.GothamBold)
    fpsLabel.TextXAlignment = Enum.TextXAlignment.Right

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
    toggle.Active = true
    corner(toggle, 0.18)
    stroke(toggle, RED, 1, 0.15)

    local expanded = true
    local originalVisible = {}
    local legacyTitle = panel:FindFirstChild("MiniMapTitle")
    if legacyTitle then legacyTitle:Destroy() end
    for _, child in ipairs(panel:GetChildren()) do
        if child ~= header and child:IsA("GuiObject") then
            originalVisible[child] = child.Visible
        end
    end

    local sizeTween
    toggle.Activated:Connect(function()
        if toggle:GetAttribute("WasDragged") then return end
        expanded = not expanded
        local targetSize = expanded and expandedSize or collapsedSize
        if sizeTween then sizeTween:Cancel() end
        sizeTween = TweenService:Create(panel,
            TweenInfo.new(0.24, Enum.EasingStyle.Quad, expanded and Enum.EasingDirection.Out or Enum.EasingDirection.In),
            {Size = targetSize})
        sizeTween:Play()
        if expanded then
            toggle.Text = "−"
            for child, wasVisible in pairs(originalVisible) do
                if child and child.Parent == panel and child ~= header then
                    child.Visible = wasVisible
                    if wasVisible then animateIn(child, 0.24) end
                end
            end
        else
            toggle.Text = "+"
            for child, wasVisible in pairs(originalVisible) do
                if child and child.Parent == panel and child ~= header and wasVisible then
                    animateToggle(child)
                end
            end
            task.delay(0.27, function()
                if not expanded then
                    for child in pairs(originalVisible) do
                        if child and child.Parent == panel then child.Visible = false end
                    end
                end
            end)
        end
    end)

    local dragging = false
    local dragInput
    local dragStart
    local startPosition

    header.InputBegan:Connect(function(input)
        -- Keep the collapse button attached: tapping +/- must not start panel dragging.
        local p = input.Position
        local tPos, tSize = toggle.AbsolutePosition, toggle.AbsoluteSize
        if p.X >= tPos.X and p.X <= tPos.X + tSize.X
        and p.Y >= tPos.Y and p.Y <= tPos.Y + tSize.Y then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPosition = panel.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    header.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            panel.Position = UDim2.new(
                startPosition.X.Scale, startPosition.X.Offset + delta.X,
                startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
            )
            rememberHudPosition(panel)
        end
    end)
end

makePanelMovableAndCollapsible(left, "PLAYER TRACKER", UDim2.fromOffset(205, 205), UDim2.fromOffset(42, 112))
makePanelMovableAndCollapsible(right, "MINI MAP", UDim2.fromOffset(220, 220), UDim2.fromOffset(42, 112))

-- CENTRAL: circular targeting HUD inspired by the supplied reference.
local center = frame(gui, "CentralHUD", UDim2.fromOffset(330, 330), UDim2.new(0.5, -165, 0.5, -165), BLACK, 1)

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

-- V28.10: layered instrument bezel and cinematic edge telemetry.
-- These elements are decorative only; they do not read or track other players.
local bezelOuter = frame(center, "BezelOuter", UDim2.fromOffset(318, 318),
    UDim2.new(0.5, -159, 0.5, -159), BLACK, 1)
corner(bezelOuter, 1)
stroke(bezelOuter, WHITE, 1.5, 0.78)

local bezelInner = frame(center, "BezelInner", UDim2.fromOffset(300, 300),
    UDim2.new(0.5, -150, 0.5, -150), BLACK, 1)
corner(bezelInner, 1)
stroke(bezelInner, RED, 1, 0.78)

for i = 0, 23 do
    local angle = math.rad(i * 15)
    local major = i % 2 == 0
    local radius = major and 151 or 154
    local tickLength = major and 7 or 4
    local tick = line(center, "BezelTick_" .. i,
        UDim2.fromOffset(tickLength, major and 1.5 or 1),
        UDim2.fromOffset(165 + math.cos(angle) * radius, 165 + math.sin(angle) * radius),
        major and WHITE or RED, i * 15, major and 0.32 or 0.58)
    tick.AnchorPoint = Vector2.new(0.5, 0.5)
end

local function makeEdgeRail(name, position, size, alignRight)
    local rail = frame(gui, name, size, position, BLACK, 1)
    rail.Active = false
    local accent = frame(rail, "Accent", UDim2.new(0.28, 0, 0, 2),
        alignRight and UDim2.new(1, 0, 0.5, 0) or UDim2.new(0, 0, 0.5, 0), RED, 0.12)
    accent.AnchorPoint = Vector2.new(alignRight and 1 or 0, 0.5)
    local guide = frame(rail, "Guide", UDim2.new(0.62, 0, 0, 1),
        alignRight and UDim2.new(0.30, 0, 0.5, 0) or UDim2.new(0.38, 0, 0.5, 0), WHITE, 0.72)
    guide.AnchorPoint = Vector2.new(alignRight and 1 or 0, 0.5)
    return rail
end

makeEdgeRail("TopLeftTelemetryRail", UDim2.new(0, 18, 0, 12),
    UDim2.new(0.24, 0, 0, 8), false)
makeEdgeRail("TopRightTelemetryRail", UDim2.new(0.76, -18, 0, 12),
    UDim2.new(0.24, 0, 0, 8), true)
makeEdgeRail("BottomLeftTelemetryRail", UDim2.new(0, 18, 1, -20),
    UDim2.new(0.24, 0, 0, 8), false)
makeEdgeRail("BottomRightTelemetryRail", UDim2.new(0.76, -18, 1, -20),
    UDim2.new(0.24, 0, 0, 8), true)


-- EXPANSION PACK: threat compass, player analysis, motion tracker,
-- system diagnostics, friend link and active scan. Informational only.
-- Compact telemetry panel with its own independent MOVE / LOCK controls.
local infoPanel = frame(gui, "SuperiorTelemetry", UDim2.fromOffset(270, 82),
    UDim2.new(0.5, -135, 1, -98), PANEL, 0.16)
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

local telemetryLocked = true
local function refreshTelemetryLock()
    telemetryLock.Text = telemetryLocked and "LOCK" or "MOVE"
    telemetryLock.TextColor3 = telemetryLocked and WHITE or RED
    telemetryLockStroke.Color = telemetryLocked and RED or WHITE
    telemetryMoveHint.Text = telemetryLocked and "DRAG" or "MOVE"
end
telemetryLock.Activated:Connect(function()
    if telemetryLock:GetAttribute("WasDragged") then return end
    telemetryLocked = not telemetryLocked
    refreshTelemetryLock()
end)
refreshTelemetryLock()

local telemetryDragging = false
local telemetryDragInput
local telemetryDragStart
local telemetryStartPosition
local telemetryInputService = game:GetService("UserInputService")
telemetryHeader.InputBegan:Connect(function(input)
    if telemetryLocked then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        telemetryDragging = true
        telemetryDragStart = input.Position
        telemetryStartPosition = infoPanel.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                telemetryDragging = false
            end
        end)
    end
end)
telemetryHeader.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch then
        telemetryDragInput = input
    end
end)
telemetryInputService.InputChanged:Connect(function(input)
    if telemetryDragging and not telemetryLocked
    and (input == telemetryDragInput or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - telemetryDragStart
        infoPanel.Position = UDim2.new(
            telemetryStartPosition.X.Scale, telemetryStartPosition.X.Offset + delta.X,
            telemetryStartPosition.Y.Scale, telemetryStartPosition.Y.Offset + delta.Y
        )
        rememberHudPosition(infoPanel)
    end
end)

-- Animated sweep line for the active scan display.
local scanSweep = frame(miniMap, "ActiveScanSweep", UDim2.fromOffset(72, 1),
    UDim2.new(0.5, 0, 0.5, 0), RED, 0.18)
scanSweep.AnchorPoint = Vector2.new(0, 0.5)
scanSweep.ZIndex = 5

local friendCache = {}
local function isFriend(player)
    if friendCache[player.UserId] ~= nil then return friendCache[player.UserId] end
    local ok, result = pcall(function() return LocalPlayer:IsFriendsWith(player.UserId) end)
    friendCache[player.UserId] = ok and result or false
    return friendCache[player.UserId]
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
mainBtn.ZIndex = 25
mainBtn.Active = true
mainBtn.Selectable = true
mainBtn.Parent = gui
corner(mainBtn, 1); stroke(mainBtn, RED, 2, 0.05)

-- Os botões começam bloqueados. O utilizador ativa MOVE para os reposicionar.
local UserInputService = game:GetService("UserInputService")
local botoesTravados = true

local function tornarMovel(button, alwaysMovable)
    if button:GetAttribute("DragHandlerRegistered") then return end
    button:SetAttribute("DragHandlerRegistered", true)
    local dragging = false
    local dragInput = nil
    local dragStart = nil
    local startPosition = nil
    local moved = false

    button.InputBegan:Connect(function(input)
        -- Dock controls are tap-only; moving one must never detach it from its dock.
        if button:GetAttribute("NoDrag") then return end
        -- The radial ORB launcher has independent dragging, even while the HUD is LOCKed.
        if botoesTravados and not alwaysMovable then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            dragStart = input.Position
            startPosition = button.Position

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if moved then
                        button:SetAttribute("WasDragged", true)
                        task.delay(0.25, function()
                            if button and button.Parent then
                                button:SetAttribute("WasDragged", false)
                            end
                        end)
                    end
                end
            end)
        end
    end)

    button.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            if math.abs(delta.X) > 5 or math.abs(delta.Y) > 5 then
                moved = true
            end
            if moved then
                button.Position = UDim2.new(
                    startPosition.X.Scale, startPosition.X.Offset + delta.X,
                    startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
                )
                rememberHudPosition(button)
            end
        end
    end)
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
    if lockBtn:GetAttribute("WasDragged") then return end
    botoesTravados = not botoesTravados
    refreshLockButton()
end)
refreshLockButton()

-- ORB SPEED SLIDER: arraste o marcador para ajustar a velocidade de voo.
local speedPanel = frame(gui, "OrbSpeedPanel", UDim2.fromOffset(184, 48),
    UDim2.new(0.5, -92, 1, -68), BLACK, 0.16)
corner(speedPanel, 0.18)
stroke(speedPanel, RED, 1.1, 0.18)
local speedDragBar = Instance.new("TextButton")
speedDragBar.Name = "SpeedPanelDragBar"
speedDragBar.Size = UDim2.new(1, 0, 0, 17)
speedDragBar.Position = UDim2.fromOffset(0, 0)
speedDragBar.BackgroundTransparency = 1
speedDragBar.Text = "ORBE SPEED  //  MOVE"
speedDragBar.TextColor3 = MUTED
speedDragBar.TextSize = 7
speedDragBar.Font = Enum.Font.GothamBold
speedDragBar.Parent = speedPanel
speedDragBar.ZIndex = 4
local speedPanelDragging, speedPanelStart, speedPointerStart = false, nil, nil
speedDragBar.InputBegan:Connect(function(input)
    if botoesTravados then return end
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        speedPanelDragging = true
        speedPointerStart = input.Position
        speedPanelStart = speedPanel.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then speedPanelDragging = false end
        end)
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if speedPanelDragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local delta = input.Position - speedPointerStart
        speedPanel.Position = UDim2.new(speedPanelStart.X.Scale, speedPanelStart.X.Offset + delta.X,
            speedPanelStart.Y.Scale, speedPanelStart.Y.Offset + delta.Y)
        rememberHudPosition(speedPanel)
    end
end)
local speedTitle = label(speedPanel, "OrbSpeedTitle", "SPEED // 45",
    UDim2.new(1, -12, 0, 14), UDim2.fromOffset(8, 17), 9, WHITE, Enum.Font.GothamBold)
local speedTrack = frame(speedPanel, "SpeedTrack", UDim2.new(1, -24, 0, 5),
    UDim2.fromOffset(12, 37), MUTED, 0.25)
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

local minOrbSpeed, maxOrbSpeed = 15, 320
local speedDragging = false
local function setOrbSpeedFromX(x)
    local width = math.max(speedTrack.AbsoluteSize.X, 1)
    local alpha = math.clamp((x - speedTrack.AbsolutePosition.X) / width, 0, 1)
    velocidadeVoo = math.floor(minOrbSpeed + (maxOrbSpeed - minOrbSpeed) * alpha + 0.5)
    speedFill.Size = UDim2.new(alpha, 0, 1, 0)
    speedKnob.Position = UDim2.new(alpha, 0, 0.5, 0)
    speedTitle.Text = "ORBE SPEED  //  " .. tostring(velocidadeVoo)
end
local function updateSpeedFromInput(input)
    setOrbSpeedFromX(input.Position.X)
end
speedKnob.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        speedDragging = true
        updateSpeedFromInput(input)
    end
end)
speedTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        speedDragging = true
        updateSpeedFromInput(input)
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if speedDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        updateSpeedFromInput(input)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        speedDragging = false
    end
end)
local initialSpeedAlpha = (velocidadeVoo - minOrbSpeed) / (maxOrbSpeed - minOrbSpeed)
speedFill.Size = UDim2.new(initialSpeedAlpha, 0, 1, 0)
speedKnob.Position = UDim2.new(initialSpeedAlpha, 0, 0.5, 0)

local function setVertical(value)
    direcaoVertical = value
end
upBtn.MouseButton1Down:Connect(function() setVertical(1) end)
upBtn.MouseButton1Up:Connect(function() if direcaoVertical == 1 then setVertical(0) end end)
upBtn.MouseLeave:Connect(function() if direcaoVertical == 1 then setVertical(0) end end)
downBtn.MouseButton1Down:Connect(function() setVertical(-1) end)
downBtn.MouseButton1Up:Connect(function() if direcaoVertical == -1 then setVertical(0) end end)
downBtn.MouseLeave:Connect(function() if direcaoVertical == -1 then setVertical(0) end end)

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
end

for _, p in ipairs(Players:GetPlayers()) do
    if p ~= LocalPlayer then makeMarker(p); makeRow(p) end
end
Players.PlayerAdded:Connect(function(p)
    if p ~= LocalPlayer then makeMarker(p); makeRow(p) end
end)
Players.PlayerRemoving:Connect(removeMarker)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function clearSight(targetCharacter, targetRoot)
    local camera = workspace.CurrentCamera
    rayParams.FilterDescendantsInstances = {LocalPlayer.Character, targetCharacter}
    local direction = targetRoot.Position - camera.CFrame.Position
    return workspace:Raycast(camera.CFrame.Position, direction, rayParams) == nil
end

local function createOrb()
    if bolinha and bolinha.Parent then return end
    bolinha = Instance.new("Part")
    bolinha.Name = "SuperiorOrb"
    bolinha.Shape = Enum.PartType.Ball
    bolinha.Size = Vector3.new(1.3, 1.3, 1.3)
    bolinha.Material = Enum.Material.Neon
    bolinha.Color = RED
    bolinha.CanCollide = false
    bolinha.Anchored = false
    bolinha.Parent = workspace

    local att = Instance.new("Attachment")
    att.Parent = bolinha
    velocityMotor = Instance.new("LinearVelocity")
    velocityMotor.Attachment0 = att
    velocityMotor.MaxForce = 100000
    velocityMotor.RelativeTo = Enum.ActuatorRelativeTo.World
    velocityMotor.Parent = bolinha

    local antiGrav = Instance.new("BodyForce")
    antiGrav.Force = Vector3.new(0, bolinha:GetMass() * workspace.Gravity, 0)
    antiGrav.Parent = bolinha
end

local function toggleOrbPilot()
    if mainBtn:GetAttribute("WasDragged") then return end
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then
        mainBtn.Text = "NO\nCHARACTER"
        task.delay(1, function()
            if mainBtn and mainBtn.Parent and not controlandoBolinha then
                mainBtn.Text = "ORBE\nPILOTAR"
            end
        end)
        return
    end

    if not controlandoBolinha then
        local ok = pcall(function()
            createOrb()
            if not bolinha or not bolinha.Parent then error("Orb unavailable") end
            bolinha.CFrame = root.CFrame * CFrame.new(0, 4, -5)
            bolinha.AssemblyLinearVelocity = Vector3.zero
            root.Anchored = true
            controlandoBolinha = true
            mainBtn.Text = "RETURN"
            mainBtn.TextColor3 = WHITE
            animateIn(upBtn, 0.22)
            animateIn(downBtn, 0.22)
            local cam = workspace.CurrentCamera
            if cam then cam.CameraSubject = bolinha end
        end)
        if not ok then
            controlandoBolinha = false
            root.Anchored = false
            mainBtn.Text = "PILOT ERROR"
            task.delay(1.2, function()
                if mainBtn and mainBtn.Parent and not controlandoBolinha then
                    mainBtn.Text = "ORBE\nPILOTAR"
                    mainBtn.TextColor3 = RED
                end
            end)
        end
    else
        controlandoBolinha = false
        root.Anchored = false
        mainBtn.Text = "ORBE\nPILOTAR"
        mainBtn.TextColor3 = RED
        animateToggle(upBtn)
        animateToggle(downBtn)
        direcaoVertical = 0
        local cam = workspace.CurrentCamera
        if cam then cam.CameraSubject = hum end
    end
end
mainBtn.Activated:Connect(toggleOrbPilot)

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
    UDim2.new(0, 10, 0.5, 120), PANEL, 0.18)
awarenessPanel.ZIndex = 22
stroke(awarenessPanel, RED, 1, 0.28)
corner(awarenessPanel, 0.08)
label(awarenessPanel, "AwarenessTitle", "SUPERIOR // AWARENESS", UDim2.new(1, -12, 0, 18), UDim2.fromOffset(7, 5), 9, WHITE, Enum.Font.GothamBold)
local awarenessStatus = label(awarenessPanel, "AwarenessStatus", "ENVIRONMENT // INITIALIZING", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(7, 25), 8, MUTED)
local memoryStatus = label(awarenessPanel, "MemoryStatus", "MEMORY // 0 CHECKPOINTS", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(7, 42), 8, MUTED)
local profileStatus = label(awarenessPanel, "ProfileStatus", "PROFILE // STANDARD", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(7, 59), 8, WHITE)
local function coreButton(name, text, x, width)
    local b = Instance.new("TextButton")
    b.Name = name; b.Size = UDim2.fromOffset(width, 25); b.Position = UDim2.fromOffset(x, 86)
    b.BackgroundColor3 = BLACK; b.BackgroundTransparency = 0.12; b.BorderSizePixel = 0
    b.Text = text; b.TextColor3 = WHITE; b.TextSize = 8; b.Font = Enum.Font.GothamBold
    b.ZIndex = 25; b.Active = true; b.Selectable = true
    b.Parent = awarenessPanel; corner(b, 0.18); stroke(b, RED, 1, 0.3)
    return b
end
local memoryButton = coreButton("SaveCheckpoint", "SAVE POS", 7, 55)
local profileButton = coreButton("CycleProfile", "PROFILE", 67, 55)
local traceButton = coreButton("GhostTraceToggle", "TRACE OFF", 127, 55)
local checkpoints = {}
local profileNames = {"STANDARD", "EXPLORER", "COMPACT"}
local profileIndex = 1
local ghostTraceEnabled = false
local ghostDots = {}
local movementHistory = {}
local tracePanel = frame(gui, "TraceFeaturePanel", UDim2.fromOffset(190, 62),
    UDim2.new(0.5, -95, 0, 42), PANEL, 0.14)
corner(tracePanel, 0.1)
stroke(tracePanel, RED, 1.2, 0.15)
local tracePanelTitle = Instance.new("TextButton")
tracePanelTitle.Name = "TracePanelTitle"
tracePanelTitle.Size = UDim2.new(1, -12, 0, 22)
tracePanelTitle.Position = UDim2.fromOffset(6, 3)
tracePanelTitle.BackgroundTransparency = 1
tracePanelTitle.BorderSizePixel = 0
tracePanelTitle.Text = "TRACE // LOCAL HISTORY"
tracePanelTitle.TextXAlignment = Enum.TextXAlignment.Left
tracePanelTitle.TextColor3 = RED
tracePanelTitle.TextSize = 9
tracePanelTitle.Font = Enum.Font.GothamBold
tracePanelTitle.Active = true
tracePanelTitle.Parent = tracePanel
local tracePanelStatus = label(tracePanel, "TracePanelStatus", "STATUS // STANDBY",
    UDim2.new(1, -12, 0, 16), UDim2.fromOffset(8, 29), 8, WHITE)
-- Drag the entire TRACE // LOCAL HISTORY panel from its title bar.
do
    local dragging, dragInput, dragStart, panelStart = false, nil, nil, nil
    tracePanelTitle.InputBegan:Connect(function(input)
        if botoesTravados then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            panelStart = tracePanel.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    tracePanelTitle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            tracePanel.Position = UDim2.new(
                panelStart.X.Scale, panelStart.X.Offset + delta.X,
                panelStart.Y.Scale, panelStart.Y.Offset + delta.Y
            )
        end
    end)
end
tracePanel.Visible = false
local lastCheckpoint = 0
local visibleNow = {}
local function updateProfile()
    local name = profileNames[profileIndex]
    profileStatus.Text = "PROFILE // " .. name
    if name == "COMPACT" then
        awarenessPanel.Size = UDim2.fromOffset(190, 96)
        memoryButton.Visible = false
        profileButton.Position = UDim2.fromOffset(37, 68)
        traceButton.Position = UDim2.fromOffset(98, 68)
    else
        awarenessPanel.Size = UDim2.fromOffset(190, 118)
        memoryButton.Visible = true
        profileButton.Position = UDim2.fromOffset(67, 86)
        traceButton.Position = UDim2.fromOffset(127, 86)
    end
end
memoryButton.Activated:Connect(function()
    if memoryButton:GetAttribute("WasDragged") then return end
    local ch = LocalPlayer.Character
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    if not root then return end
    table.insert(checkpoints, {Position = root.Position, Time = os.clock()})
    if #checkpoints > 20 then table.remove(checkpoints, 1) end
    memoryStatus.Text = "MEMORY // " .. tostring(#checkpoints) .. " CHECKPOINTS"
end)
profileButton.Activated:Connect(function()
    if profileButton:GetAttribute("WasDragged") then return end
    profileIndex = profileIndex % #profileNames + 1
    updateProfile()
end)
local function toggleGhostTrace()
    ghostTraceEnabled = not ghostTraceEnabled
    tracePanelStatus.Text = ghostTraceEnabled and "STATUS // RECORDING LOCAL PATH" or "STATUS // STANDBY"
    animateToggle(tracePanel)
    traceButton.Text = ghostTraceEnabled and "TRACE ON" or "TRACE OFF"
    traceButton.TextColor3 = ghostTraceEnabled and RED or WHITE
    traceButton.BackgroundTransparency = ghostTraceEnabled and 0.02 or 0.12
    for _, dot in ipairs(ghostDots) do
        dot.Visible = ghostTraceEnabled and (#movementHistory > 0)
    end
end
traceButton.Activated:Connect(function()
    if traceButton:GetAttribute("WasDragged") then return end
    toggleGhostTrace()
end)
for i = 1, 12 do
    local dot = frame(gui, "GhostTraceDot" .. i, UDim2.fromOffset(5, 5), UDim2.fromOffset(0, 0), RED, 0.12)
    corner(dot, 1); dot.Visible = false; dot.ZIndex = 35; dot.Active = false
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
hudToggle.Activated:Connect(function()
    if hudToggle:GetAttribute("WasDragged") then return end
    hudHidden = not hudHidden
    if hudHidden then
        table.clear(savedHudVisibility)
        for _, child in ipairs(gui:GetChildren()) do
            if child:IsA("GuiObject") and child ~= hudToggle
            and not child:GetAttribute("KeepVisibleWhenHidden") then
                savedHudVisibility[child] = child.Visible
                if child.Visible then animateToggle(child) end
            end
        end
    else
        for child, wasVisible in pairs(savedHudVisibility) do
            if child and child.Parent == gui and wasVisible then
                restoreHudPosition(child)
                animateIn(child, 0.30)
            end
        end
        table.clear(savedHudVisibility)
    end
    hudToggle.Text = hudHidden and "SHOW" or "HIDE"
end)


-- SUPERIOR ORB // RADIAL COMMAND MENU (mobile-first, existing red/white/black theme)
local radialOpen = true
local radialMenu = Instance.new("Frame")
radialMenu.Name = "SuperiorRadialMainMenu"
radialMenu.Size = UDim2.fromOffset(292, 292)
radialMenu.AnchorPoint = Vector2.new(0.5, 0.5)
radialMenu.Position = UDim2.fromScale(0.5, 0.5)
radialMenu.BackgroundTransparency = 1
radialMenu.ZIndex = 80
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

-- V30 ADAPTIVE FOCUS: selected modules move to center while visible
-- companion modules shrink into an orbital layout. Original layout is restored
-- before changing focus, so user drag positions are preserved.
local focusModules = {
    {Name = "RADAR", Panel = right, Accent = Color3.fromRGB(255, 55, 65)},
    {Name = "TRACK", Panel = left, Accent = Color3.fromRGB(225, 225, 225)},
    {Name = "DATA", Panel = infoPanel, Accent = Color3.fromRGB(125, 125, 125)},
    {Name = "CORE", Panel = awarenessPanel, Accent = Color3.fromRGB(125, 15, 25)},
    {Name = "TRACE", Panel = tracePanel, Accent = Color3.fromRGB(245, 245, 245)},
}
local focusActive = nil
local focusSaved = {}
local focusScaleObjects = {}
local focusAccents = {}
local focusExit = Instance.new("TextButton")
focusExit.Name = "AdaptiveFocusExit"
focusExit.Size = UDim2.fromOffset(104, 30)
focusExit.AnchorPoint = Vector2.new(0.5, 1)
focusExit.Position = UDim2.new(0.5, 0, 1, -18)
focusExit.BackgroundColor3 = BLACK
focusExit.BackgroundTransparency = 0.08
focusExit.BorderSizePixel = 0
focusExit.Text = "EXIT FOCUS"
focusExit.TextColor3 = WHITE
focusExit.TextSize = 9
focusExit.Font = Enum.Font.GothamBold
focusExit.Visible = false
focusExit.ZIndex = 110
focusExit.Parent = gui
corner(focusExit, 0.3)
local focusExitStroke = stroke(focusExit, RED, 1.5, 0.08)

local function restoreAdaptiveFocus()
    if not focusActive then return end
    for _, entry in ipairs(focusModules) do
        local panel = entry.Panel
        local saved = focusSaved[panel]
        local scale = focusScaleObjects[panel]
        if panel and panel.Parent and saved then
            panel.Visible = saved.Visible
            if scale then
                playAnimationTween(scale, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    {Scale = saved.Scale})
            end
            if saved.Visible then
                playAnimationTween(panel, TweenInfo.new(0.26, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                    {Position = saved.Position})
            else
                panel.Position = saved.Position
            end
        end
    end
    focusActive = nil
    table.clear(focusSaved)
    for panel, accent in pairs(focusAccents) do
        if accent and accent.Parent then
            playAnimationTween(accent, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {Transparency = 0.72})
        end
    end
    focusExit.Visible = false
end

local function focusModule(targetPanel, moduleName)
    if focusActive == targetPanel then
        restoreAdaptiveFocus()
        return
    end
    restoreAdaptiveFocus()
    focusActive = targetPanel

    local orbitPositions = {
        UDim2.new(0, 12, 0, 54),
        UDim2.new(1, -12, 0, 54),
        UDim2.new(0, 12, 1, -54),
        UDim2.new(1, -12, 1, -54),
        UDim2.new(0.5, 0, 1, -62),
    }
    local orbitIndex = 0
    for _, entry in ipairs(focusModules) do
        local panel = entry.Panel
        if panel and panel.Parent then
            local accent = focusAccents[panel]
            if not accent then
                accent = stroke(panel, entry.Accent, 2.2, 0.72)
                focusAccents[panel] = accent
            end
            local scale = panel:FindFirstChild("AdaptiveFocusScale") or Instance.new("UIScale")
            scale.Name = "AdaptiveFocusScale"
            scale.Parent = panel
            focusScaleObjects[panel] = scale
            focusSaved[panel] = {
                Position = hudPositionMemory[panel] or panel.Position,
                Visible = panel.Visible,
                Scale = scale.Scale,
            }
            if panel == targetPanel then
                if not panel.Visible then
                    animateIn(panel, 0.28)
                else
                    restoreVisualTree(panel)
                end
                panel.Visible = true
                playAnimationTween(accent, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    {Transparency = 0.04})
                local width = panel.AbsoluteSize.X
                local height = panel.AbsoluteSize.Y
                local camera = workspace.CurrentCamera
                local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
                local fit = math.clamp(math.min((viewport.X - 36) / math.max(width, 1),
                    (viewport.Y - 120) / math.max(height, 1)), 1.05, 1.22)
                playAnimationTween(panel, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                    {Position = UDim2.new(0.5, -(width * fit) / 2, 0.5, -(height * fit) / 2)})
                playAnimationTween(scale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                    {Scale = fit})
            elseif panel.Visible then
                playAnimationTween(accent, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    {Transparency = 0.78})
                orbitIndex += 1
                local pos = orbitPositions[orbitIndex] or UDim2.new(0.5, 0, 0, 50)
                playAnimationTween(panel, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                    {Position = pos})
                -- Keep supporting panels at their original readable size.
                -- Only the selected module grows; the others move aside without shrinking.
                playAnimationTween(scale, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                    {Scale = focusSaved[panel].Scale})
            end
        end
    end
    focusExit.Text = "EXIT " .. string.upper(moduleName)
    focusExit.Visible = true
    focusExit.TextTransparency = 1
    playAnimationTween(focusExit, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {TextTransparency = 0})
    playAnimationTween(focusExitStroke, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {Transparency = 0.08})
end

focusExit.Active = true
focusExit.Selectable = false
focusExit.Activated:Connect(restoreAdaptiveFocus)
focusExit.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        restoreAdaptiveFocus()
    end
end)

local radialNodes = {}
local setRadialOpen
local radialItems = {
    {name = "RADAR", action = function() focusModule(right, "RADAR") end},
    {name = "TRACK", action = function() focusModule(left, "TRACK") end},
    {name = "DATA", action = function() focusModule(infoPanel, "DATA") end},
    {name = "CORE", action = function() focusModule(awarenessPanel, "CORE") end},
    {name = "TRACE", action = function()
        if not ghostTraceEnabled then
            ghostTraceEnabled = true
            tracePanelStatus.Text = "STATUS // RECORDING LOCAL PATH"
            traceButton.Text = "TRACE ON"
            traceButton.TextColor3 = RED
            traceButton.BackgroundTransparency = 0.02
            for _, dot in ipairs(ghostDots) do
                dot.Visible = (#movementHistory > 0)
            end
        end
        focusModule(tracePanel, "TRACE")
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
    corner(node, 0.35)
    local nodeStroke = stroke(node, RED, 1.6, 0.08)
    radialNodes[#radialNodes + 1] = {Button = node, Stroke = nodeStroke, TargetSize = node.Size}
    node.AutoButtonColor = false
    node.Active = true
    node.Selectable = false

    -- Delta/mobile compatibility: some touch executors fail to forward
    -- TextButton.Activated consistently. InputEnded is the primary tap path;
    -- Activated remains as a fallback. A short debounce prevents double runs.
    local radialTapLocked = false
    local function activateRadialItem()
        if radialTapLocked then return end
        radialTapLocked = true

        local ok, err = pcall(item.action)
        -- Always dismiss the menu after a tap, even if a feature action errors.
        if setRadialOpen then
            setRadialOpen(false)
        end
        if not ok then
            warn("[SUPERIOR ORB] Radial action failed (" .. item.name .. "): " .. tostring(err))
        end

        task.delay(0.35, function()
            radialTapLocked = false
        end)
    end

    node.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseButton1 then
            activateRadialItem()
        end
    end)
    node.Activated:Connect(activateRadialItem)
end

local radialTransition = 0
setRadialOpen = function(open)
    radialTransition += 1
    local token = radialTransition
    radialOpen = open
    if open then
        radialMenu.Visible = true
        local radialScale = radialMenu:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
        radialScale.Parent = radialMenu
        radialScale.Scale = 0.78
        radialRing.Rotation = -32
        for _, entry in ipairs(radialNodes) do
            entry.Button.Visible = true
            entry.Button.Size = UDim2.fromOffset(1, 1)
            entry.Button.TextTransparency = 1
        end
        playAnimationTween(radialScale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
        playAnimationTween(radialRing, TweenInfo.new(0.48, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Rotation = 0})
        for index, entry in ipairs(radialNodes) do
            task.delay((index - 1) * 0.045, function()
                if token ~= radialTransition or not radialOpen then return end
                -- One tween per target: playAnimationTween cancels an earlier
                -- tween on the same instance, so Size and TextTransparency
                -- must be animated together or the node stays collapsed.
                playAnimationTween(entry.Button, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                    {Size = entry.TargetSize, TextTransparency = 0})
                playAnimationTween(entry.Stroke, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    {Transparency = 0.08})
            end)
        end
    else
        for index, entry in ipairs(radialNodes) do
            task.delay((index - 1) * 0.025, function()
                if token ~= radialTransition then return end
                playAnimationTween(entry.Button, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
                    {Size = UDim2.fromOffset(1, 1), TextTransparency = 1})
            end)
        end
        task.delay(0.22, function()
            if token == radialTransition and not radialOpen then radialMenu.Visible = false end
        end)
    end
end

radialCore.Activated:Connect(function()
    if radialCore:GetAttribute("WasDragged") then return end
    animateToggle(awarenessPanel)
    setRadialOpen(false)
end)
radialLauncher.Activated:Connect(function()
    if radialLauncher:GetAttribute("WasDragged") then return end
    if focusActive then
        restoreAdaptiveFocus()
    end
    setRadialOpen(not radialOpen)
end)
radialLauncher.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        if focusActive then restoreAdaptiveFocus() end
    end
end)
-- Only the ORB launcher itself is draggable; radial menu entries remain fixed.
tornarMovel(radialLauncher, true)
rememberHudPosition(radialLauncher)

-- V28 Dynamic: every GUI button can be repositioned while the global switch is in MOVE.
-- The speed knob is excluded because dragging it changes the ORB speed directly.
for _, descendant in ipairs(gui:GetDescendants()) do
    if descendant:IsA("TextButton")
    and descendant ~= speedKnob
    and descendant ~= speedDragBar
    and descendant ~= tracePanelTitle
    and descendant ~= traceButton
    and descendant.Name ~= "CollapseButton"
    and not descendant:IsDescendantOf(radialMenu) then
        tornarMovel(descendant)
    end
end

local fpsSmoothed = 60
local trackerAccumulator = 0
local telemetryAccumulator = 0
local visualAccumulator = 0
local cachedPingText = "--"
local centerOrbitDots = {}
for index = 1, 3 do
    local dot = frame(center, "OrbitSignal_" .. index, UDim2.fromOffset(5, 5),
        UDim2.new(0.5, -2.5, 0.5, -2.5), index == 1 and RED or WHITE, 0.05)
    corner(dot, 1)
    dot.ZIndex = 18
    centerOrbitDots[index] = dot
end
local altPulse = 0
RunService.RenderStepped:Connect(function(dt)
    if dt and dt > 0 then fpsSmoothed = fpsSmoothed * 0.9 + (1 / dt) * 0.1 end
    visualAccumulator += dt
    if visualAccumulator >= (1 / 15) then
        visualAccumulator %= (1 / 15)
        scanSweep.Rotation = (os.clock() * 95) % 360
        animateVignette(1 / 15)
        reactiveClockV31 += 1 / 15
        for _, pair in ipairs(reactiveCornersV31) do
            local pulse = 0.12 + math.abs(math.sin(reactiveClockV31 * 1.35 + pair.Phase)) * 0.42
            if pair.H and pair.H.Parent then pair.H.BackgroundTransparency = pulse end
            if pair.V and pair.V.Parent then pair.V.BackgroundTransparency = pulse end
        end
        local scanRotation = (os.clock() * 22) % 360
        for index, dot in ipairs(centerOrbitDots) do
            local angle = os.clock() * (index == 1 and 0.8 or -0.55) + (index - 1) * (math.pi * 2 / 3)
            local radius = index == 2 and 91 or 104
            dot.Position = UDim2.new(0.5, math.cos(angle) * radius - 2.5,
                0.5, math.sin(angle) * radius - 2.5)
            dot.BackgroundTransparency = 0.12 + ((math.sin(os.clock() * 2 + index) + 1) * 0.22)
        end
        altPulse += dt
        if altPulse >= 0.1 then
            altPulse = 0
            local pulse = (math.sin(os.clock() * 2.2) + 1) * 0.5
            altLive.TextColor3 = WHITE:Lerp(RED, pulse * 0.65)
            for index, status in ipairs(alternateStatusLabels) do
                status.TextColor3 = (index == 1 and RED or WHITE):Lerp(MUTED, pulse * 0.28)
            end
        end
        for index, spoke in ipairs(scanSpokes) do
            local angle = (index - 1) * 30 + scanRotation
            local radians = math.rad(angle)
            spoke.Position = UDim2.new(0.5, math.cos(radians) * 112, 0.5, math.sin(radians) * 112)
            spoke.Rotation = angle
        end
    end

    local camera = workspace.CurrentCamera
    local char = LocalPlayer.Character
    local myRoot = char and char:FindFirstChild("HumanoidRootPart")
    if not camera or not myRoot then return end
    if fpsSmoothed < 24 and not lowFpsNoticeV31 then
        lowFpsNoticeV31 = true
        notifyV31("PERFORMANCE ALERT", "FPS is low; hide optional visual effects if needed.")
    elseif fpsSmoothed > 32 then
        lowFpsNoticeV31 = false
    end

    -- V27.1: radar and proximity use the active observer (orb while piloting).
    -- Character root remains available for character-only visuals and orb follow behavior.
    local observerCFrame = (controlandoBolinha and bolinha and bolinha.Parent)
        and bolinha.CFrame or myRoot.CFrame
    local observerPosition = observerCFrame.Position

    -- Keep a short local movement history for the optional on-screen ghost trace.
    if os.clock() - lastCheckpoint >= 0.22 then
        lastCheckpoint = os.clock()
        table.insert(movementHistory, myRoot.Position)
        if #movementHistory > 12 then table.remove(movementHistory, 1) end
    end
    if ghostTraceEnabled then
        for i, dot in ipairs(ghostDots) do
            local historyIndex = math.max(1, #movementHistory - 12 + i)
            local pos = movementHistory[historyIndex]
            if pos then
                local projected, onScreen = camera:WorldToViewportPoint(pos + Vector3.new(0, 1.5, 0))
                dot.Visible = onScreen and projected.Z > 0
                if dot.Visible then dot.Position = UDim2.fromOffset(projected.X - 2, projected.Y - 2) end
                dot.BackgroundTransparency = 0.12 + (i / 12) * 0.72
            else
                dot.Visible = false
            end
        end
    else
        for _, dot in ipairs(ghostDots) do dot.Visible = false end
    end

    trackerAccumulator += dt
    telemetryAccumulator += dt
    if trackerAccumulator >= 0.35 then
        trackerAccumulator %= 0.35
        local count = 0
        local visibleCount = 0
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
                local visible = onScreen and screenPos.Z > 0 and clearSight(targetChar, targetRoot)
                marker.Frame.Visible = visible
                if visible then
                    visibleCount += 1
                    if not visibleNow[player] then
                        awarenessStatus.Text = "ENVIRONMENT // NEW CONTACT"
                        awarenessStatus.TextColor3 = RED
                    end
                    visibleNow[player] = true
                    marker.Frame.Position = UDim2.fromOffset(screenPos.X - 58, screenPos.Y - 31)
                    marker.Name.Text = player.DisplayName
                    marker.Distance.Text = string.format("%d studs", math.floor(dist + 0.5))
                else
                    visibleNow[player] = nil
                end
                updateRadar(player, targetRoot, observerCFrame)
            else
                marker.Frame.Visible = false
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
        for player, item in pairs(radarDots) do
            if item.Dot.Visible then
                table.insert(rankedRadar, {Player = player, Item = item, Distance = item.Distance})
            end
        end
        table.sort(rankedRadar, function(a, b) return a.Distance < b.Distance end)
        for index, entry in ipairs(rankedRadar) do
            entry.Item.Name.Visible = index <= RADAR_NAME_LIMIT
        end
        if visibleCount == 0 then
            awarenessStatus.Text = "ENVIRONMENT // CLEAR"
            awarenessStatus.TextColor3 = MUTED
        else
            awarenessStatus.Text = "VISIBLE CONTACTS // " .. tostring(visibleCount)
            awarenessStatus.TextColor3 = RED
        end
        playerCount.Text = "PLAYERS: " .. tostring(count)
        list.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 4)
        if nearestPlayer and nearestRoot and nearestHum then
            local speed = nearestRoot.AssemblyLinearVelocity.Magnitude
            local direction = compassDirection(observerPosition, nearestRoot.Position)
            compassReadout.Text = "PROXIMITY COMPASS  //  " .. direction
            analysisReadout.Text = string.format("ANALYSIS  //  %s  %d%%", string.sub(nearestPlayer.DisplayName, 1, 10), math.floor((nearestHum.Health / math.max(nearestHum.MaxHealth, 1)) * 100 + 0.5))
            motionReadout.Text = string.format("MOTION  //  %.1f ST/S", speed)
            friendReadout.Text = isFriend(nearestPlayer) and "FRIEND LINK  //  FRIEND" or "FRIEND LINK  //  NOT FRIEND"
            friendReadout.TextColor3 = isFriend(nearestPlayer) and WHITE or RED
        else
            compassReadout.Text = "PROXIMITY COMPASS  //  NO CONTACT"
            analysisReadout.Text = "ANALYSIS  //  --"
            motionReadout.Text = "MOTION  //  --"
            friendReadout.Text = "FRIEND LINK  //  NO CONTACT"
            friendReadout.TextColor3 = MUTED
        end
    end
    if telemetryAccumulator >= 0.75 then
        telemetryAccumulator %= 0.75
        pcall(function()
            local stats = game:GetService("Stats")
            local item = stats.Network.ServerStatsItem["Data Ping"]
            if item then cachedPingText = tostring(math.floor(item:GetValue())) .. " ms" end
        end)
        local fpsValue = math.floor(fpsSmoothed + 0.5)
        local activeMode = controlandoBolinha and "PILOT ACTIVE" or "SCAN ACTIVE"
        diagnosticsReadout.Text = string.format("DIAGNOSTICS  //  FPS %d  |  PING %s  |  %s", fpsValue, cachedPingText, activeMode)
        diagnosticsReadout.TextColor3 = fpsValue < 45 and RED or WHITE
        local miniMapHeader = right:FindFirstChild("TabHeader")
        local miniMapFPS = miniMapHeader and miniMapHeader:FindFirstChild("HeaderFPS")
        if miniMapFPS then
            miniMapFPS.Text = "FPS " .. tostring(fpsValue)
            miniMapFPS.TextColor3 = fpsValue < 30 and RED or WHITE
        end

    end

    if controlandoBolinha and bolinha and bolinha.Parent and velocityMotor then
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

-- HUD STYLE SWITCH: classic circular reticle or compact three-module console.
local alternateHud = frame(gui, "AlternateHUD", UDim2.fromOffset(320, 142),
    UDim2.new(0.5, -160, 0.5, -71), PANEL, 0.08)
corner(alternateHud, 0.09)
stroke(alternateHud, RED, 1.6, 0.08)
local altHeader = frame(alternateHud, "AltHeader", UDim2.new(1, -2, 0, 24),
    UDim2.fromOffset(1, 1), BLACK, 0.08)
corner(altHeader, 0.12)
label(altHeader, "AltHudTitle", "SUPERIOR // COMMAND DECK", UDim2.new(0.72, 0, 1, 0),
    UDim2.fromOffset(10, 0), 10, RED, Enum.Font.GothamBold)
local altLive = label(altHeader, "AltHudLive", "● LIVE", UDim2.new(0.25, -8, 1, 0),
    UDim2.new(0.75, 0, 0, 0), 8, WHITE, Enum.Font.GothamBold)
altLive.TextXAlignment = Enum.TextXAlignment.Right
local alternateStatusLabels = {}
for i, titleText in ipairs({"CORE", "TRACE", "RADAR"}) do
    local module = frame(alternateHud, "Module_" .. titleText, UDim2.fromOffset(88, 82),
        UDim2.fromOffset(10 + (i - 1) * 101, 34), BLACK, 0.08)
    corner(module, 0.12)
    stroke(module, i == 1 and RED or WHITE, 1.25, 0.18)
    local topRail = frame(module, "ModuleRail", UDim2.new(1, -14, 0, 2),
        UDim2.fromOffset(7, 7), i == 1 and RED or WHITE, 0.08)
    local innerRing = frame(module, "ModuleRing", UDim2.fromOffset(42, 42),
        UDim2.new(0.5, -21, 0, 13), BLACK, 1)
    corner(innerRing, 1)
    stroke(innerRing, RED, 1.1, 0.28)
    local moduleTitle = label(module, "ModuleLabel", titleText, UDim2.new(1, -4, 0, 13),
        UDim2.new(0, 2, 0, 25), 9, WHITE, Enum.Font.GothamBold)
    moduleTitle.TextXAlignment = Enum.TextXAlignment.Center
    local status = label(module, "ModuleStatus", "STANDBY", UDim2.new(1, -4, 0, 11),
        UDim2.new(0, 2, 1, -16), 7, MUTED)
    status.TextXAlignment = Enum.TextXAlignment.Center
    if titleText == "CORE" then status.Text = "ONLINE"
    elseif titleText == "TRACE" then status.Text = "LOCAL"
    else status.Text = "SCAN" end
    alternateStatusLabels[#alternateStatusLabels + 1] = status
end
local altFooter = label(alternateHud, "AltHudFooter", "SYSTEMS SYNCHRONIZED  //  MOBILE INTERFACE",
    UDim2.new(1, -18, 0, 12), UDim2.new(0, 9, 1, -13), 7, MUTED, Enum.Font.GothamMedium)
alternateHud.Visible = false

local hudStyle = 1
local hudStyleButton = Instance.new("TextButton")
hudStyleButton.Name = "HudStyleSwitch"
hudStyleButton.Size = UDim2.fromOffset(76, 28)
hudStyleButton.Position = UDim2.new(1, -88, 0, 150)
hudStyleButton.BackgroundColor3 = BLACK
hudStyleButton.BackgroundTransparency = 0.12
hudStyleButton.Text = "HUD // 01"
hudStyleButton.TextColor3 = WHITE
hudStyleButton.TextSize = 9
hudStyleButton.Font = Enum.Font.GothamBold
hudStyleButton.ZIndex = 100
hudStyleButton.Parent = gui
corner(hudStyleButton, 0.2)
stroke(hudStyleButton, RED, 1.2, 0.12)
hudStyleButton.Activated:Connect(function()
    if hudStyleButton:GetAttribute("WasDragged") then return end
    hudStyle = hudStyle == 1 and 2 or 1
    if hudStyle == 2 then
        animateToggle(center)
        animateIn(alternateHud, 0.32)
        hudStyleButton.Text = "HUD // 02"
    else
        animateToggle(alternateHud)
        animateIn(center, 0.32)
        hudStyleButton.Text = "HUD // 01"
    end
end)

-- Animation preference switch. Tap to disable/enable entry and exit effects.
local animationButton = Instance.new("TextButton")
animationButton.Name = "AnimationToggle"
animationButton.Size = UDim2.fromOffset(76, 26)
animationButton.Position = UDim2.new(1, -88, 0, 184)
animationButton.BackgroundColor3 = BLACK
animationButton.BackgroundTransparency = 0.12
animationButton.Text = "FX // ON"
animationButton.TextColor3 = RED
animationButton.TextSize = 9
animationButton.Font = Enum.Font.GothamBold
animationButton.ZIndex = 100
animationButton.Parent = gui
corner(animationButton, 0.2)
stroke(animationButton, RED, 1, 0.2)
animationButton.Activated:Connect(function()
    if animationButton:GetAttribute("WasDragged") then return end
    setAnimationsEnabled(not animationsEnabled)
    animationButton.Text = animationsEnabled and "FX // ON" or "FX // OFF"
    animationButton.TextColor3 = animationsEnabled and RED or MUTED
end)

-- V29.2: unified mobile command dock.
-- Four primary controls share one clean 2x2 panel with larger touch targets.
local commandDock = frame(gui, "SuperiorCommandDock", UDim2.fromOffset(180, 82),
    UDim2.new(1, -192, 0, 12), PANEL, 0.08)
commandDock:SetAttribute("KeepVisibleWhenHidden", true)
corner(commandDock, 0.14)
stroke(commandDock, RED, 1.4, 0.08)
commandDock.ZIndex = 99
local dockTitle = label(commandDock, "DockTitle", "SUPERIOR // CONTROL", UDim2.new(1, -12, 0, 11),
    UDim2.fromOffset(7, 1), 7, RED, Enum.Font.GothamBold)
dockTitle.ZIndex = 101
local dockAccent = frame(commandDock, "DockAccent", UDim2.new(1, -14, 0, 1),
    UDim2.fromOffset(7, 13), RED, 0.22)
dockAccent.ZIndex = 100

local function styleDockButton(button, textValue, x, y, accent)
    button.Parent = commandDock
    button:SetAttribute("NoDrag", true)
    button.Size = UDim2.fromOffset(82, 32)
    button.Position = UDim2.fromOffset(x, y)
    button.BackgroundColor3 = BLACK
    button.BackgroundTransparency = 0.08
    button.BorderSizePixel = 0
    button.Text = textValue
    button.TextSize = 10
    button.Font = Enum.Font.GothamBold
    button.TextColor3 = accent and RED or WHITE
    button.ZIndex = 101
    corner(button, 0.18)
    stroke(button, accent and RED or WHITE, 1.1, 0.28)
end

styleDockButton(lockBtn, lockBtn.Text, 5, 17, false)
styleDockButton(hudToggle, hudToggle.Text, 93, 17, false)
styleDockButton(hudStyleButton, hudStyleButton.Text, 5, 51, false)
styleDockButton(animationButton, animationButton.Text, 93, 51, true)
for _, control in ipairs({lockBtn, hudToggle, hudStyleButton, animationButton}) do
    control.AutoButtonColor = false
    local edge = control:FindFirstChildOfClass("UIStroke")
    if edge then edge.Thickness = 1.25 end
end


-- V31 // SESSION LAYOUT STUDIO, SMART TOASTS AND REACTIVE CORNER FX
local savedLayoutV31 = nil
local layoutTargetsV31 = {left, right, center, infoPanel, awarenessPanel, tracePanel, speedPanel, alternateHud, commandDock}
local toastBusyV31 = false
local toastLayerV31 = Instance.new("Frame")
toastLayerV31.Name = "SuperiorToastLayer"
toastLayerV31.Size = UDim2.fromOffset(244, 52)
toastLayerV31.Position = UDim2.new(0.5, -122, 0, 100)
toastLayerV31.BackgroundTransparency = 1
toastLayerV31.ZIndex = 140
toastLayerV31.Parent = gui

local function notifyV31(head, body)
    if toastBusyV31 then return end
    toastBusyV31 = true
    local toast = frame(toastLayerV31, "SuperiorToast", UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), BLACK, 0.06)
    toast.ZIndex = 141
    corner(toast, 0.16)
    stroke(toast, RED, 1.4, 0.1)
    local h = label(toast, "ToastHeading", head, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 4), 9, RED, Enum.Font.GothamBold)
    local b = label(toast, "ToastBody", body, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 24), 8, WHITE, Enum.Font.GothamMedium)
    h.ZIndex = 142
    b.ZIndex = 142
    toast.Position = UDim2.fromOffset(0, -10)
    playAnimationTween(toast, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position = UDim2.fromOffset(0, 0)})
    task.delay(2.15, function()
        if toast and toast.Parent then
            playAnimationTween(toast, TweenInfo.new(0.16), {Position = UDim2.fromOffset(0, -10), BackgroundTransparency = 1})
            task.delay(0.18, function() if toast and toast.Parent then toast:Destroy() end end)
        end
        toastBusyV31 = false
    end)
end

local layoutButtonV31 = Instance.new("TextButton")
layoutButtonV31.Name = "LayoutStudioLauncher"
layoutButtonV31.Size = UDim2.fromOffset(58, 30)
layoutButtonV31.Position = UDim2.new(0, 70, 1, -62)
layoutButtonV31.BackgroundColor3 = BLACK
layoutButtonV31.BackgroundTransparency = 0.08
layoutButtonV31.BorderSizePixel = 0
layoutButtonV31.Text = "LAYOUT"
layoutButtonV31.TextColor3 = WHITE
layoutButtonV31.TextSize = 9
layoutButtonV31.Font = Enum.Font.GothamBold
layoutButtonV31.ZIndex = 102
layoutButtonV31.Parent = gui
corner(layoutButtonV31, 0.22)
stroke(layoutButtonV31, RED, 1.3, 0.12)

local layoutPanelV31 = frame(gui, "SuperiorLayoutStudio", UDim2.fromOffset(220, 136), UDim2.new(0.5, -110, 0.5, -68), PANEL, 0.06)
layoutPanelV31.Visible = false
layoutPanelV31.ZIndex = 130
corner(layoutPanelV31, 0.12)
stroke(layoutPanelV31, RED, 1.5, 0.08)
local layoutTitleV31 = label(layoutPanelV31, "LayoutTitle", "LAYOUT STUDIO // SESSION", UDim2.new(1, -14, 0, 20), UDim2.fromOffset(8, 4), 9, RED, Enum.Font.GothamBold)
layoutTitleV31.ZIndex = 132
local layoutStatusV31 = label(layoutPanelV31, "LayoutStatus", "NO SNAPSHOT SAVED", UDim2.new(1, -14, 0, 16), UDim2.fromOffset(8, 25), 8, MUTED)
layoutStatusV31.ZIndex = 132
local function layoutActionV31(name, caption, y)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.new(1, -16, 0, 26)
    b.Position = UDim2.fromOffset(8, y)
    b.BackgroundColor3 = BLACK
    b.BackgroundTransparency = 0.04
    b.BorderSizePixel = 0
    b.Text = caption
    b.TextColor3 = WHITE
    b.TextSize = 9
    b.Font = Enum.Font.GothamBold
    b.ZIndex = 132
    b.Parent = layoutPanelV31
    corner(b, 0.18)
    stroke(b, RED, 1, 0.25)
    return b
end
local saveLayoutV31 = layoutActionV31("SaveLayoutSnapshot", "SAVE CURRENT LAYOUT", 46)
local restoreLayoutV31 = layoutActionV31("RestoreLayoutSnapshot", "RESTORE SAVED LAYOUT", 76)
local closeLayoutV31 = layoutActionV31("CloseLayoutStudio", "CLOSE", 106)
saveLayoutV31.Activated:Connect(function()
    savedLayoutV31 = {}
    for _, panel in ipairs(layoutTargetsV31) do
        if panel and panel.Parent then
            savedLayoutV31[panel] = {Position = panel.Position, Size = panel.Size, Visible = panel.Visible}
        end
    end
    layoutStatusV31.Text = "SAVED FOR THIS SESSION"
    layoutStatusV31.TextColor3 = RED
    notifyV31("LAYOUT SAVED", "Panel arrangement stored for this session.")
end)
restoreLayoutV31.Activated:Connect(function()
    if not savedLayoutV31 then
        layoutStatusV31.Text = "SAVE A LAYOUT FIRST"
        notifyV31("NO SNAPSHOT", "Save the current arrangement first.")
        return
    end
    if focusActive then restoreAdaptiveFocus() end
    for panel, state in pairs(savedLayoutV31) do
        if panel and panel.Parent then
            panel.Size = state.Size
            panel.Position = state.Position
            hudPositionMemory[panel] = state.Position
            if state.Visible then animateIn(panel, 0.22) else panel.Visible = false end
        end
    end
    notifyV31("LAYOUT RESTORED", "Saved panel arrangement restored.")
end)
closeLayoutV31.Activated:Connect(function() animateToggle(layoutPanelV31) end)
layoutButtonV31.Activated:Connect(function()
    if layoutButtonV31:GetAttribute("WasDragged") then return end
    if layoutPanelV31.Visible then animateToggle(layoutPanelV31) else animateIn(layoutPanelV31, 0.22) end
end)

-- Radial 2.0 status pips: compact indicators on each module shortcut.
for _, entry in ipairs(radialNodes) do
    local node = entry.Button
    if node and node.Parent then
        local pip = Instance.new("Frame")
        pip.Name = "StatePip"
        pip.Size = UDim2.fromOffset(5, 5)
        pip.Position = UDim2.new(1, -10, 0, 6)
        pip.BackgroundColor3 = RED
        pip.BorderSizePixel = 0
        pip.ZIndex = node.ZIndex + 1
        pip.Parent = node
        corner(pip, 1)
    end
end

local reactiveCornersV31 = {}
for index = 1, 4 do
    local xPos = index % 2 == 1 and 0 or 1
    local xOffset = index % 2 == 1 and 10 or -40
    local yPos = index <= 2 and 0 or 1
    local yOffset = index <= 2 and 92 or -94
    local color = index == 2 and WHITE or RED
    local h = frame(gui, "ReactiveCornerH_" .. index, UDim2.fromOffset(30, 2), UDim2.new(xPos, xOffset, yPos, yOffset), color, 0.18)
    local v = frame(gui, "ReactiveCornerV_" .. index, UDim2.fromOffset(2, 24), UDim2.new(xPos, index % 2 == 1 and 10 or -12, yPos, yOffset), color, 0.18)
    h.ZIndex = 4
    v.ZIndex = 4
    reactiveCornersV31[index] = {H = h, V = v, Phase = index * 0.8}
end
local reactiveClockV31 = 0
local lowFpsNoticeV31 = false
-- Initial holographic entrance sequence, staggered to avoid a single heavy burst.
local introTargets = {left, right, center, infoPanel, awarenessPanel, tracePanel, speedPanel, commandDock}
for index, target in ipairs(introTargets) do
    target.Visible = false
    task.delay(0.18 * (index - 1), function()
        if target and target.Parent then animateIn(target, 0.3) end
    end)
end

-- Register controls created after the initial GUI pass (HUD style + FX switches).
-- Drag registration is idempotent, so existing controls keep their original handlers.
for _, descendant in ipairs(gui:GetDescendants()) do
    if descendant:IsA("TextButton")
    and descendant ~= speedKnob
    and descendant ~= speedDragBar
    and descendant ~= tracePanelTitle
    and descendant ~= traceButton
    and descendant.Name ~= "CollapseButton"
    and not descendant:IsDescendantOf(radialMenu) then
        tornarMovel(descendant)
    end
end

-- V29.3: cohesive HUD styling, staggered radial choreography and mobile command dock.
print("[SUPERIOR ORB V31.1] Layout Studio + Reactive FX + Initialization Diagnostics")
end, function(err)
    local trace = (debug and debug.traceback) and debug.traceback(tostring(err), 2) or tostring(err)
    return trace
end)
if not __superiorInitOk then
    warn("[SUPERIOR ORB INIT ERROR] " .. tostring(__superiorInitError))
else
    print("[SUPERIOR ORB] Inicialização concluída.")
end
