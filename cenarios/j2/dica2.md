**Dica 2: o que está errado.** Os carrinhos novos foram criados sem `EXPIRE`, então nunca somem.
Apagar resolve o tamanho, mas joga fora o carrinho de quem ia voltar. O certo é dar a cada um o
prazo de 1 hora (3600 segundos): `EXPIRE carrinho:5 3600`. São dezenas, então vale um laço.
