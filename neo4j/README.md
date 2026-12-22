# 4️⃣ Neo4j — banco de **grafos**

> ⬅️ Anterior: [redis/](../redis/README.md) · [README principal](../README.md)

> **Esta é a parada mais importante do repositório.** É aqui que fica claro
> que existe uma classe de pergunta que os outros bancos simplesmente não
> respondem bem.

## O problema

O `jornada_dados` pega fraude com regras de linha: *"este pedido saiu de fora
de SP/MG/RJ"*, *"esta pessoa trocou de celular"*. Regras que olham **um
registro por vez**.

Agora considere o seguinte cenário:

> Cinco contas. Cinco CPFs válidos e diferentes. Cinco nomes diferentes.
> Todas comprando de dentro de São Paulo. Todas usando "o seu" celular de
> sempre. Cada pedido, isolado, é **perfeitamente normal**.
>
> O que elas têm em comum: é o **mesmo aparelho físico** e o **mesmo
> telefone**.

Nenhuma regra de linha pega isso, porque a informação não está **numa** linha
— está na **ligação entre** as linhas.

## A modelagem que torna isso visível

A decisão inteira está em uma frase: **`Dispositivo`, `Telefone` e `Local`
viram NÓS, não colunas.**

Como nó, eles podem ser *compartilhados* — e o compartilhamento é exatamente
o que queremos enxergar.

```
(:Pessoa)-[:FEZ]->(:Pedido)-[:CONTEM]->(:Produto)-[:PERTENCE_A]->(:Categoria)
                      │
                      ├──[:USOU]────────►(:Dispositivo)
                      ├──[:VIA_TELEFONE]►(:Telefone)
                      └──[:ORIGINADO_EM]►(:Local)

(:Pessoa)-[:DISPOSITIVO_PADRAO]->(:Dispositivo)
(:Pessoa)-[:TEM_TELEFONE]------->(:Telefone)
```

<!-- videos:inicio -->
## 🎬 Vídeos desta etapa

- [NoSQL na Prática | Aula 30 – Origem dos grafos: Euler, pontes de Königsberg e nós e arestas](https://www.youtube.com/watch?v=eBFInhqqXIM)
- [NoSQL na Prática | Aula 31 – Banco de grafos: armazenamento em nós e arestas e a linguagem Cypher](https://www.youtube.com/watch?v=zNRsd2SRyKU)
- [NoSQL na Prática | Aula 32 – Grafos x relacional: o dilema da conectividade e casos de uso](https://www.youtube.com/watch?v=Hr9iT3RNyLk)
<!-- videos:fim -->

## Subindo

<!-- rodar: shell -->
```bash
docker compose --profile grafo up -d
docker compose run --rm seeder python neo4j/seed_neo4j.py
```

O seed já confere sozinho se achou os 6 anéis que o gerador plantou:

```
  dispositivos compartilhados (aneis): 6
  esperado pelo gerador .............. 6
```

## A consulta que justifica o banco existir

```cypher
MATCH (d:Dispositivo)<-[:USOU]-(:Pedido)<-[:FEZ]-(p:Pessoa)
WITH d, collect(DISTINCT p.id) AS pessoas, count(DISTINCT p) AS qtd
WHERE qtd > 1
RETURN d.device_id, d.modelo, qtd, pessoas ORDER BY qtd DESC;
```

Leia o `MATCH` como um **desenho**: *uma Pessoa fez um Pedido que USOU um
Dispositivo… que foi usado por Pedido de OUTRA Pessoa.*

Resultado:

```
"d-32df8d45", "Motorola Edge 40", 5, [1, 45, 81, 123, 336]
"d-855b6c5b", "iPad Air",         5, [19, 87, 185, 315, 346]
...
```

Agora veja quem são:

```
dispositivo   | nome                   | cpf              | uf
d-32df8d45    | Davi Miguel Teixeira   | 701.829.453-32   | RJ
d-32df8d45    | Dra. Alexia Porto      | 604.782.135-90   | SP
d-32df8d45    | Ravi Rocha             | 064.891.537-93   | MG
d-32df8d45    | Thomas Camargo         | 934.058.627-10   | SP
d-32df8d45    | Srta. Luana Viana      | 952.078.364-47   | SP
```

CPFs diferentes. Nomes diferentes. UFs todas válidas. Nenhuma linha, sozinha,
levanta suspeita.

## O caminho mais curto: a consulta impossível em SQL

Escolha duas das pessoas do quadro acima e pergunte como elas se ligam:

```cypher
MATCH (a:Pessoa {nome: "Thomas Camargo"}), (b:Pessoa {nome: "Srta. Luana Viana"})
MATCH caminho = shortestPath((a)-[:FEZ|USOU|VIA_TELEFONE*..6]-(b))
RETURN length(caminho), [n IN nodes(caminho) | labels(n)[0] + ": " + coalesce(n.nome, n.device_id, n.numero, toString(n.id))];
```

```
4 saltos:
  Pessoa: Thomas Camargo
    → Pedido: 3558
      → Dispositivo: d-32df8d45
        → Pedido: 902
          → Pessoa: Srta. Luana Viana
```

(Os pedidos do meio podem ser outros: há mais de um caminho com 4 saltos.)

Em SQL isso seria **seis self-joins encadeados**, um por salto possível — e
você precisaria saber *antes* quantos saltos procurar. Aqui você diz `*..6` e
o banco encontra.

> Repare no `[:FEZ|USOU|VIA_TELEFONE*..6]`: filtramos os **tipos** de aresta
> de propósito. Sem isso, o caminho mais curto poderia passar por um produto
> que as duas compraram por coincidência — verdade, mas não é o que estamos
> investigando.

## Veja o grafo desenhado

Abra **http://localhost:7474** (usuário `neo4j`, senha `sudoers123`) e cole:

```cypher
MATCH (d:Dispositivo)<-[:USOU]-(:Pedido)<-[:FEZ]-(p:Pessoa)
WITH d, count(DISTINCT p) AS qtd WHERE qtd > 1
WITH d LIMIT 1
MATCH caminho = (d)<-[:USOU]-(:Pedido)<-[:FEZ]-(:Pessoa)
RETURN caminho
```

É o "aha" da aula: a estrela de contas em volta de um único aparelho, na tela.

## O grafo também devolve valor para o outro repositório

A consulta 6 do [`consultas.cypher`](./consultas.cypher) calcula um
**score de risco** por pessoa, combinando três sinais que só o grafo conhece:

* proporção de pedidos fraudulentos,
* quantos aparelhos distintos a pessoa usou,
* **quantas outras contas se conectam a ela** por aparelho compartilhado.

Esse score é exportado para o Data Lake e volta para a camada gold do
`jornada_dados`. O ciclo fecha: o lake alimenta o grafo, o grafo devolve
inteligência ao lake.

## Rodando tudo

<!-- teste: make q-neo4j -->
```bash
make q-neo4j

# ou interativo
docker exec -it sudoers_neo4j cypher-shell -u neo4j -p sudoers123
```

## Sua vez: grave a sua resposta

As conferências acima olham só se o banco está **populado** — e o `make tudo`
já cuida disso sozinho. Esta etapa só passa de verdade quando **você** responde
uma pergunta e grava o resultado. O `make conferir e=4` recalcula a resposta
certa na hora, a partir dos dados carregados, e compara com a sua.

**Pergunta:** quantas **pessoas** estão ligadas a um dispositivo compartilhado
(ou seja, aparecem num anel)? A consulta de anel acima acha os **dispositivos**;
agora conte as pessoas que caem neles.

Parta da consulta que justifica o banco existir (a do `MATCH` com
`[:USOU]`/`[:FEZ]`), dê mais um salto até as pessoas e conte-as com
`count(DISTINCT ...)`. Grave o número num nó seu, o `(:Resposta {etapa: 4})` —
troque `<SEU_NUMERO>` pelo valor que achou:

```bash
docker exec -it sudoers_neo4j cypher-shell -u neo4j -p sudoers123 \
  "MERGE (r:Resposta {etapa: 4}) SET r.valor = <SEU_NUMERO>"
```

O seed começa com `MATCH (n) DETACH DELETE n`, que apaga o grafo inteiro. Se
você rodar o seed de novo, grave a sua resposta outra vez.

Se a resposta estiver errada, o `make conferir e=4` **não mostra o número
certo** (seria entregar o gabarito): ele só diz que não conferiu, para você
revisar a consulta e gravar de novo.

## ✔️ Confira a etapa 4

No terminal, na pasta do repositório (fora do shell do banco):

<!-- rodar: shell -->
```bash
make conferir e=4
```

```
Conferindo a etapa 4 - Neo4j, grafo (neo4j/README.md)

  ✅ Neo4j no ar e saudável
  Comparando com o gerador (as mesmas conferências do make validar):
  ✅ nos (:Pessoa): 500
  ✅ nos (:Produto): 200
  ✅ nos (:Pedido): 5000
  ✅ arestas [:CONTEM]: 14976
  ✅ pedidos marcados como fraude: 235
  ✅ ANEIS detectados por Cypher: 6
  A sua vez (seção «Sua vez: grave a sua resposta» do roteiro):
  ✅ pessoas ligadas a um dispositivo compartilhado: a sua resposta (o número que você achou) confere

✅ Etapa 4 conferida. Roteiro seguinte: cassandra/README.md
```

As seis linhas depois da primeira são as conferências do `make validar` para o
Neo4j: os nós e as arestas batem com o gerador, e a última é a mais
importante do repositório. **`ANEIS detectados por Cypher: 6`** quer dizer
que a consulta de anel, rodada agora no seu banco, achou exatamente os seis
aparelhos compartilhados que o gerador plantou.

Desenhar o anel no Neo4j Browser é com você: essa prova está na tela.

Saiu algum ❌? Ele diz, entre parênteses, qual trecho deste roteiro resolve.
Corrija e rode o comando de novo: ele só **lê** o ambiente, então pode ser
repetido quantas vezes você quiser.

> **Confira antes dos exercícios.** Alguns exercícios abaixo gravam dados
> (um documento a mais, uma chave nova). Depois deles a conferência passa a
> apontar a diferença para o gerador, e isso é esperado: rodar o seed de novo
> devolve o banco ao estado original.


## Exercícios rápidos

1. Ache os telefones compartilhados por mais de uma conta. Eles são os mesmos
   anéis dos dispositivos? Por quê?
2. Escreva a consulta "produtos comprados junto com o produto 42". Note que é
   **o mesmo padrão** da detecção de fraude: dois nós ligados por um terceiro.
   Fraude e recomendação são o mesmo problema de grafo.
3. Tente escrever, em SQL, a consulta de anel de fraude contra o Postgres do
   `jornada_dados`. Cronometre quanto tempo você leva só para escrever.

---

# ➡️ Continue no [cassandra/README.md](../cassandra/README.md)
