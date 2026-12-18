# A busca de produtos ficou lenta

**De:** Fábio, do time do site

> Ontem o pessoal de banco fez uma faxina e apagou os índices que pareciam repetidos.
> Desde então a busca de produtos do site ficou lenta: em produção, com 2 milhões de
> produtos, a página de uma categoria passou de 50 ms para 4 s. Ninguém anotou que índice
> era. Deixei o profiler do MongoDB ligado por uns minutos, e ele guardou as buscas do site.
> Descubra do que a busca precisa e crie o índice. A cópia aqui tem só 200 produtos, então
> o relógio não vai mostrar nada: o que entrega o problema é o plano da consulta.

**Está resolvido quando:** a busca do site usa um índice do começo ao fim (não varre a coleção, não ordena na memória e não lê documento que não devolve), em qualquer categoria e faixa de preço; os resultados continuam os mesmos; e os índices que já existiam continuam lá.

## Como resolver

1. Ache as buscas do site no profiler do MongoDB.
2. Rode uma delas com `.explain("executionStats")` e leia o plano.
3. Crie o índice de que a busca precisa e leia o plano de novo.
4. Confira: `make conferir c=p1`

## Onde digitar

| Banco | Como entrar |
|---|---|
| MongoDB | `docker exec -it sudoers_mongo mongosh -u sudoers -p sudoers --authenticationDatabase admin liga_sudoers` |
| Redis | `docker exec -it sudoers_redis redis-cli -a sudoers` |
| Neo4j | `docker exec -it sudoers_neo4j cypher-shell -u neo4j -p sudoers123`, ou o navegador em http://localhost:7474 |
