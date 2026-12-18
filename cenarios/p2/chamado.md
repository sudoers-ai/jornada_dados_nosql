# A página do campeão de vendas não abre

**De:** Juliana, do Atendimento

> A página do produto mais vendido da loja não abre: o aplicativo fica rodando e desiste.
> E quem tenta deixar uma avaliação nele recebe um erro. O produto está em
> `chamados/p2.txt`. Os outros produtos abrem normalmente, e o time do site jura que não
> mexeu no código da página.

**Está resolvido quando:** a página abre numa leitura só, com as 20 avaliações mais recentes dentro do produto; todas as avaliações dele ficam na coleção `avaliacoes`, uma por documento, com o `id_produto`, sem perder nenhuma; a lista "ver mais" (as avaliações do produto, da mais nova para a mais antiga) usa um índice; a nota do produto (`avaliacao`) continua contando todas; e os outros produtos não mudam.

## Como resolver

1. Veja o produto: `cat chamados/p2.txt`
2. Descubra por que a página não abre (sem imprimir o produto inteiro no terminal).
3. Leve as avaliações para a coleção `avaliacoes` e deixe no produto só as 20 mais recentes.
4. Confira: `make conferir c=p2`

## Onde digitar

| Banco | Como entrar |
|---|---|
| MongoDB | `docker exec -it sudoers_mongo mongosh -u sudoers -p sudoers --authenticationDatabase admin liga_sudoers` |
| Redis | `docker exec -it sudoers_redis redis-cli -a sudoers` |
| Neo4j | `docker exec -it sudoers_neo4j cypher-shell -u neo4j -p sudoers123`, ou o navegador em http://localhost:7474 |
