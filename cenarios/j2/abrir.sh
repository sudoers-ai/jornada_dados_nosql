# j2: carrinhos criados sem prazo (TTL), como se a versao nova do site tivesse esquecido o EXPIRE
precisa_no_ar redis
[ -f "$ESTADO/j2.carrinhos" ] && . cenarios/j2/desfazer.sh
[ "$(redis_cmd EXISTS rank:produtos)" = 1 ] || recusa "O Redis está vazio. Este chamado vem depois da etapa 3: make seed-redis (e confira com make conferir e=3)"
criados=$(redis_cmd EVAL "local c = {} for _, id in ipairs(ARGV) do local k = 'carrinho:' .. id if redis.call('EXISTS', k) == 0 then redis.call('HSET', k, tostring(id * 7 % 200 + 1), 1, tostring(id * 13 % 200 + 1), 2) c[#c + 1] = id end end return c" 0 $(seq 5 16 500) | tr '\n' ' ')
[ -n "$criados" ] || recusa "Não consegui criar os carrinhos no Redis."
echo "$criados" > "$ESTADO/j2.carrinhos"
