# Rumo ao Estrelato Mobile

Jogo de carreira de futebol (RPG narrativo) da HUGO GAME STUDIO, feito em **Godot 4.8** (estável) para Android.
Versão atual: **27.1** (Godot 4.8 estável, branch `migration/godot-4.8`): botões do menu (Competições, Mercado, Social, Personalizar, Avisos) abrem direto a própria tela; gol sofrido na defesa que falha sem colar em outro gol nem somar com o gol que já vinha, placar sem gol duplicado quando a tela da partida é remontada; leitura da narração Lenta, Normal ou Rápida (separada da velocidade da partida) e pausa dramática antes do gol; bola que perde força ao quicar na grama e passe longo que toca o chão e dá um pulinho antes do domínio; torcida que acompanha a pressão do jogo, cala no gol sofrido e pausa com a partida, apito no impedimento e nos cartões narrados; treino com a chance real na tela (bônus do equipamento, idade), aviso de teto ("SÓ XP") e antes → depois no resultado; narração no ritmo de leitura (cada frase fica o tempo de ler; tocar adianta) e EDITAR APARÊNCIA do jogador criado a qualquer momento da carreira; o seu jogador decide sozinho nos lances (sem cartões de opção; os lances 3D continuam jogáveis e o jogo segue sozinho) e avisos da vida pessoal esperam o fim da partida; lance 3D de defesa com a bola girando no pé do atacante, tremor nas trombadas e bola no fundo da rede no gol sofrido; treino com "+1" na tela, desafio do treinador que só conta o treino, bola parada que vale a pena, negociação sem atalho para o teto, propostas que expiram e folga que não deixa o saldo negativo; no lance 3D a bola gira ao rolar e cai no fundo da rede, o goleiro se arma antes do chute e a câmera treme no gol; herói comemorando na tela de EVOLUÇÃO e sons novos nas mini cenas (troféu, fogos, lamento da torcida, lesão e pazes); intervalo "Poupar energia" vale no 2º tempo, "segurar" sem ritmo grátis, chance mostrada com o bônus tático, frases variadas nos seus lances e o herói nas cenas de convite e discussão; apito final com o resultado, defesas do goleiro com frases variadas, narração sem falas fora de clima, minuto ou situação, e herói animado na cena de pazes; gols dos seus lances também narrados com o momento do jogo e frase na cena de vitória; narração da partida mais viva (gols com contexto, frases sem repetição, placar aos 75') e cena de derrota nova; legenda dos pênaltis e aviso do treino sem texto sobreposto, teste de coerência entre placar e melhores momentos; cabeceio e escanteio em 3D (cruzamento, salto e cabeçada); narração com os nomes dos jogadores e APK mais leve; estatísticas ao vivo na central da narração (finalizações e o seu jogo); partida narrada em cartões (central da narração), sem o minicampo 2D, estado da partida no placar e escalação em lista no pré-jogo; goleiro reage só depois do chute, gols simulados com jogada narrada e espaçados, lance 3D sem pausa nem placar duplicado; marcador que dá o bote no Campo ao Vivo; Football Social com posts de clube, imprensa, mercado, rival e companheiros; chute por gesto e goleiro que defende no Campo ao Vivo; apagar carreira pede duas confirmações e mostra de quem é; três comemorações novas e câmeras do lance 3D mais bonitas; chutes no alvo, impedimento marcado na hora do chute, câmeras e ritmo do lance 3D; Central Oficial mais rápida; correções na troca automática de qualidade do 3D; qualidade do 3D em BAIXA, MÉDIA e ALTA (a ALTA ainda não medida em celular); rastro da bola, borda escura na câmera lenta e letreiro do gol com entrada; câmera atrás da rede no gol e faixa de TV com o autor do gol e o placar; rede do gol com molas e três comemorações novas (deslize de joelhos, braços cruzados, apontar para a torcida); passadas com o pé preso ao gramado, comemoração sem flutuar, goleiro com luva nova, árbitro com distintivo e apito, bola com gomos; luz de preenchimento suave com cor por horário e sombra só nos perfis médio e alto (23.6); estádios com escadas, mureta na cor do clube, placas nas laterais e refletores com lâmpadas (23.5); gramado com faixas e linhas inteiras (23.4); uniformes com gola, punho, faixa na meia e número com contorno (23.3); menu principal novo e abertura 3D completa (23.2) (branch `migration/godot-4.7.2`; a branch principal continua na 20.3 com o Godot 4.3).

## Abrir e rodar
1. Instale o Godot 4.8 stable (versão padrão, não a .NET). Não abra este projeto no 4.3: os arquivos `.uid` e `.import` novos não são lidos por ele.
2. Abra a pasta do projeto (`project.godot`) e rode a cena principal.

## Testes
```
godot --headless --path . scenes/tests/test_runner.tscn
```
Outras baterias em `scenes/tests/` (navegação, layout, toque, robô, stress, capturas).

## Gerar o APK
As credenciais de assinatura **não** ficam no repositório: em `export_presets.cfg` os campos
`keystore/release`, `keystore/release_user` e `keystore/release_password` estão vazios.
Preencha-os localmente (ou use as variáveis `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`,
`GODOT_ANDROID_KEYSTORE_RELEASE_USER` e `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`) e exporte:
```
godot --headless --path . --export-release "Android" build/RumoAoEstrelato-Godot.apk
```

O histórico técnico de cada versão está em `MIGRACAO.md`.
Origem e licença de cada recurso de terceiros: `CREDITOS.md`.
Ferramentas de recorte das artes (Python 3 + Pillow, NumPy, SciPy): pasta `tools/`.
