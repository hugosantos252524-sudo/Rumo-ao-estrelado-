# Relatório do ambiente de desenvolvimento

Data: 06/12/2026. Tudo aqui foi conferido com comandos nesta sessão.

## 1. Onde o Claude roda

| Item | Valor real |
|---|---|
| Tipo | **Claude Code em sessão remota na nuvem** (contêiner temporário). Não é o app Android nem o seu computador. |
| Sistema | Ubuntu 24.04.5 LTS, x86_64, 4 núcleos, 15 GB de RAM |
| Terminal | Sim (bash) |
| Ferramentas | Node 22.23, npm 10.9, git 2.43, Python 3.13, uv 0.11, bun 1.4, Docker 29.9, Java 21, gh 2.89 |
| Godot | 4.3.stable (executável headless), modelos de export Android 4.3 |
| Android | SDK em `/root/android-sdk` (build-tools, platform-tools); `apksigner` e `aapt` instalados; **sem `adb` com aparelho conectado**: não há celular ligado a este contêiner |
| Ambiente na nuvem | "rumo-ao-estrelado" (pessoal). Rede limitada: gerenciadores de pacotes, servidores MCP e kenney.nl, opengameart.org, godotengine.org e itch.io. **Sem script de preparação.** |
| GitHub | Repositório `rumo-ao-estrelado-`, branch de trabalho `claude/projeto-v19.4` (nunca a principal). Push funciona. |
| Computador seu conectado | Nenhum |

## 2. Limitações reais

1. **O contêiner é temporário.** O Godot, o SDK Android e a **chave de assinatura do APK** (`release.keystore`) foram instalados ou criados à mão nesta máquina e não estão no GitHub.
   - Se a máquina for reciclada, uma sessão nova começa sem Godot.
   - Pior: **sem a chave, os próximos APKs terão outra assinatura** e o Android não instala por cima da versão atual. Seria preciso desinstalar, e isso apaga os saves do aparelho.
   - **Ação necessária:** você decide como guardar a chave. Ver o plano.
2. **Não há celular conectado.** Os testes são headless e em tela virtual (xvfb) com resolução de celular. Desempenho real, toque físico e notificações nativas só podem ser testados num aparelho.
3. **O editor gráfico do Godot não roda aqui.** Só o modo headless (scripts, testes, export).
   - Cenas são criadas e editadas como texto (`.tscn`) ou por código.
   - Ferramentas que exigem o editor aberto com plugin, como alguns servidores MCP de Godot, não funcionam neste contêiner.
4. **Executar servidores MCP de terceiros via `npx` foi bloqueado** pela proteção de permissões desta sessão. O teste do `@coding-solo/godot-mcp` não rodou. Liberar isso é decisão sua.
5. O projeto está em **Godot 4.3**. A missão cita 4.4+, mas atualizar o motor não foi feito: depende de você.

## 3. O que foi instalado e testado nesta sessão

| Ferramenta | Instalação | Teste | Resultado |
|---|---|---|---|
| gdtoolkit 4.5.0 (gdlint, gdformat, gdparse, gdradon), MIT | `uv tool install "gdtoolkit==4.*"` (só neste contêiner) | `gdlint scripts`, `gdparse shootout.gd` | Funciona. 1.627 avisos de estilo (1.441 de linha longa), nenhum erro de sintaxe. |
| Godot 4.3 headless | Já estava instalado | Testes, auditorias, capturas, export | Funciona (resultados em `TESTES_EVOLUCAO_2.md`) |
| GitHub (git e conector MCP do GitHub) | Já disponível | Clone dos repositórios de pesquisa e push dos commits | Funciona |
| Context7 (documentação de bibliotecas) | Já disponível | Não foi necessário nesta etapa | — |
| `@coding-solo/godot-mcp` | Não instalado | Teste de conexão **bloqueado** pela proteção de permissões | Não verificado |

## 4. Conectores já disponíveis nesta conta (não configurados por mim)

- GitHub, Context7, Figma, Canva, ElevenLabs (versão restrita: voz e efeitos), Notion, Linear, Supabase, Cloudflare, Google Agenda, Gmail, Google Sheets e memória (Mnemoverse).
- Só GitHub e Context7 são úteis no dia a dia do jogo.
- O ElevenLabs gasta os seus créditos e só deve ser usado com o seu pedido.
- Nenhum deles dá acesso ao editor Godot.

## 5. Diferenças importantes

- **Acesso ao GitHub não é acesso ao Godot.** O conector do GitHub lê e grava código; quem executa o jogo é o Godot headless deste contêiner.
- **Ler código não é executar o jogo.** Os testes rodam o jogo de verdade (headless e xvfb); a análise do gdlint só lê o texto.
- **Testar no contêiner não é testar no celular.** Desempenho e toque reais continuam pendentes.
