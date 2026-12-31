# Revisão V29.1 → V30

## Os 5 pontos que indicaste
| # | Ponto | Resultado |
|---|---|---|
| 1 | Versão V29.1 vs V29 | O nome do arquivo dizia V29.1; cabeçalho e `print` diziam V29. O GitHub era **idêntico byte a byte** ao teu arquivo (SHA-256 `fc3b4361…`). Agora é V30 em todo o lado. |
| 2 | `UserInputService` duplicado | Confirmado (não dava erro, só sombreava). Removido. |
| 3 | Restos de jogadores que saem | Marcadores, linha e radar **já eram destruídos**. Ficavam só `visibleNow` e a cache de amizade; agora também são limpos. Problema real parecido: sem personagem (respawn), os marcadores ficavam parados no ecrã. |
| 4 | Radar depende da câmera | Os marcadores no ecrã têm de usar a câmera. O erro real: o radar usava a rotação da orbe, que nunca gira. Agora usa a posição da orbe e a direção da câmera. |
| 5 | Menu radial aberto | Confirmado. Agora começa fechado. |

## Outros problemas encontrados e corrigidos
**Graves**
- Botão PILOT do menu radial dava erro: `GuiButton` não tem o método `Activate`.
- Reexecutar duplicava ciclos, eventos e orbes (no teste: 3 orbes após 2 reexecuções).
- Morrer ou fazer respawn a pilotar deixava o modo orbe preso.
- `IsFriendsWith` (espera pela rede) era chamado dentro do ciclo de desenho.

**Toque e botões**
- Um segundo dedo (ex.: o do joystick) arrastava painéis e mexia na velocidade.
- ▲▼ podiam ficar presos ao soltar fora do botão.
- Arrastar o botão LOCK/MOVE contava também como toque.
- 12 ligações a `InputChanged` passaram a 1; barra de velocidade com área de toque maior.

**Interface**
- O controlo de velocidade tapava o painel de telemetria.
- Em 844×390 havia sobreposições e um painel fora do ecrã; há agora escala e disposição para ecrãs baixos.
- HIDE: os marcadores voltavam a aparecer.
- A linha de varrimento não girava em torno do centro do minimapa.
- O cabeçalho arrastável ficava por cima do título "SUPERIOR // ORB".
- Mensagens como NEW CONTACT eram substituídas no mesmo instante.
- Nomes com acentos ou emojis podiam ser cortados a meio de um caractere.
- Botões sobrepostos ao texto no perfil COMPACT.
- Textos longos da telemetria invadiam a coluna ao lado.
- Marcadores só se moviam ~8 vezes por segundo; agora seguem a câmera em cada frame.
- `BodyForce` (obsoleto) substituído por `VectorForce`.

## Mudanças que vais notar
- **Novo:** script de servidor que autoriza quem vê o HUD.
- O painel da lista ficou um pouco mais alto; o painel Awareness fica no canto inferior esquerdo.
- `PROXIMITY COMPASS` passou a `COMPASS`, `FRIEND LINK` a `FRIEND`.
- No rasto, o ponto mais antigo é o mais apagado.

## Não alterado
- RADAR / TRACK / DATA / CORE no menu radial só mostram o painel (na V28 alternavam).
- EXPLORER continua igual a STANDARD; SAVE POS não tem ecrã de consulta.

## Testes realmente feitos
- Compilação com `luau-compile` (compilador oficial Luau).
- `luau-lsp` com as definições da API do Roblox: sem erros; o modo estrito só aponta tipos genéricos de `FindFirstChild` e `Stats.Network` (usado dentro de `pcall`).
- 21 cenários num **Roblox simulado escrito para esta revisão**: V30 passa 21/21; V29.1 passa 3/21 (duas falhas são a autorização, que não existia).

## Não testado
- Nada foi executado no Roblox Studio nem num telemóvel real.
- Aspeto visual, FPS, física da orbe, joystick com o personagem ancorado e eventos diferidos reais.

**Antes de dar por estável, no Studio:** pilotar e voltar, morrer a pilotar, sair um segundo jogador (Test → 2 players) e o emulador de telemóvel.
