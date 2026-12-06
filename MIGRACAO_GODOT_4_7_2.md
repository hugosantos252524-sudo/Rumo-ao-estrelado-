# Migração para o Godot 4.7.2 Stable

Data: 06/12/2026. Branch: `migration/godot-4.7.2`, criada a partir da v20.3 (commit `89117db`, tag `backup/v20.3-godot4.3`). A branch principal (`claude/projeto-v19.4`) continua no Godot 4.3 e não foi alterada.

## 1. Preparação

| Item | Situação |
|---|---|
| Versão de origem | Godot 4.3 stable (`config/features` = "4.3"), jogo v20.3 |
| Versão de destino | Godot 4.7.2 stable (`4.7.2.stable.official`), editor e modelos de export oficiais do GitHub do Godot |
| Backup | `backups/RumoAoEstrelatoGodot-v20.3-pre-godot472.tar.gz` (projeto) e `backups/userdata-4.3-*.tar.gz` (saves e configurações de teste), além da tag git `backup/v20.3-godot4.3` |
| Plugins e dependências | Um plugin de editor, `addons/rae_notify` (notificações nativas, pendente), desligado e fora do APK. Carrega no 4.7.2 sem erros. Nenhuma GDExtension. |
| Mudanças incompatíveis | Analisadas em `COMPATIBILIDADE_GODOT_4_7_2.md` |
| Versões beta e RC | Não usadas. Também não existe 4.8 estável. |

## 2. Ambiente

| Ferramenta | Versão |
|---|---|
| Godot (editor e headless) | 4.7.2 stable official |
| Modelos de export Android | 4.7.2 (`android_release.apk`, `android_debug.apk`, `android_source.zip`) |
| Java | OpenJDK 21 |
| Ferramentas Android | apksigner, aapt, zipalign (pacotes do Ubuntu) |
| Tela virtual para capturas | xvfb |
| Script de ambiente | `tools/preparar_ambiente.sh` agora instala o 4.7.2 |
| CI do GitHub | `.github/workflows/testes.yml` agora usa o 4.7.2 |

Durante a migração, o 4.3 e o 4.7.2 ficaram instalados lado a lado, cada um com sua pasta de dados (`XDG_DATA_HOME`), para comparar os dois sem que um interferisse no outro.

## 3. O que foi feito no projeto

1. O projeto foi aberto no 4.7.2 (`godot --headless --import`):
   - 796 dos 830 arquivos `.import` foram regravados no formato novo, com os mesmos parâmetros de antes;
   - foram criados 94 arquivos `.uid`, um por script.
2. A bateria de testes rodou no 4.7.2 e apontou 3 problemas:
   - erros de lambda com nó liberado;
   - o teste do campo de busca da tela Clubes do Mundo;
   - o stress viu números que voltavam do save diferentes na 16ª casa decimal. É um erro de leitura de JSON do motor que o 4.3 também tinha, e com mais frequência.
   Os três foram resolvidos (detalhes em `COMPATIBILIDADE_GODOT_4_7_2.md` e `TESTES_POS_MIGRACAO.md`).
3. `project.godot`:
   - `config/features` passou para "4.7";
   - versão 20.4 (código 2040).
4. `export_presets.cfg`: versão 20.4. O resto das opções do Android foi mantido.
5. Ferramentas: o script de ambiente e o CI foram apontados para o 4.7.2.

## 4. Android

| Item | Antes (4.3) | Depois (4.7.2) |
|---|---|---|
| Android mínimo | 5.0 (API 21) | **7.0 (API 24)** |
| Android alvo | API 34 | **API 36** |
| Bibliotecas | páginas de 4 KB | **páginas de 16 KB** (Android 15+ e Google Play) |
| Assinatura | chave de release | **a mesma chave**: instala por cima da 20.3, com o save |
| Permissões | `VIBRATE` | `VIBRATE` |

O APK de teste foi exportado e conferido (`apksigner`, `aapt`, `zipalign`, `readelf`). Falta rodar num celular de verdade: este servidor não tem emulador nem aparelho.

## 5. Preservação

- Nenhum sistema foi removido nem reescrito.
- Nenhum ID permanente mudou: clubes, missões, conversas, itens e conquistas são os mesmos.
- Os saves não precisaram de migração nova: são JSON, e o formato não depende do motor. Os saves gravados pelo jogo no 4.3 foram carregados no 4.7.2 e comparados campo a campo (ver `TESTES_POS_MIGRACAO.md`).
- O banco de clubes (3.476 clubes reais), o calendário, as partidas, os treinos, as relações, o inventário e as missões passaram pelos mesmos testes de antes.

## 6. Arquivos modificados

Ver `CHANGELOG_GODOT_4_7_2.md`.

## 7. Como voltar para o 4.3

- A branch principal continua no 4.3. Basta não mesclar esta branch.
- Para descartar a migração depois de mesclada, use a tag `backup/v20.3-godot4.3`.
- Um projeto aberto no 4.7.2 não deve ser aberto de novo no 4.3: os `.import` novos e os `.uid` não são entendidos pelo 4.3. Por isso a migração fica numa branch separada.
