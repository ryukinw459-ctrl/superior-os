-- Roblox simulado: apenas o que o SUPERIOR ORB usa. Não substitui o Roblox Studio.
local NOW, DEFERRED, ERRORS, WARNS = 100, false, {}, {}
local deferredQueue, delayed = {}, {}
local os = { clock = function() return NOW end }
local function run(fn, ...)
    local co = coroutine.create(fn)
    local ok, err = coroutine.resume(co, ...)
    if not ok then table.insert(ERRORS, tostring(err)) end
end
local task = {
    wait = function(t) NOW += t or 0.03 return t or 0.03 end,
    spawn = function(f, ...) run(f, ...) end,
    delay = function(t, f) table.insert(delayed, { at = NOW + t, fn = f }) end,
}
local function warn(m) table.insert(WARNS, m) end

local Signal = {}
Signal.__index = Signal
local function newSignal() return setmetatable({ list = {} }, Signal) end
function Signal:Connect(fn)
    local c = { fn = fn, on = true }
    local list = self.list
    function c:Disconnect()
        self.on = false
        local i = table.find(list, self)
        if i then table.remove(list, i) end
    end
    table.insert(list, c)
    return c
end
function Signal:Fire(...) for _, c in ipairs(table.clone(self.list)) do if c.on then run(c.fn, ...) end end end
function Signal:count() return #self.list end

local V3 = {}
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
V3.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b)
    if type(a) == "number" then a, b = b, a end
    if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
    return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__index = function(a, k)
    if k == "Magnitude" then return math.sqrt(a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) end
    if k == "Unit" then local m = a.Magnitude return v3(a.X / m, a.Y / m, a.Z / m) end
    return nil
end
local Vector3 = { new = v3, zero = v3() }
local Vector2 = { new = function(x, y) return { X = x, Y = y } end }
local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local function cross(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end

local CF = {}
local function cf(p, r, u, b) return setmetatable({ Position = p, R = r or v3(1, 0, 0), U = u or v3(0, 1, 0), B = b or v3(0, 0, 1) }, CF) end
local function rotate(c, v) return c.R * v.X + c.U * v.Y + c.B * v.Z end
CF.__index = function(c, k)
    if k == "LookVector" then return -c.B end
    if k == "UpVector" then return c.U end
    if k == "PointToObjectSpace" then
        return function(self, p) local d = p - self.Position return v3(dot(d, self.R), dot(d, self.U), dot(d, self.B)) end
    end
    return nil
end
CF.__mul = function(a, b) return cf(a.Position + rotate(a, b.Position), rotate(a, b.R), rotate(a, b.U), rotate(a, b.B)) end
local CFrame = {
    new = function(x, y, z) if type(x) == "table" then return cf(x) end return cf(v3(x, y, z)) end,
    lookAt = function(pos, target)
        local look = (target - pos).Unit
        local right = cross(look, v3(0, 1, 0))
        right = right.Magnitude < 1e-6 and v3(1, 0, 0) or right.Unit
        return cf(pos, right, cross(right, look), -look)
    end,
}

local function ud(s, o) return { Scale = s or 0, Offset = o or 0 } end
local UDim = { new = ud }
local UDim2 = {
    new = function(a, b, c, d) return { X = ud(a, b), Y = ud(c, d) } end,
    fromOffset = function(x, y) return { X = ud(0, x), Y = ud(0, y) } end,
    fromScale = function(x, y) return { X = ud(x, 0), Y = ud(y, 0) } end,
}
local function color(r, g, b) return { R = r, G = g, B = b, Lerp = function(s, o, t) return color(s.R + (o.R - s.R) * t, s.G + (o.G - s.G) * t, s.B + (o.B - s.B) * t) end } end
local Color3 = { fromRGB = color }
local NumberSequenceKeypoint = { new = function(...) return { ... } end }
local NumberSequence = { new = function(...) return { ... } end }
local ColorSequence = { new = function(...) return { ... } end }
local RaycastParams = { new = function() return {} end }
local Enum = setmetatable({}, { __index = function(root, group)
    local g = setmetatable({}, { __index = function(t, item) local e = { Name = item } rawset(t, item, e) return e end })
    rawset(root, group, g) return g
end })

local SIGNALS = {}
for _, n in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up", "MouseLeave", "InputBegan",
    "InputChanged", "InputEnded", "Changed", "Destroying", "PlayerAdded", "PlayerRemoving", "RenderStepped",
    "WindowFocusReleased", "Died", "CharacterRemoving", "Loaded" }) do SIGNALS[n] = true end
local GUI = { Frame = true, TextLabel = true, TextButton = true, ScrollingFrame = true }
local PART = { Part = true }

local methods = {}
local Inst = {}
local function isInst(x) return type(x) == "table" and getmetatable(x) == Inst end
Inst.__index = function(self, k)
    if methods[k] then return methods[k] end
    local props = rawget(self, "_p")
    if k == "Position" and PART[rawget(self, "_class")] then return props.CFrame.Position end
    local v = props[k]
    if v ~= nil then return v end
    if SIGNALS[k] then
        local s = rawget(self, "_s")
        s[k] = s[k] or newSignal()
        return s[k]
    end
    for _, c in ipairs(rawget(self, "_c")) do if c.Name == k then return c end end
    return nil
end
Inst.__newindex = function(self, k, v)
    local props = rawget(self, "_p")
    if k == "Parent" then
        local old = props.Parent
        if old then local i = table.find(rawget(old, "_c"), self) if i then table.remove(rawget(old, "_c"), i) end end
        props.Parent = v
        if v then table.insert(rawget(v, "_c"), self) end
        return
    end
    props[k] = v
end
local function inst(class, name, extra)
    local self = setmetatable({ _class = class, _p = { Name = name or class, ClassName = class }, _c = {}, _s = {}, _a = {}, _ps = {} }, Inst)
    local p = rawget(self, "_p")
    if GUI[class] then
        p.Visible, p.Active, p.Rotation, p.Text, p.ZIndex = true, false, 0, "", 1
        p.Position, p.Size = UDim2.new(), UDim2.new()
        p.AbsoluteSize, p.AbsolutePosition = { X = 160, Y = 5 }, { X = 500, Y = 600 }
    end
    if class == "UIListLayout" then p.AbsoluteContentSize = { X = 0, Y = 0 } end
    if class == "ScreenGui" then p.AbsoluteSize = { X = 1280, Y = 720 } end
    if PART[class] then p.CFrame, p.Anchored, p.AssemblyLinearVelocity = CFrame.new(0, 0, 0), false, v3() end
    for key, value in pairs(extra or {}) do p[key] = value end
    return self
end
function methods.GetChildren(s) return table.clone(rawget(s, "_c")) end
function methods.FindFirstChild(s, n) for _, c in ipairs(rawget(s, "_c")) do if c.Name == n then return c end end return nil end
function methods.FindFirstChildOfClass(s, n) for _, c in ipairs(rawget(s, "_c")) do if rawget(c, "_class") == n then return c end end return nil end
function methods.WaitForChild(s, n) return methods.FindFirstChild(s, n) end
function methods.IsA(s, n) local c = rawget(s, "_class") return n == c or (n == "GuiObject" and GUI[c] == true) end
function methods.SetAttribute(s, k, v) rawget(s, "_a")[k] = v end
function methods.GetAttribute(s, k) return rawget(s, "_a")[k] end
function methods.GetPropertyChangedSignal(s, k) local t = rawget(s, "_ps") t[k] = t[k] or newSignal() return t[k] end
function methods.GetAttributeChangedSignal(s, k) return newSignal() end
function methods.GetMass() return 1 end
function methods.Destroy(s)
    local sig = rawget(s, "_s")
    local d = sig.Destroying
    if d then
        if DEFERRED then
            local list = table.clone(d.list)
            table.insert(deferredQueue, function() for _, c in ipairs(list) do run(c.fn) end end)
        else d:Fire() end
    end
    for _, child in ipairs(table.clone(rawget(s, "_c"))) do methods.Destroy(child) end
    for _, signal in pairs(sig) do for _, c in ipairs(table.clone(signal.list)) do c:Disconnect() end end
    s.Parent = nil
end
local Instance = { new = function(class) return inst(class) end }

local game, workspace
local W -- mundo atual
local function newCharacter(pos)
    local char = inst("Model", "Character")
    local root = inst("Part", "HumanoidRootPart")
    root.CFrame = CFrame.new(pos)
    root.Parent = char
    local hum = inst("Humanoid", "Humanoid", { Health = 100, MaxHealth = 100, MoveDirection = v3() })
    hum.Parent = char
    return char
end
local nextId = 2
local function addPlayer(name, pos)
    local p = inst("Player", name, { UserId = nextId, DisplayName = name, Character = newCharacter(pos) })
    nextId += 1
    p.Parent = W.players
    W.players.PlayerAdded:Fire(p)
    return p
end
local function newWorld(opts)
    opts = opts or {}
    NOW, DEFERRED, ERRORS, WARNS, deferredQueue, delayed, nextId = 100, opts.deferred == true, {}, {}, {}, {}, 2
    workspace = inst("Workspace", "Workspace", { Gravity = 196.2 })
    local camera = inst("Camera", "Camera", { CFrame = CFrame.lookAt(v3(0, 10, 30), v3(0, 10, 0)) })
    camera.Parent = workspace
    workspace.CurrentCamera = camera
    rawget(workspace, "_p").Raycast = function() return nil end
    rawget(camera, "_p").WorldToViewportPoint = function(self, p)
        local rel = self.CFrame:PointToObjectSpace(p)
        local depth = -rel.Z
        local x, y = 640 + rel.X / math.max(depth, 0.01) * 600, 360 - rel.Y / math.max(depth, 0.01) * 600
        return v3(x, y, depth), depth > 0 and x >= 0 and x <= 1280 and y >= 0 and y <= 720
    end
    local players = inst("Players", "Players")
    rawget(players, "_p").GetPlayers = function() return players:GetChildren() end
    local me = inst("Player", "Me", { UserId = 1, DisplayName = "Me", Character = newCharacter(v3(0, 3, 0)) })
    me.Parent = players
    players.LocalPlayer = me
    local playerGui = inst("PlayerGui", "PlayerGui")
    playerGui.Parent = me
    rawget(me, "_p").IsFriendsWith = function() return false end
    rawget(me, "_p").IsFriendsWithAsync = function() return false end
    if opts.allowed == nil then me:SetAttribute("SuperiorOrbAllowed", true)
    elseif opts.allowed ~= "missing" then me:SetAttribute("SuperiorOrbAllowed", opts.allowed) end
    local ping = { GetValue = function() return 80 end }
    local services = {
        Players = players, RunService = inst("RunService"), UserInputService = inst("UserInputService"),
        Stats = inst("Stats", "Stats", { Network = { ServerStatsItem = { ["Data Ping"] = ping } } }),
    }
    game = { IsLoaded = function() return true end, GetService = function(_, n) return services[n] end }
    W = { players = players, me = me, gui = playerGui, camera = camera, run = services.RunService,
        uis = services.UserInputService, workspace = workspace }
    return W
end
