-- [[ SUPERIOR ORB - ACESSO (V30) ]]
-- Script (não LocalScript) em ServerScriptService.
-- O HUD mostra a posição de outros jogadores, por isso só o servidor decide quem o pode usar:
-- o dono do jogo (se for um utilizador), os UserIds da lista abaixo e testes no Roblox Studio.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- Ex.: moderadores do teu jogo.
local EXTRA_USER_IDS: { [number]: boolean } = {
    -- [123456789] = true,
}

local function isAllowed(player: Player): boolean
    if RunService:IsStudio() or EXTRA_USER_IDS[player.UserId] then
        return true
    end
    -- Em jogos de um grupo, adiciona os UserIds à lista acima.
    return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

local function onPlayer(player: Player)
    player:SetAttribute("SuperiorOrbAllowed", isAllowed(player))
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in ipairs(Players:GetPlayers()) do
    task.spawn(onPlayer, player)
end
