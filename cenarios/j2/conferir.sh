# j2: nenhum carrinho sem prazo, nenhum prazo acima de 1 hora, e os do chamado continuam la, inteiros
precisa_no_ar redis
r=$(redis_cmd EVAL "local sem, longo = 0, 0 for _, k in ipairs(redis.call('KEYS', 'carrinho:*')) do local t = redis.call('TTL', k) if t == -1 then sem = sem + 1 elseif t > 3600 then longo = longo + 1 end end local faltam, mudou = 0, 0 for _, id in ipairs(ARGV) do local k = 'carrinho:' .. id if redis.call('EXISTS', k) == 0 then faltam = faltam + 1 elseif redis.call('HLEN', k) ~= 2 then mudou = mudou + 1 end end return {sem, longo, faltam, mudou}" 0 $(cat "$ESTADO/j2.carrinhos") | tr '\n' ' ')
set -- $r
total=$(wc -w < "$ESTADO/j2.carrinhos" | tr -d ' ')
[ "$1" = 0 ] && passou "nenhum carrinho sem prazo" || falhou "$1 carrinho(s) ainda sem prazo (TTL -1)"
[ "$2" = 0 ] && passou "nenhum prazo passa de 1 hora" || falhou "$2 carrinho(s) com prazo maior que 1 hora (3600 segundos)"
if [ "$3" = 0 ]; then passou "os $total carrinhos continuam lá"
else falhou "sumiram $3 dos $total carrinhos: o certo é dar prazo, não apagar (se você deu o prazo há mais de 1 hora, eles expiraram: make cenario c=0 e abra de novo)"; fi
[ "$4" = 0 ] && passou "com os mesmos produtos" || falhou "$4 carrinho(s) com os produtos mudados"
