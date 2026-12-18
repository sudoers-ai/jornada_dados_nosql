**Dica 2: onde está.** A partição de `entregas` é o pedido, e o painel pergunta pelo dia. O
Cassandra não troca a chave primária de uma tabela, nem muda o nome dela: é preciso apagar e criar
`entregas` de novo, com outra chave. Por isso, antes do `DROP`, as linhas precisam estar guardadas
fora da tabela. Um índice em `dia` faz a consulta rodar, mas pergunta a todos os nós a cada abertura
do painel: não serve.
