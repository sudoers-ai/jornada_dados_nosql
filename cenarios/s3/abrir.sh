# s3: o Redis caiu no meio de uma leva de vendas; o ranking e as metricas do dia ficaram diferentes do
# MongoDB (vendas que nao entraram e vendas contadas duas vezes). O aluno escreve a rotina que reconcilia.
precisa_no_ar mongodb redis
imagem_ok || recusa "Este chamado roda a sua rotina na caixa de ferramentas. Construa com: make ferramentas"
. cenarios/s3/redis.sh
[ -f "$ESTADO/s3.guarda" ] && . cenarios/s3/desfazer.sh
[ "$(mongo_js 'print(db.pedidos.countDocuments({}) > 0)')" = true ] || recusa "O MongoDB está vazio. Este chamado vem depois das etapas 2 e 3: make seed-mongo (e confira com make conferir e=2)"
[ "$(redis_cmd EXISTS rank:produtos)" = 1 ] || recusa "O Redis está vazio. Este chamado vem depois da etapa 3: make seed-redis (e confira com make conferir e=3)"
s3_guardar > "$ESTADO/s3.guarda"
[ -s "$ESTADO/s3.guarda" ] || { rm -f "$ESTADO/s3.guarda"; recusa "Não consegui ler o ranking do Redis. Recarregue: make seed-redis"; }
s3_provocar 10 recentes
entregar chamados/s3.py "$(cat cenarios/s3/rotina.py)"
echo -e "  A rotina: ${N}chamados/s3.py${F}  (rode com: docker compose run --rm seeder python chamados/s3.py)"
