**Dica 3: quase lá.** A partição é o `dia` (umas 30 entregas por dia cabem com folga numa
partição, sem bucket). As colunas de agrupamento dão a ordem do painel e precisam deixar cada entrega
única: o Cassandra grava por cima, sem avisar, duas linhas com a mesma chave. O caminho, no cqlsh:
`COPY liga_sudoers.entregas (id_pedido, dia, ...) TO '/tmp/entregas.csv';`, `DROP TABLE`, `CREATE
TABLE` com as mesmas colunas e tipos e a chave nova, `COPY ... FROM` o mesmo arquivo, com a mesma
lista de colunas (sem ela, o `COPY` usa a ordem da tabela, que muda com a chave), e conte as linhas
antes e depois.
