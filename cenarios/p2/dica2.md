**Dica 2: onde está.** `bsonsize(db.produtos.findOne({_id: 123}))` dá o tamanho do
documento, e `$size` numa agregação conta o array `reviews`. São dezenas de milhares de
avaliações dentro de um documento só, encostado no teto de 16 MB do MongoDB: por isso a página
não abre e a avaliação nova é recusada. É o array que cresce sem limite (`docs/modelagem.md` e o
desafio 2). A saída é o padrão subconjunto: todas as avaliações numa coleção à parte, e no
produto só as que a página mostra.
