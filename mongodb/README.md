# 2️⃣ MongoDB — banco de **documentos**

> ⬅️ Anterior: [gerador/](../gerador/README.md) · [README principal](../README.md)

## Por que documento?

Olhe estes três produtos da Liga Sudoers:

```json
{ "categoria": "Eletronicos", "atributos": { "voltagem": "Bivolt", "garantia_meses": 3, "potencia_w": 800 } }
{ "categoria": "Livros",      "atributos": { "autor": "...", "paginas": 320, "isbn": "...", "editora": "..." } }
{ "categoria": "Pet",         "atributos": { "porte_animal": "medio", "peso_g": 500, "sabor": "salmao" } }
```

Nenhum campo de `atributos` se repete entre eles. Como você põe isso numa
tabela? Três saídas, todas ruins:

1. **Uma coluna por atributo de cada categoria** → tabela com 60 colunas, 58
   delas `NULL` em cada linha.
2. **Tabela EAV** (entidade-atributo-valor) → um `JOIN` por atributo, e
   qualquer consulta vira ilegível.
3. **Um blob JSON numa coluna** → você acabou de fazer um banco de documentos
   mal-feito dentro do relacional.

O MongoDB guarda cada produto com exatamente os campos que fazem sentido para
ele — e ainda consegue **indexar e consultar dentro** desses campos.

## As decisões de modelagem deste repositório

| Dado | Decisão | Motivo |
|---|---|---|
| `reviews` | **embutidas** no produto | a página do produto é uma leitura só, sem `JOIN` |
| `itens` | **embutidos** no pedido | o pedido é um agregado; ninguém lê "meio pedido" |
| `pessoas` | **referenciadas** por id | mudam sozinhas, em outro ritmo |
| `sessoes_checkout` | com **TTL de 7 dias** | dado de vida curta; some sozinho |

> **A regra prática:** embuta o que é lido junto e muda junto. Referencie o
> que tem ciclo de vida próprio. Se você precisa de `$lookup` toda hora, o
> modelo de documentos está errado.

<!-- videos:inicio -->
## 🎬 Vídeos desta etapa

- [NoSQL na Prática | Aula 14 – MongoDB x JSON em banco relacional e casos de uso](https://www.youtube.com/watch?v=39YQ-Wkyuo4)
- [NoSQL na Prática | Aula 15 – MongoDB: JSON, BSON e tipos de dados em bancos de documentos](https://www.youtube.com/watch?v=0W9cr8ClNmU)
- [NoSQL na Prática | Aula 16 – CRUD no MongoDB: insert, find, update, delete e o campo _id](https://www.youtube.com/watch?v=m4eZTzHpdzQ)
<!-- videos:fim -->

## Subindo

<!-- rodar: shell -->
```bash
docker compose --profile documento up -d
docker compose run --rm seeder python mongodb/seed_mongo.py
```

Isso sobe **dois** containers: o `mongodb` e o `mongo-express` (interface web
em http://localhost:8091, usuário `sudoers`, senha `sudoers`).

Você vai ver também um `sudoers_mongo_rs_init` que sobe e morre com
`Exited (0)`. **Isso é o esperado**: ele existe só para iniciar o replica set.

### Por que replica set num banco de um nó só?

Porque **Change Stream** — o CDC nativo do MongoDB — só funciona com replica
set. E como este container tem autenticação ligada, o MongoDB exige um
`keyFile`. O script `entrypoint-rs.sh` gera esse keyfile no primeiro boot.

Sem isso você veria este erro, que é comum e confuso:

```
BadValue: security.keyFile is required when authorization is enabled with replica sets
```

## Explorando

<!-- teste: make q-mongo -->
```bash
# roda o roteiro completo de consultas comentadas
make q-mongo

# ou entre no shell e explore
docker exec -it sudoers_mongo mongosh -u sudoers -p sudoers \
  --authenticationDatabase admin liga_sudoers
```

O arquivo [`consultas.js`](./consultas.js) tem 11 consultas guiadas. Os
destaques:

**Consulta 3 — o índice esparso está sendo usado?**

```javascript
db.produtos.find({ "atributos.voltagem": "220V" }).explain("executionStats")
```

Procure por `IXSCAN` (usou índice) ou `COLLSCAN` (varreu tudo). Um índice
**esparso** só indexa os documentos que *têm* aquele campo — perfeito para
atributos que só existem em algumas categorias.

**Consulta 8 — dá para achar o anel de fraude aqui?**

Dá. Mas repare no esforço: é preciso agrupar todos os pedidos, montar um
conjunto de pessoas por dispositivo e filtrar. E isso é só o **primeiro
salto**. Perguntar "e quem mais se conecta a essas pessoas?" vira um pesadelo.

Guarde essa dor. No Neo4j isso é uma linha.

**Consulta 10 — "NoSQL não tem schema" é mito**

```javascript
db.pedidos.insertOne({ _id: 999999, id_pessoa: 1 })   // faltam campos obrigatórios
// MongoServerError: Document failed validation (code 121)
```

A coleção `pedidos` tem um validador `$jsonSchema`. Você **escolhe** onde
colocar o schema: no banco, na aplicação, ou em lugar nenhum. NoSQL te dá a
escolha — não te tira o schema.

## Change Streams: o CDC nativo

Abra **dois terminais** na pasta do repositório. No primeiro, deixe o banco
"escutando"; no segundo, provoque uma mudança:

<!-- teste: docker exec sudoers_mongo mongosh --quiet -u sudoers -p sudoers --authenticationDatabase admin liga_sudoers --eval 'db.pedidos.updateOne({_id: 1}, {$set: {valor_total: 99999.99}})' -->
```bash
# terminal 1 — fica escutando
docker exec -it sudoers_mongo mongosh --quiet -u sudoers -p sudoers \
  --authenticationDatabase admin liga_sudoers \
  --eval 'db.pedidos.watch().forEach(e => printjson({op: e.operationType, id: e.documentKey._id}))'

# terminal 2 — provoca uma mudança
docker exec -it sudoers_mongo mongosh --quiet -u sudoers -p sudoers \
  --authenticationDatabase admin liga_sudoers \
  --eval 'db.pedidos.updateOne({_id: 1}, {$set: {valor_total: 99999.99}})'
```

O terminal 1 imprime o evento na hora. É exatamente disso que o Debezium se
alimenta — veja em [`integracao/`](../integracao/README.md). Para sair do
terminal 1, aperte `Ctrl+C`.

> O valor tem casas decimais de propósito (`99999.99`). O validador da coleção
> exige que `valor_total` seja um número decimal (`double`): um `99999`
> "redondo" seria gravado como inteiro e recusado com
> `Document failed validation`. É a consulta 10, de novo, trabalhando.

## Sua vez: grave a sua resposta

As conferências acima olham só se o banco está **populado** — e o `make tudo`
já cuida disso sozinho. Esta etapa só passa de verdade quando **você** responde
uma pergunta e grava o resultado. O `make conferir e=2` recalcula a resposta
certa na hora, a partir dos dados carregados, e compara com a sua.

**Pergunta:** quantos produtos têm `atributos.voltagem = "Bivolt"`?

A Consulta 2 acima mostra o caminho (`countDocuments` dentro de `atributos`,
usando o índice esparso): troque `"220V"` por `"Bivolt"`. Depois grave o número
numa coleção sua, a `respostas` — troque `<SEU_NUMERO>` pelo valor que achou:

```bash
docker exec -it sudoers_mongo mongosh --quiet -u sudoers -p sudoers \
  --authenticationDatabase admin liga_sudoers \
  --eval 'db.respostas.replaceOne({_id:"etapa2"}, {_id:"etapa2", valor: <SEU_NUMERO>}, {upsert:true})'
```

Por que numa coleção à parte? Porque o seed só apaga e recria `produtos`,
`pessoas`, `pedidos` e `sessoes_checkout`. A sua `respostas` fica de fora: a
resposta que você gravar sobrevive a um novo seed.

Se a resposta estiver errada, o `make conferir e=2` **não mostra o número
certo** (seria entregar o gabarito): ele só diz que não conferiu, para você
revisar a consulta e gravar de novo.

## ✔️ Confira a etapa 2

No terminal, na pasta do repositório (fora do shell do banco):

<!-- rodar: shell -->
```bash
make conferir e=2
```

```
Conferindo a etapa 2 - MongoDB, documento (mongodb/README.md)

  ✅ MongoDB no ar e saudável
  Comparando com o gerador (as mesmas conferências do make validar):
  ✅ produtos: 200
  ✅ pessoas: 500
  ✅ pedidos: 5000
  ✅ pedidos fraudulentos: 235
  ✅ fraude: dispositivo_compartilhado: 112
  ✅ fraude: geolocalizacao: 46
  ✅ fraude: troca_dispositivo: 77
  ✅ nome da pessoa 1: Thomas Camargo
  ✅ indice TTL em sessoes_checkout: sim
  ✅ replica set iniciado (o nó é PRIMARY): é o que permite o Change Stream
  ✅ Change Stream exercitado: o pedido 1 está com o valor_total que o roteiro manda gravar (99999.99)
  A sua vez (seção «Sua vez: grave a sua resposta» do roteiro):
  ✅ produtos com voltagem Bivolt: a sua resposta (o número que você achou) confere

✅ Etapa 2 conferida. Roteiro seguinte: redis/README.md
```

O que cada linha quer dizer:

* **no ar e saudável** — o container do MongoDB passou no *healthcheck*;
* **as nove linhas seguintes** são as conferências do `make validar` para o
  MongoDB: as contagens e as fraudes batem com o gerador, a pessoa 1 é a
  mesma dos outros bancos e o índice TTL existe;
* **replica set iniciado** — o nó é `PRIMARY`, pré-requisito do Change Stream;
* **Change Stream exercitado** — o pedido 1 está com o valor que você gravou
  no terminal 2. Se ainda não fez o experimento, a linha vem como ⚠️ (um
  lembrete, não um erro).

Saiu algum ❌? Ele diz, entre parênteses, qual trecho deste roteiro resolve.
Corrija e rode o comando de novo: ele só **lê** o ambiente, então pode ser
repetido quantas vezes você quiser.

> **Confira antes dos exercícios.** Alguns exercícios abaixo gravam dados
> (um documento a mais, uma chave nova). Depois deles a conferência passa a
> apontar a diferença para o gerador, e isso é esperado: rodar o seed de novo
> devolve o banco ao estado original.

## Exercícios rápidos

1. Crie um índice em `atributos.paginas` e compare o `explain` antes e depois.
2. Descubra qual categoria tem a melhor nota média (dica: `$group` + `$avg`).
3. Insira um produto de uma categoria nova, com atributos que não existem em
   nenhum outro. Confirme que o banco aceita sem reclamar. Depois pense: isso
   é uma vantagem ou um risco?

---

# ➡️ Continue no [redis/README.md](../redis/README.md)
