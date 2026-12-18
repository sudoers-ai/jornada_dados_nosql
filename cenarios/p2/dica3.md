**Dica 3: quase lá.** Três passos no mongosh, nesta ordem:

1. Copie o array para `avaliacoes`: uma agregação com `$match` no produto, `$unwind` em
   `reviews` e `$replaceRoot` com `$mergeObjects`, juntando o `id_produto` a cada avaliação,
   terminando em `$merge` (não use `$out`: ele substitui a coleção inteira).
2. Crie em `avaliacoes` o índice composto da lista "ver mais": primeiro o campo do filtro,
   depois a data, decrescente.
3. Corte o array do produto com `$push` usando `$each: []`, `$sort` pela data decrescente e
   `$slice: 20`.

Não recalcule `avaliacao`: ela já conta todas. Meça o tamanho de novo antes do `make conferir c=p2`.
