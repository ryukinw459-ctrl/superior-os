-- [[ SUPERIOR ORB V8 - HOLOGRAM + VISIBLE PLAYER SCANNER ]]
-- Local visual HUD. Player markers are shown only when the character is on-screen
-- and has a clear line of sight (no wall-through highlighting).

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Camera = workspace.CurrentCamera
local controlandoBolinha = false
local bolinha = nil
local velocityMotor = nil
local velocidadeVoo = 45
local direcaoVertical = 0

local cicloCores = {
    Color3.fromRGB(235, 255, 255),
    Color3.fromRGB(0, 220, 255),
    Color3.fromRGB(55, 125, 255),
}

-- Remove a versão anterior, caso exista.
local antigo = PlayerGui:FindFirstChild("OrbeControlHub")
if antigo then antigo:Destroy() end

local cyan = Color3.fromRGB(0, 220, 255)
local white = Color3.fromRGB(235, 250, 255)
local dark = Color3.fromRGB(5, 15, 25)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "OrbeControlHub"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 20
ScreenGui.Parent = PlayerGui

local function arredondar(obj, raio)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(raio or 1, 0)
    c.Parent = obj
    return c
end

local function contorno(obj, cor, espessura, transparencia)
    local s = Instance.new("UIStroke")
    s.Color = cor
    s.Thickness = espessura or 1.5
    s.Transparency = transparencia or 0
    s.Parent = obj
    return s
end

local function criarBotao(nome, texto, tamanho, posicao, cor, textoSize)
    local btn = Instance.new("TextButton")
    btn.Name = nome
    btn.Size = tamanho
    btn.Position = posicao
    btn.BackgroundColor3 = dark
    btn.BackgroundTransparency = 0.24
    btn.Text = texto
    btn.TextColor3 = cor
    btn.TextSize = textoSize or 14
    btn.Font = Enum.Font.GothamBold
    btn.TextWrapped = true
    btn.Active = true
    btn.AutoButtonColor = true
    btn.Parent = ScreenGui
    arredondar(btn, 1)
    contorno(btn, cor, 1.8, 0.08)
    return btn
end

-- Botão principal e controlos verticais.
local MainBtn = criarBotao(
    "MainBtn", "ORBE\nPILOTAR",
    UDim2.new(0, 88, 0, 88),
    UDim2.new(0.5, -44, 0.13, 0),
    cyan, 13
)

local UpBtn = criarBotao(
    "UpBtn", "▲",
    UDim2.new(0, 54, 0, 54),
    UDim2.new(1, -70, 0.52, -60),
    white, 20
)
UpBtn.Visible = false

local DownBtn = criarBotao(
    "DownBtn", "▼",
    UDim2.new(0, 54, 0, 54),
    UDim2.new(1, -70, 0.52, 8),
    white, 20
)
DownBtn.Visible = false

UpBtn.MouseButton1Down:Connect(function()
    direcaoVertical = 1
end)
UpBtn.MouseButton1Up:Connect(function()
    if direcaoVertical == 1 then direcaoVertical = 0 end
end)
UpBtn.MouseLeave:Connect(function()
    if direcaoVertical == 1 then direcaoVertical = 0 end
end)

DownBtn.MouseButton1Down:Connect(function()
    direcaoVertical = -1
end)
DownBtn.MouseButton1Up:Connect(function()
    if direcaoVertical == -1 then direcaoVertical = 0 end
end)
DownBtn.MouseLeave:Connect(function()
    if direcaoVertical == -1 then direcaoVertical = 0 end
end)

-- Scanner: um marcador simples por jogador, apenas com linha de visão.
local marcadores = {}

local function criarMarcador(player)
    local holder = Instance.new("Frame")
    holder.Name = "Player_" .. player.UserId
    holder.Size = UDim2.fromOffset(130, 76)
    holder.BackgroundTransparency = 1
    holder.Visible = false
    holder.Parent = ScreenGui

    local circle = Instance.new("Frame")
    circle.Name = "Circle"
    circle.Size = UDim2.fromOffset(38, 38)
    circle.Position = UDim2.new(0.5, -19, 0, 18)
    circle.BackgroundTransparency = 1
    circle.Parent = holder
    arredondar(circle, 1)
    contorno(circle, cyan, 1.7, 0.05)

    local inner = Instance.new("Frame")
    inner.Size = UDim2.fromOffset(5, 5)
    inner.Position = UDim2.new(0.5, -2.5, 0.5, -2.5)
    inner.BackgroundColor3 = white
    inner.BackgroundTransparency = 0.1
    inner.Parent = circle
    arredondar(inner, 1)

    local name = Instance.new("TextLabel")
    name.Name = "PlayerName"
    name.Size = UDim2.new(1, 0, 0, 18)
    name.Position = UDim2.new(0, 0, 0, 0)
    name.BackgroundTransparency = 1
    name.TextColor3 = white
    name.TextStrokeTransparency = 0.55
    name.TextSize = 12
    name.Font = Enum.Font.GothamBold
    name.Text = player.DisplayName
    name.Parent = holder

    local distance = Instance.new("TextLabel")
    distance.Name = "Distance"
    distance.Size = UDim2.new(1, 0, 0, 16)
    distance.Position = UDim2.new(0, 0, 0, 57)
    distance.BackgroundTransparency = 1
    distance.TextColor3 = cyan
    distance.TextStrokeTransparency = 0.6
    distance.TextSize = 11
    distance.Font = Enum.Font.GothamMedium
    distance.Parent = holder

    marcadores[player] = holder
end

local function removerMarcador(player)
    local marker = marcadores[player]
    if marker then marker:Destroy() end
    marcadores[player] = nil
end

for _, player in ipairs(Players:GetPlayers()) do
    if player ~= LocalPlayer then criarMarcador(player) end
end

Players.PlayerAdded:Connect(function(player)
    if player ~= LocalPlayer then criarMarcador(player) end
end)

Players.PlayerRemoving:Connect(removerMarcador)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function temLinhaDeVisao(targetCharacter, targetRoot)
    local camera = workspace.CurrentCamera
    local character = LocalPlayer.Character
    rayParams.FilterDescendantsInstances = {character, targetCharacter}
    local origem = camera.CFrame.Position
    local direcao = targetRoot.Position - origem
    local resultado = workspace:Raycast(origem, direcao, rayParams)
    -- Como o personagem alvo foi excluído, qualquer resultado é um obstáculo.
    return resultado == nil
end

-- Cria o orbe com o mesmo sistema de movimento da V5.
local function atualizarOrbe()
    if bolinha and bolinha.Parent then return end

    bolinha = Instance.new("Part")
    bolinha.Name = "SuperiorOrb"
    bolinha.Shape = Enum.PartType.Ball
    bolinha.Size = Vector3.new(1.3, 1.3, 1.3)
    bolinha.Material = Enum.Material.Neon
    bolinha.Color = cyan
    bolinha.CanCollide = false
    bolinha.Anchored = false
    bolinha.Parent = workspace

    local att = Instance.new("Attachment")
    att.Parent = bolinha

    velocityMotor = Instance.new("LinearVelocity")
    velocityMotor.Attachment0 = att
    velocityMotor.MaxForce = 100000
    velocityMotor.RelativeTo = Enum.ActuatorRelativeTo.World
    velocityMotor.VectorVelocity = Vector3.zero
    velocityMotor.Parent = bolinha

    local antiGrav = Instance.new("BodyForce")
    antiGrav.Force = Vector3.new(0, bolinha:GetMass() * workspace.Gravity, 0)
    antiGrav.Parent = bolinha
end

MainBtn.MouseButton1Click:Connect(function()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    controlandoBolinha = not controlandoBolinha

    if controlandoBolinha then
        atualizarOrbe()
        root.Anchored = true
        bolinha.CFrame = root.CFrame * CFrame.new(0, 4, -5)
        MainBtn.Text = "RETURN"
        MainBtn.TextColor3 = white
        UpBtn.Visible = true
        DownBtn.Visible = true
        local camera = workspace.CurrentCamera
        if camera then camera.CameraSubject = bolinha end
    else
        root.Anchored = false
        MainBtn.Text = "ORBE\nPILOTAR"
        MainBtn.TextColor3 = cyan
        UpBtn.Visible = false
        DownBtn.Visible = false
        direcaoVertical = 0
        local hum = char:FindFirstChildOfClass("Humanoid")
        local camera = workspace.CurrentCamera
        if camera and hum then camera.CameraSubject = hum end
    end
end)

-- Atualização do scanner, movimento e efeito de cor.
RunService.RenderStepped:Connect(function()
    local camera = workspace.CurrentCamera
    if not camera then return end
    Camera = camera

    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")

    for player, marker in pairs(marcadores) do
        local targetChar = player.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        local humanoid = targetChar and targetChar:FindFirstChildOfClass("Humanoid")

        if targetRoot and humanoid and humanoid.Health > 0 then
            local screenPos, onScreen = camera:WorldToViewportPoint(targetRoot.Position + Vector3.new(0, 2.8, 0))
            local distanceStuds = root and (targetRoot.Position - root.Position).Magnitude or 0
            local visible = onScreen and screenPos.Z > 0 and temLinhaDeVisao(targetChar, targetRoot)

            marker.Visible = visible
            if visible then
                marker.Position = UDim2.fromOffset(screenPos.X - 65, screenPos.Y - 38)
                marker.PlayerName.Text = player.DisplayName
                marker.Distance.Text = string.format("%d studs", math.floor(distanceStuds + 0.5))
            end
        else
            marker.Visible = false
        end
    end

    if not root then return end

    if controlandoBolinha and bolinha and bolinha.Parent and velocityMotor then
        local hum = char:FindFirstChildOfClass("Humanoid")
        local moveDirection = hum and hum.MoveDirection or Vector3.zero
        velocityMotor.VectorVelocity =
            (moveDirection * velocidadeVoo) +
            (Vector3.new(0, direcaoVertical, 0) * velocidadeVoo)
    else
        if not bolinha or not bolinha.Parent then
            atualizarOrbe()
        end
        if bolinha and velocityMotor then
            local posAlvo = (root.CFrame * CFrame.new(2.5, 2, 2.5)).Position
            velocityMotor.VectorVelocity = (posAlvo - bolinha.Position) * 5
        end
    end

    if bolinha and bolinha.Parent then
        local tempo = os.clock()
        local progresso = (tempo * 0.7) % #cicloCores
        local indice = math.floor(progresso) + 1
        local proximo = (indice % #cicloCores) + 1
        bolinha.Color = cicloCores[indice]:Lerp(cicloCores[proximo], progresso % 1)
    end
end)

print("[SUPERIOR ORB V8] Hologram HUD + visible player scanner loaded")
