# 3️⃣ Redis — banco **chave-valor**

> ⬅️ Anterior: [mongodb/](../mongodb/README.md) · [README principal](../README.md)

## Por que chave-valor?

A regra antifraude do `jornada_dados` diz: *"se o cliente mudou de
dispositivo, marque como suspeito"*.

Para aplicar essa regra **no momento do checkout**, você precisa saber, em
menos de 1 milissegundo, qual era o dispositivo anterior daquele cliente. Ir
ao Postgres, ao Data Lake ou ao DW é inviável — o cliente está olhando a tela
de pagamento esperando.

Esse **estado quente** vive no Redis:

```bash
GET device:atual:1
# "d-5a856750"
```

O(1). Microssegundos. É isso.

## O erro mais comum: achar que Redis é "só cache"

Aqui você usa **oito estruturas de dados** diferentes, cada uma resolvendo um
problema que seria caro em qualquer outro banco:

| Estrutura | Chave neste repo | O que resolve |
|---|---|---|
| `STRING` | `metrica:pedidos:2026-08-01` | contador atômico, sem *race condition* |
| `HASH` | `pessoa:1`, `carrinho:314` | ler/escrever **um campo** sem desserializar o objeto |
| `LIST` | `pessoa:ultimos_pedidos:1` | fila de tamanho fixo (`LPUSH` + `LTRIM`) |
| `SET` | `device:hist:1` | histórico com deduplicação automática |
| `ZSET` | `rank:produtos` | ranking sempre ordenado, leitura O(log N) |
| `HYPERLOGLOG` | `hll:visitantes:2026-08-01` | visitantes únicos em **no máximo 12 KB** |
| `GEO` | `geo:pedidos` | busca por proximidade (usa geohash por dentro) |
| `STREAM` | `stream:fraude` | fila durável de alertas — a ponte para o Kafka |

<!-- videos:inicio -->
## 🎬 Vídeos desta etapa

- [NoSQL na Prática | Aula 23 – Banco chave-valor: o que é, por que é rápido e para que serve](https://www.youtube.com/watch?v=1pZtTBtv4Q4)
- [NoSQL na Prática | Aula 25 – Chave-valor na prática: Redis, DynamoDB, CAP e consistência eventual](https://www.youtube.com/watch?v=p6kktjFBe48)
<!-- videos:fim -->

## Subindo

<!-- rodar: shell -->
```bash
docker compose --profile chavevalor up -d
docker compose run --rm seeder python redis/seed_redis.py
```

> A porta no host é **6380**, não 6379. Muita gente tem um Redis local
> ocupando a 6379. Mude no `.env` se quiser.

## Explorando

<!-- teste: make q-redis -->
```bash
make q-redis

# ou interativo
docker exec -it sudoers_redis redis-cli -a sudoers
```

O [`consultas.sh`](./consultas.sh) tem 12 blocos comentados. Os destaques:

**A regra antifraude, em dois comandos:**

```bash
GET device:atual:1        # aparelho de hoje
SMEMBERS device:hist:1    # todos os que já usou
```

Se o histórico tem mais de um item, o cliente trocou de aparelho em algum
momento. Compare com a decisão do `jornada_dados`.

**HyperLogLog — contar sem guardar:**

```bash
PFCOUNT hll:visitantes:2026-08-01
MEMORY USAGE hll:visitantes:2026-08-01
```

Um `SET` com os mesmos ids gastaria muito mais memória. O HLL nunca passa de
~12 KB (mais um pouco de cabeçalho), tenha ele 10 mil ou 100 milhões de itens.
Com poucos itens ele gasta bem menos, como você acabou de ver: o Redis guarda
de forma compacta até valer a pena usar o tamanho cheio. O preço é ~0,81% de
erro na contagem. Para "quantos visitantes únicos hoje?", esse erro não
importa. Para "quantos reais faturamos hoje?", importa muito — e aí você
**não** usa HLL.

**GEO — o Redis fala geohash nativamente:**

```bash
GEOSEARCH geo:pedidos FROMLONLAT -46.6333 -23.5505 BYRADIUS 50 km COUNT 5 ASC
GEOHASH geo:pedidos ped:1
```

**TTL — o dado que morre sozinho:**

```bash
TTL carrinho:314
# 3556
```

Carrinho abandonado não precisa de job de limpeza. Ele expira. Compare com o
esforço de fazer isso no Postgres (job noturno, `DELETE` em massa, vacuum...).

**O perigo — nunca rode `KEYS *`:**

```bash
KEYS *                          # ❌ bloqueia o Redis inteiro
SCAN 0 MATCH 'device:atual:*'   # ✅ pagina com cursor
```

O Redis é *single-threaded*. Um `KEYS *` numa base grande trava **todos** os
outros clientes enquanto varre. É um dos incidentes mais clássicos da área.

## Persistência: Redis não é volátil por obrigação

Este container sobe com `--appendonly yes`. Ou seja, ele grava em disco e
sobrevive a um restart. Teste:

<!-- rodar: shell -->
```bash
docker compose --profile chavevalor restart redis
docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning DBSIZE
```

As chaves continuam lá (menos as que expiraram por TTL). "Redis perde dados"
é uma escolha de configuração, não uma característica do banco.

## O `stream:fraude` e o `jornada_dados`

Cada pedido fraudulento vira um evento numa STREAM:

```bash
XLEN stream:fraude
XRANGE stream:fraude - + COUNT 2
```

Uma STREAM é uma fila **durável e com consumer groups** — o mesmo modelo do
Kafka, em escala menor. É daqui que sai a ponte para o pipeline do outro
repositório. Veja [`integracao/`](../integracao/README.md).

## Sua vez: grave a sua resposta

As conferências acima olham só se o banco está **populado** — e o `make tudo`
já cuida disso sozinho. Esta etapa só passa de verdade quando **você** responde
uma pergunta e grava o resultado. O `make conferir e=3` recalcula a resposta
certa na hora, a partir dos dados carregados, e compara com a sua.

**Pergunta:** quantas pessoas usaram **mais de um** dispositivo? (é o
Exercício 1 abaixo: quem tem o `device:hist` com mais de um item trocou de
aparelho em algum momento — candidato a fraude.)

Varra as chaves `device:hist:*` com `SCAN` (nunca `KEYS *`), conte com `SCARD`
quantas têm mais de um item e grave o total numa chave sua, a
`resposta:etapa3` — troque `<SEU_NUMERO>` pelo valor que achou:

```bash
docker exec -it sudoers_redis redis-cli -a sudoers SET resposta:etapa3 <SEU_NUMERO>
```

O seed recria o Redis inteiro (`FLUSHDB`). Se você rodar o seed de novo, grave
a sua resposta outra vez.

Se a resposta estiver errada, o `make conferir e=3` **não mostra o número
certo** (seria entregar o gabarito): ele só diz que não conferiu, para você
revisar a consulta e gravar de novo.

## ✔️ Confira a etapa 3

No terminal, na pasta do repositório (fora do shell do banco):

<!-- rodar: shell -->
```bash
make conferir e=3
```

```
Conferindo a etapa 3 - Redis, chave-valor (redis/README.md)

  ✅ Redis no ar e saudável
  Comparando com o gerador (as mesmas conferências do make validar):
  ✅ ranking de produtos (ZSET): 200
  ✅ alertas no STREAM de fraude: 235
  ✅ device atual da pessoa 1: d-5a856750
  ✅ contador: dispositivo_compartilhado: 112
  ✅ contador: geolocalizacao: 46
  ✅ contador: troca_dispositivo: 77
  ✅ geo:pedidos indexado: 5000
  A sua vez (seção «Sua vez: grave a sua resposta» do roteiro):
  ✅ pessoas que usaram mais de um dispositivo: a sua resposta (o número que você achou) confere

✅ Etapa 3 conferida. Roteiro seguinte: neo4j/README.md
```

As sete linhas depois da primeira são as conferências do `make validar` para o
Redis: o ranking tem os 200 produtos, a STREAM tem um alerta por fraude, o
aparelho da pessoa 1 é o mesmo do gerador, os três contadores por motivo
batem e todos os pedidos estão no índice geográfico.

(Se você acabou de reiniciar o Redis, o comando espera alguns segundos até
ele ficar pronto antes de conferir.)

Saiu algum ❌? Ele diz, entre parênteses, qual trecho deste roteiro resolve.
Corrija e rode o comando de novo: ele só **lê** o ambiente, então pode ser
repetido quantas vezes você quiser.

> **Confira antes dos exercícios.** Alguns exercícios abaixo gravam dados
> (um documento a mais, uma chave nova). Depois deles a conferência passa a
> apontar a diferença para o gerador, e isso é esperado: rodar o seed de novo
> devolve o banco ao estado original.

## Exercícios rápidos

1. Descubra quantas pessoas usaram mais de um `device_id` (dica: `SCAN` +
   `SCARD`). Compare com o total de fraudes por troca de dispositivo.
2. Simule um checkout: leia `device:atual:X`, compare com um device diferente
   e escreva um alerta no `stream:fraude` com `XADD`.
3. Compare `MEMORY USAGE` de um HyperLogLog com o de um SET que tenha os
   mesmos ids. Quantas vezes maior?

---

# ➡️ Continue no [neo4j/README.md](../neo4j/README.md)
