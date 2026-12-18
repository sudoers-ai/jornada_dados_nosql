**Dica 3: quase lá.** É um índice composto, e a ordem dos campos é tudo. A regra é a ESR:
primeiro os campos de **igualdade** (Equality), depois o da **ordenação** (Sort, com a mesma direção
da busca) e por último o da **faixa** (Range). Se a faixa vier antes da ordenação, o `SORT` volta.
Se faltar um campo do filtro, o MongoDB lê documentos que vai jogar fora. Crie com
`db.produtos.createIndex({...}, {name: "ix_busca"})`, rode o `explain` de novo e só confira quando
não houver `SORT` nem `COLLSCAN` e `totalDocsExamined` for igual a `nReturned`.
