**Dica 1: por onde começar.** Antes do código, compare à mão um produto: quantas unidades dele
somam os itens dos pedidos no MongoDB, e quanto diz `ZSCORE rank:produtos produto:17`. Depois um dia:
quantos pedidos o MongoDB tem nele, e quanto diz `GET metrica:pedidos:2026-08-31`. A rotina faz
essa comparação para todas as chaves da lista.
