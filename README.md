# 🗄️ Liga Sudoers — o lado NoSQL

> 🗺️ **Na Jornada, este curso é «A informação que ficou velha».** Você escolhe a forma certa de guardar cada dado para que a resposta venha na hora, mesmo com milhões de acessos.
> Veja onde ele fica no [Mapa da Jornada](https://sudoers-ai.github.io/#/mapa/jornada_dados_nosql) e [como a Jornada funciona](https://sudoers-ai.github.io/#/como).

> Repositório-irmão do [`jornada_dados`](https://github.com/sudoers-ai/jornada_dados). Lá você constrói a
> trilha **relacional**: OLTP → CDC → Kafka → Spark → Delta Lake → DW.
> Aqui você constrói os **satélites**: os bancos que o mundo real coloca em
> volta desse núcleo, e que servem de **origem** para aquele pipeline.
> Depois, na [Parte 3 — Modelagem de Dados](https://github.com/sudoers-ai/jornada_dados_modelagem), você dá **forma** ao dado.

Bem-vindo à segunda parte do Mapa do Engenheiro de Dados. Se no primeiro
repositório o desafio era mover dado de um lado para o outro, aqui o desafio é
outro e mais difícil: **escolher onde o dado deve morar.**

---

## 🎯 O que você vai aprender aqui

Não é "como usar o MongoDB". É **por que existe um MongoDB**.

Cada um dos cinco bancos deste repositório resolve um problema que o
PostgreSQL do `jornada_dados` resolveria mal — e cada um deles é péssimo em
alguma coisa que o PostgreSQL faz muito bem. Ao final você vai conseguir
defender, numa reunião de arquitetura, por que colocou cada peça no lugar
onde colocou.

### Os cinco paradigmas e o papel de cada um

| Paradigma | Banco | O problema que ele resolve na Liga Sudoers |
|---|---|---|
| 📄 **Documento** | MongoDB | Produto de categoria diferente tem atributo diferente. Livro tem ISBN, eletrônico tem voltagem. Tabela não acomoda isso. |
| 🔑 **Chave-valor** | Redis | Decidir, em menos de 1 ms durante o checkout, se o cliente trocou de aparelho. Ir ao banco transacional é inviável. |
| 🕸️ **Grafo** | Neo4j | Cinco contas diferentes usando o mesmo celular. Nenhuma regra de linha pega isso; a ligação entre elas é que denuncia. |
| 🏛️ **Wide-column** | Cassandra | Clickstream: escrita massiva, contínua, sempre lida por chave e em ordem cronológica. |
| 📈 **Colunar** | ClickHouse | Somar bilhões de linhas em milissegundos para o dashboard. |

> **Atenção a uma confusão muito comum:** Cassandra e ClickHouse são chamados
> de "colunares", mas são coisas diferentes. Cassandra é *wide-column store*
> (agrupa **linhas** por partição, otimizado para escrita). ClickHouse é
> *colunar analítico* (agrupa **colunas** em disco, otimizado para agregação).
> Ter os dois lado a lado, com o mesmo dado, resolve essa dúvida de vez.

---

## 🔗 A ideia central: um universo, cinco bancos

Todos os bancos são populados pelo **mesmo gerador**, com a **mesma semente**.

Isso significa que `pessoa.id = 1` é a **mesma pessoa** no MongoDB, no Redis,
no Neo4j, no Cassandra, no ClickHouse — e também no PostgreSQL do
`jornada_dados`, quando você rodar a carga.

Sem isso, os bancos seriam cinco ilhas e nenhum exercício de cruzamento faria
sentido. Com isso, você consegue seguir a *mesma pessoa* atravessando toda a
arquitetura.

```
                    gerador/liga_sudoers_gen.py
                         (semente = 42)
                               │
      ┌──────────┬─────────────┼─────────────┬──────────┐
      ▼          ▼             ▼             ▼          ▼
  MongoDB     Redis         Neo4j       Cassandra   ClickHouse
 (documento) (chave-valor)  (grafo)   (wide-column)  (colunar)
      │          │             │             │          │
      └──────────┴──────┬──────┴─────────────┴──────────┘
                        │  integracao/
                        ▼
         ┌──────────────────────────────────┐
         │   repo jornada_dados             │
         │   Postgres OLTP → Debezium →     │
         │   Kafka → Spark → Delta → DW     │
         └──────────────────────────────────┘
```

---

## 🕵️ A história que amarra tudo: fraude

O `jornada_dados` detecta fraude com duas regras de linha:

* **Geolocalização** — compra fora de SP, MG ou RJ.
* **Troca de dispositivo** — o cliente mudou de aparelho.

Este repositório acrescenta a terceira, que **nenhuma regra de linha pega**:

* **Anel de fraude** — cinco contas, cinco CPFs, cinco nomes, todas comprando
  de dentro de SP, todas com "seu" celular de sempre. Cada pedido, isolado, é
  perfeitamente normal. O que denuncia o grupo é que o **aparelho físico é o
  mesmo**.

Achar isso em SQL exige *self-join* sobre *self-join*, e piora a cada salto.
Em Cypher é um desenho de uma linha. Esse contraste é o coração do repositório.

---

## 📺 Recursos complementares

O curso **NoSQL na Prática**, do canal da Sudoers, cobre os cinco bancos deste
repositório — MongoDB, Redis, Cassandra, Neo4j e HBase — do porquê do NoSQL à
modelagem de cada paradigma. São as aulas para assistir junto com o passo a passo.

**🎥 Curso NoSQL na Prática — [playlist completa](https://www.youtube.com/playlist?list=PLN9iC1ZkuDpk)**

- [Aula 01 – Por que o NoSQL surgiu: limites do banco relacional](https://www.youtube.com/watch?v=t1CZ05n-Zn0&list=PLN9iC1ZkuDpk)
- [Aula 03 – O que é NoSQL: características e quando cada modelo faz sentido](https://www.youtube.com/watch?v=TB8kvDoKSdE&list=PLN9iC1ZkuDpk)
- [Aula 04 – Os 4 tipos de bancos NoSQL: documento, colunar, chave-valor e grafo](https://www.youtube.com/watch?v=j-7PMgVh13k&list=PLN9iC1ZkuDpk)
- [Aula 05 – Panorama NoSQL: Redis, Cassandra, Mongo, Elastic, Neo4j, Influx e HBase](https://www.youtube.com/watch?v=pRGYzLE3xOw&list=PLN9iC1ZkuDpk)
- [Aula 06 – As regras de Codd e as propriedades ACID](https://www.youtube.com/watch?v=_l7NWDOyD5c&list=PLN9iC1ZkuDpk)
- [Aula 07 – ACID em sistemas distribuídos: isolamento, atomicidade e durabilidade](https://www.youtube.com/watch?v=Oq7yUnUoK3Y&list=PLN9iC1ZkuDpk)
- [Aula 09 – Conflitos de leitura e escrita: anomalias e isolamento](https://www.youtube.com/watch?v=xrigkTX3XoU&list=PLN9iC1ZkuDpk)
- [Aula 10 – MongoDB e a abordagem otimista de concorrência](https://www.youtube.com/watch?v=W9MIxhzRQSM&list=PLN9iC1ZkuDpk)
- [Aula 11 – Teorema CAP: consistência, disponibilidade e tolerância a partições](https://www.youtube.com/watch?v=6-USXehk-xk&list=PLN9iC1ZkuDpk)
- [Aula 12 – CAP na prática: AP, CP, CA e o PACELC](https://www.youtube.com/watch?v=tyFp53i6Fzw&list=PLN9iC1ZkuDpk)
- [Aula 13 – BASE: o modelo do Cassandra para consistência eventual](https://www.youtube.com/watch?v=KN8dAH8Me08&list=PLN9iC1ZkuDpk)
- [Aula 14 – MongoDB x JSON em banco relacional e casos de uso](https://www.youtube.com/watch?v=39YQ-Wkyuo4&list=PLN9iC1ZkuDpk)
- [Aula 15 – MongoDB: JSON, BSON e tipos de dados em bancos de documentos](https://www.youtube.com/watch?v=0W9cr8ClNmU&list=PLN9iC1ZkuDpk)
- [Aula 16 – CRUD no MongoDB: insert, find, update, delete e o campo _id](https://www.youtube.com/watch?v=m4eZTzHpdzQ&list=PLN9iC1ZkuDpk)
- [Aula 17 – Índices no MongoDB: single, composto, multikey, texto e TTL e o explain](https://www.youtube.com/watch?v=m80jeWNx6Ms&list=PLN9iC1ZkuDpk)
- [Aula 18 – Replicação e sharding: como escalar leitura e escrita (base do MongoDB)](https://www.youtube.com/watch?v=jRneTpNoCb0&list=PLN9iC1ZkuDpk)
- [Aula 21 – MongoDB: replica set, failover, read concern e réplica x backup](https://www.youtube.com/watch?v=mzPUaVFdDYs&list=PLN9iC1ZkuDpk)
- [Aula 22 – Sharding no MongoDB: mongos router, config servers, shards e shard key](https://www.youtube.com/watch?v=kvRi_g3vvfg&list=PLN9iC1ZkuDpk)
- [Aula 23 – Banco chave-valor: o que é, por que é rápido e para que serve](https://www.youtube.com/watch?v=1pZtTBtv4Q4&list=PLN9iC1ZkuDpk)
- [Aula 24 – Redis em memória: chave, referência e valor em swap (simulação)](https://www.youtube.com/watch?v=mLJ9kMQdZBM&list=PLN9iC1ZkuDpk)
- [Aula 25 – Chave-valor na prática: Redis, DynamoDB, CAP e consistência eventual](https://www.youtube.com/watch?v=p6kktjFBe48&list=PLN9iC1ZkuDpk)
- [Aula 26 – Chave-valor x relacional, casos de uso e estratégias de cache (TTL)](https://www.youtube.com/watch?v=VnRh3x--TZM&list=PLN9iC1ZkuDpk)
- [Aula 27 – Banco colunar na prática: linha x coluna em blocos de memória](https://www.youtube.com/watch?v=ITvrj2GUUS8&list=PLN9iC1ZkuDpk)
- [Aula 28 – Bancos colunares: leitura, compressão e casos de uso](https://www.youtube.com/watch?v=UcCsbtNRsLs&list=PLN9iC1ZkuDpk)
- [Aula 29 – HBase em produção: o caso das brocas da Petrobras (Oracle vs NoSQL)](https://www.youtube.com/watch?v=0LSuSk-l8JY&list=PLN9iC1ZkuDpk)
- [Aula 30 – Origem dos grafos: Euler, pontes de Königsberg e nós e arestas](https://www.youtube.com/watch?v=eBFInhqqXIM&list=PLN9iC1ZkuDpk)
- [Aula 31 – Banco de grafos: armazenamento em nós e arestas e a linguagem Cypher](https://www.youtube.com/watch?v=zNRsd2SRyKU&list=PLN9iC1ZkuDpk)
- [Aula 32 – Grafos x relacional: o dilema da conectividade e casos de uso](https://www.youtube.com/watch?v=Hr9iT3RNyLk&list=PLN9iC1ZkuDpk)
- [Aula 33 – Mentalidade de modelagem no NoSQL: query-driven design](https://www.youtube.com/watch?v=c5KaAPBTRoA&list=PLN9iC1ZkuDpk)
- [Aula 34 – Embedding x referencing em bancos de documentos (MongoDB)](https://www.youtube.com/watch?v=hZ-YpN28Crs&list=PLN9iC1ZkuDpk)
- [Aula 35 – Boas práticas de modelagem de coleções no MongoDB](https://www.youtube.com/watch?v=7LnzW4-PKNA&list=PLN9iC1ZkuDpk)
- [Aula 36 – Trade-offs da modelagem NoSQL: duplicação, governança e versão](https://www.youtube.com/watch?v=g1Mou63EnYA&list=PLN9iC1ZkuDpk)
- [Aula 37 – Quando usar e quando evitar NoSQL](https://www.youtube.com/watch?v=lpe2hfytu-4&list=PLN9iC1ZkuDpk)
- [Aula 38 – Relacional e NoSQL juntos: sessão, documentos, colunar e grafos](https://www.youtube.com/watch?v=KWl22jJN-5M&list=PLN9iC1ZkuDpk)

Os vídeos abaixo são de **fundamentos**: assista para entender o problema que
cada banco resolve antes de subir o primeiro container.

**Antes de começar: o dado e as garantias do banco relacional**
- [Jornada Engenheiro de Dados 04 - Tipos Estruturados de Dados](https://www.youtube.com/watch?v=NFVhP04wlUU&list=PLD3-a_5KsN3kAtHZeYwgKTC_Axn1Hl-Sk&index=5) — estruturado, semiestruturado e não estruturado: a base do modelo de documento (MongoDB)  
- [Jornada Engenheiro de Dados 05 - A importância da ACID](https://www.youtube.com/watch?v=3GlHqI0LP9w&list=PLD3-a_5KsN3kAtHZeYwgKTC_Axn1Hl-Sk&index=6) — o que o PostgreSQL garante e cada NoSQL troca por outra coisa (veja o [comparativo](./docs/comparativo.md))  

**Tempo real e analítico**
- [Aula 18 - Ferramentas para Realtime](https://www.youtube.com/watch?v=PHh2s2NsfoQ&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=36) — o cenário de tempo real em que o Redis e o Cassandra trabalham  
- [Aula 13 - Streaming](https://www.youtube.com/watch?v=gnHJrsGMIQc&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=39) — o fluxo que a [integração](./integracao/README.md) usa para levar o MongoDB ao Kafka  

**A ponte com o Data Lake**
- [Aula 17 - Data Lake vs DW vs Lake House](https://www.youtube.com/watch?v=fypYvwFgwNQ&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=35) — o cenário analítico do ClickHouse  
- [Aula 12 - Formatos de Arquivos (Hudi, Delta, Iceberg)](https://www.youtube.com/watch?v=uqm6x2mjJuA&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=33) — por que a exportação para o lake usa Parquet  

**📖 Artigos**

Para ler com calma, no Medium (opcional):

- [NoSQL na Era da Informação](https://medium.com/@aquino.vale/nosql-na-era-da-informa%C3%A7%C3%A3o-302c6ac9903f): os tipos de banco NoSQL

Deixe seu like e comentário nos vídeos do YouTube, isso ajuda e incentiva nosso trabalho.

---

## ✅ Pré-requisitos

* [ ] **Docker** e **Docker Compose v2** instalados
* [ ] ~6 GB de RAM livres para a stack completa (ou suba um profile por vez)
* [ ] ~6 GB de disco para as imagens
* [ ] `make` (opcional — todo comando tem o equivalente em `docker compose`)

> **Você não precisa instalar Python, nem driver nenhum.** Todos os scripts
> rodam dentro do container `seeder`, que já vem com os cinco drivers — é a
> imagem `liga-nosql` da família de ferramentas da Jornada, baixada pronta.

---

## Instalar

Você vai precisar do Docker aberto. Só isso.

1. `make instalar` — baixa as ferramentas prontas da Jornada (só na primeira
   vez; depois fica guardado no seu computador).
2. `make subir` — liga tudo e deixa o ambiente pronto com os dados da Liga.

Pronto. Comece pela primeira pasta da trilha.

Dica: se um dia aparecer "há versão nova", é porque a Jornada melhorou as
ferramentas. Enquanto você estiver no meio de um desafio, nada muda. Quando
quiser atualizar, feche os desafios abertos e rode `make atualizar`.

---

## ▶️ Começando em 5 minutos

### Antes de tudo: confira o terreno

<!-- rodar: shell -->
```bash
make verificar
```

Ele checa Docker, Compose v2, portas ocupadas e memória disponível — e diz,
em português, o que fazer se algo estiver errado. **Vale os 5 segundos:** a
maioria dos problemas de aula é porta ocupada ou memória baixa, e é bem mais
fácil corrigir antes do que depois.

### Opção A — a stack inteira

<!-- rodar: shell -->
```bash
make tudo
```

Isso roda a verificação, sobe os cinco bancos, espera todos ficarem
saudáveis e popula todos. Leva ~1 a 3 minutos (a primeira vez é mais
demorada, porque baixa ~4 GB de imagens).

> Você **não** precisa configurar nada antes. Sem arquivo `.env`, sem editar
> porta, sem instalar driver. Se precisar mudar alguma coisa, aí sim existe o
> `.env` — mas isso é opcional e vem depois.

### Opção B — uma aula por vez (recomendado em máquina modesta)

```bash
make aula a=grafo
```

Sobe **só** o profile daquele paradigma, popula, e imprime o roteiro da aula:
o que ler, quais consultas rodar, qual interface abrir, como conferir a etapa
e como derrubar no final. Rode `make aula` sem argumento para ver as cinco
opções.

Isso existe para turma com máquina modesta: em vez de subir 6 GB para usar um
banco só, o aluno sobe o do dia e derruba no fim.

### Opção C — na mão, com os profiles

É aqui que os **profiles** entram. Você sobe só o que vai usar na aula de hoje:

```bash
docker compose --profile documento  up -d   # MongoDB
docker compose --profile chavevalor up -d   # Redis
docker compose --profile grafo      up -d   # Neo4j
docker compose --profile widecolumn up -d   # Cassandra
docker compose --profile colunar    up -d   # ClickHouse
docker compose --profile viz        up -d   # painel Streamlit
docker compose --profile bi         up -d   # Metabase (use `make bi`: baixa o driver)
docker compose --profile tudo       up -d   # tudo junto
```

Depois popule o que subiu:

```bash
docker compose run --rm seeder python mongodb/seed_mongo.py
```

### Conferindo que deu certo

Dois comandos acompanham você pela trilha inteira. O primeiro responde
"onde eu estou?":

<!-- rodar: shell -->
```bash
make status
```

Depois da Opção A (`make tudo`), a resposta é esta:

```
  serviços  5 de 5 bancos no ar
   ● mongodb   ● redis   ● neo4j   ● cassandra   ● clickhouse   |   ● streamlit   ● metabase

  0 ambiente    leitura ✅ Docker   ✅ caixa de ferramentas   ✅ gerador (semente 42)
  1 gerador     leitura e experimentos: confira pelo roteiro (e por make conferir e=1)
  2 mongodb     conta   ✅ no ar   ✅ populado, igual ao gerador (9 conferências)
  3 redis       conta   ✅ no ar   ✅ populado, igual ao gerador (7 conferências)
  4 neo4j       conta   ✅ no ar   ✅ populado, igual ao gerador (6 conferências)
  5 cassandra   conta   ✅ no ar   ✅ populado, igual ao gerador (4 conferências)
  6 clickhouse  extra   ✅ no ar   ✅ populado, igual ao gerador (6 conferências)
  7 integração  extra   opcional: precisa do repositório jornada_dados no ar
  8 dataviz     extra   ✅ painel Streamlit no ar   ✅ Metabase no ar
  9 replica     conta   réplica e consistência: suba a réplica (make replica) e confira (make conferir e=9)
  contam para a disciplina: etapas 2 a 5 e 9.   extra (opcional, aprofunda o assunto): 6, 7 e 8.

  ➡️  No ar e prontas para estudar: etapas 2, 3, 4 e 5.
     Siga os roteiros na ordem da trilha: gerador/README.md (etapa 1, de leitura), depois mongodb/README.md, e assim por diante.
     O ambiente mostra que o banco está no ar e populado, e não até onde você leu:
     o roteiro é quem guia, e cada um termina com o make conferir e=N da etapa.
     Depois, a próxima a subir é a etapa 9 - Réplica e consistência (Redis): replica/README.md (make replica)
  O detalhe de uma etapa, item por item: make conferir e=2   (de 0 a 9)
```

Leia assim:

* **serviços** — bolinha verde é serviço no ar; ○ é serviço fora do ar. Com a
  Opção B (uma aula por vez) é normal ver só uma verde.
* **as linhas numeradas** são as etapas da trilha, na ordem da
  tabela da seção *Como este repositório está organizado*, mais abaixo. ✅ é o que já
  está pronto no ambiente (o banco no ar, populado e igual ao gerador) e ⬜ o
  que ainda falta.
* **a linha com ➡️** diz qual roteiro abrir.

O segundo comando confere **uma** etapa, item por item. A preparação do
ambiente é a etapa 0:

<!-- rodar: shell -->
```bash
make conferir e=0
```

```
Conferindo a etapa 0 - Ambiente (README.md)

  ✅ Docker e Docker Compose v2 respondendo
  ✅ caixa de ferramentas pronta: a imagem tem os drivers dos 5 bancos
  ✅ gerador responde: semente 42, 500 pessoas, 200 produtos, 5000 pedidos
  ✅ bancos no ar e saudáveis: mongodb, redis, neo4j, cassandra, clickhouse

✅ Etapa 0 conferida. Roteiro seguinte: gerador/README.md
```

E, com os cinco bancos no ar, o `make validar` compara todos de uma vez com o
gerador:

<!-- rodar: shell -->
```bash
make validar
```

Esperado na última linha: **32 passaram, 0 falharam**.

Os dois comandos novos estão explicados em
[Onde eu parei? Fiz certo?](#-onde-eu-parei-fiz-certo), mais abaixo.

### Se algo der errado

```bash
make consertar     # recria os containers SEM apagar seus dados
make diagnostico   # relatório completo para mandar ao instrutor
```

E consulte o [❓ FAQ de Aula](./docs/faq.md) — ele cobre porta ocupada,
memória insuficiente, Compose v1, Cassandra lento e o erro mais traiçoeiro
de todos (container que sobe "healthy" mas sem rede).

O `make validar` é o seu **guia de evidências**: ele regera o universo em
memória e confere cada contagem. Se algo divergir, ele diz exatamente o quê.

---

## 🚪 Endereços

| Serviço | Endereço | Credenciais |
|---|---|---|
| Mongo Express | http://localhost:8091 | `sudoers` / `sudoers` |
| Neo4j Browser | http://localhost:7474 | `neo4j` / `sudoers123` |
| ClickHouse Play | http://localhost:8123/play | `sudoers` / `sudoers` |
| Painel Streamlit | http://localhost:8501 | — |
| Metabase | http://localhost:3010 | você cria no 1º acesso |
| MongoDB | `127.0.0.1:27017` | `sudoers` / `sudoers` |
| Redis | `127.0.0.1:6380` | senha `sudoers` |
| Cassandra | `127.0.0.1:9042` | sem auth |

> As portas só aceitam conexão da **sua própria máquina**, porque os bancos usam senha de
> laboratório. Nos programas de banco (Compass, RedisInsight...), use `127.0.0.1`: em alguns
> computadores `localhost` aponta para outro endereço.

> As portas do Redis (6380) e do ClickHouse nativo (9010) foram trocadas de
> propósito: 6379 costuma estar ocupado por um Redis local, e a 9000 é do
> MinIO do `jornada_dados`. Tudo é configurável no arquivo `.env`.

---

## 🗂️ Como este repositório está organizado

Cada pasta é uma **parada da trilha** e tem o seu próprio README, com a teoria
e os comandos daquele paradigma. Siga na ordem:

| # | Pasta | O que você faz lá | Conta para a disciplina? |
|---|---|---|---|
| 1 | [`gerador/`](./gerador/README.md) | Entende a semente e o universo compartilhado | leitura/preparação |
| 2 | [`mongodb/`](./mongodb/README.md) | Documento: schema flexível, embedding, Change Streams | ✅ conta |
| 3 | [`redis/`](./redis/README.md) | Chave-valor: 8 estruturas, TTL, Streams | ✅ conta |
| 4 | [`neo4j/`](./neo4j/README.md) | Grafo: acha o anel de fraude | ✅ conta |
| 5 | [`cassandra/`](./cassandra/README.md) | Wide-column: modelagem por consulta | ✅ conta |
| 6 | [`clickhouse/`](./clickhouse/README.md) | Colunar: agregação e compressão | 🔹 extra (opcional) |
| 7 | [`integracao/`](./integracao/README.md) | Vira **origem** do `jornada_dados` | 🔹 extra (opcional) |
| 8 | [`viz/`](./viz/README.md) | Dataviz: o painel comparativo | 🔹 extra (opcional) |
| 9 | [`replica/`](./replica/README.md) | Réplica e consistência: réplica do Redis, `WAIT`, consistência eventual | ✅ conta |
| — | [`desafios/`](./desafios/desafios.md) | Desafios Júnior, Pleno e Sênior (depois da trilha) | — |

> **Contam para a disciplina as etapas 2 a 5 e a 9.** As etapas 6, 7 e 8 são
> **extras**: continuam na trilha, são **opcionais** e aprofundam o assunto —
> não é preciso fazê-las para concluir a disciplina.

Material de apoio:

* [📐 Guia de modelagem](./docs/modelagem.md) — como o mesmo dado vira cinco modelos
* [⚖️ Matriz de decisão](./docs/comparativo.md) — qual banco escolher e por quê
* [✅ Checklist do aluno](./docs/checklist.md) — para não se perder
* [🔎 Validação por evidências](./docs/validacao_evidencia.md) — como provar que funcionou
* [❓ FAQ de Aula](./docs/faq.md) — erros comuns e como resolver
* [👩‍💻 Perfis e responsabilidades](./docs/perfis.md) — quem faz o quê no time

---

## 🧭 Onde eu parei? Fiz certo?

Dois comandos acompanham você pela trilha inteira. Eles olham o **estado** do
ambiente (os containers e o que está gravado em cada banco), e não o que você
digitou. E só **leem**: nada é alterado, então pode rodar quantas vezes quiser.

```bash
make status          # onde eu parei?  os serviços e o resumo de cada etapa
make conferir e=3    # fiz certo?      uma etapa (aqui, a 3), item por item
```

(Sem `make`? São `bash scripts/status.sh` e `bash scripts/conferir.sh 3`.)

### `make status` — onde eu parei?

É o comando do começo de cada aula. Este é o de quem estuda **uma aula por
vez**: fez a do MongoDB ontem, derrubou no fim, e hoje subiu a do Redis
(`make aula a=chavevalor`):

```
  serviços  1 de 5 bancos no ar
   ○ mongodb   ● redis   ○ neo4j   ○ cassandra   ○ clickhouse   |   ○ streamlit   ○ metabase
   ● no ar   ○ fora do ar (é o normal para quem sobe uma aula por vez: make aula a=...)

  0 ambiente    leitura ✅ Docker   ✅ caixa de ferramentas   ✅ gerador (semente 42)
  1 gerador     leitura e experimentos: confira pelo roteiro (e por make conferir e=1)
  2 mongodb     conta   fora do ar agora; os dados estão guardados (para ver: make aula a=documento)
  3 redis       conta   ✅ no ar   ✅ populado, igual ao gerador (7 conferências)
  4 neo4j       conta   ⬜ ainda não subiu   (para subir só este banco: make aula a=grafo)
  5 cassandra   conta   ⬜ ainda não subiu   (para subir só este banco: make aula a=widecolumn)
  6 clickhouse  extra   ⬜ ainda não subiu   (para subir só este banco: make aula a=colunar)
  7 integração  extra   opcional: precisa do repositório jornada_dados no ar
  8 dataviz     extra   ⬜ painel Streamlit no ar   ⬜ Metabase no ar
  9 replica     conta   réplica e consistência: suba a réplica (make replica) e confira (make conferir e=9)
  contam para a disciplina: etapas 2 a 5 e 9.   extra (opcional, aprofunda o assunto): 6, 7 e 8.

  ➡️  No ar e pronta para estudar: etapa 3 - Redis, chave-valor: redis/README.md
     O ambiente mostra que o banco está no ar e populado, e não até onde você leu:
     o roteiro é quem guia, e cada um termina com o make conferir e=N da etapa.
     Depois, a próxima a subir é a etapa 4 - Neo4j, grafo: neo4j/README.md (make aula a=grafo)
  Não deu para olhar a etapa 2: o banco dela está fora do ar (os dados ficam guardados).
  Para conferir, suba o banco (make aula a=documento) e rode make conferir e=2.
  O detalhe de uma etapa, item por item: make conferir e=3   (de 0 a 9)
```

* ✅ **no ar** e ✅ **populado** dizem que o banco da etapa está de pé e com os
  mesmos dados do gerador. ⬜ é o que falta.
* **fora do ar agora; os dados estão guardados** não é erro: é o banco de uma
  aula que você já derrubou. Os dados ficam no volume do Docker até um
  `make limpar`.
* A linha com ➡️ diz qual roteiro abrir e qual é a próxima etapa a subir.

> **O que o `make status` não sabe.** O seed roda no começo da aula, então o
> ambiente fica "pronto" antes de você ler a primeira linha do roteiro. O
> `make status` mostra o que está pronto para estudar, e não até onde você
> leu. Quem marca o seu avanço é o roteiro, que termina com o
> `make conferir e=N` da etapa, e o [checklist](./docs/checklist.md).

### `make conferir e=N` — fiz certo?

É o comando do **fim** de cada etapa (o roteiro lembra você). Ele mostra um
item por linha:

| Símbolo | Quer dizer | O que fazer |
|---|---|---|
| ✅ | Está feito e está certo | Nada |
| ❌ | Falta fazer, ou ficou diferente do esperado | O texto entre parênteses diz qual seção do roteiro resolve. Corrija e confira de novo |
| ⚠️ | Um lembrete (um passo opcional, um experimento que ainda não foi feito) | Leia; não impede de seguir |

Por exemplo, quem sobe o Redis e esquece de popular vê:

```
Conferindo a etapa 3 - Redis, chave-valor (redis/README.md)

  ✅ Redis no ar e saudável
  ❌ o Redis está vazio: o seed ainda não rodou (seção Subindo: docker compose run --rm seeder python redis/seed_redis.py)
       Se o seed também falhar, o motivo aparece em: make logs s=redis

1 item a corrigir. O texto entre parênteses diz como resolver. Roteiro desta etapa: redis/README.md

make: *** [Makefile:111: conferir] Error 1
```

O ❌ diz o que falta (`o seed ainda não rodou`) e onde está a solução (seção
`Subindo` do roteiro, com o comando pronto para copiar).

> A última linha, `make: *** [...] Error 1`, aparece sempre que há um ❌. Não é
> um erro novo: é só o `make` avisando que a conferência não passou.

O que cada conferência olha:

| Comando | Roteiro | O que é conferido |
|---|---|---|
| `make conferir e=0` | este README | Docker, a caixa de ferramentas, o gerador e os bancos que estão no ar |
| `make conferir e=1` | [gerador](./gerador/README.md) | o universo da sua semente e os arquivos gerados em `saida/` |
| `make conferir e=2` | [mongodb](./mongodb/README.md) | MongoDB no ar, populado e igual ao gerador; replica set; o Change Stream; **a sua resposta** (seção Sua vez) |
| `make conferir e=3` | [redis](./redis/README.md) | Redis no ar, populado e igual ao gerador; **a sua resposta** (seção Sua vez) |
| `make conferir e=4` | [neo4j](./neo4j/README.md) | Neo4j no ar, populado, os 6 anéis achados por Cypher; **a sua resposta** (seção Sua vez) |
| `make conferir e=5` | [cassandra](./cassandra/README.md) | Cassandra no ar, populado, as duas tabelas de evento com a mesma contagem; **a sua resposta** (seção Sua vez) |
| `make conferir e=6` | [clickhouse](./clickhouse/README.md) | ClickHouse no ar, populado, a *materialized view* batendo com a fato; **a sua resposta** (seção Sua vez) |
| `make conferir e=7` | [integracao](./integracao/README.md) | **opcional**: os bancos ligados à rede do `jornada_dados` (Ponte 0) |
| `make conferir e=8` | [viz](./viz/README.md) | o painel no ar e executando sem exceção; o Metabase e o driver do ClickHouse |
| `make conferir e=9` | [replica](./replica/README.md) | a réplica do Redis sincronizada; o que o `WAIT` confirma; a sua conclusão |

"Igual ao gerador" quer dizer exatamente o que o `make validar` confere: o
`make conferir` usa as mesmas regras, separadas por banco. A diferença é que
ele olha **uma etapa** e diz **onde, no roteiro**, está a solução.

### Voltando para a aula seguinte

1. Na pasta do repositório, suba o que você vai usar: `make tudo` (a stack
   inteira) ou `make aula a=<paradigma>` (só o banco do dia). Os seus dados
   continuam onde você deixou.
2. Rode `make status` e leia a linha com ➡️.
3. Abra o roteiro que ela indica e continue de onde parou.
4. Ao terminar a etapa, rode o `make conferir e=N` dela.
5. Ao fim da aula, `make derruba` para os containers e **mantém** os dados.
   Quem usa uma aula por vez pode derrubar só o banco do dia (o comando
   aparece no fim do `make aula`).

---

## 🚨 Chamados do dia a dia

Depois da trilha, vem o trabalho de verdade: alguém da empresa abre um chamado, e o
problema aparece **no seu ambiente**. São 9 chamados em três níveis: 🟢 Júnior
(`j1` a `j3`), 🟡 Pleno (`p1` a `p3`) e 🔴 Sênior (`s1` a `s3`). Por enquanto,
estão prontos os do Júnior e os do Pleno, que pedem as etapas 2 a 4 feitas (MongoDB, Redis
e Neo4j no ar e populados), e os do Sênior, que pedem também a etapa 5 (Cassandra) e a caixa
de ferramentas (`make ferramentas`). No Pleno, o chamado conta só o sintoma: a causa, você
investiga. No Sênior, a correção é uma decisão sua, e a conferência pode levar alguns minutos:
a do `s2` derruba o Cassandra de propósito.

| Comando | O que faz |
|---|---|
| `make cenarios` | lista os chamados: abertos, resolvidos e as dicas vistas |
| `make cenario c=j1` | abre o chamado `j1`: cria o problema e mostra o pedido |
| `make dica c=j1` | a próxima dica (são 3: onde olhar, o que está errado, como resolver) |
| `make conferir c=j1` | resolveu? sem estragar o resto? |
| `make cenario c=0` | desfaz os chamados abertos (os seus arquivos ficam) |

Você resolve dentro dos bancos (`mongosh`, `redis-cli`, `cypher-shell`, `cqlsh`), e o que o chamado
precisa de você fica em `chamados/`. Recarregar os bancos (`make seed-…`) não resolve
chamado nenhum, e o `make conferir` percebe quando a correção estraga o resto.

> Quem é da Liga Sudoers (Os escolhidos) abre os chamados pela **Jornada**, na tela
> **Meu trabalho**. Lá o chamado tem relógio, cada dica mostra o preço antes de abrir e
> cada chamado resolvido vale tokens de conhecimento da Liga.

Para quem mantém o repositório: [como os chamados são feitos](./cenarios/README.md).

---

## 📐 Próximo passo — Parte 3, Modelagem de Dados

Aqui você escolhe onde o dado mora. Na Parte 3 você dá **forma** a ele.

👉 **[sudoers-ai/jornada_dados_modelagem](https://github.com/sudoers-ai/jornada_dados_modelagem)**

Lá você evolui o modelo transacional (3ª forma normal) e o dimensional (star schema) da Liga Sudoers até
responder a três demandas da diretoria: antifraude, logística e operações. É **autocontido**: sobe com Docker
e `make`, nas próprias portas, e não depende deste repositório.

---

## 🧹 Encerrando

```bash
make derruba    # para os containers, mantém os dados
make limpar     # para e APAGA os volumes (recomeça do zero)
```

---

# ➡️ Continue no [gerador/README.md](./gerador/README.md)
