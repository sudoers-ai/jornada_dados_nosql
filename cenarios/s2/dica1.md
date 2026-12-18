**Dica 1: por onde começar.** Ache primeiro quais pedidos faltam: os ids do registro do caixa
contra os da tabela (`SELECT id_pedido FROM liga_caixa.pedidos_confirmados;`). Repare que não
sumiu tudo, nem só os do dia: sumiram os últimos antes da queda. O que o Cassandra faz com uma
gravação antes de responder "ok", e o que disso sobrevive a uma queda?
