# j3: um aparelho que aparece em varias contas; a resposta esta no grafo
precisa_no_ar neo4j
[ "$(cypher 'MATCH (p:Pedido) RETURN count(p) > 0')" = TRUE ] || recusa "O Neo4j está vazio. Este chamado vem depois da etapa 4: make seed-neo4j (e confira com make conferir e=4)"
aparelhos=$(cypher "MATCH (d:Dispositivo)<-[:USOU]-(:Pedido)<-[:FEZ]-(p:Pessoa) WITH d, count(DISTINCT p) AS n WHERE n > 1 RETURN d.device_id + ' ' + coalesce(d.modelo, '?')" | tr ' ' '_')
[ -n "$aparelhos" ] || recusa "Não achei aparelho compartilhado no grafo. Recarregue: make seed-neo4j"
set -- $aparelhos
escolhido=$(eval echo "\${$(( RANDOM % $# + 1 ))}" | tr '_' ' ')
echo "$escolhido" > "$ESTADO/j3.aparelho"
entregar chamados/j3.txt "# Chamado j3: quem mais usa este aparelho?
# aparelho: $escolhido
#
# Escreva abaixo os ids das contas que fizeram pedido com ele, um por linha.
# (As linhas que começam com # não contam.)
"
echo -e "  O aparelho do chamado: ${N}$escolhido${F}  (também em chamados/j3.txt)"
