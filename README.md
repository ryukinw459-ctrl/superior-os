# SUPERIOR ORB V30

HUD de observação em vermelho, branco e preto para **o teu próprio jogo** no Roblox Studio.

## Funcionalidades
- Lista de jogadores com distância e minimapa circular com nomes (mostra também quem está atrás de paredes).
- Marcadores no ecrã só para jogadores com linha de visão.
- Orbe companheira e pilotável, com ▲▼, velocidade ajustável (15–120) e botão RETURN.
- Telemetria: bússola, vida, velocidade e amizade do jogador mais próximo, FPS e ping.
- Painel Awareness: SAVE POS, PROFILE e rasto (TRACE).
- Painéis recolhíveis e móveis (LOCK / MOVE), HIDE / SHOW e menu radial no botão **ORB** (começa fechado).

## Instalação
1. **ServerScriptService** → novo `Script` chamado `SuperiorOrbAccess` → cola `SuperiorOrbAccess.server.lua`.
2. **StarterPlayer → StarterPlayerScripts** → novo `LocalScript` chamado `SuperiorOS` → cola `SuperiorOS.lua`.
3. Carrega em **Play**.

## Quem vê o HUD
Como o HUD mostra a posição de outros jogadores, o servidor decide quem o pode usar:
o dono do jogo (quando o dono é um utilizador), os UserIds em `EXTRA_USER_IDS` e testes no Studio.
Em jogos de grupo, adiciona os UserIds à lista. Sem o script de servidor, o HUD não arranca.

## Limitações conhecidas
- Ainda não foi executado no Roblox Studio nem num dispositivo real (ver `REVISAO_V30.md`).
- Com `StreamingEnabled`, a zona longe do personagem pode não estar carregada ao pilotar a orbe.
- `SAVE POS` guarda posições, mas ainda não há ecrã para as consultar.
- O perfil `EXPLORER` é hoje igual ao `STANDARD`.

## Testes
`sh tests/run.sh` executa 21 cenários num Roblox simulado.
