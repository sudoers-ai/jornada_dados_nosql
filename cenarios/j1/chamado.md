# O site mostra o aparelho antigo da cliente

**De:** Carla, do Atendimento

> Uma cliente trocou de celular e já comprou com o aparelho novo. Só que a regra
> antifraude, que lê o Redis, ainda acha que o aparelho dela é o antigo, e vai barrar a
> próxima compra. O id dela está em `chamados/j1.txt`. O último pedido dela, no
> MongoDB, está certo. Arrume o Redis.

**Está resolvido quando:** `device:atual:<id>` é o aparelho do último pedido da cliente, o histórico de aparelhos dela continua completo e as chaves das outras pessoas não mudam.

## Como resolver

1. Veja o id da cliente: `cat chamados/j1.txt`
2. Ache o aparelho do último pedido dela no MongoDB.
3. Veja o que o Redis diz e corrija.
4. Confira: `make conferir c=j1`

## Onde digitar

| Banco | Como entrar |
|---|---|
| MongoDB | `docker exec -it sudoers_mongo mongosh -u sudoers -p sudoers --authenticationDatabase admin liga_sudoers` |
| Redis | `docker exec -it sudoers_redis redis-cli -a sudoers` |
| Neo4j | `docker exec -it sudoers_neo4j cypher-shell -u neo4j -p sudoers123`, ou o navegador em http://localhost:7474 |

<!-- videos:inicio -->
## 💡 Dica de apoio (grátis)

Esta dica é grátis: o material explica o conceito por trás do chamado, não a resposta.

- [NoSQL na Prática | Aula 26 – Chave-valor x relacional, casos de uso e estratégias de cache (TTL)](https://www.youtube.com/watch?v=VnRh3x--TZM)
<!-- videos:fim -->
