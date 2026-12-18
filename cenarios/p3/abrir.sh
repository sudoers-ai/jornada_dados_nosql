# p3: a recomendacao do site e uma consulta de um colega (chamados/p3.cypher) que erra de varios jeitos
precisa_no_ar neo4j
[ "$(cypher 'MATCH (p:Pedido) RETURN count(p) > 0')" = TRUE ] || recusa "O Neo4j está vazio. Este chamado vem depois da etapa 4: make seed-neo4j (e confira com make conferir e=4)"
# para cada produto: a recomendacao certa (E) e a de tres consertos pela metade (A: com fraude,
# B: um MATCH so, C: count(*)); O diz se a consulta do colega recomenda o proprio produto em qualquer desempate
IFS= read -r -d '' lote <<'CYPHER'
MATCH (alvo:Produto)<-[:CONTEM]-(p1:Pedido)<-[:FEZ]-(c:Pessoa) WHERE NOT p1.fraude
WITH DISTINCT alvo, c
MATCH (c)-[:FEZ]->(p2:Pedido)-[:CONTEM]->(outro:Produto) WHERE NOT p2.fraude AND outro <> alvo
WITH alvo, outro, count(DISTINCT c) AS n ORDER BY alvo.id, n DESC, outro.id
WITH alvo, collect(outro.id)[0..5] AS top
RETURN 'E ' + alvo.id + ' ' + reduce(s = '', x IN top | s + x + ',');
MATCH (alvo:Produto)<-[:CONTEM]-(:Pedido)<-[:FEZ]-(c:Pessoa)
WITH DISTINCT alvo, c
MATCH (c)-[:FEZ]->(:Pedido)-[:CONTEM]->(outro:Produto) WHERE outro <> alvo
WITH alvo, outro, count(DISTINCT c) AS n ORDER BY alvo.id, n DESC, outro.id
WITH alvo, collect(outro.id)[0..5] AS top
RETURN 'A ' + alvo.id + ' ' + reduce(s = '', x IN top | s + x + ',');
MATCH (alvo:Produto)<-[:CONTEM]-(p1:Pedido)<-[:FEZ]-(c:Pessoa)-[:FEZ]->(p2:Pedido)-[:CONTEM]->(outro:Produto)
WHERE NOT p1.fraude AND NOT p2.fraude AND outro <> alvo
WITH alvo, outro, count(DISTINCT c) AS n ORDER BY alvo.id, n DESC, outro.id
WITH alvo, collect(outro.id)[0..5] AS top
RETURN 'B ' + alvo.id + ' ' + reduce(s = '', x IN top | s + x + ',');
MATCH (alvo:Produto)<-[:CONTEM]-(p1:Pedido)<-[:FEZ]-(c:Pessoa) WHERE NOT p1.fraude
MATCH (c)-[:FEZ]->(p2:Pedido)-[:CONTEM]->(outro:Produto) WHERE NOT p2.fraude AND outro <> alvo
WITH alvo, outro, count(*) AS n ORDER BY alvo.id, n DESC, outro.id
WITH alvo, collect(outro.id)[0..5] AS top
RETURN 'C ' + alvo.id + ' ' + reduce(s = '', x IN top | s + x + ',');
MATCH (alvo:Produto)<-[:CONTEM]-(:Pedido)<-[:FEZ]-(:Pessoa)-[:FEZ]->(:Pedido)-[:CONTEM]->(outro:Produto)
WITH alvo, outro, count(*) AS n
WITH alvo, collect({id: outro.id, n: n}) AS l
WITH alvo, l, [x IN l WHERE x.id = alvo.id | x.n][0] AS na
RETURN 'O ' + alvo.id + ' ' + CASE WHEN na IS NOT NULL AND size([x IN l WHERE x.id <> alvo.id AND x.n >= na]) <= 4 THEN 1 ELSE 0 END;
MATCH (n) WITH count(n) AS nos MATCH ()-[r]->() WITH nos, count(r) AS arestas
MATCH (p:Pedido) WHERE p.fraude WITH nos, arestas, count(p) AS fraudes RETURN 'G ' + nos + ' ' + arestas + ' ' + fraudes;
CYPHER
r=$(echo "$lote" | docker exec -i sudoers_neo4j cypher-shell -u "${NEO%%/*}" -p "${NEO#*/}" --format plain 2>/dev/null | tr -d '"' | grep -E '^[EABCOG] ')
[ "$(echo "$r" | grep -c '^E ')" -ge 20 ] || recusa "Não consegui calcular as recomendações no Neo4j. Ele está populado? (make conferir e=4)"
# o produto do chamado: os tres consertos pela metade erram, e a consulta do colega recomenda o proprio produto
escolhas() {   # $1: o quanto exigir (3: tudo; 2: sem o O; 1: so o B)
  echo "$r" | awk -v nivel="$1" '
    { v[$1, $2] = $3; ids[$2] = 1 }
    END { for (i in ids) { e = v["E", i]; if (split(e, x, ",") < 6) continue
            ok = (e != v["B", i])
            if (nivel >= 2) ok = ok && e != v["A", i] && e != v["C", i]
            if (nivel >= 3) ok = ok && v["O", i] == 1
            if (ok) print i } }' | sort -n
}
sorteia() { [ $# -gt 0 ] && eval echo "\${$(( RANDOM % $# + 1 ))}"; }
candidatos=$(escolhas 3); [ -n "$candidatos" ] || candidatos=$(escolhas 2); [ -n "$candidatos" ] || candidatos=$(escolhas 1)
alvo=$(sorteia $candidatos)
[ -n "$alvo" ] || recusa "Não achei um produto para o chamado. Recarregue: make seed-neo4j"
# mais dois produtos para a conferencia, em que um MATCH so tambem erra
extra1=$(sorteia $(escolhas 1 | grep -vx "$alvo"))
extra2=$(sorteia $(escolhas 1 | grep -vx "$alvo" | grep -vx "$extra1"))
: > "$ESTADO/p3.certo"
for i in $alvo $extra1 $extra2; do echo "$r" | awk -v i="$i" '$1 == "E" && $2 == i { print $2, $3 }' >> "$ESTADO/p3.certo"; done
echo "$r" | sed -n 's/^G //p' > "$ESTADO/p3.grafo"
[ -s "$ESTADO/p3.grafo" ] || recusa "Não consegui contar o grafo no Neo4j. Ele está no ar? (make status)"
nome=$(cypher "MATCH (p:Produto {id: $alvo}) RETURN p.descricao")
entregar chamados/p3.cypher "// Chamado p3: o produto do chamado é o id $alvo ($nome)
//
// Recomendação \"Quem comprou isto também comprou\", da página do produto.
// O site roda esta consulta com o id do produto em \$produto. Para rodar daqui:
//   docker exec -i sudoers_neo4j cypher-shell -u neo4j -p sudoers123 --param 'produto => $alvo' < chamados/p3.cypher
MATCH (alvo:Produto {id: \$produto})<-[:CONTEM]-(:Pedido)<-[:FEZ]-(:Pessoa)-[:FEZ]->(:Pedido)-[:CONTEM]->(outro:Produto)
RETURN outro.id AS id, outro.descricao AS produto, count(*) AS clientes
ORDER BY clientes DESC
LIMIT 5;"
echo -e "  O produto do chamado: ${N}id $alvo ($nome)${F}  (a consulta está em chamados/p3.cypher)"
