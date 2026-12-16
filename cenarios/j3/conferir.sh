# j3: a lista do aluno bate com as contas que fizeram pedido com o aparelho
precisa_no_ar neo4j
read -r aparelho modelo < "$ESTADO/j3.aparelho"
certo=$(cypher "MATCH (:Dispositivo {device_id: '$aparelho'})<-[:USOU]-(:Pedido)<-[:FEZ]-(p:Pessoa) RETURN DISTINCT p.id ORDER BY p.id" | sort -u)
if [ ! -f chamados/j3.txt ]; then
  falhou "o arquivo chamados/j3.txt sumiu: abra o chamado de novo (make cenario c=j3)"
else
  aluno=$(grep -v '^[[:space:]]*#' chamados/j3.txt | grep -oE '[0-9]+' | sort -u)
  n_certo=$(echo "$certo" | grep -c .)
  if [ -z "$aluno" ]; then falhou "a lista em chamados/j3.txt está vazia: escreva os ids das contas, um por linha"
  else
    faltam=$(comm -23 <(echo "$certo") <(echo "$aluno") | grep -c .)
    sobram=$(comm -13 <(echo "$certo") <(echo "$aluno") | grep -c .)
    [ "$faltam" = 0 ] && passou "estão na lista todas as $n_certo contas que usaram o $aparelho" || falhou "faltam $faltam das $n_certo contas que fizeram pedido com o $aparelho"
    [ "$sobram" = 0 ] && passou "nenhuma conta a mais" || falhou "$sobram conta(s) na lista nunca fizeram pedido com o $aparelho"
  fi
fi
