# s3: a conferencia provoca outra queda, roda a rotina do aluno duas vezes e compara o Redis com o MongoDB;
# o resto do Redis (e os carrinhos vivos que ela planta) continua la
precisa_no_ar mongodb redis
. cenarios/s3/redis.sh
if [ ! -f chamados/s3.py ]; then
  falhou "não achei a sua rotina em chamados/s3.py (abra o chamado de novo para receber o esqueleto: make cenario c=s3)"
elif ! imagem_ok >/dev/null; then
  falhou "a caixa de ferramentas não está construída: make ferramentas"
else
  # carrinhos de quem esta comprando agora: so existem no Redis
  carrinhos=""
  for id in $(redis_cmd EVAL "local c = {} for i = 1, 500 do if #c < 3 and redis.call('EXISTS', 'carrinho:' .. ((i * 37 + tonumber(ARGV[1])) % 500 + 1)) == 0 then c[#c+1] = (i * 37 + tonumber(ARGV[1])) % 500 + 1 end end return c" 0 "$RANDOM"); do
    redis_cmd HSET "carrinho:$id" "$((RANDOM % 200 + 1))" "$((RANDOM % 3 + 1))" >/dev/null
    redis_cmd EXPIRE "carrinho:$id" 3600 >/dev/null
    carrinhos="$carrinhos $id"
  done
  echo "$carrinhos" > "$ESTADO/s3.carrinhos"
  antes=$(for id in $carrinhos; do echo "$id $(redis_cmd HGETALL "carrinho:$id" | tr '\n' ' ')"; done)
  resto=$(s3_resto)
  s3_provocar 12 todos
  echo -e "  ${C}A queda nova foi provocada. Rodando a sua rotina duas vezes...${F}"
  rotina=ok
  for vez in primeira segunda; do
    if ! saida=$(docker compose run --rm -T seeder python chamados/s3.py 2>&1); then
      falhou "a rotina terminou com erro na $vez vez: $(echo "$saida" | grep -v '^ *$' | tail -1)"; rotina=; break
    fi
  done
  if [ -n "$rotina" ]; then
    passou "a rotina rodou duas vezes sem erro"
    difs=$(s3_diferencas)
    for fam in rank:produtos rank:categoria metrica:pedidos metrica:faturamento; do
      d=$(echo "$difs" | grep "^$fam" )
      if [ -z "$d" ]; then passou "$fam bate com o MongoDB"
      else
        ex=$(echo "$d" | head -1); IFS='|' read -r k m certo tinha <<< "$ex"
        if [ "$fam" = metrica:faturamento ]; then
          certo=$(LC_ALL=C printf '%.2f' "$certo"); [ "$tinha" = nada ] || tinha=$(LC_ALL=C printf '%.2f' "$tinha")
        fi
        falhou "$fam: $(echo "$d" | grep -c .) diferença(s) com o MongoDB (ex.: $k ${m:+$m }deveria ser $certo, e o Redis tem $tinha)"
      fi
    done
  fi
  depois=$(for id in $carrinhos; do echo "$id $(redis_cmd HGETALL "carrinho:$id" | tr '\n' ' ')"; done)
  [ "$depois" = "$antes" ] && passou "os carrinhos de quem está comprando continuaram lá" \
    || falhou "sumiram carrinhos de quem está comprando agora: a rotina não pode apagar o Redis nem recarregar do zero"
  [ "$(s3_resto)" = "$resto" ] && passou "o resto do Redis (pessoas, produtos, aparelhos, fraudes) não mudou" \
    || falhou "a rotina mexeu no resto do Redis: era $resto, e ficou $(s3_resto)"
  for id in $carrinhos; do redis_cmd DEL "carrinho:$id" >/dev/null; done
  rm -f "$ESTADO/s3.carrinhos"
fi
