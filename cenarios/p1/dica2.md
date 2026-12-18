**Dica 2: onde está.** O profiler grava em `db.system.profile`. As buscas do site têm o
comentário `site: busca de produtos`:
`db.system.profile.find({"command.comment": "site: busca de produtos"})`. Repare no filtro, na
ordenação e em `planSummary`, `docsExamined`, `nreturned` e `hasSortStage`. A busca filtra por
igualdade em dois campos, por faixa num terceiro e ordena por um quarto. Nenhum índice que
sobrou serve para tudo: `ix_categoria` ajuda no filtro, mas obriga a ordenar na memória, e
`ix_nota` dá a ordem, mas passa pelo catálogo inteiro.
