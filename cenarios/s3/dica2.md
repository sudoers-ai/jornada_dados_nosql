**Dica 2: onde está a armadilha.** Não há como saber quais vendas faltaram e quais entraram duas
vezes. E somar o que parece faltar faz a rotina contar de novo na segunda vez. Calcule o valor certo
de cada chave a partir de todos os pedidos do MongoDB e grave o valor inteiro, não a diferença, só onde
estiver errado. Nada de `FLUSHDB` nem de rodar o seed: os carrinhos e as sessões vivas não estão no
MongoDB.
