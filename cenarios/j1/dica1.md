**Dica 1: onde olhar.** No MongoDB, o último pedido dela:
`db.pedidos.find({id_pessoa: 123}).sort({dt_venda: -1}).limit(1)` (troque 123 pelo id). O
aparelho está em `auditoria.device_id`. No Redis: `GET device:atual:123` e `SMEMBERS device:hist:123`.
