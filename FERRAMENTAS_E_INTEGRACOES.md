# Ferramentas e integrações

Data: 06/12/2026. Critérios de escolha: funciona neste ambiente (nuvem, headless, Godot 4.3), ganho real para o jogo, licença, manutenção, segurança e custo.

A pesquisa anterior, com as fontes, está em `RELATORIO_ECOSSISTEMA_MCP.md` e `RELATORIO_REPOSITORIOS_GITHUB_2.md`.

## 1. Em uso

| Ferramenta | Para quê | Situação |
|---|---|---|
| Godot 4.3 headless e xvfb | Executar o jogo de verdade: testes, auditorias, capturas, export do APK | Em uso |
| Bateria própria de testes | `test_runner` (584 verificações), navegação, layout, toque, robô, stress (10 carreiras) e capturas | Em uso |
| **GitHub Actions (novo)** | Roda a bateria a cada push no GitHub, independente deste contêiner. Simulação longa toda segunda. Sem segredo e sem chave. | Configurado (`.github/workflows/testes.yml`). Repositório público, então os minutos são gratuitos. |
| **gdtoolkit / gdlint (configurado)** | Análise estática de GDScript | `gdlintrc` ajustado ao projeto; módulos novos com 0 avisos, conferidos no CI |
| **Revisão de código com agentes (`code-review`)** | Revisores automáticos leem a mudança procurando bugs antes da entrega | Usado na v20.3: **6 achados, todos corrigidos** |
| git e conector GitHub | Histórico, branch de trabalho, push | Em uso. Nunca na branch principal. |
| apksigner e aapt | Conferir assinatura e dados do APK | Em uso |
| Python e PIL | Imagens de prévia, scripts de dados | Em uso |
| Context7 | Documentação atualizada de bibliotecas | Disponível para consultas pontuais |
| **Script de preparação do ambiente** | Toda sessão nova começa com Godot 4.3, modelos de export, Java, assinador e `tripo-cli` | **Aprovado e gravado no ambiente.** Vai ser comprovado na próxima sessão nova. |
| **Pipeline 3D → pixel art (novo)** | Transforma um modelo 3D em folha de sprites com a paleta do jogo (`tools/pixel_pipeline/`) | Testado com um modelo próprio, sem custo: 24 quadros, cores estáveis. Detalhes em `tools/pixel_pipeline/README.md`. |
| **Tripo AI (`tripo-cli` 0.11.5)** | Gerar modelos 3D, rig e animações para o pipeline | Instalado; região `ov` (internacional), conforme a sua resposta. **Falta o login**: o código de autorização vale cerca de 1 minuto, então só gero quando você estiver pronto. Rede liberada para `openapi.tripo3d.ai` e `apiplatform.tripo3d.ai`. |

## 2. Agentes especializados

O ambiente permite agentes auxiliares. Como uso:

| Papel pedido | Como é coberto |
|---|---|
| Testes e qualidade | Bateria automática, CI e revisores do `code-review` |
| Segurança e saves | Testes de migração e de falha de save, `security-review` disponível |
| Arquitetura, GDScript, Godot, carreira, futebol, narrativa | Feito por mim, como integrador, com auditoria e testes a cada etapa |
| Arte, áudio, animação | Pipeline 3D → pixel art e Tripo AI; ferramentas de áudio. Sempre com a sua autorização quando gastam créditos. |

**Regra:** agentes só fazem leitura e revisão em paralelo. Quem edita os arquivos sou eu, um de cada vez, para não haver dois agentes mexendo no mesmo arquivo. Testes do Godot também rodam um de cada vez (a pasta `user://` é compartilhada).

## 3. Disponíveis, dependem de você

| Ferramenta | O que traria | Por que preciso de você | Alternativa sem ela |
|---|---|---|---|
| **Guarda da chave de assinatura** | Garante que as próximas versões instalam por cima, sem perder saves | É uma chave privada: não posso expor nem decidir sozinho onde guardá-la | Nenhuma segura. Sem a chave, uma reinstalação apaga os saves do aparelho. |
| **Seu computador com o celular (Remote Control)** | Instalar o APK no celular por USB (`adb`) e medir FPS, memória, CPU e bateria de verdade | Conectar o seu computador a esta sessão exige a sua aprovação | Você instala o APK e me conta como ficou |
| **ElevenLabs** (conector já ligado) | Narração de gol, sons de estádio e efeitos sob medida | Gasta os seus créditos | Sons livres (CC0) e gerados por código, como hoje |
| **Canva e Figma** (já ligados) | Artes de divulgação, ícone da loja, banners | Uso das suas contas | Pixel art própria, como hoje |
| **MCP do Tripo** (`tripo mcp --toolset full`) | Gerar e acompanhar modelos por ferramentas MCP | Depende do login. Como o `tripo-cli` já faz tudo pelo terminal, o MCP é opcional. | Usar o `tripo-cli` direto, como agora |
| **Atualizar para Godot 4.4 ou 4.5** | Melhorias do motor (UIDs de arquivo, desempenho, Android) | Mexe em tudo e exige revalidação completa | Continuar no 4.3, estável |
| **godot-mcp via `npx`** | Controlar o Godot por MCP | O teste foi bloqueado pela proteção de permissões | Já executo o Godot direto pelo terminal (ganho pequeno) |
| **Memória entre sessões (Mnemoverse)** | Lembrar decisões do projeto entre conversas | Enviaria resumos do projeto a um serviço externo | Os documentos `.md` do repositório já fazem esse papel |

## 4. Avaliadas e descartadas

| Ferramenta | Motivo |
|---|---|
| Arcade GNT (conector de jogos web) | Exige Godot 4.8 e exportação web; o jogo é Android em 4.3 |
| Godot-MCP com plugin de editor, godot-dap-mcp | Exigem o editor gráfico aberto, que não roda aqui |
| zprofiler, godot_tracy | Exigem recompilar o motor |
| gdUnit4 | Duplicaria a bateria atual (584 verificações) |
| Supabase e Cloudflare | Saves na nuvem e placar online exigiriam conta, servidor e política de privacidade. Possível no futuro, com a sua decisão. |
| Notion, Linear, Gmail, Agenda | Não acrescentam ao jogo. O planejamento fica nos `.md` do repositório. |

## 5. Permissões pedidas nesta rodada

Ver as perguntas no relatório final da entrega e em `PENDENCIAS_E_LIMITACOES.md`.
