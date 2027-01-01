# SUPERIOR ORB V31 — Teste no Roblox Studio

Esta versão do HUD é um **LocalScript para uma experiência tua**, não um script para executor externo.

## 1. Instalação

1. Abre a tua experiência no Roblox Studio.
2. Em **StarterPlayer > StarterPlayerScripts**, cria um **LocalScript** chamado `SuperiorOS`.
3. Cola nele o conteúdo completo de `SuperiorOS.lua` (V31).
4. Em **ServerScriptService**, cria um **Script** chamado `SuperiorOrbAccess`.

Conteúdo de `SuperiorOrbAccess` para permitir o HUD a todos os jogadores da tua experiência de teste:

```lua
local Players = game:GetService("Players")

local function allowPlayer(player)
    player:SetAttribute("SuperiorOrbAllowed", true)
end

Players.PlayerAdded:Connect(allowPlayer)

for _, player in ipairs(Players:GetPlayers()) do
    allowPlayer(player)
end
```

> Numa experiência publicada, substitui a autorização aberta por uma verificação de permissões do teu próprio jogo.

## 2. Testes básicos

Executa com **Play** e verifica:

- O Output mostra `[SUPERIOR ORB V31] pronto`.
- O HUD aparece sem erros vermelhos no Output.
- Os painéis podem ser arrastados e recolhidos.
- Os controlos de minimapa/radar atualizam quando há outros jogadores.
- SAVE guarda o ponto e RECALL tenta reposicionar o orbe quando está em modo de pilotagem.
- COMPACT oculta os controlos de memória; os outros perfis voltam a mostrá-los.
- Ao parar a sessão, o HUD e o orbe são limpos.

## 3. Teste com vários jogadores

Em **Test**, inicia um servidor local com 2 ou mais jogadores. Confirma se os nomes e marcadores correspondem aos jogadores presentes e se o HUD continua responsivo.

## 4. Diagnóstico

Se falhar, copia a primeira mensagem vermelha completa do **View > Output**, juntamente com:
- o passo que estavas a testar;
- se estavas a controlar a personagem ou o orbe;
- se o erro acontece ao iniciar ou depois de carregar num botão.

## Limite do teste

A atualização do repositório não executa o jogo. O funcionamento real, a interface e os controlos precisam de ser confirmados numa sessão do Roblox Studio.