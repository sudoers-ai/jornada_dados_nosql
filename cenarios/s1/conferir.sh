# s1: o painel roda sem ALLOW FILTERING e sem indice, na ordem do horario; nenhuma entrega se perdeu
# ou mudou; as tabelas da trilha nao mudaram
precisa_no_ar cassandra
. cenarios/s1/linhas.sh
colunas=$(s1_colunas)
if [ -z "$colunas" ]; then
  falhou "a tabela liga_sudoers.entregas não existe. Se as entregas se perderam, abra o chamado de novo: make cenario c=s1"
else
  [ "$colunas" = "$(cat "$ESTADO/s1.colunas")" ] && passou "entregas tem as mesmas colunas, com os mesmos tipos" \
    || falhou "as colunas de entregas mudaram (nome ou tipo): o app grava nelas, e elas ficam como eram"
  idx=$(cql_json "SELECT JSON index_name FROM system_schema.indexes WHERE keyspace_name = 'liga_sudoers' AND table_name = 'entregas'" | grep -oE '"index_name": "[^"]*"' | cut -d'"' -f4 | tr '\n' ' ' | sed 's/ $//')
  [ -z "$idx" ] && passou "sem índice secundário em entregas" \
    || falhou "entregas tem índice ($idx): o índice pergunta a todos os nós a cada consulta. Quem acha a partição é a chave da tabela"
  painel=ok
  while read -r dia ids; do
    saida=$(cql "SELECT JSON dt_venda, id_pedido, id_pessoa, uf, transportadora, status FROM liga_sudoers.entregas WHERE dia = '$dia'")
    if echo "$saida" | grep -qiE 'ALLOW FILTERING|InvalidRequest|Error'; then
      falhou "a consulta do painel ainda não roda sem ALLOW FILTERING (no dia $dia)"; painel=; break
    fi
    veio=$(echo "$saida" | grep -oE '"id_pedido": [0-9]+' | grep -oE '[0-9]+' | sort -n | tr '\n' ' ' | sed 's/ $//')
    if [ "$veio" != "$(echo $ids)" ]; then
      falhou "no dia $dia, o painel trouxe $(echo $veio | wc -w | tr -d ' ') entregas, e são $(echo $ids | wc -w | tr -d ' ')"; painel=; break
    fi
    horas=$(echo "$saida" | grep -oE '"dt_venda": "[^"]*"')
    if [ "$horas" != "$(echo "$horas" | sort)" ]; then
      falhou "no dia $dia, as entregas não vêm na ordem do horário da venda (da mais cedo para a mais tarde)"; painel=; break
    fi
  done < "$ESTADO/s1.dias"
  [ -n "$painel" ] && passou "a consulta do painel roda sem ALLOW FILTERING e traz as entregas do dia, na ordem do horário"
  if [ "$colunas" = "$(cat "$ESTADO/s1.colunas")" ]; then
    atual=$(s1_linhas)
    total=$(grep -c . "$ESTADO/s1.linhas")
    faltam=$(comm -23 <(cut -d' ' -f1 "$ESTADO/s1.linhas" | sort) <(echo "$atual" | cut -d' ' -f1 | sort) | grep -c .)
    sobram=$(comm -13 <(cut -d' ' -f1 "$ESTADO/s1.linhas" | sort) <(echo "$atual" | cut -d' ' -f1 | sort) | grep -c .)
    mudaram=$(comm -13 "$ESTADO/s1.linhas" <(echo "$atual") | grep -c .)
    mudaram=$((mudaram - sobram))
    if [ "$faltam" = 0 ] && [ "$sobram" = 0 ] && [ "$mudaram" = 0 ]; then passou "as $total entregas continuam lá, com os mesmos dados"
    else
      [ "$faltam" = 0 ] || falhou "faltam $faltam das $total entregas: o Cassandra grava por cima quando a chave se repete, e o DROP leva o que não foi guardado"
      [ "$mudaram" -le 0 ] || falhou "$mudaram entregas mudaram de dados (status, transportadora ou outro campo): elas só existiam nesta tabela"
      [ "$sobram" = 0 ] || falhou "há $sobram entregas a mais na tabela"
    fi
  fi
fi
[ "$(cql_trilha)" = "$(cat "$ESTADO/s1.trilha")" ] && passou "as tabelas da trilha (etapa 5) não mudaram" \
  || falhou "as tabelas da trilha mudaram: era $(cat "$ESTADO/s1.trilha"), e agora é $(cql_trilha)"
