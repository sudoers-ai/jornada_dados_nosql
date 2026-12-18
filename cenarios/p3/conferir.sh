# p3: a consulta do aluno acerta a recomendacao do produto do chamado e a de outros dois, e o grafo nao mudou
precisa_no_ar neo4j
arq=chamados/p3.cypher
if [ ! -s "$arq" ]; then
  falhou "o arquivo $arq sumiu ou está vazio: abra o chamado de novo (make cenario c=p3)"
elif ! grep -v '^[[:space:]]*//' "$arq" | grep -q '\$produto'; then
  falhou "a consulta precisa usar o parâmetro \$produto: o site troca o id a cada página"
else
  primeiro=1; errou=""; outros_errados=""; ok_outros=""
  while read -r id certo; do
    saida=$(docker exec -i sudoers_neo4j cypher-shell -u "${NEO%%/*}" -p "${NEO#*/}" --format plain --access-mode read \
              --param "produto => $id" < "$arq" 2>&1)
    if [ $? -ne 0 ]; then
      falhou "a consulta deu erro (com produto => $id): $(echo "$saida" | grep -v '^[[:space:]]*$' | head -1)"; errou=x; break
    fi
    deu=$(echo "$saida" | tail -n +2 | cut -d, -f1 | tr -d ' "' | grep -E '^[0-9]+$' | paste -sd, -)
    certo=${certo%,}
    if [ "$primeiro" = 1 ]; then
      if [ "$deu" = "$certo" ]; then passou "a consulta acerta a recomendação do produto $id, o do chamado: $certo"
      else falhou "para o produto $id, o do chamado, a consulta devolve ${deu:-nada}, e o certo é $certo"; errou=x; fi
    elif [ "$deu" = "$certo" ]; then ok_outros="$ok_outros $id"
    else outros_errados="$outros_errados $id"; fi
    primeiro=0
  done < "$ESTADO/p3.certo"
  if [ -z "$errou" ] && [ -z "$outros_errados" ]; then passou "e acerta também a dos produtos$ok_outros (a regra vale para qualquer produto)"
  elif [ -n "$outros_errados" ]; then falhou "a consulta erra a recomendação de outros produtos (${outros_errados# }): ela vale para qualquer id em \$produto"; fi
fi
g=$(cypher "MATCH (n) WITH count(n) AS nos MATCH ()-[r]->() WITH nos, count(r) AS arestas MATCH (p:Pedido) WHERE p.fraude WITH nos, arestas, count(p) AS fraudes RETURN nos + ' ' + arestas + ' ' + fraudes")
if [ -z "$g" ]; then falhou "não consegui contar o grafo no Neo4j (make status)"
elif [ "$g" = "$(cat "$ESTADO/p3.grafo")" ]; then passou "o grafo continua o mesmo"
else falhou "o grafo mudou (nós, arestas ou pedidos de fraude): a recomendação só lê o grafo (ele volta com make seed-neo4j)"; fi
