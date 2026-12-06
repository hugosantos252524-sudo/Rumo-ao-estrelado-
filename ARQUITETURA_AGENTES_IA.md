# Arquitetura de desenvolvimento com IA

```
Você (aprova fases, testa no celular)
        │ pedidos e aprovações
        ▼
Claude Code (sessão na nuvem): planeja, edita, testa, documenta
   ├── Godot 4.3 headless ─── executa o jogo, os testes, as capturas e o export do APK assinado
   ├── gdtoolkit ──────────── análise estática dos scripts novos
   ├── git + GitHub ───────── branch de trabalho, commits, histórico (nunca na principal)
   ├── Context7 ───────────── documentação de bibliotecas, quando preciso
   └── repositórios de referência (só leitura, fora do projeto) ─── conceitos, com licença conferida
        │
        ▼
Entrega: APK assinado + zip + prévia + relatório em português
        │
        ▼
Celular Android (você): teste real de desempenho e toque
```

## Ciclo de cada fase

1. **Inspecionar**: ler o código e os dados envolvidos.
2. **Planejar**: escrever a mudança pequena e verificável, com o impacto no save.
3. **Editar**: scripts e dados. Cenas como texto ou criadas por código.
4. **Testar**:
   - `test_runner` com testes novos da fase;
   - auditorias de navegação, layout e toque;
   - robô;
   - stress;
   - capturas de tela;
   - simulação de calibragem quando mexe em chances.
5. **Corrigir** até tudo passar.
6. **Validar visualmente** as capturas.
7. **Versionar**: versão nova, notícia no jogo, `MIGRACAO.md`, changelog e créditos.
8. **Entregar**: APK assinado verificado, zip, commit e push na branch de trabalho, relatório.

## O que cada parte não faz

| Parte | Não faz |
|---|---|
| Conector do GitHub | Não executa o jogo |
| gdlint | Não encontra erro de lógica; só estilo e sintaxe |
| Contêiner | Não substitui o celular: desempenho e toque reais ficam com você |
| Agentes paralelos (subagentes) | Úteis só para pesquisas amplas. O trabalho no código fica num único agente, para não haver edições conflitantes. |

## Automação possível

- **Já existe**: a bateria de testes roda inteira com um comando, e o export verifica a assinatura.
- **Proposta (com sua aprovação)**:
  - script de preparação do ambiente na nuvem, para instalar Godot 4.3 e os modelos de export em sessões novas;
  - `gdlintrc` no repositório;
  - um script `tools/check_all.sh` que roda gdlint nos arquivos alterados e a bateria completa antes de cada commit.
