**Dica 2: o que está errado.** O Redis é uma cópia rápida que a regra antifraude lê a cada
compra. Quem grava o pedido no MongoDB precisa atualizar essa cópia, e desta vez não atualizou:
`device:atual` ficou com o aparelho antigo. A verdade está no MongoDB. Não apague o
`device:hist`: ele é a memória dos aparelhos que ela já usou.
