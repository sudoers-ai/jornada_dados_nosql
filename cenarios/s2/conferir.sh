# s2: os pedidos confirmados estao todos la (e so eles), o keyspace grava no commitlog, e uma queda
# logo depois de gravar nao leva nada; as tabelas da trilha nao mudaram
precisa_no_ar cassandra
. cenarios/s2/queda.sh
ks=$(cql_json "SELECT JSON keyspace_name, durable_writes FROM system_schema.keyspaces")
if ! echo "$ks" | grep -q '"keyspace_name": "liga_caixa"'; then
  falhou "o keyspace liga_caixa não existe mais, e os pedidos do caixa estavam nele. Abra o chamado de novo: make cenario c=s2"
else
  s2_comparar
  echo "$ks" | grep '"keyspace_name": "liga_caixa"' | grep -q '"durable_writes": true' \
    && passou "liga_caixa grava no commitlog (durable_writes)" \
    || falhou "o keyspace liga_caixa ainda grava sem passar pelo commitlog: a próxima queda leva o que estiver só na memória"
  outros=$(echo "$ks" | grep '"durable_writes": false' | grep -oE '"keyspace_name": "[^"]*"' | cut -d'"' -f4 | grep -vx liga_caixa | tr '\n' ' ')
  [ -z "$outros" ] || falhou "outros keyspaces também gravam sem commitlog: $outros"
  [ "$(cql_trilha)" = "$(cat "$ESTADO/s2.trilha")" ] && passou "as tabelas da trilha (etapa 5) não mudaram" \
    || falhou "as tabelas da trilha mudaram: era $(cat "$ESTADO/s2.trilha"), e agora é $(cql_trilha)"
  if [ -z "$FALHAS" ]; then
    echo -e "  ${C}Agora a queda: 5 pedidos de teste, 15 segundos para o commitlog ir para o disco e o Cassandra derrubado (de 1 a 3 minutos)...${F}"
    teste="900001, 900002, 900003, 900004, 900005"
    for i in 1 2 3 4 5; do
      cql "INSERT INTO liga_caixa.pedidos_confirmados (id_pedido, id_pessoa, valor_total, confirmado_em, autorizacao) VALUES (90000$i, 0, 1.00, toTimestamp(now()), 'TESTE')" >/dev/null
    done
    sleep 15
    if derrubar_cassandra; then
      n=$(cql_json "SELECT JSON count(*) AS n FROM liga_caixa.pedidos_confirmados WHERE id_pedido IN ($teste)" | grep -oE '[0-9]+')
      [ "${n:-0}" = 5 ] && passou "o nó caiu 15 segundos depois da gravação, e os 5 pedidos de teste continuaram lá" \
        || falhou "o nó caiu 15 segundos depois da gravação, e sumiram $((5 - ${n:-0})) dos 5 pedidos de teste"
      cql "DELETE FROM liga_caixa.pedidos_confirmados WHERE id_pedido IN ($teste)" >/dev/null
      s2_comparar "depois da queda, " " (o que foi gravado antes da correção estava só na memória)"
    else
      falhou "o Cassandra não voltou depois da queda. Veja: make logs s=cassandra (e suba de novo com make widecolumn)"
    fi
  fi
fi
