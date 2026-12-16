**Dica 3: como resolver.** Um laço que roda dentro do Redis (em Lua), de uma vez só. Cole no redis-cli:

```
EVAL "local n = 0 for _, k in ipairs(redis.call('KEYS', 'carrinho:*')) do if redis.call('TTL', k) == -1 then redis.call('EXPIRE', k, 3600) n = n + 1 end end return n" 0
```

Ele responde quantos carrinhos ganharam prazo. (`KEYS` serve aqui, com poucas chaves; num Redis
grande, use `SCAN`.) Depois: `make conferir c=j2`.
