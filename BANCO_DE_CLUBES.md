# Banco Mundial de Clubes — Rumo ao Estrelato Mobile (v19.1)

## Resultado da validação (números conferidos pelo importador e pelos testes)

| | |
|---|---|
| Registros importados | 3476 |
| Registros únicos (IDs) | 3476 |
| Clubes ativos | 3332 |
| **Clubes principais ativos e únicos** | **3268** |
| Equipes reserva/B (não contam como clube) | 64 |
| Clubes históricos/extintos | 144 |
| Países | 101 |
| Competições | 34 |
| Temporadas | 21 |
| Estádios | 506 |
| Associações clube-competição-temporada | 4623 |
| Clubes com liga atual conhecida | 747 |
| Duplicidades resolvidas (mesmo país+nome+cidade) | 0 |
| Nomes parecidos mantidos separados (verificar) | 13 |

A meta de 3.000 clubes únicos foi **confirmada**: 3268 clubes principais ativos, sem contar equipes B nem clubes extintos.

### Registros incompletos (clubes ativos, campo sem fonte = null, nunca inventado)

- sem cidade: 702
- sem ano de fundação: 2444
- sem estádio: 3015
- sem liga atual conhecida: 2585 (a fonte só traz participantes das ~30 ligas principais)
- apelido (alcunha): não preenchido; nenhuma fonte CC0 consultada traz apelidos confirmados

### Por continente (todos / principais ativos)

- Europa: 2595 / 2413
- América do Sul: 346 / 343
- Ásia: 206 / 201
- América do Norte: 161 / 147
- África: 71 / 71
- América Central: 47 / 47
- Caribe: 27 / 25
- Oceania: 23 / 21

### Países com mais clubes

- Áustria (AT): 234
- Alemanha (DE): 218
- Inglaterra (EN): 203
- Suíça (CH): 160
- Espanha (ES): 125
- Estados Unidos (US): 102
- Itália (IT): 100
- França (FR): 86
- Brasil (BR): 74
- Turquia (TR): 71
- Suécia (SE): 68
- Argentina (AR): 66
- Portugal (PT): 61
- Rússia (RU): 57
- Romênia (RO): 55
- Dinamarca (DK): 50
- Grécia (GR): 50
- Japão (JP): 50
- Holanda (NL): 50
- México (MX): 49
- Escócia (SC): 49
- Polônia (PL): 48
- Israel (IL): 46
- Finlândia (FI): 45
- Bélgica (BE): 44
- Noruega (NO): 42
- Tchéquia (CZ): 41
- Hungria (HU): 41
- Colômbia (CO): 37
- Sérvia (RS): 35

Lista completa por país e por competição: `data/world/IMPORT_REPORT.md`.

## Fontes e licenças (verificadas)
| Fonte | Uso | Licença | Situação |
|---|---|---|---|
| github.com/openfootball/clubs | cadastro (nome, outros nomes, cidade, região, fundação, estádio, extintos) | CC0 1.0 (domínio público) | **usada** |
| github.com/openfootball/football.json | participantes das ligas por temporada (liga atual, divisão, competições) | CC0 1.0 | **usada** |
| github.com/florentfougeres/OpenFootballBase-Data | — | código MIT, **dados CC BY-SA 4.0** | **não copiada**: exige atribuição e compartilhamento pela mesma licença (afetaria a base do jogo) |
| Wikidata | complemento (fundação, capacidade, apelidos) | CC0 | **não consultada**: o acesso de rede a wikidata.org está bloqueado no ambiente de build. O importador está pronto para receber um módulo de complemento quando houver acesso |

Escudos oficiais não são usados. Cores oficiais não foram registradas (`official_colors: false`):
todas as cores e padrões são genéricos, sorteados de forma fixa pelo ID.

**Atenção (jurídico):** nomes de clubes são dados factuais, mas o uso comercial de nomes de clubes
e ligas em jogos às vezes é licenciado. Antes de publicar na loja, avalie com orientação jurídica;
a base permite trocar o nome exibido por um nome do universo do jogo sem mudar o ID.

## Estrutura (`data/world/`)
| Tabela | Arquivo | Conteúdo |
|---|---|---|
| COUNTRIES | `countries.json` | código, nome, continente, nº de clubes |
| CLUBS | `clubs/<PAÍS>.json` → `clubs` | ID, nome, nome oficial, curto, apelido, país, continente, cidade, região, fundação, extinção, estádio, capacidade, liga, divisão, nível, situação, tipo (principal/reserva), fonte, referência externa, data de verificação |
| CLUB_ALIASES | `clubs/<PAÍS>.json` → `aliases` | outros nomes por clube |
| CLUB_ASSETS | `clubs/<PAÍS>.json` → `assets` | escudo genérico (formato, emblema, cores) e 4 uniformes (titular, reserva, alternativo, goleiro) |
| atributos simulados | `clubs/<PAÍS>.json` → `sim` | força, reputação, finanças, treino, infraestrutura, torcida, prestígio, nível (`"sim": true`) |
| COMPETITIONS | `competitions.json` | ligas por país e divisão + copas continentais |
| SEASONS | `seasons.json` | temporadas com dados |
| CLUB_COMPETITIONS | `club_competitions.json` | clube × competição × temporada |
| STADIUMS | `stadiums.json` | nome, cidade, capacidade (quando confirmada), outros nomes |
| índice | `index.json` | busca/filtros/paginação sem abrir os países |
| IDs | `id_registry.json` (fora do APK) | referência externa → ID permanente |

**IDs:** `BR-000001`, `EN-000001`... O ID nunca muda (nem com troca de nome, divisão ou estádio):
o registro guarda a referência externa (`openfootball:PAÍS:nome|cidade`) e reimportar só cria IDs
novos para clubes novos. Divisões são por país (cada liga tem `country` e `division`).

**Atributos simulados:** força = base do país + ajuste pela divisão + variação fixa pelo ID, na mesma
escala do jogo (liga nacional fictícia 58–66; elite europeia ~80–86). Não são dados oficiais.

## No jogo
- `WorldDB`: índice sob demanda, cache dos últimos 6 países, busca por nome/cidade, filtro por
  país, liga, divisão e situação, paginação.
- Mais > **Clubes do Mundo**: busca, filtros, páginas de 20, ficha com dados reais e simulados
  separados, escudo e uniformes genéricos.
- **Propostas** internacionais vêm de clubes reais (ID na proposta); ao assinar, o save guarda
  `club_wid`, a liga passa a ser a competição real do clube (8 clubes reais, cada um com ID) e o
  histórico de clubes guarda o ID. Torneio continental sorteia rival real do mesmo continente.
- Escudo e cores dos clubes reais saem do ID (sem associação por nome solto).
- **Preservado:** a carreira continua começando no Lobos FC (universo fictício), a liga nacional e
  os clubes fictícios não mudaram; saves antigos carregam normalmente. A escolha do clube inicial
  entre clubes reais não foi feita nesta versão (mudaria a história do início); o banco já dá a
  busca para isso.
- Elencos: nenhum jogador real foi associado a clube. Os jogadores do elenco continuam gerados pelo
  jogo (personagens fictícios).

## Painel de administração (`tools/clubdb/admin.py`)
`find`, `show`, `fix` (exige `--source`; trocar valor preenchido exige `--replace`), `add`,
`division`, `historic`, `duplicates`, `incomplete`, `validate`, `update` (baixa as fontes e
reimporta, IDs preservados). As correções ficam em `overrides.json` e são reaplicadas em toda
importação, com o resultado listado no relatório.

## Reimportar
```
python3 tools/clubdb/import_clubs.py --src /pasta/fontes --fetch
python3 tools/clubdb/admin.py validate
```
