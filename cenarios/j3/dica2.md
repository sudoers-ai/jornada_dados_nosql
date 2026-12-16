**Dica 2: o caminho.** O aparelho não liga direto na pessoa: o caminho é
`(:Pessoa)-[:FEZ]->(:Pedido)-[:USOU]->(:Dispositivo)`. O que se quer são as pessoas na ponta desse
caminho, sem repetir: a mesma pessoa pode ter feito vários pedidos com o aparelho.
