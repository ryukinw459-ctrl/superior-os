--[[
    SUPERIOR OS V6.2
    SPECTATOR ORB + OBSERVATION HUD

    COLOR SYSTEM:
    RED / WHITE / BLACK

    Use como LocalScript em StarterPlayer > StarterPlayerScripts.
]]

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- PlayerModule supplies the actual mobile joystick / keyboard input vector.
local PlayerControls = nil
pcall(function()
    local PlayerScripts = LocalPlayer:WaitForChild("PlayerScripts", 10)
    local PlayerModule = PlayerScripts and PlayerScripts:WaitForChild("PlayerModule", 10)
    if PlayerModule then
        PlayerControls = require(PlayerModule):GetControls()
    end
end)

--==================================================
-- CONFIGURATION
--==================================================

local controlandoBolinha = false
local bolinha = nil

local velocidadeVoo = 45
local direcaoVertical = 0

local inicioSessao = os.clock()
local fps = 0
local frames = 0
local ultimoFPS = os.clock()

local TOPO = 64              -- espaço para os botões do Roblox
local ALTURA_TELA_PEQUENA = 600

-- SUPERIOR COLOR PALETTE

local RED = Color3.fromRGB(235, 15, 35)
local WHITE = Color3.fromRGB(255, 255, 255)
local DARK = Color3.fromRGB(5, 5, 7)
local GREY = Color3.fromRGB(155, 155, 165)
local BLACK = Color3.fromRGB(0, 0, 0)

local cicloCores = {
    RED,
    WHITE,
    Color3.fromRGB(25, 25, 28)
}

--==================================================
-- GUI SETUP
--==================================================

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

if PlayerGui:FindFirstChild("SuperiorOS") then
    PlayerGui.SuperiorOS:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SuperiorOS"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 20
ScreenGui.Parent = PlayerGui

--==================================================
-- UI UTILITIES
--==================================================

local function corner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 5)
    c.Parent = obj
end

local function stroke(obj, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or RED
    s.Thickness = thickness or 1
    s.Transparency = 0.2
    s.Parent = obj
    return s
end

local function label(parent, name, text, size, pos, color, textSize)

    local l = Instance.new("TextLabel")

    l.Name = name
    l.Size = size
    l.Position = pos
    l.BackgroundTransparency = 1

    l.Text = text
    l.TextColor3 = color or WHITE
    l.TextSize = textSize or 12

    l.Font = Enum.Font.GothamMedium
    l.TextXAlignment = Enum.TextXAlignment.Left

    l.Parent = parent

    return l
end

local function panel(name, size, pos, parent)

    local p = Instance.new("Frame")

    p.Name = name
    p.Size = size
    p.Position = pos

    p.BackgroundColor3 = DARK
    p.BackgroundTransparency = 0.12
    p.BorderSizePixel = 0

    p.Parent = parent or ScreenGui

    corner(p, 5)
    stroke(p, RED, 1)

    return p
end

--==================================================
-- HEADER (toque para abrir/fechar os painéis)
--==================================================

local Header = panel(
    "Header",
    UDim2.new(0, 205, 0, 57),
    UDim2.new(0, 12, 0, TOPO)
)

label(
    Header,
    "Title",
    "SUPERIOR OS",
    UDim2.new(1,-15,0,29),
    UDim2.new(0,10,0,4),
    RED,
    21
)

local Subtitle = label(
    Header,
    "Subtitle",
    "SYSTEM ACTIVE",
    UDim2.new(1,-15,0,16),
    UDim2.new(0,11,0,34),
    WHITE,
    10
)

local HeaderToggle = Instance.new("TextButton")
HeaderToggle.Name = "Toggle"
HeaderToggle.Size = UDim2.new(1,0,1,0)
HeaderToggle.BackgroundTransparency = 1
HeaderToggle.Text = ""
HeaderToggle.Parent = Header

-- Coluna rolável: nunca passa do fim da tela

local Column = Instance.new("ScrollingFrame")
Column.Name = "Column"
Column.Position = UDim2.new(0,10,0,TOPO+65)
Column.Size = UDim2.new(0,221,1,-(TOPO+73))
Column.CanvasSize = UDim2.new(0,0,0,468)
Column.BackgroundTransparency = 1
Column.BorderSizePixel = 0
Column.ScrollBarThickness = 3
Column.ScrollBarImageColor3 = RED
Column.ScrollingDirection = Enum.ScrollingDirection.Y
Column.Parent = ScreenGui

local columnLimit = Instance.new("UISizeConstraint")
columnLimit.MaxSize = Vector2.new(221,468)
columnLimit.Parent = Column

local function mostrarPaineis(abrir)
    Column.Visible = abrir
    Subtitle.Text = abrir and "SYSTEM ACTIVE  [-]" or "SYSTEM ACTIVE  [+]"
end

local function telaPequena()
    return Camera.ViewportSize.Y < ALTURA_TELA_PEQUENA
end

mostrarPaineis(not telaPequena())

HeaderToggle.Activated:Connect(function()
    mostrarPaineis(not Column.Visible)
end)

--==================================================
-- SERVER MONITOR
--==================================================

local Monitor = panel(
    "Monitor",
    UDim2.new(0, 130, 0, 57),
    UDim2.new(1,-142,0,TOPO)
)

local FPSLabel = label(
    Monitor,
    "FPS",
    "FPS: 0",
    UDim2.new(1,-12,0,23),
    UDim2.new(0,9,0,5),
    WHITE,
    16
)

local PingLabel = label(
    Monitor,
    "PING",
    "PING: --",
    UDim2.new(1,-12,0,20),
    UDim2.new(0,9,0,30),
    GREY,
    11
)

--==================================================
-- SUIT DIAGNOSTICS
--==================================================

local Diagnostics = panel(
    "Diagnostics",
    UDim2.new(0, 215, 0, 195),
    UDim2.new(0,2,0,2),
    Column
)

label(
    Diagnostics,
    "DiagTitle",
    "SUIT DIAGNOSTICS",
    UDim2.new(1,-15,0,23),
    UDim2.new(0,10,0,5),
    WHITE,
    12
)

local HealthLabel = label(
    Diagnostics,
    "Health",
    "100%",
    UDim2.new(1,0,0,35),
    UDim2.new(0,0,0,35),
    RED,
    27
)

HealthLabel.TextXAlignment = Enum.TextXAlignment.Center

local IntegrityLabel = label(
    Diagnostics,
    "Integrity",
    "SUIT INTEGRITY",
    UDim2.new(1,0,0,18),
    UDim2.new(0,0,0,70),
    WHITE,
    10
)

IntegrityLabel.TextXAlignment = Enum.TextXAlignment.Center

local function diagnosticLine(y, name, initial)

    label(
        Diagnostics,
        name,
        name,
        UDim2.new(0,115,0,20),
        UDim2.new(0,12,0,y),
        GREY,
        10
    )

    local right = label(
        Diagnostics,
        name.."Value",
        initial,
        UDim2.new(0,75,0,20),
        UDim2.new(1,-83,0,y),
        RED,
        10
    )

    right.TextXAlignment = Enum.TextXAlignment.Right

    return right
end

local WebStatus = diagnosticLine(100,"WEB SHOOTERS","READY")
local SenseStatus = diagnosticLine(121,"SPIDER SENSE","ACTIVE")
local OrbStatus = diagnosticLine(142,"ORBITAL SYSTEM","ONLINE")
local SessionStatus = diagnosticLine(163,"SESSION","ACTIVE")

--==================================================
-- OBSERVATION SCANNER
--==================================================

local ScanPanel = panel(
    "ObservationScan",
    UDim2.new(0,215,0,175),
    UDim2.new(0,2,0,207),
    Column
)

label(
    ScanPanel,
    "ScanTitle",
    "OBSERVATION SCAN",
    UDim2.new(1,-15,0,23),
    UDim2.new(0,10,0,5),
    RED,
    12
)

local PlayerCount = label(
    ScanPanel,
    "PlayerCount",
    "PLAYERS: 0",
    UDim2.new(1,-15,0,18),
    UDim2.new(0,10,0,27),
    WHITE,
    10
)

local PlayerList = Instance.new("ScrollingFrame")

PlayerList.Name = "PlayerList"
PlayerList.Size = UDim2.new(1,-15,1,-53)
PlayerList.Position = UDim2.new(0,8,0,47)

PlayerList.BackgroundTransparency = 1
PlayerList.BorderSizePixel = 0

PlayerList.ScrollBarThickness = 2
PlayerList.ScrollBarImageColor3 = RED

PlayerList.CanvasSize = UDim2.new(0,0,0,0)
PlayerList.Parent = ScanPanel

local PlayerLayout = Instance.new("UIListLayout")

PlayerLayout.Padding = UDim.new(0,4)
PlayerLayout.Parent = PlayerList

--==================================================
-- ENVIRONMENT
--==================================================

local Environment = panel(
    "Environment",
    UDim2.new(0,215,0,75),
    UDim2.new(0,2,0,391),
    Column
)

label(
    Environment,
    "EnvironmentTitle",
    "ENVIRONMENT",
    UDim2.new(1,-15,0,20),
    UDim2.new(0,10,0,3),
    WHITE,
    11
)

local TimeLabel = label(
    Environment,
    "Time",
    "SESSION: 00:00",
    UDim2.new(1,-15,0,18),
    UDim2.new(0,10,0,25),
    GREY,
    10
)

local LocationLabel = label(
    Environment,
    "Location",
    "LOCATION: LOCAL",
    UDim2.new(1,-15,0,18),
    UDim2.new(0,10,0,46),
    GREY,
    10
)

--==================================================
-- CENTRAL TARGETING RETICLE
--==================================================

local Reticle = Instance.new("Frame")

Reticle.Name = "TargetingReticle"
Reticle.Size = UDim2.new(0,145,0,145)

Reticle.AnchorPoint = Vector2.new(0.5,0.5)
Reticle.Position = UDim2.new(0.5,0,0.5,0)

Reticle.BackgroundTransparency = 1
Reticle.Parent = ScreenGui

local Ring = Instance.new("Frame")

Ring.Size = UDim2.new(1,0,1,0)
Ring.BackgroundTransparency = 1
Ring.Parent = Reticle

corner(Ring,100)
local ringStroke = stroke(Ring,RED,2)

-- A rotação é aplicada ao Frame do anel.
-- UIGradient não pode ser colocado dentro de UIStroke; isso causava
-- um erro de execução antes de os botões serem criados.

local InnerRing = Instance.new("Frame")

InnerRing.Size = UDim2.new(0,35,0,35)

InnerRing.AnchorPoint = Vector2.new(0.5,0.5)
InnerRing.Position = UDim2.new(0.5,0,0.5,0)

InnerRing.BackgroundTransparency = 1
InnerRing.Parent = Reticle

corner(InnerRing,100)
stroke(InnerRing,WHITE,1)

local CenterDot = Instance.new("Frame")

CenterDot.Size = UDim2.new(0,5,0,5)

CenterDot.AnchorPoint = Vector2.new(0.5,0.5)
CenterDot.Position = UDim2.new(0.5,0,0.5,0)

CenterDot.BackgroundColor3 = RED
CenterDot.BorderSizePixel = 0
CenterDot.Parent = Reticle

corner(CenterDot,10)

local function makeLine(parent,size,pos)

    local line = Instance.new("Frame")

    line.Size = size
    line.Position = pos

    line.BackgroundColor3 = RED
    line.BorderSizePixel = 0

    line.Parent = parent

    return line
end

makeLine(
    Reticle,
    UDim2.new(0,1,0,25),
    UDim2.new(0.5,0,0,-28)
)

makeLine(
    Reticle,
    UDim2.new(0,1,0,25),
    UDim2.new(0.5,0,1,3)
)

makeLine(
    Reticle,
    UDim2.new(0,25,0,1),
    UDim2.new(0,-28,0.5,0)
)

makeLine(
    Reticle,
    UDim2.new(0,25,0,1),
    UDim2.new(1,3,0.5,0)
)

--==================================================
-- RETICLE ANIMATION
--==================================================

task.spawn(function()

    while ScreenGui.Parent do

        TweenService:Create(
            Ring,
            TweenInfo.new(
                1.5,
                Enum.EasingStyle.Sine,
                Enum.EasingDirection.InOut
            ),
            {
                Rotation = Ring.Rotation + 90
            }
        ):Play()

        TweenService:Create(
            CenterDot,
            TweenInfo.new(0.7),
            {
                BackgroundColor3 = WHITE
            }
        ):Play()

        task.wait(0.7)

        TweenService:Create(
            CenterDot,
            TweenInfo.new(0.7),
            {
                BackgroundColor3 = RED
            }
        ):Play()

        task.wait(0.8)

    end
end)

--==================================================
-- ORB BUTTONS
--==================================================

local function criarBotao(nome,texto,tamanho,posicao,cor)

    local btn = Instance.new("TextButton")

    btn.Name = nome
    btn.Size = tamanho
    btn.Position = posicao

    btn.BackgroundColor3 = DARK
    btn.BackgroundTransparency = 0.1

    btn.Text = texto
    btn.TextColor3 = cor
    btn.TextSize = 13

    btn.Font = Enum.Font.GothamBold
    btn.Active = true

    btn.Parent = ScreenGui

    corner(btn,100)
    stroke(btn,cor,2)

    return btn
end

local MainBtn = criarBotao(
    "MainBtn",
    "CONTROL ORB",
    UDim2.new(0,100,0,48),
    UDim2.new(0.5,-50,0.83,0),
    RED
)

MainBtn.Draggable = true

local UpBtn = criarBotao(
    "UpBtn",
    "▲",
    UDim2.new(0,55,0,55),
    UDim2.new(1,-70,0.55,-60),
    WHITE
)

local DownBtn = criarBotao(
    "DownBtn",
    "▼",
    UDim2.new(0,55,0,55),
    UDim2.new(1,-70,0.55,5),
    WHITE
)

UpBtn.Visible = false
DownBtn.Visible = false

-- Mantém a direção vertical enquanto o botão estiver pressionado.
local toqueVerticalAtivo = nil

local function segurar(btn, direcao)
    btn.InputBegan:Connect(function(input)
        local tipo = input.UserInputType
        if tipo ~= Enum.UserInputType.Touch
            and tipo ~= Enum.UserInputType.MouseButton1 then
            return
        end

        direcaoVertical = direcao
        toqueVerticalAtivo = input
    end)
end

UserInputService.InputEnded:Connect(function(input)
    if toqueVerticalAtivo == input then
        toqueVerticalAtivo = nil
        direcaoVertical = 0
    elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
        direcaoVertical = 0
    end
end)

segurar(UpBtn, 1)
segurar(DownBtn, -1)

--==================================================
-- ORB CREATION
--==================================================

local function atualizarOrbe()
    if bolinha and bolinha.Parent then
        return bolinha
    end

    -- Orb ancorada: movimento controlado pelo RenderStepped,
    -- sem depender da simulação de física/rede do jogo.
    bolinha = Instance.new("Part")
    bolinha.Name = "SpectatorOrb"
    bolinha.Shape = Enum.PartType.Ball
    bolinha.Size = Vector3.new(1.3, 1.3, 1.3)
    bolinha.Material = Enum.Material.Neon
    bolinha.Color = RED
    bolinha.Transparency = 0
    bolinha.CastShadow = false
    bolinha.CanCollide = false
    bolinha.CanTouch = false
    bolinha.CanQuery = false
    bolinha.Anchored = true

    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then
        bolinha.CFrame = root.CFrame * CFrame.new(2.5, 2, 2.5)
    else
        bolinha.CFrame = Camera.CFrame * CFrame.new(0, 0, -5)
    end

    bolinha.Parent = workspace

    local light = Instance.new("PointLight")
    light.Name = "OrbGlow"
    light.Color = RED
    light.Brightness = 1.5
    light.Range = 9
    light.Parent = bolinha

    return bolinha
end

--==================================================
-- ORB CONTROL
--==================================================

MainBtn.Activated:Connect(function()

    local char = LocalPlayer.Character

    local root = char and
        char:FindFirstChild("HumanoidRootPart")

    local hum = char and
        char:FindFirstChildOfClass("Humanoid")

    if not root or not hum then
        return
    end

    controlandoBolinha = not controlandoBolinha

    if controlandoBolinha then

        root.Anchored = true

        MainBtn.Text = "RETURN"
        MainBtn.TextColor3 = WHITE

        UpBtn.Visible = true
        DownBtn.Visible = true

        local orb = atualizarOrbe()
        orb.CFrame = root.CFrame * CFrame.new(0, 4, -5)

        Camera.CameraSubject = orb

        OrbStatus.Text = "PILOT MODE"

        -- libera a área do joystick no celular
        if telaPequena() then
            mostrarPaineis(false)
        end

    else

        root.Anchored = false

        MainBtn.Text = "CONTROL ORB"
        MainBtn.TextColor3 = RED

        UpBtn.Visible = false
        DownBtn.Visible = false

        direcaoVertical = 0

        Camera.CameraSubject = hum

        OrbStatus.Text = "COMPANION"

    end
end)

--==================================================
-- PLAYER SCANNER
--==================================================

local function atualizarPlayers()

    for _,v in ipairs(PlayerList:GetChildren()) do

        if v:IsA("Frame") then
            v:Destroy()
        end

    end

    local char = LocalPlayer.Character

    local root = char and
        char:FindFirstChild("HumanoidRootPart")

    local jogadores = {}

    for _,player in ipairs(Players:GetPlayers()) do

        if player ~= LocalPlayer then

            local pchar = player.Character

            local proot = pchar and
                pchar:FindFirstChild("HumanoidRootPart")

            local hum = pchar and
                pchar:FindFirstChildOfClass("Humanoid")

            if proot and hum then

                local distancia = root and
                    (root.Position-proot.Position).Magnitude or 0

                table.insert(jogadores,{
                    player = player,
                    humanoid = hum,
                    distance = distancia
                })

            end
        end
    end

    table.sort(jogadores,function(a,b)
        return a.distance < b.distance
    end)

    PlayerCount.Text = "PLAYERS: "..#jogadores

    for i,info in ipairs(jogadores) do

        if i > 8 then
            break
        end

        local row = Instance.new("Frame")

        row.Size = UDim2.new(1,-5,0,31)
        row.BackgroundColor3 = Color3.fromRGB(20,20,23)
        row.BackgroundTransparency = 0.15

        row.BorderSizePixel = 0
        row.Parent = PlayerList

        corner(row,3)

        label(
            row,
            "PlayerName",
            info.player.DisplayName,
            UDim2.new(0.48,0,0,15),
            UDim2.new(0,5,0,1),
            WHITE,
            10
        )

        local health = math.floor(info.humanoid.Health)
        local maxHealth = math.floor(info.humanoid.MaxHealth)

        label(
            row,
            "Health",
            health.."/"..maxHealth,
            UDim2.new(0.28,0,0,15),
            UDim2.new(0.48,0,0,1),
            RED,
            9
        )

        label(
            row,
            "Distance",
            math.floor(info.distance).."m",
            UDim2.new(0.23,0,0,15),
            UDim2.new(0.76,0,0,1),
            WHITE,
            9
        )

        -- HEALTH BAR

        local barBG = Instance.new("Frame")

        barBG.Size = UDim2.new(1,-10,0,3)
        barBG.Position = UDim2.new(0,5,1,-6)

        barBG.BackgroundColor3 = Color3.fromRGB(45,10,15)
        barBG.BorderSizePixel = 0

        barBG.Parent = row

        local bar = Instance.new("Frame")

        bar.Size = UDim2.new(
            math.clamp(
                info.humanoid.Health /
                math.max(info.humanoid.MaxHealth,1),
                0,
                1
            ),
            0,1,0
        )

        bar.BackgroundColor3 = RED
        bar.BorderSizePixel = 0

        bar.Parent = barBG

    end

    PlayerList.CanvasSize = UDim2.new(
        0,
        0,
        0,
        PlayerLayout.AbsoluteContentSize.Y+5
    )
end

--==================================================
-- MAIN UPDATE LOOP
--==================================================

RunService.RenderStepped:Connect(function(deltaTime)

    if workspace.CurrentCamera then
        Camera = workspace.CurrentCamera
    end

    local char = LocalPlayer.Character

    local root = char and
        char:FindFirstChild("HumanoidRootPart")

    local hum = char and
        char:FindFirstChildOfClass("Humanoid")

    if root and hum then

        local proporcao = math.clamp(
            hum.Health / math.max(hum.MaxHealth,1),
            0,
            1
        )

        HealthLabel.Text = math.max(0, math.ceil(proporcao*100 - 0.001)).."%"

        if hum.Health <= 0 then
            HealthLabel.TextColor3 = RED
        else
            HealthLabel.TextColor3 = WHITE
        end

        -- a orbe aparece desde o início (e volta se for destruída)
        atualizarOrbe()

        if bolinha and bolinha.Parent then
            if controlandoBolinha then
                local moveVector = Vector3.zero

                if PlayerControls then
                    local ok, result = pcall(function()
                        return PlayerControls:GetMoveVector()
                    end)
                    if ok and typeof(result) == "Vector3" then
                        moveVector = result
                    end
                end

                -- Convert joystick direction to world space using the camera.
                local cam = workspace.CurrentCamera
                local movimento = Vector3.zero
                if cam then
                    local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
                    local forward = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
                    if right.Magnitude > 0 then right = right.Unit end
                    if forward.Magnitude > 0 then forward = forward.Unit end
                    movimento = right * moveVector.X - forward * moveVector.Z
                end

                if movimento.Magnitude > 1 then
                    movimento = movimento.Unit
                end

                local vertical = Vector3.new(0, direcaoVertical, 0)
                bolinha.Position = bolinha.Position
                    + (movimento + vertical) * velocidadeVoo * deltaTime
            else
                local posAlvo = (root.CFrame * CFrame.new(2.5, 2, 2.5)).Position
                local alpha = math.clamp(deltaTime * 5, 0, 1)
                bolinha.Position = bolinha.Position:Lerp(posAlvo, alpha)
            end
        end
    end

    -- ORB COLOR ANIMATION

    if bolinha and bolinha.Parent then

        local tempo = os.clock()*0.7

        local progresso = tempo%#cicloCores

        local indice = math.floor(progresso)+1

        local proximo = (indice%#cicloCores)+1

        bolinha.Color = cicloCores[indice]:Lerp(
            cicloCores[proximo],
            progresso%1
        )
        local glow = bolinha:FindFirstChild("OrbGlow")
        if glow then
            glow.Color = bolinha.Color
        end

    end

    -- FPS COUNTER

    frames = frames+1

    if os.clock()-ultimoFPS >= 1 then

        fps = frames
        frames = 0
        ultimoFPS = os.clock()

        FPSLabel.Text = "FPS: "..fps

    end

end)

--==================================================
-- INFORMATION REFRESH
--==================================================

task.spawn(function()

    while ScreenGui.Parent do

        local elapsed = math.floor(
            os.clock()-inicioSessao
        )

        local minutes = math.floor(elapsed/60)
        local seconds = elapsed%60

        TimeLabel.Text = string.format(
            "SESSION: %02d:%02d",
            minutes,
            seconds
        )

        local pingText = "--"

        pcall(function()

            local network = Stats.Network

            local item =
                network.ServerStatsItem["Data Ping"]

            pingText = math.floor(
                item:GetValue()
            ).." MS"

        end)

        PingLabel.Text = "PING: "..pingText

        local char = LocalPlayer.Character

        local hum = char and
            char:FindFirstChildOfClass("Humanoid")

        if hum then

            WebStatus.Text = "READY"
            SenseStatus.Text = "ACTIVE"

        else

            WebStatus.Text = "OFFLINE"
            SenseStatus.Text = "OFFLINE"

        end

        atualizarPlayers()

        task.wait(1)

    end
end)

--==================================================
-- RESPAWN HANDLING
--==================================================

LocalPlayer.CharacterAdded:Connect(function(char)

    controlandoBolinha = false
    direcaoVertical = 0

    MainBtn.Text = "CONTROL ORB"
    MainBtn.TextColor3 = RED

    UpBtn.Visible = false
    DownBtn.Visible = false

    OrbStatus.Text = "COMPANION"

    task.wait(1)

    local hum = char:FindFirstChildOfClass("Humanoid")

    if workspace.CurrentCamera then
        Camera = workspace.CurrentCamera
    end

    if hum and Camera then
        Camera.CameraSubject = hum
    end

end)

--==================================================
-- SYSTEM START
--==================================================

print("--------------------------------")
print("SUPERIOR OS V6.2")
print("COLOR SYSTEM: RED / WHITE / BLACK")
print("OBSERVATION SYSTEM: ACTIVE")
print("SPECTATOR ORB: READY")
print("ORB INPUT:", PlayerControls and "PLAYER CONTROLS READY" or "FALLBACK INPUT")
print("--------------------------------")
