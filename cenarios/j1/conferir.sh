# j1: a chave bate com o ultimo pedido (do MongoDB), o historico esta inteiro e as outras chaves nao mudaram
precisa_no_ar mongodb redis
read -r id certo antigo < "$ESTADO/j1.cliente"
ultimo=$(mongo_js "const p = db.pedidos.find({id_pessoa: $id}).sort({dt_venda: -1}).limit(1).toArray()[0]; print(p ? p.auditoria.device_id : '')")
atual=$(redis_cmd GET "device:atual:$id")
if [ -z "$ultimo" ]; then falhou "não achei os pedidos da cliente $id no MongoDB: o MongoDB precisa continuar como estava"
elif [ "$atual" = "$ultimo" ]; then passou "device:atual:$id é $ultimo, o aparelho do último pedido"
elif [ -z "$atual" ]; then falhou "a chave device:atual:$id sumiu; ela precisa existir, com o aparelho do último pedido"
else falhou "device:atual:$id ainda é $atual; o último pedido foi feito no $ultimo"; fi
faltam=0
for m in $(cat "$ESTADO/j1.hist"); do [ "$(redis_cmd SISMEMBER "device:hist:$id" "$m")" = 1 ] || faltam=$((faltam + 1)); done
[ "$faltam" = 0 ] && passou "o histórico de aparelhos dela continua completo" || falhou "sumiram $faltam aparelho(s) do histórico device:hist:$id: o histórico não se apaga"
[ "$(redis_cmd EVAL "local t={} for _,k in ipairs(redis.call('KEYS','device:atual:*')) do if k~=KEYS[1] then t[#t+1]=k..'='..(redis.call('GET',k) or '') end end table.sort(t) return redis.sha1hex(table.concat(t,','))" 1 "device:atual:$id")" = "$(cat "$ESTADO/j1.outros")" ] \
  && passou "as chaves device:atual das outras pessoas não mudaram" \
  || falhou "mudaram chaves device:atual de outras pessoas: só a desta cliente estava errada"
