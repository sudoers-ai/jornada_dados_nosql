# s3: devolve ao Redis o ranking e as metricas de antes do chamado; tira os carrinhos de teste da
# conferencia, se ficaram. A rotina do aluno fica em chamados/.
. cenarios/s3/redis.sh
[ -f "$ESTADO/s3.guarda" ] && s3_restaurar
if [ -f "$ESTADO/s3.carrinhos" ]; then for id in $(cat "$ESTADO/s3.carrinhos"); do redis_cmd DEL "carrinho:$id" >/dev/null; done; fi
rm -f "$ESTADO/s3.guarda" "$ESTADO/s3.carrinhos"
