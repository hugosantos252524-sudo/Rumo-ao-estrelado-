# Auditoria do Ultra Master Prompt (13/12/2026)

Esta é a Fase 1 do prompt "ULTRA MASTER DEVELOPMENT PROMPT". Nesta fase nada foi alterado no código; o documento só descreve o projeto como ele está na versão 24.5.

O prompt chegou cortado no item 17 ("Evitar: - Operações pesadas na..."). Esta auditoria cobre os itens 1 a 17.

## 1. Retrato do projeto

| Item | Estado |
|---|---|
| Motor | Godot 4.7.2 estável, GDScript, renderizador de compatibilidade (OpenGL ES 3) |
| Orientação | Retrato (vertical) travado |
| Tamanho | 364 scripts, 96 cenas, 134 arquivos de dados, cerca de 2.070 arquivos de arte e som |
| Testes | 59 cenas de teste; a bateria completa tem mais de 1.100 verificações, robô de toque, auditorias de navegação, layout e toque, e teste de memória |
| Android | minSdk 24 (Android 7), targetSdk 36 (Android 16), arm64-v8a e armeabi-v7a, assinatura de release própria |
| Permissões | Só `VIBRATE` e `POST_NOTIFICATIONS`. Sem internet, sem localização, sem contatos, sem arquivos. |
| Backend | Nenhum. O jogo é 100% offline: sem conta, sem servidor, sem Firebase e sem Supabase. |
| Save | 3 espaços de carreira, arquivo com versão (`SAVE_VERSION` 3), cópia `.bak`, gravação atômica via `.tmp` e migração por versão |

## 2. O que já funciona

### Gameplay 3D (itens 3, 5 e 6 do prompt)

**Lance 3D dentro da partida:**
- Chute por gesto (deslizar o dedo): direção, força e efeito.
- Goleiro com mergulho, defesa alta e baixa, rebatida e agarrada.
- Rede com molas que deforma no ponto do impacto.
- Traves com colisão.
- Câmera cinematográfica no gol e 9 comemorações.

**Partida 3D ao vivo:**
- Passes, dribles, companheiros e adversários com IA (Fases 02 a 06 do Pixel 3D).
- Defesa, marcação e desarmes.
- Estádios, torcida, clima e iluminação.

**Personagem original (voxel blocado):**
- Rig próprio com passadas presas ao chão: o pé não desliza.
- Sombra no corpo e contorno.
- Uniformes genéricos.

**Campo ao Vivo (`scripts/live/`):**
- Campo inteiro, controle "segure o dedo para correr" e condução de bola.
- Câmera que acompanha o jogador.
- Fica no treino livre e ainda não tem passe nem chute próprios.

**Quem decide:** o MatchEngine continua sendo a autoridade do resultado; a animação só apresenta.

### Partida (item 4)

Os itens abaixo já existem:
- Pré-jogo, escalações dos dois times, cerimônia e entrada pelo túnel.
- Dois tempos, intervalo, acréscimos, prorrogação e pênaltis interativos.
- Faltas, cartões, impedimento e substituição.
- Estatísticas, nota individual, melhores momentos e coletiva pós-jogo.
- Velocidade da partida, perfis gráficos (Econômico, Equilibrado, Alto, com escolha automática) e dificuldade calibrada.

### Treino (item 7)

- Treino interativo com minijogos de toque.
- Cobrança de falta e pênaltis.
- Desafios do técnico com prazo.
- Semana de trabalho no calendário.
- Os resultados mexem nos atributos.

### Carreira e progressão (item 8)

- **Criação do atleta (Player Creator 2.0):** nome, aparência, cabelo, rosto, número, posição e pé.
- **Progressão:** nível, XP, atributos, condição física, moral, confiança do técnico, reputação, popularidade, valor de mercado, contrato e salário.
- **Vida pessoal:** relacionamentos, família, imóveis, finanças.
- **Fim de carreira:** aposentadoria e legado.

### Clubes e ligas (item 9)

**Banco Mundial (`data/world/`):**
- 3.476 clubes reais de 101 países, importados do OpenFootball (licença CC0), com fonte e data registradas por clube.
- 506 estádios e 34 competições.
- Motor de competições (v23.1): regras de pontos, acesso e rebaixamento por liga.

**Escudos e uniformes:**
- Nenhum escudo ou uniforme real.
- O gerador próprio (`CrestForge`) cria escudos genéricos.

### Mercado (item 11)

- Propostas, negociação, transferências, empréstimos, renovação, rumores e salários.
- Já usa o Banco Mundial para as propostas.

### Football Social (item 12)

- Já existe uma tela de rede social com perfil, seguidores, popularidade, crescimento e "Postar hoje".
- O menu tem o botão FOOTBALL SOCIAL.

### Slots (item 13)

- 3 espaços de carreira independentes.
- Cada espaço mostra nome, OVR, clube, temporada, data e rosto.
- Substituir ou apagar pede confirmação.
- Apagar remove só os arquivos daquele espaço (`.json`, `.bak` e `.tmp`).

### Configurações (item 14)

Já existem:
- Qualidade gráfica e perfis.
- Velocidade, lances 3D e notificações por categoria.
- Interface clássica ou nova.
- Movimento reduzido e áudio.

## 3. O que está parcial

| Sistema | O que falta |
|---|---|
| Campo ao Vivo | Passe e chute próprios, partida completa ligada à carreira (Fases 2 a 7 do `GAMEPLAY_AO_VIVO.md`) |
| Banco de clubes nos 10 países | Os nomes de 1ª e 2ª divisão existem, mas a maioria das 3ª divisões não tem fonte livre. Estádios: Espanha, Itália, Portugal, Países Baixos e Turquia têm 0. A Turquia só tem a 1ª divisão. |
| Escolha livre do clube no início | A carreira ainda começa fixa (Lobos FC, Sub-17, liga fictícia de 8 clubes). O Banco Mundial ainda não entra no início da carreira. |
| Elencos dos clubes reais | Só o clube do jogador tem elenco vivo. Faltam jogadores fictícios gerados para milhares de clubes. |
| Football Social | Falta feed com posts de outros perfis, comentários, stories e reações automáticas aos acontecimentos |
| Confirmação de apagar | Pede confirmação, mas não mostra o nome do atleta e o clube, como o prompt pede (13.2) |
| Configurações | Faltam sensibilidade, tamanho e posição dos botões (não há botões de jogo ainda) e idiomas |

## 4. O que está quebrado

Nada quebrado conhecido na versão 24.5.

| Origem | Situação |
|---|---|
| Itens conhecidos em `PENDENCIAS_E_LIMITACOES.md` | Sem relação com o jogo: 7 avisos falsos da auditoria de navegação e um falso alarme do robô |
| Bugs que você relatou | Chutes indo para fora e impedimento sem sentido: corrigidos na 24.4 |

## 5. O que precisa ser criado

1. **Controles com botões no Campo ao Vivo:** analógico virtual, passe, chute, corrida, drible e ação. Inclui personalização e a escolha entre botões, gestos ou híbrido. Ver a decisão 1.
2. **Carreira com escolha de clube:** pequeno, médio, grande, outro país ou divisão inferior.
3. **Jogadores fictícios gerados por clube:** sem gravar milhares no save.
4. **Football Social completo:** feed, comentários, stories e reações à carreira. Tudo simulado e offline: sem servidor, porque não há usuários reais.
5. **Idiomas:** inglês e espanhol. Hoje todos os textos estão em português direto no código (0 usos de tradução). É uma mudança grande.
6. **Pacote para a Play Store:**
   - Android App Bundle (`.aab`). Hoje só sai APK, e o `.aab` exige o modelo de build Gradle do Godot.
   - Política de privacidade e formulário Data Safety.
   - Textos da ficha e capturas reais.

## 5b. Itens 17 a 20 (desempenho, arquitetura, regressão, fases)

**Desempenho (17):**
- O jogo já limita a 60 FPS (`run/max_fps=60`).
- O lance 3D escolhe o perfil gráfico sozinho e baixa a qualidade quando o FPS cai (v24.2). As medições descartam os primeiros quadros de carregamento.
- Partículas e sombras dependem do perfil.
- Os efeitos são preparados antes do primeiro chute (v24.4).
- Há um teste de memória (`soak_memory`).
- **Falta:**
  - opção de taxa de quadros (30 ou 60) nas configurações;
  - medição em aparelho Android real (em computador não vale como aprovação).

**Arquitetura (18):**
- O código já está separado por responsabilidade: `match`, `career`, `club`, `world`, `transfer`, `save`, `live`, `labs` (3D), `notify` e `ui`.
- Quatro scripts são grandes: `pitch_view.gd` (2.459 linhas), `match_screen.gd` (2.000), `goal_scene.gd` (1.815) e `pixel3d_goal_lab.gd` (1.788). Eles funcionam e são testados. Dividi-los agora traria risco sem ganho para o jogador.
- Proposta: os sistemas novos (controles, elencos, Social) vão em arquivos próprios, e os grandes só são divididos quando forem mexidos.

**Segurança (15):**
- Não há conta, servidor nem banco online. Por isso autenticação, sessões, RLS e denúncia entre usuários reais não se aplicam hoje.
- O Football Social continua simulado e offline, sem dependência de servidor, como o próprio prompt pede.
- O APK não leva chave, senha, keystore nem arquivo de serviço. Isso é conferido a cada versão.
- As permissões são só vibração e notificação.

**Regressão (19):** a bateria atual já cobre:
- abertura e carregamento;
- menu e criação de carreira;
- partida, gol, estatísticas e save;
- recarregar a carreira;
- configurações e Social;
- funcionamento offline.

O que **não existe** como teste automático é o roteiro "criar segunda carreira, excluir uma e conferir que as outras ficaram intactas". Ele entra na Etapa A.

**Fases (20):** as 16 fases do prompt correspondem às etapas da seção 8:

| Fases do prompt | Etapa |
|---|---|
| 3 a 5 | B e C |
| 9 | D |
| 7 e 8 | E |
| 11 | F |
| 12 | A |
| 15 | G |
| 14 | C e H |

As fases 6 (treino), 10 (mercado) e 13 (segurança) já estão implementadas. Nessas, o trabalho é de revisão.

## 6. Riscos técnicos

1. **Save:** elencos e rede social podem inchar o save. A saída é gerar por semente e gravar só o que muda. A regra de não aumentar `SAVE_VERSION` sem migração testada continua valendo.
2. **Desempenho no Android:** só foi medido no computador de testes. Nada pode ser dado como aprovado sem aparelho real.
3. **Nomes reais de clubes:** o alerta de `BANCO_DE_CLUBES.md` continua valendo. Antes de publicar na loja, consultar orientação jurídica sobre o uso comercial dos nomes reais.
4. **`.aab` e assinatura:** trocar para o build Gradle mexe na exportação. A chave de assinatura não pode mudar, ou as próximas atualizações deixam de instalar por cima.
5. **Jogo de referência da Play Store:** o ambiente não acessa a Play Store e não dá para jogar o jogo citado. Ele só pode servir de inspiração de conceito, sem copiar nada.

## 7. Dependências entre sistemas

- Escolha de clube → Banco Mundial completo nas divisões escolhidas → elencos fictícios → motor de competições na carreira.
- Football Social reativo → central de eventos com ID único (evita post duplicado) → eventos da partida e do mercado.
- Controles com botões → Campo ao Vivo com passe e chute → partida ao vivo ligada à carreira.
- `.aab` → build Gradle → testes de instalação por cima da versão atual com a mesma chave.

## 8. Plano proposto (uma versão por etapa, com bateria completa, APK conferido e commit)

| Etapa | Conteúdo | Depende de você? |
|---|---|---|
| A | Confirmação de apagar carreira com nome, clube e temporada; pequenos polimentos | Não |
| B | Campo ao Vivo: passe e chute por gesto, com o controle atual | Não |
| C | Controles com botões (opção nas configurações) | Sim, decisão 1 |
| D | Elencos fictícios gerados por clube (sem mudar o save) | Não |
| E | Carreira começando em qualquer clube do Banco Mundial, com o começo atual preservado | Decisões 2 e 3 |
| F | Football Social: feed, comentários e reações aos acontecimentos | Não |
| G | Pacote da Play Store (`.aab`, política de privacidade, Data Safety, ficha) | Decisão 4 |
| H | Idiomas (inglês e espanhol) | Decisão 5 |

## 9. Decisões que dependem de você

1. **Joystick e botões.** Antes você pediu: "NÃO transforme o jogo em um simulador tradicional com joystick". O prompt novo pede analógico virtual e botões. Minha proposta é colocá-los como opção nas configurações ("Botões", "Gestos" ou "Híbrido"), com o controle atual por toque e gesto como padrão. Assim nada do que existe muda. Posso seguir assim?
2. **Fonte dos clubes que faltam.** Há três caminhos (a regra de não inventar clube real vale em todos):
   - liberar no ambiente o acesso ao Wikidata (www.wikidata.org e query.wikidata.org, licença CC0), para importar a Turquia, as 3ª divisões e os estádios com fonte registrada;
   - você enviar as listas oficiais;
   - deixar essas divisões marcadas como "a cadastrar".
3. **Bélgica ou Turquia.** O plano anterior tinha a Bélgica; o prompt novo pede a Turquia. A Turquia substitui a Bélgica, ou as duas ficam?
4. **Play Store.** Para gerar o `.aab`, posso ativar o build Gradle do Godot, mantendo a mesma chave de assinatura? E qual e-mail e site de contato vão na ficha e na política de privacidade? Não vou inventar esses dados.
5. **Idiomas.** Inglês e espanhol exigem tirar todos os textos do código. É um trabalho longo. Faço agora ou depois das etapas de gameplay?
