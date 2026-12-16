# j1: o Redis fica com um aparelho antigo para uma cliente (o MongoDB continua certo)
precisa_no_ar mongodb redis
[ -f "$ESTADO/j1.cliente" ] && . cenarios/j1/desfazer.sh
[ "$(mongo_js 'print(db.pedidos.countDocuments({}) > 0)')" = true ] || recusa "O MongoDB está vazio. Este chamado vem depois das etapas 2 e 3: make seed-mongo (e confira com make conferir e=2)"
[ "$(redis_cmd EXISTS rank:produtos)" = 1 ] || recusa "O Redis está vazio. Este chamado vem depois da etapa 3: make seed-redis (e confira com make conferir e=3)"
# uma cliente (nunca a 1, que a etapa 3 confere) cujo ultimo pedido bate com o Redis e nao e fraude
id=""; certo=""
for tentativa in $(seq 1 40); do
  x=$(( RANDOM % 499 + 2 ))
  r=$(mongo_js "const p = db.pedidos.find({id_pessoa: $x}).sort({dt_venda: -1}).limit(1).toArray()[0]; print(p && !p.fraude ? p.auditoria.device_id : '')")
  [ -n "$r" ] && [ "$(redis_cmd GET "device:atual:$x")" = "$r" ] && { id=$x; certo=$r; break; }
done
[ -n "$id" ] || recusa "Não achei uma cliente com o Redis em dia. Recarregue: make seed-redis"
antigo=$(printf 'd-%08x' $(( $(date +%s) % 4294967296 )))
redis_cmd SET "device:atual:$id" "$antigo" >/dev/null
redis_cmd SADD "device:hist:$id" "$antigo" >/dev/null
nome=$(mongo_js "print(db.pessoas.findOne({_id: $id}).nome)")
echo "$id $certo $antigo" > "$ESTADO/j1.cliente"
redis_cmd SMEMBERS "device:hist:$id" | sort > "$ESTADO/j1.hist"
redis_cmd EVAL "local t={} for _,k in ipairs(redis.call('KEYS','device:atual:*')) do if k~=KEYS[1] then t[#t+1]=k..'='..(redis.call('GET',k) or '') end end table.sort(t) return redis.sha1hex(table.concat(t,','))" 1 "device:atual:$id" > "$ESTADO/j1.outros"
entregar chamados/j1.txt "Chamado j1: a cliente que trocou de celular
cliente: id $id ($nome)"
echo -e "  A cliente do chamado: ${N}id $id ($nome)${F}  (também em chamados/j1.txt)"
