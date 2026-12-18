**Dica 3: quase lá.** Um laço em `db.pedidos.find({}, {...})` que acumula, em dicionários, as
unidades por produto, as unidades por categoria e produto, e os pedidos e o faturamento por dia
(`p["dt_venda"].strftime("%Y-%m-%d")`). Depois, chave por chave, compare com `r.zscore(...)` ou
`r.get(...)` e corrija com `r.zadd(...)` ou `r.set(...)`. O faturamento pode diferir na última
casa decimal: compare com tolerância de 1 centavo. Imprima o que corrigiu: na segunda vez, a lista
vem vazia.
