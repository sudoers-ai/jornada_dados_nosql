**Dica 1: por onde começar.** Comece pelo que o site pergunta ao banco, e não pela lista de
índices: ache a busca que o profiler guardou e rode a mesma consulta com
`.explain("executionStats")`. Com 200 produtos o tempo não ajuda. Olhe três coisas: se ele
varre a coleção (`COLLSCAN`), se ordena na memória (um estágio `SORT`) e quantos documentos lê
(`totalDocsExamined`) para devolver quantos (`nReturned`).
