# s2: a queda do no e a comparacao da tabela do caixa com o que foi confirmado

# derruba o Cassandra como numa queda de energia (SIGKILL: sem tempo de descarregar a memoria) e espera
# ele voltar saudavel (ate 5 minutos; o healthcheck do compose e o que o make status mostra)
derrubar_cassandra() {
  local i
  docker kill -s KILL sudoers_cassandra >/dev/null 2>&1 || return 1
  sleep 2
  docker start sudoers_cassandra >/dev/null 2>&1 || return 1
  for i in $(seq 1 60); do
    sleep 5
    [ "$(saude cassandra)" = healthy ] && return 0
  done
  return 1
}

# a tabela do caixa, normalizada: "id,pessoa,valor,data,autorizacao" (sem os pedidos de teste da conferencia)
s2_tabela() {
  cql_csv "liga_caixa.pedidos_confirmados (id_pedido, id_pessoa, valor_total, confirmado_em, autorizacao)" \
    | awk -F, '$1 != "" && $1 < 900000 { printf "%s,%s,%.2f,%s,%s\n", $1, $2, $3, substr($4, 1, 19), $5 }' | sort
}

# compara com .cenarios/s2.verdade; s2_comparar [prefixo]: passou/falhou com o que falta, sobra ou mudou
s2_comparar() {
  local atual total faltam sobram mudaram
  atual=$(s2_tabela)
  total=$(grep -c . "$ESTADO/s2.verdade")
  faltam=$(comm -23 <(cut -d, -f1 "$ESTADO/s2.verdade" | sort) <(echo "$atual" | cut -d, -f1 | sort) | grep -c .)
  sobram=$(comm -13 <(cut -d, -f1 "$ESTADO/s2.verdade" | sort) <(echo "$atual" | cut -d, -f1 | sort) | grep -c .)
  mudaram=$(( $(comm -13 "$ESTADO/s2.verdade" <(echo "$atual") | grep -c .) - sobram ))
  if [ "$faltam" = 0 ] && [ "$sobram" = 0 ] && [ "$mudaram" -le 0 ]; then passou "${1:-}os $total pedidos confirmados estão todos na tabela, com os dados do caixa"; return 0; fi
  [ "$faltam" = 0 ] || falhou "${1:-}faltam $faltam dos $total pedidos confirmados na tabela${2:-}"
  [ "$mudaram" -le 0 ] || falhou "${1:-}$mudaram pedidos estão com dados diferentes do registro do caixa"
  [ "$sobram" = 0 ] || falhou "${1:-}há $sobram pedidos na tabela que o caixa não confirmou"
}
