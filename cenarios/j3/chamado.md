# Quem mais usa este aparelho?

**De:** Marta, da Prevenção a Fraude

> Um pedido de hoje veio de um aparelho que já apareceu em outras contas. O id do
> aparelho está no topo de `chamados/j3.txt`. Preciso da lista de **todas** as contas
> que já fizeram pedido com ele, para revisar uma a uma. Escreva os ids nesse arquivo,
> um por linha.

**Está resolvido quando:** a lista tem todas as contas que fizeram pedido com o aparelho, e nenhuma outra.

## Como resolver

1. Veja o aparelho: `cat chamados/j3.txt`
2. Pergunte ao Neo4j quem fez pedido com ele.
3. Escreva os ids em `chamados/j3.txt`, um por linha, e salve.
4. Confira: `make conferir c=j3`

## Onde digitar

| Banco | Como entrar |
|---|---|
| MongoDB | `docker exec -it sudoers_mongo mongosh -u sudoers -p sudoers --authenticationDatabase admin liga_sudoers` |
| Redis | `docker exec -it sudoers_redis redis-cli -a sudoers` |
| Neo4j | `docker exec -it sudoers_neo4j cypher-shell -u neo4j -p sudoers123`, ou o navegador em http://localhost:7474 |

<!-- videos:inicio -->
## 💡 Dica de apoio (grátis)

Esta dica é grátis: o material explica o conceito por trás do chamado, não a resposta.

- [NoSQL na Prática | Aula 31 – Banco de grafos: armazenamento em nós e arestas e a linguagem Cypher](https://www.youtube.com/watch?v=zNRsd2SRyKU)
<!-- videos:fim -->
