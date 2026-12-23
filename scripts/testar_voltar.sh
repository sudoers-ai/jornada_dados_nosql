#!/usr/bin/env bash
# ==========================================================================
# (manutencao) make testar-voltar SIM=1 - parar e subir de novo apaga algo?
#
# Com os bancos de verdade: sobe, grava em cada um uma marca DENTRO dos dados
# do curso (o que um aluno faria), para (make derruba) e sobe (make subir). As
# marcas tem de continuar la. No fim, o make seed, que e o aluno pedindo, tem de
# tirar todas. Apaga o que houver nos bancos: rode so numa copia de teste.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.."
falhas=0
certo() { echo "  ✅ $*"; }
fal()   { echo "  ❌ $*"; falhas=$((falhas + 1)); }

mongo()  { docker exec sudoers_mongo mongosh --quiet -u sudoers -p sudoers --authenticationDatabase admin liga_sudoers --eval "$1"; }
redis()  { docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning "$@"; }
neo4j()  { docker exec sudoers_neo4j cypher-shell -u neo4j -p sudoers123 --format plain "$1"; }
cql()    { docker exec sudoers_cassandra cqlsh -k liga_sudoers -e "$1"; }
ch()     { docker exec sudoers_clickhouse clickhouse-client -u sudoers --password sudoers -q "$1"; }

# a marca de cada banco: um dado a mais no que o seed grava (e apaga)
marcar() {
  mongo 'db.produtos.insertOne({_id: "marca_do_teste"})' >/dev/null
  redis SET resposta:teste marca >/dev/null
  neo4j 'CREATE (:Resposta {etapa: 0, valor: 1})' >/dev/null
  cql "INSERT INTO sessoes_ativas (id_sessao, ts) VALUES ('marca_do_teste', 0)" >/dev/null
  ch "INSERT INTO liga_sudoers.eventos (id_pessoa, tipo_evento) VALUES (999999, 'marca_do_teste')"
}
tem() {
  case "$1" in
    MongoDB)    mongo 'print(db.produtos.countDocuments({_id: "marca_do_teste"}))' ;;
    Redis)      redis EXISTS resposta:teste ;;
    Neo4j)      neo4j 'MATCH (r:Resposta {etapa: 0}) RETURN count(r)' | tail -1 ;;
    Cassandra)  cql "SELECT count(*) FROM sessoes_ativas WHERE id_sessao = 'marca_do_teste'" | sed -n 4p ;;
    ClickHouse) ch "SELECT count() FROM liga_sudoers.eventos WHERE tipo_evento = 'marca_do_teste'" ;;
  esac | tr -d '[:space:]'
}
conferir() {   # conferir <1 a marca tem de estar la | 0 tem de ter saido> <quando>
  local b n
  for b in MongoDB Redis Neo4j Cassandra ClickHouse; do
    n=$(tem "$b")
    [ "$n" = "$1" ] && certo "$b: $2" || fal "$b: $2 (achei «$n», esperava $1)"
  done
}
passo() { echo; echo "== $*"; "$@" > "$saida" 2>&1 || { tail -30 "$saida"; fal "$* falhou"; }; }
saida=$(mktemp); trap 'rm -f "$saida"' EXIT

passo make subir
passo make seed
marcar
conferir 1 "a marca foi gravada"

passo make replica
passo make derruba
restou=$(docker ps -a --format '{{.Names}}' --filter name=sudoers_ | grep -v '^sudoers_seeder$' | tr '\n' ' ')
[ -z "$restou" ] && certo "make derruba parou tudo, com a réplica" || fal "o make derruba deixou no ar: $restou"
passo make subir
conferir 1 "a marca continua lá depois de parar e subir"
[ "$(redis EVAL "return #redis.call('KEYS', 'carrinho:*')" 0)" -gt 0 ] && certo "Redis: há carrinhos com prazo para a aula" || fal "Redis: sem carrinhos"

# os carrinhos vencem em 1 hora: quem volta no dia seguinte tem de achar carrinhos vivos
redis EVAL "for _, k in ipairs(redis.call('KEYS', 'carrinho:*')) do redis.call('DEL', k) end" 0 >/dev/null
passo make aula a=chavevalor
[ "$(redis EVAL "return #redis.call('KEYS', 'carrinho:*')" 0)" -gt 0 ] && certo "Redis: os carrinhos vencidos voltaram" || fal "Redis: sem carrinhos"
[ "$(tem Redis)" = 1 ] && certo "Redis: a marca continua lá depois do make aula" || fal "Redis: o make aula apagou a marca"

passo make seed
conferir 0 "o make seed recarrega: a marca saiu"

# carga interrompida nao pode passar por carga feita: o make subir termina, e o make validar passa
neo4j 'MATCH (p:Pedido) WHERE p.id > 2000 DETACH DELETE p' >/dev/null
redis DEL stream:fraude >/dev/null
passo make subir
passo make validar

echo
[ "$falhas" = 0 ] && echo "✅ parar e voltar não apaga nada" || echo "❌ $falhas item(ns)"
[ "$falhas" = 0 ]
