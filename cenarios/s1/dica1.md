**Dica 1: por onde começar.** No Cassandra, a consulta barata é a que diz a partição inteira no
`WHERE`. Veja a chave da tabela (`DESCRIBE TABLE liga_sudoers.entregas;`) e compare com o filtro do
painel. Antes de mexer, conte as linhas (`SELECT count(*) FROM liga_sudoers.entregas;`) e pense no que
acontece com elas se a tabela for recriada.
