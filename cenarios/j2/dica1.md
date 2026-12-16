**Dica 1: onde olhar.** No redis-cli, liste os carrinhos com `SCAN 0 MATCH carrinho:* COUNT 1000`
e veja o prazo de um deles com `TTL carrinho:5`. O `TTL` responde quantos segundos faltam para a chave
sumir: `-1` quer dizer **sem prazo**, e `-2`, que a chave não existe.
