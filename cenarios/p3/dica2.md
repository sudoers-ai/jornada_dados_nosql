**Dica 2: onde está.** São cinco defeitos na mesma consulta. `count(*)` conta caminhos, e
não clientes. Nada impede o próprio produto de voltar como `outro`. Os pedidos de fraude
entram. A ordenação não tem desempate. E o mais escondido: dentro de **um** `MATCH`, o Neo4j
nunca passa duas vezes pela mesma aresta. Os dois `[:FEZ]` do padrão viram pedidos diferentes,
e o que o cliente comprou no mesmo pedido fica de fora.
