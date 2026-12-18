# s2: o keyspace do caixa grava sem commitlog (durable_writes = false); o no cai e leva o que ainda
# estava so na memoria. Os pedidos ja descarregados em disco (flush) sobrevivem.
precisa_no_ar cassandra
. cenarios/s2/queda.sh
[ -f "$ESTADO/s2.verdade" ] && . cenarios/s2/desfazer.sh
n=$(cql_json "SELECT JSON count(*) AS n FROM liga_sudoers.pedidos_por_pessoa" | grep -oE '[0-9]+')
[ "${n:-0}" -gt 0 ] || recusa "O Cassandra está vazio. Este chamado vem depois da etapa 5: make seed-cassandra (e confira com make conferir e=5)"
cql "DROP KEYSPACE IF EXISTS liga_caixa" >/dev/null
cql "CREATE KEYSPACE liga_caixa WITH replication = {'class': 'SimpleStrategy', 'replication_factor': 1} AND durable_writes = false" >/dev/null
cql "CREATE TABLE liga_caixa.pedidos_confirmados (
  id_pedido int PRIMARY KEY, id_pessoa int, valor_total decimal, confirmado_em timestamp, autorizacao text
) WITH comment = 'Pedidos confirmados pelo caixa (cartao aprovado)'" >/dev/null
# os 400 pedidos mais recentes da trilha, com a autorizacao do cartao (sorteada: so existe aqui e no registro).
# Os 360 primeiros e os 25 seguintes descem para o disco; os 15 ultimos ficam so na memoria.
docker exec -i sudoers_cassandra sh -s -- "$RANDOM" <<'EOF'
cqlsh -e "COPY liga_sudoers.pedidos_por_pessoa (id_pedido, id_pessoa, valor_total, dt_venda) TO '/tmp/s2_pedidos.csv'" >/dev/null 2>&1
L=ABCDEFGHJKLMNPQRSTUVWXYZ23456789
tr -d '\r' < /tmp/s2_pedidos.csv | sort -t, -k4,4 | tail -400 | awk -F, -v OFS=, -v s="$1" -v L="$L" 'BEGIN { srand(s) }
  { a = ""; for (i = 0; i < 6; i++) a = a substr(L, int(rand() * 32) + 1, 1); print $1, $2, $3, $4, a }' > /tmp/s2_todos.csv
head -360 /tmp/s2_todos.csv > /tmp/s2_a.csv; sed -n 361,385p /tmp/s2_todos.csv > /tmp/s2_b.csv; tail -15 /tmp/s2_todos.csv > /tmp/s2_c.csv
for p in a b c; do
  cqlsh -e "COPY liga_caixa.pedidos_confirmados (id_pedido, id_pessoa, valor_total, confirmado_em, autorizacao) FROM '/tmp/s2_$p.csv'" >/dev/null 2>&1
  [ $p = c ] || nodetool flush liga_caixa >/dev/null 2>&1
done
EOF
s2_tabela > "$ESTADO/s2.verdade"
if [ "$(grep -c . "$ESTADO/s2.verdade")" != 400 ]; then
  rm -f "$ESTADO/s2.verdade"; cql "DROP KEYSPACE IF EXISTS liga_caixa" >/dev/null
  recusa "Não consegui gravar os pedidos do caixa no Cassandra. Veja: make logs s=cassandra"
fi
# o registro do caixa: as 40 confirmacoes do dia
entregar chamados/s2.log "$(docker exec sudoers_cassandra sh -c 'sed -n 361,400p /tmp/s2_todos.csv; rm -f /tmp/s2_*.csv' \
  | awk -F, '{ printf "%s+0000  CONFIRMADO  pedido=%s  pessoa=%s  valor=%s  autorizacao=%s\n", substr($4, 1, 19), $1, $2, $3, $5 }')"
cql_trilha > "$ESTADO/s2.trilha"
echo -e "  ${C}Simulando a queda do nó: o Cassandra cai e volta (leva de 1 a 3 minutos)...${F}"
if ! derrubar_cassandra; then
  rm -f "$ESTADO/s2.verdade" "$ESTADO/s2.trilha"
  recusa "O Cassandra não voltou depois da queda. Veja: make logs s=cassandra (e suba de novo com make widecolumn)"
fi
sumiram=$(( 400 - $(s2_tabela | grep -c .) ))
if [ "$sumiram" -le 0 ]; then
  rm -f "$ESTADO/s2.verdade" "$ESTADO/s2.trilha"; cql "DROP KEYSPACE IF EXISTS liga_caixa" >/dev/null
  recusa "A queda não levou nenhum pedido (o Cassandra descarregou a memória antes). Abra de novo: make cenario c=s2"
fi
echo -e "  O registro do caixa: ${N}chamados/s2.log${F}  (a tabela: liga_caixa.pedidos_confirmados)"
