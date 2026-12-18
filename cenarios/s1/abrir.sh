# s1: a tabela de entregas foi criada com a particao errada (o pedido); o painel, que pergunta pelo dia,
# so roda com ALLOW FILTERING. O status e a transportadora so existem nela: recriar sem guardar perde tudo.
precisa_no_ar cassandra
. cenarios/s1/linhas.sh
[ -f "$ESTADO/s1.linhas" ] && . cenarios/s1/desfazer.sh
n=$(cql_json "SELECT JSON count(*) AS n FROM liga_sudoers.pedidos_por_pessoa" | grep -oE '[0-9]+')
[ "${n:-0}" -gt 0 ] || recusa "O Cassandra está vazio. Este chamado vem depois da etapa 5: make seed-cassandra (e confira com make conferir e=5)"
cql "DROP TABLE IF EXISTS liga_sudoers.entregas" >/dev/null
cql "CREATE TABLE liga_sudoers.entregas (
  id_pedido int, dia date, dt_venda timestamp, id_pessoa int, uf text, valor_total decimal,
  transportadora text, status text,
  PRIMARY KEY ((id_pedido))
) WITH comment = 'Entregas: uma linha por pedido (time de logistica)'" >/dev/null
# uma entrega por pedido da trilha, com transportadora e status sorteados (so existem aqui)
docker exec -i sudoers_cassandra sh -s -- "$RANDOM" <<'EOF'
cqlsh -e "COPY liga_sudoers.pedidos_por_pessoa (id_pedido, dt_venda, id_pessoa, uf, valor_total) TO '/tmp/s1_pedidos.csv'" >/dev/null 2>&1
awk -F, -v OFS=, -v s="$1" 'BEGIN { srand(s); t[1] = "Correios"; t[2] = "Jadlog"; t[3] = "Loggi"; t[4] = "Total Express" }
  { sub(/\r$/, ""); r = rand(); st = (r < 0.78) ? "entregue" : (r < 0.86) ? "devolvida" : (r < 0.94) ? "em_rota" : "aguardando"
    print $1, substr($2, 1, 10), $2, $3, $4, $5, t[int(rand() * 4) + 1], st }' /tmp/s1_pedidos.csv > /tmp/s1_entregas.csv
cqlsh -e "COPY liga_sudoers.entregas (id_pedido, dia, dt_venda, id_pessoa, uf, valor_total, transportadora, status) FROM '/tmp/s1_entregas.csv'" >/dev/null 2>&1
EOF
s1_linhas > "$ESTADO/s1.linhas"
total=$(grep -c . "$ESTADO/s1.linhas")
if [ "$total" != "$n" ]; then
  rm -f "$ESTADO/s1.linhas"; cql "DROP TABLE IF EXISTS liga_sudoers.entregas" >/dev/null
  recusa "Não consegui criar as entregas no Cassandra ($total de $n). Veja: make logs s=cassandra"
fi
# os dias que a conferencia pergunta ao painel: o de mais entregas e mais tres, com os pedidos de cada um
docker exec sudoers_cassandra sh -c 'tr -d "\r" < /tmp/s1_entregas.csv | sort -t, -k2,2 -k1,1n | awk -F, -v s="$1" '"'"'
  { ids[$2] = ids[$2] " " $1; n[$2]++; if (n[$2] > max) { max = n[$2]; maior = $2 } }
  END { srand(s); print maior ids[maior]; k = 0; for (d in ids) dias[++k] = d
        for (i = 0; i < 3; i++) { d = dias[int(rand() * k) + 1]; if (d != maior) print d ids[d] } }'"'"'; rm -f /tmp/s1_pedidos.csv /tmp/s1_entregas.csv' sh "$RANDOM" > "$ESTADO/s1.dias"
s1_colunas > "$ESTADO/s1.colunas"
cql_trilha > "$ESTADO/s1.trilha"
echo -e "  A tabela do chamado: ${N}liga_sudoers.entregas${F}, com $total entregas"
