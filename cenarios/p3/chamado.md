# Quem comprou isto também comprou o quê?

**De:** Renata, do time de Produto

> O bloco "Quem comprou isto também comprou", na página do produto, está estranho. No
> produto do chamado, ele recomenda o próprio produto, e a ordem não bate com o que os
> clientes compram de fato. A consulta que o site roda está em `chamados/p3.cypher`: foi
> escrita por um colega que já saiu, e o site passa o id do produto em `$produto`.
> Conserte a consulta. O produto do chamado está no começo do arquivo.

**A regra da recomendação:** entre os clientes que compraram o produto, os 5 outros produtos que mais clientes compraram. Cada cliente conta uma vez. Vale qualquer pedido do cliente, inclusive o mesmo pedido em que ele comprou o produto. Pedido marcado como fraude não conta. O próprio produto não entra. No empate, vem primeiro o de menor id.

**Está resolvido quando:** a consulta de `chamados/p3.cypher` (uma só, com o id do produto recomendado na primeira coluna, um por linha) devolve a recomendação certa para o produto do chamado e para outros produtos que a conferência escolhe, e o grafo continua o mesmo.

## Como resolver

1. Veja o produto e a consulta: `cat chamados/p3.cypher`
2. Rode a consulta para o produto do chamado e confira o resultado à mão.
3. Conserte a consulta no arquivo.
4. Confira: `make conferir c=p3`

Para rodar a consulta do arquivo (troque 42 pelo id do produto):
`docker exec -i sudoers_neo4j cypher-shell -u neo4j -p sudoers123 --param 'produto => 42' < chamados/p3.cypher`

## Onde digitar

| Banco | Como entrar |
|---|---|
| MongoDB | `docker exec -it sudoers_mongo mongosh -u sudoers -p sudoers --authenticationDatabase admin liga_sudoers` |
| Redis | `docker exec -it sudoers_redis redis-cli -a sudoers` |
| Neo4j | `docker exec -it sudoers_neo4j cypher-shell -u neo4j -p sudoers123`, ou o navegador em http://localhost:7474 |
