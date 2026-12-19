# Auditoria ULTRA MASTER — Fase 1 (19/12/2026)

Projeto: THE FOOTBALL LIFE — RUMO AO ESTRELATO · Godot 4.8 stable (conferido: 4.8.stable.official.6b1d9928d)
Branch `migration/godot-4.8` (nunca `main`), último commit 8736a86 (v26.7). Cópia de trabalho `/home/user/mig48`.
Auditoria só de leitura, feita por 4 subagentes em paralelo + conferências do integrador. Nada foi medido em aparelho.

## Ferramentas realmente disponíveis
- Agentes do Claude Code Game Studios (49 definições em `.claude/agents/`): esta sessão não os executa como tipo de agente;
  os auditores (tipo Explore) leram a definição do papel e trabalharam nele: gameplay-programmer + ai-programmer,
  technical-artist, sound-designer + ux-designer, qa-lead + performance-analyst. O integrador (sessão principal) é o agente 9.
- Skills usadas: hugo-studio (rotas), code-review (antes de cada commit). Blender: **não instalado** → playbook Blender não usado.

## 1. Partida (arquitetura e IA)
O que já está certo (conferido no código):
- Uma fonte de verdade: `MatchEngine` (`ms.sc`). A tela só mostra uma cópia (`_shown_sc`).
- Relógio parado e narração bloqueada enquanto o 3D está aberto.
- Gol não é registrado duas vezes (`resolved[eid]` + `once`).
- Goleiro só reage depois do chute (GK_REACT 0,15 s; goal lab 0,1–0,36 s).
- Minicampo 2D fora do fluxo padrão (só com a chave antiga `match_pitch2d`).
- O 3D abre só em decisões reais do atleta, nunca por citação do nome.

Problemas:
- **P1** Defesa falha → gol extra em 48 % dos casos, no minuto da decisão, sem jogada de construção e fora do espaçamento de gols
  (`match_engine.gd:842`). Infla gols contra do zagueiro e pode empilhar dois gols em poucos minutos.
- **P2** Reconstrução da tela no meio da fila pode mostrar um gol duas vezes no placar (só visual; `match_screen.gd:786`). Não confirmado em execução.
- **P3** Bola atravessa o corpo do goleiro quando o resultado não é DEFESA (`pixel3d_goal_lab.gd:815`).
- **P4** Jogadas sem cena: escanteio/falta com opção de passe, recepção, falta tática, disputa aérea defensiva; passe/drible/desarme
  só abrem 3D nos momentos "importantes". Falta cobrada é minijogo 2D (desenho), não 3D.
- **P5** Atleta nunca é goleiro (posições: Atacante, Meia, Volante, Zagueiro).
- **P6** Textos "minicampo" ainda nas opções (sem efeito real).
- **P7** Valores de jogo fixos no código (GK_REACT, 48 %, limiares de "importante") — regra do projeto pede dados externos.
- **Decisão pendente do dono:** na v26.4 o dono pediu "tirar as escolhas" (o herói decide sozinho, inclusive no 3D);
  o pedido ULTRA MASTER pede controle direto no 3D. A chave `match_choices` já existe.

## 2. 3D, animação e efeitos
Existe: rig procedural com ~33 animações de linha e ~17 de goleiro; passadas com IK e relógio pela distância (pé não desliza);
rede com simulação; torcida em MultiMesh; perfis ECONOMICO/EQUILIBRADO/ALTO com queda automática por FPS; câmeras de TV
e cinematográficas (orbit, chase, goal_side, net_back, keeper, celebrate).

Problemas:
- **A1** Jogadores se atravessam: sem separação na cena de construção (só a defesa afasta zagueiros).
- **A2** Cena de construção sempre usa "corrida", mesmo devagar (passada arrastada); quase parado "corre no lugar".
- **A3** Bola presa rígida a 0,55 m do condutor, sem toque no pé.
- **A4** Sombra dupla (blob + sol) nos perfis com sombra.
- **A5** Custo Android: ~21 malhas por jogador, todas com sombra; contorno dobra as chamadas de desenho.
- **A6** Partículas criam malha e material novos a cada disparo (sem cache).
- **A7** Faltam animações: recepção/domínio, freada/virada, passo lateral e soco do goleiro, reação ao gol sofrido, comemoração em grupo.
- **A8** Sem câmera de replay/pênalti própria; tremor é ruído por quadro.

## 3. Áudio e interface
Existe: 34 efeitos, 5 músicas, torcida que segue a pressão (v26.7), 4 barras de volume (Música, Efeitos, Voz, Ambiente),
pausa manual, velocidade Normal/Rápida/Turbo, auditorias automáticas de layout e toque.

Problemas:
- **S1** Não há narração lenta; tempo de leitura e velocidade da partida estão no mesmo controle; Turbo desliga os lances 3D.
- **S2** Sem volume geral; "Voz" não faz nada (não há narração falada); sem mudo por categoria; barras sem valor e com 56 px.
- **S3** Volume grava no disco a cada passo da barra.
- **S4** Faltam sons: passe, domínio, quique, trave, cartão (usa o som de erro da interface), escanteio; apito único para tudo.
- **S5** Licenças: 26 sons/músicas sintetizados pelo estúdio constam só no MIGRACAO.md, não no CREDITOS.md. `conversa.ogg` não é usado.
- **S6** Tela de configurações longa, sem grupos; rótulos longos.

## 4. Criador, edição, saves e desempenho
Existe: criador em 7 passos com prévia 3D (girar, zoom, frente/lado/costas/rosto), cabelo, barba/bigode, sobrancelhas,
olhos, pele, rosto, biotipo, uniforme, chuteiras, acessórios, número, posições secundárias, pé. Edição na carreira
("EDITAR APARÊNCIA") só grava `look` e preserva atributos/XP/contrato (testado). Save atômico com .tmp/.bak.
Substituir carreira pede confirmação (`menu_screen.gd:330`); apagar pede duas.

Problemas:
- **C1** Edição só existe para jogador criado; heróis clássicos não podem editar.
- **C2** Não se chama "EDITAR MEU JOGADOR"; não edita nome na camisa nem número.
- **C3** Sair da edição descarta mudanças sem perguntar.
- **C4** Nome na camisa = apelido (não há campo próprio); bigode junto da barba; sem cor de sobrancelha; altura/peso só derivados.
- **C5** Prévia do criador ignora o perfil gráfico (MSAA 2x + sombra sempre).
- **C6** Sem teste de migração de aparência em saves antigos.
- **C7** Ao substituir uma carreira, o `.bak` antigo é apagado antes da nova ser salva.
- **C8** Perfil automático de FPS não é lembrado entre sessões.

## 5. Plano (uma versão testada por vez, cada uma com bateria, revisão de código, APK e commit)
| Versão | Fase | Conteúdo | Risco |
|---|---|---|---|
| 26.8 | 4 | Física da bola (quique, passe longo) — pronta, falta confirmar test_runner | baixo |
| 26.9 | 3 | Narração: opção LENTA/NORMAL/RÁPIDA de leitura separada da velocidade da partida (S1) | baixo |
| 27.0 | 2/11 | Gol contra após defesa falha com espaçamento e jogada narrada (P1) + placar duplo na reconstrução (P2) | médio (balanço) |
| 27.1 | 4/5 | Separação entre jogadores, passada pela velocidade, sombra dupla (A1, A2, A4) | baixo |
| 27.2 | 6 | Sons novos sintetizados (passe, quique, trave, cartão, apitos de início/intervalo/fim) + créditos (S4, S5) | baixo |
| 27.3 | 6 | Mixagem: volume geral, mudo por categoria, gravação ao soltar a barra, Voz escondida (S2, S3) | baixo |
| 27.4 | 7/10 | EDITAR MEU JOGADOR: nome na camisa, número, confirmar ao sair, heróis clássicos (C1–C3) | médio (save, sem SAVE_VERSION) |
| 27.5 | 5 | Animações novas com poses existentes: domínio, freada, passo lateral do goleiro, reação ao gol (A7) | baixo |
| 27.6 | 4 | Bola não atravessa o goleiro (P3) + bola no pé do condutor (A3) | médio |
| 27.7 | 9 | Desempenho: prévia do criador por perfil, cache de partículas, perfil lembrado (C5, A6, C8) | baixo |
| depois | 2 | Mais jogadas em 3D (escanteio/falta com passe), câmera de replay, valores em JSON (P4, A8, P7) | médio/alto |

Riscos gerais: Android só aprovado com aparelho real; sem SAVE_VERSION; qualquer mudança de balanço pede teste de coerência
(match_consistency_test) e simulação de muitas partidas.
