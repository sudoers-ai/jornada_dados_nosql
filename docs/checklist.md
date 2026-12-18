# ✅ Checklist Imprimível (Aluno) — Jornada NoSQL

> ⬅️ [README principal](../README.md)
>
> Marque cada item **somente após validar a evidência** correspondente.
>
> Dois comandos ajudam a preencher esta lista: `make status` mostra onde você
> está na trilha, e `make conferir e=N` confere a etapa `N`, item por item.
> (A numeração das seções abaixo é a deste checklist; o `N` de cada etapa está
> escrito no item.)
>
> **Contam para a disciplina as etapas 2 a 5 e a 9.** As etapas 6, 7 e 8 são
> **extras**: continuam na trilha, são **opcionais** e aprofundam o assunto —
> não é preciso fazê-las para concluir a disciplina.

### 1) Preparação

* [ ] Rodei `make verificar` e ele terminou com "Tudo certo. Pode subir."
* [ ] Docker + Docker Compose v2 instalados (`docker compose version`)
* [ ] ~6 GB de RAM livres (ou vou subir um profile por vez)
* [ ] Portas livres: 27017, 8091, 6380, 7474, 7687, 9042, 8123, 9010, 8501
* [ ] `docker compose config --quiet` roda sem erro
* [ ] Imagem de ferramentas construída (`make ferramentas`)
* [ ] `make conferir e=0`: **Etapa 0 conferida**

### 2) Gerador — o universo compartilhado

* [ ] `make ajuda` lista os comandos
* [ ] `docker compose run --rm seeder python gerador/liga_sudoers_gen.py --resumo` funciona
* [ ] Entendi o que é a **semente** e por que ela precisa ser a mesma
* [ ] Entendi que **não preciso editar o `.env`** para seguir a trilha
* [ ] Provei o determinismo (gerei duas vezes e comparei)
* [ ] Sei a diferença entre `dispositivo` (modelo) e `device_id` (aparelho)
* [ ] `make conferir e=1`: **Etapa 1 conferida**

### 3) MongoDB — documento (etapa 2 — conta para a disciplina)

* [ ] `docker compose --profile documento up -d` sem erro
* [ ] `sudoers_mongo` está `healthy`
* [ ] `sudoers_mongo_rs_init` saiu com `Exited (0)` — **é o esperado**
* [ ] Seed rodou: 200 produtos, 500 pessoas, 5000 pedidos
* [ ] Mongo Express abre em http://localhost:8091
* [ ] Vi produtos de categorias diferentes com **chaves diferentes** em `atributos`
* [ ] Vi `IXSCAN` no `explain` do índice esparso
* [ ] O insert inválido foi **rejeitado** pelo `$jsonSchema` (código 121)
* [ ] Abri um Change Stream e vi o evento aparecer
* [ ] Respondi a pergunta da seção **Sua vez** e gravei o resultado na coleção `respostas`
* [ ] `make conferir e=2`: **Etapa 2 conferida**, sem ⚠️

### 4) Redis — chave-valor (etapa 3 — conta para a disciplina)

* [ ] `docker compose --profile chavevalor up -d` sem erro
* [ ] Seed rodou e `DBSIZE` > 3000
* [ ] `GET device:atual:1` devolve um `device_id`
* [ ] `SMEMBERS device:hist:1` mostra o histórico
* [ ] Vi o `PFCOUNT` e comparei o `MEMORY USAGE` do HyperLogLog
* [ ] Rodei um `GEOSEARCH` e recebi pedidos próximos
* [ ] `XLEN stream:fraude` bate com o total de fraudes
* [ ] Entendi por que **nunca** rodar `KEYS *`
* [ ] Respondi a pergunta da seção **Sua vez** e gravei em `resposta:etapa3`
* [ ] `make conferir e=3`: **Etapa 3 conferida**

### 5) Neo4j — grafo (etapa 4 — conta para a disciplina)

* [ ] `docker compose --profile grafo up -d` sem erro
* [ ] Seed reportou `aneis: 6` = `esperado: 6`
* [ ] Neo4j Browser abre em http://localhost:7474
* [ ] Rodei a consulta de anel e vi **6 dispositivos compartilhados**
* [ ] Vi os membros de um anel: CPFs e nomes diferentes, mesmo aparelho
* [ ] Rodei o `shortestPath` e li a rota salto a salto
* [ ] **Desenhei o anel na tela** do Browser
* [ ] Entendi por que `Dispositivo` é nó e não coluna
* [ ] Respondi a pergunta da seção **Sua vez** e gravei no nó `(:Resposta {etapa: 4})`
* [ ] `make conferir e=4`: **Etapa 4 conferida** (com `ANEIS detectados por Cypher: 6`)

### 6) Cassandra — wide-column (etapa 5 — conta para a disciplina)

* [ ] `docker compose --profile widecolumn up -d` (esperei ~60s até `healthy`)
* [ ] Seed rodou: `eventos_por_pessoa` e `eventos_por_dia` com a **mesma contagem**
* [ ] Consulta **com** partition key funcionou
* [ ] Consulta **sem** partition key foi **recusada** (`ALLOW FILTERING`)
* [ ] Rodei com `ALLOW FILTERING` e entendi por que não devo usar
* [ ] Comparei os tempos no `TRACING` (com e sem partition key)
* [ ] `INSERT` na tabela de `counter` foi recusado
* [ ] Entendi o que é **hot partition** e para que serve o `hora_bucket`
* [ ] Respondi a pergunta da seção **Sua vez** e gravei na tabela `respostas`
* [ ] `make conferir e=5`: **Etapa 5 conferida**

### 7) ClickHouse — colunar (etapa 6 — extra, opcional)

* [ ] `docker compose --profile colunar up -d` sem erro
* [ ] Seed rodou e reportou o fator de compressão
* [ ] http://localhost:8123/play abre
* [ ] Vi o `read_rows` de uma consulta com filtro por data (partition pruning)
* [ ] Comparei `LowCardinality` x `String` no tamanho em disco
* [ ] Confirmei que a `MATERIALIZED VIEW` bate com a tabela fato
* [ ] Sei explicar a diferença entre Cassandra e ClickHouse
* [ ] Respondi a pergunta da seção **Sua vez** e gravei na tabela `respostas`
* [ ] `make conferir e=6`: **Etapa 6 conferida**

### 8) Validação geral

* [ ] `make validar` → **32 passaram, 0 falharam**
* [ ] `make status` mostra **5 de 5 bancos no ar** e ✅ nas etapas 2 a 6
* [ ] Confirmei que `pessoa 1` é a **mesma** nos cinco bancos

### 9) Integração com o `jornada_dados` (etapa 7 — extra, opcional)

* [ ] O outro repositório está no ar
* [ ] `make lake-conectar` rodou e `docker exec debezium getent hosts mongodb` resolve
* [ ] `make lake-oltp` (sem flag) **recusou** escrever sobre dados existentes
* [ ] `make lake-oltp args=--limpar` carregou 5000 pedidos
* [ ] `pessoa id=1` no Postgres = `pessoa id=1` no gerador
* [ ] `make lake-export` gravou 8 objetos na zona `raw`
* [ ] Li um Parquet de volta (Spark ou o próprio script)
* [ ] Conector Debezium do Mongo `RUNNING` **e** tópicos criados
* [ ] Fiz um insert no Mongo e capturei o evento no Kafka
* [ ] `make conferir e=7`: **Etapa 7 conferida** (a Ponte 0, com o apelido certo)

### 10) Dataviz (etapa 8 — extra, opcional)

* [ ] Painel abre em http://localhost:8501
* [ ] As 7 abas carregam sem erro
* [ ] Vi o mapa dos pedidos com fraude destacada
* [ ] Na aba Comparativo, entendi **por que o Redis responde 10**
* [ ] `docker compose run --rm seeder python tests/teste_viz.py` → `exceptions: 0`
* [ ] `make conferir e=8`: **Etapa 8 conferida**

### Réplica e consistência (etapa 9 — conta para a disciplina)

* [ ] `make replica` subiu a réplica `sudoers_redis_replica`
* [ ] `INFO replication` na réplica mostra `master_link_status:up`
* [ ] Vi o `WAIT 1 300` devolver `1` com a réplica no ar
* [ ] Derrubei a réplica e vi o `WAIT 1 300` devolver `0` (a escrita no primário não se perdeu)
* [ ] Religuei a réplica e ela ressincronizou (o dado gravado durante a queda voltou)
* [ ] Gravei a conclusão em `resposta:etapa9`
* [ ] `make conferir e=9`: **Etapa 9 conferida**

### 11) Chamados do dia a dia

* [ ] `make cenarios` lista os chamados do Júnior, do Pleno e do Sênior
* [ ] `make conferir c=j1`: **Chamado j1 resolvido**
* [ ] `make conferir c=j2`: resolvido
* [ ] `make conferir c=j3`: resolvido
* [ ] `make conferir c=p1`: resolvido
* [ ] `make conferir c=p2`: resolvido
* [ ] `make conferir c=p3`: resolvido
* [ ] `make conferir c=s1`: resolvido
* [ ] `make conferir c=s2`: resolvido (a conferência derruba o Cassandra e espera ele voltar)
* [ ] `make conferir c=s3`: resolvido
