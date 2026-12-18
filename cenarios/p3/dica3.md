**Dica 3: quase lá.** Quebre o padrão em dois `MATCH`, ligados por um `WITH`. No primeiro,
os clientes que compraram o produto em pedido que não é fraude (`WITH DISTINCT`). No segundo, o
que esses clientes compraram em pedidos que não são fraude, tirando o próprio produto. Conte com
`count(DISTINCT ...)`, ordene pela contagem (decrescente) e pelo id (crescente) e corte em 5.
Antes do `make conferir c=p3`, rode a consulta para dois ou três ids diferentes.
