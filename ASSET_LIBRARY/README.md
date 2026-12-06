# ASSET_LIBRARY: biblioteca de assets segura para uso comercial

Biblioteca de recursos visuais e sonoros com origem e licença comprovadas, pensada para a publicação na Google Play.

**Esta pasta não entra no APK.** O arquivo `.gdignore` faz o Godot ignorá-la: nada daqui é importado nem exportado. Para usar um recurso no jogo, copie o arquivo para `assets/`, otimize (webp, tamanho de celular) e registre em `CREDITOS.md`.

## Regras

0. **Só futebol tradicional** (11 contra 11, bola redonda, gol com rede e goleiro). Nada de futebol americano, rugby ou outros esportes. O que veio misturado num pacote vai para `../QUARENTENA_ASSETS/`, fora da biblioteca, do APK e do GitHub.

1. Só entra arquivo com licença lida na página de origem ou no arquivo de licença do próprio pacote. O trecho fica em `SOURCES/evidencias/`.
2. Categorias:
   - **A**: CC0, domínio público ou licença comercial explícita.
   - **B**: CC BY ou CC BY-SA, condicional. Exige crédito, e SA exige a mesma licença na arte derivada.
   - **C**: rejeitado. NC, ND, sem licença, procedência duvidosa, marca de terceiros, material de FIFA, eFootball ou FM.
3. Nada de escudo, uniforme, troféu, logotipo ou bola de marca real, mesmo dentro de um pacote CC0. Esse conteúdo é apagado da cópia, e a alteração fica registrada no README da pasta.
4. Licença que não pôde ser verificada fica **PENDENTE**, e o arquivo não é baixado.
5. Nenhum arquivo do jogo é trocado sem checar onde ele é usado.

## Conteúdo (v21.4)

| Pasta | O que tem | Licença |
|---|---|---|
| `PLAYERS/kenney_sports_pack` | Só a parte de futebol: jogadores vistos de cima, bolas de futebol, cartões, bandeiras, traves e redes | CC0 |
| `GOALKEEPERS/looneybits_basic_soccer_pack` | Luvas, bolas, gol, gramados (2 bolas de marca apagadas) | CC0 |
| `STADIUMS/looneybits_billboards` | Placas de publicidade em branco (PNG e SVG) | CC0 |
| `BALLS/hayashi19_ball_collection` | 2 bolas de futebol em 4 tamanhos | CC0 |
| `BALLS/mustitz_soccer_ball_animation` | Bola girando, quadro a quadro | CC0 |
| `CRESTS/` | Galerias do gerador original de escudos (`CrestForge`) | Criação do jogo |
| `LICENSES/` | CC0 1.0 (texto completo), MIT, OFL | — |
| `SOURCES/` | Evidências das licenças e lista de links | — |

As outras pastas (PLAYER_ANIMATIONS, REFEREES, UNIFORMS, PITCHES, CROWD, TROPHIES, UI, ICONS, AUDIO, EFFECTS) estão vazias de propósito. O README de cada uma explica de onde o jogo tira esse tipo de recurso hoje.

Auditoria completa: `AUDITORIA_LICENCAS.md`. Pendências: `PENDING_REVIEW/PENDENCIAS.md`.
