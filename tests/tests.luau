local function step(n)
    for _ = 1, n or 1 do
        NOW += 1 / 60
        local q = deferredQueue
        deferredQueue = {}
        for _, f in ipairs(q) do f() end
        for i = #delayed, 1, -1 do if delayed[i].at <= NOW then local d = table.remove(delayed, i) run(d.fn) end end
        W.run.RenderStepped:Fire(1 / 60)
    end
end
local function boot()
    local ok, err = pcall(SCRIPT)
    if not ok then table.insert(ERRORS, tostring(err)) end
    step(20)
end
local function hub() return W.gui:FindFirstChild("OrbeControlHub") end
local function el(...)
    local x = hub()
    for _, n in ipairs({ ... }) do x = x:FindFirstChild(n) assert(x, "falta " .. n) end
    return x
end
local function touch(x, y) return { UserInputType = Enum.UserInputType.Touch, Position = v3(x or 0, y or 0, 0), Changed = newSignal(), UserInputState = Enum.UserInputState.Begin } end
local function press(b, i) i = i or touch() b.InputBegan:Fire(i) b.MouseButton1Down:Fire() return i end
local function move(i, x, y) i.Position = v3(x, y, 0) W.uis.InputChanged:Fire(i) end
local function release(i) i.UserInputState = Enum.UserInputState.End i.Changed:Fire() W.uis.InputEnded:Fire(i) end
local function click(b) local i = press(b) release(i) b.Activated:Fire() b.MouseButton1Click:Fire() end
local function orbs()
    local n = 0
    for _, c in ipairs(W.workspace:GetChildren()) do if c.Name == "SuperiorOrb" then n += 1 end end
    return n
end
local function pilotOn() return W.me.Character.HumanoidRootPart.Anchored == true end
local function pilotByMain() click(el("MainBtn")) step(10) end
local function check(cond, msg) assert(cond, msg) end

local function rect(o, sw, sh)
    local sc = 1
    local u = o:FindFirstChildOfClass("UIScale")
    if u then sc = u.Scale or 1 end
    local w, h = (o.Size.X.Scale * sw + o.Size.X.Offset) * sc, (o.Size.Y.Scale * sh + o.Size.Y.Offset) * sc
    local a = o.AnchorPoint or { X = 0, Y = 0 }
    local x, y = o.Position.X.Scale * sw + o.Position.X.Offset - a.X * w, o.Position.Y.Scale * sh + o.Position.Y.Offset - a.Y * h
    return { x = x, y = y, r = x + w, b = y + h }
end
local function overlaps(sw, sh)
    newWorld() W.screen = { X = sw, Y = sh } boot()
    hub().AbsoluteSize = W.screen
    hub():GetPropertyChangedSignal("AbsoluteSize"):Fire() step(2)
    local names = { "SystemPanel", "MiniMapPanel", "AwarenessCorePanel", "SuperiorTelemetry", "OrbSpeedPanel", "MainBtn",
        "OrbButtonsLock", "HudVisibilityToggle", "RadialMenuLauncher" }
    local bad = {}
    for i = 1, #names do
        local a = rect(el(names[i]), sw, sh)
        if a.x < 0 or a.y < 0 or a.r > sw or a.b > sh then table.insert(bad, names[i] .. " fora do ecrã") end
        for j = i + 1, #names do
            local b = rect(el(names[j]), sw, sh)
            if a.x < b.r and b.x < a.r and a.y < b.b and b.y < a.b then table.insert(bad, names[i] .. " x " .. names[j]) end
        end
    end
    return bad
end

local tests = {
    { "arranca e corre 120 frames sem erros", function() newWorld() addPlayer("Ana", v3(10, 3, -20)) boot() step(120) check(hub() and #ERRORS == 0, ERRORS[1]) end },
    { "menu radial começa fechado", function() newWorld() boot() check(el("SuperiorRadialMainMenu").Visible == false, "abriu sozinho") end },
    { "botão ORB abre e fecha o menu radial", function() newWorld() boot() local m = el("SuperiorRadialMainMenu") local before = m.Visible
        click(el("RadialMenuLauncher")) check(m.Visible ~= before, "não alternou") click(el("RadialMenuLauncher")) check(m.Visible == before, "não voltou") end },
    { "PILOT do menu radial entra em pilotagem", function() newWorld() boot() click(el("SuperiorRadialMainMenu", "RadialNode_PILOT")) step(10) check(pilotOn() and #ERRORS == 0, ERRORS[1] or "não pilotou") end },
    { "radar acompanha a rotação da câmara ao pilotar", function()
        newWorld() local p = addPlayer("Ana", v3(100, 3, -5)) boot() pilotByMain()
        local orb = W.workspace:FindFirstChild("SuperiorOrb")
        local d = el("MiniMapPanel", "MiniMap", "PlayerDot_" .. p.UserId)
        check(d.Position.X.Scale > 0.8, "a olhar em frente, o jogador devia estar à direita")
        W.camera.CFrame = CFrame.lookAt(orb.Position - v3(10, 0, 0), orb.Position) step(15)
        check(d.Position.Y.Scale < 0.2 and math.abs(d.Position.X.Scale - 0.5) < 0.1, string.format("virado para o jogador o ponto devia estar em cima (x=%.2f y=%.2f)", d.Position.X.Scale, d.Position.Y.Scale)) end },
    { "morrer a pilotar devolve o controlo", function()
        newWorld() boot() pilotByMain() local h = W.me.Character.Humanoid
        h.Health = 0 h.Died:Fire() step(5)
        check(el("MainBtn").Text ~= "RETURN" and el("UpBtn").Visible == false and W.camera.CameraSubject == h, "ficou preso no modo orbe") end },
    { "respawn a pilotar devolve o controlo", function()
        newWorld() boot() pilotByMain()
        W.me.CharacterRemoving:Fire(W.me.Character) W.me.Character = newCharacter(v3(50, 3, 50)) step(10)
        check(el("MainBtn").Text ~= "RETURN" and el("UpBtn").Visible == false, "continuou em modo orbe") end },
    { "marcadores não ficam parados no ecrã sem personagem", function()
        newWorld() local p = addPlayer("Ana", v3(0, 3, -20)) boot() check(el("Marker_" .. p.UserId).Visible, "marcador não apareceu")
        W.me.Character = nil step(10) check(el("Marker_" .. p.UserId).Visible == false, "ficou congelado") end },
    { "jogador que sai leva marcador, linha, ponto e nome", function()
        newWorld() local p = addPlayer("Ana", v3(0, 3, -20)) boot()
        W.players.PlayerRemoving:Fire(p) p.Parent = nil step(20)
        local id = p.UserId
        check(not hub():FindFirstChild("Marker_" .. id) and not el("SystemPanel", "PlayerList"):FindFirstChild("P_" .. id)
            and not el("MiniMapPanel", "MiniMap"):FindFirstChild("PlayerDot_" .. id)
            and not el("MiniMapPanel", "MiniMap"):FindFirstChild("PlayerName_" .. id), "ficaram restos") end },
    { "reexecutar não duplica interface, orbe nem conexões", function()
        newWorld() addPlayer("Ana", v3(0, 3, -20)) boot()
        local r, c, a = W.run.RenderStepped:count(), W.uis.InputChanged:count(), W.players.PlayerAdded:count()
        boot() boot()
        local guis = 0 for _, g in ipairs(W.gui:GetChildren()) do if g.Name == "OrbeControlHub" then guis += 1 end end
        check(guis == 1 and orbs() == 1 and W.run.RenderStepped:count() == r and W.uis.InputChanged:count() == c and W.players.PlayerAdded:count() == a,
            string.format("guis=%d orbes=%d RenderStepped=%d->%d InputChanged=%d->%d", guis, orbs(), r, W.run.RenderStepped:count(), c, W.uis.InputChanged:count())) end },
    { "reexecutar a pilotar (eventos diferidos) solta o personagem", function()
        newWorld({ deferred = true }) boot() pilotByMain() boot() step(10)
        check(not pilotOn() and orbs() == 1 and W.run.RenderStepped:count() == 1 and #ERRORS == 0,
            ERRORS[1] or string.format("preso=%s orbes=%d loops=%d", tostring(pilotOn()), orbs(), W.run.RenderStepped:count())) end },
    { "HIDE mantém os marcadores escondidos", function()
        newWorld() local p = addPlayer("Ana", v3(0, 3, -20)) boot() click(el("HudVisibilityToggle")) step(30)
        check(el("Marker_" .. p.UserId).Visible == false, "o marcador voltou a aparecer")
        click(el("HudVisibilityToggle")) step(30) check(el("Marker_" .. p.UserId).Visible, "não voltou depois de SHOW") end },
    { "arrastar o botão MOVE não volta a bloquear", function()
        newWorld() boot() local b = el("OrbButtonsLock") click(b) check(b.Text == "MOVE", "não entrou em MOVE")
        local i = press(b) move(i, 40, 30) b.Activated:Fire() release(i) check(b.Text == "MOVE", "o arrasto contou como toque") end },
    { "um segundo dedo não arrasta o painel", function()
        newWorld() boot() click(el("OrbButtonsLock")) local panel = el("SystemPanel")
        press(panel.TabHeader, touch(50, 50)) local other = touch(900, 600) move(other, 940, 640)
        check(panel.Position.X.Offset == 12, "o painel saltou para x=" .. panel.Position.X.Offset) end },
    { "outro dedo não mexe na velocidade nem a solta", function()
        newWorld() boot() local p = el("OrbSpeedPanel")
        local hit = p:FindFirstChild("SpeedHitArea") or p.SpeedTrack
        press(hit, touch(580, 600)) local title = p.OrbSpeedTitle.Text
        local other = touch(660, 100) move(other, 660, 100)
        check(p.OrbSpeedTitle.Text == title, "velocidade mudou com o outro dedo: " .. p.OrbSpeedTitle.Text) end },
    { "soltar ▲ fora do botão para a subida", function()
        newWorld() boot() pilotByMain() local i = press(el("UpBtn")) step(5)
        local lv = W.workspace.SuperiorOrb.LinearVelocity check(lv.VectorVelocity.Y > 0, "não subiu")
        release(i) step(5) check(lv.VectorVelocity.Y == 0, "continuou a subir") end },
    { "nome com acentos não é cortado a meio", function()
        newWorld() addPlayer("João Araújo Gonçalves", v3(0, 3, -20)) boot()
        local t = el("SuperiorTelemetry", "PlayerAnalysis").Text check(utf8.len(t) ~= nil, "UTF-8 inválido") end },
    { "sem autorização do servidor não cria nada", function() newWorld({ allowed = false }) boot() check(hub() == nil and orbs() == 0, "criou o HUD") end },
    { "sem o script de servidor avisa e não cria nada", function() newWorld({ allowed = "missing" }) boot() check(hub() == nil and #WARNS == 1, "criou o HUD ou não avisou") end },
    { "sem sobreposições em 1280x720", function() local bad = overlaps(1280, 720) check(#bad == 0, table.concat(bad, "; ")) end },
    { "sem sobreposições em 844x390 (telemóvel)", function() local bad = overlaps(844, 390) check(#bad == 0, table.concat(bad, "; ")) end },
}

local passed = 0
for _, t in ipairs(tests) do
    local ok, err = pcall(t[2])
    if ok then passed += 1 end
    print((ok and "PASSA  " or "FALHA  ") .. t[1] .. (ok and "" or "  ->  " .. tostring(err):gsub("^.-:%d+: ", "")))
end
print(string.format("%d/%d", passed, #tests))
