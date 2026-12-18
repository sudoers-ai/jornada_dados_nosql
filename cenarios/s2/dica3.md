**Dica 3: quase lá.** O keyspace foi criado com `durable_writes = false`: as gravações não passam
pelo commitlog. Mude isso com `ALTER KEYSPACE` (a replicação fica como está). Depois grave de novo,
com os dados do registro, só os confirmados que faltam (`INSERT INTO liga_caixa.pedidos_confirmados
(id_pedido, id_pessoa, valor_total, confirmado_em, autorizacao) VALUES (...)`, a data como está no
registro). A ordem importa: o que for gravado antes da correção continua só na memória.
