# Tem carrinho abandonado há meses

**De:** Mariana, da Plataforma de Dados

> O Redis não para de crescer. Achei carrinhos de clientes que não voltam há meses.
> Carrinho sempre sumiu sozinho depois de **1 hora** sem uso, mas a versão nova do site
> está criando carrinho que nunca some. Dê um jeito nos que já estão lá. E não apague
> nada: um cliente pode voltar agora e o carrinho dele precisa estar lá.

**Está resolvido quando:** nenhum carrinho fica sem prazo, nenhum prazo passa de 1 hora e todos os carrinhos continuam lá, com os mesmos produtos.

## Como resolver

1. Entre no redis-cli e veja o prazo de alguns carrinhos.
2. Dê prazo aos que estão sem.
3. Confira: `make conferir c=j2` (antes de passar 1 hora, senão eles expiram)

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
