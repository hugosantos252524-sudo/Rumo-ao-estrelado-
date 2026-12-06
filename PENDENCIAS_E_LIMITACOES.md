# Pendências e limitações

Atualizado em 06/12/2026 (v20.3).

## Decisões que dependem de você

| # | Decisão | Por que importa | Opções |
|---|---|---|---|
| D1 | **Guardar a chave de assinatura do APK** (`release.keystore`) | Ela só existe neste contêiner temporário. Sem ela, as próximas versões não instalam por cima, e desinstalar apaga os saves do aparelho. | **Sua decisão: fica aqui por enquanto.** Risco: se a sessão for encerrada, a chave se perde. Quando quiser, eu envio o arquivo para você guardar. |
| D2 | Script de preparação do ambiente na nuvem | Sem ele, cada sessão nova começa sem Godot | **Aprovado e gravado.** Falta só comprovar numa sessão nova. |
| D7 | **Login no Tripo AI** (região `ov`) | Sem login não há geração | Quando você disser "pronto", eu gero o código e você autoriza no site em até 1 minuto. A chave fica só neste ambiente (`~/.tripo`), nunca no chat nem no repositório. |
| D8 | Aprovar o resultado do piloto 3D → pixel art | Nada do 3D entra no jogo sem isso | Avaliar a folha de sprites do piloto quando ela ficar pronta |
| D3 | Atualizar para Godot 4.4 ou 4.5 | Ganhos do motor, mas exige revalidar tudo | Manter 4.3 (recomendado por enquanto) ou autorizar uma versão de teste separada |
| D4 | godot-mcp via `npx` | Ganho pequeno | Liberar ou não |
| D5 | Conectar o seu computador com o celular (Remote Control) | Medir desempenho real e testar notificações nativas | Conectar quando quiser |
| D6 | Créditos do ElevenLabs | Narração e sons sob medida | Autorizar um orçamento ou continuar com sons livres |

## Limitações atuais (reais)

1. **Sem celular conectado.** FPS, memória, bateria e toque físico não foram medidos num aparelho. Os testes rodam headless e em tela virtual de 720 x 1280.
2. **Notificação nativa do Android:** o código está pronto, mas a injeção do plugin no APK depende do seu computador ou de outro modelo de build (`NOTIFICACOES.md`).
3. **Editor gráfico do Godot:** não roda aqui. As cenas são editadas como texto ou por código.
4. **Testes do Godot rodam um de cada vez.** Dois ao mesmo tempo disputam a pasta `user://` e dão erros de leitura de JSON (visto nesta rodada).
5. **Jogadores reais:** não há banco com licença compatível. Os elencos são gerados, e os clubes são reais (CC0).
6. **CI no GitHub:** criado nesta rodada. Se o push do arquivo de workflow for recusado por falta de permissão, você pode criar o arquivo pelo site do GitHub (o conteúdo está no zip).
7. **Tripo AI:** o código de autorização expira em cerca de 1 minuto. Por isso o login precisa ser feito com você presente.
8. **Equilíbrio das missões:** o legado sobe cerca de 6% por temporada por causa das recompensas (medido na v20.2). Dá para reduzir se você quiser.

## Itens técnicos em aberto

- 93 avisos de estilo do gdlint no código antigo (nomes e linhas longas). Não bloqueiam; não vale reformatar tudo.
- APK com as duas arquiteturas (cerca de 85 MB). Um AAB para a Play Store reduz o download por aparelho.
