# CRESTS: escudos originais

Esta pasta só tem escudos **criados pelo jogo**. Escudo oficial de clube não entra aqui, nem copiado nem "parecido".

## CrestForge (`scripts/world/crest_forge.gd`)

Gerador de escudos 100% por código: nenhuma arte de terceiros e nenhum texto. Sem siglas, o escudo não reproduz o nome de nenhum clube real.

| Peça | Opções |
|---|---|
| Formato | 10: clássico, redondo, bico, quadrado, hexágono, flâmula, oval, losango, francês, octógono |
| Campo | 11: liso, listras, faixa, diagonal, quartos, listras deitadas, chevron, cruz, meio a meio, xadrez, banda |
| Mascote (genérico, em silhueta) | 8: lobo, águia, leão, touro, cavalo, peixe, coruja, raposa |
| Símbolo | 14: estrela, bola, coroa, raio, torre, âncora, sol, montanha, onda, pinheiro, chave, cruz, diamante, estrela-guia |
| Borda | 5: simples, dupla, dourada, grossa, fina |
| Estrelas de título | 0 a 5, em arco por cima do escudo |
| Emblema | no medalhão central, ou livre e maior, com contorno |
| Paleta | 20 pares de cores genéricas, mais a cor de destaque (dourado por padrão) |
| Versões | 5: principal, invertido, mono, dourado (comemorativo), simples (para tamanhos pequenos) |

São **2.904.000 combinações**, cada uma com 5 versões. O mesmo ID sempre gera o mesmo escudo (`spec_from_id`).

```gdscript
var spec := CrestForge.spec_from_id("FC_EXEMPLO")   # ou monte o dicionário à mão
spec.emblem = 2                                      # leão
spec.stars = 3
var tex := CrestForge.texture(spec, 96)              # com cache
var gold := CrestForge.render(spec, 128, "dourado")  # Image
print(CrestForge.describe(spec))
```

Um `spec` vindo de save ou da ferramenta de criação passa por `CrestForge.sanitize`, que corrige índices fora do intervalo e cores inválidas.

## Galerias (`galeria/`)

Imagens geradas pelo teste `scenes/tests/crest_gallery.tscn`:

- `galeria.png`: 48 escudos sorteados;
- `emblemas.png`: os 22 emblemas;
- `formatos.png`: os 10 formatos, com 0 a 3 estrelas;
- `campos.png`: os 11 campos;
- `versoes.png`: as 5 versões de 4 escudos.

## Integração

- O `CrestArt` (escudos do Banco Mundial nas carreiras existentes) **não foi trocado**: o escudo de cada clube continua o mesmo de antes, e nenhum save muda.
- O `CrestForge` fica pronto para clubes fictícios novos e para uma futura tela de criação ou edição de escudo.
- Os escudos são desenhados em tempo de execução. Não ocupam espaço no APK, e cada um leva poucos milissegundos (tempo medido no teste).

## Cuidados

- Uma combinação pode, por acaso, lembrar um escudo real de forma geral (cores e listras são comuns). Para um clube fictício com nome parecido com um real, troque o formato, o emblema ou a paleta.
- Não acrescente texto, sigla ou ano de fundação de clube real.
