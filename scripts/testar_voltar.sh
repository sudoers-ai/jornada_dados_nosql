#!/usr/bin/env bash
# ==========================================================================
# (manutencao) make testar-voltar SIM=1 - parar e subir de novo apaga algo?
#
# Com os bancos de verdade: sobe, grava em cada um uma marca DENTRO dos dados
# do curso (o que um aluno faria), para (make derruba) e sobe (make subir). As
# marcas tem de continuar la, e o make seed, que e o aluno pedindo, tem de tirar
# todas. Depois mata cada seed no meio (o make subir tem de recarregar) e confere
# que o make restaurar-momento nao leva a resposta gravada depois dele.
# Apaga o que houver nos bancos: rode so numa copia de teste.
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

# carga interrompida nunca passa por completa: cada seed morre no meio, com uma resposta ja
# gravada nos tres bancos em que a carga nao a apaga; o make subir recarrega os cinco
responder() {
  mongo 'db.respostas.replaceOne({_id: "teste"}, {valor: 1}, {upsert: true})' >/dev/null
  cql "CREATE TABLE IF NOT EXISTS respostas (etapa int PRIMARY KEY, valor int); INSERT INTO respostas (etapa, valor) VALUES (0, 1)" >/dev/null
  ch "CREATE TABLE IF NOT EXISTS liga_sudoers.respostas (etapa UInt8, valor Int64) ENGINE = ReplacingMergeTree ORDER BY etapa" >/dev/null
  ch "INSERT INTO liga_sudoers.respostas VALUES (0, 1)"
}
respostas() {
  echo "$(mongo 'print(db.respostas.countDocuments({_id: "teste"}))' | tr -d '[:space:]')$(cql "SELECT count(*) FROM respostas WHERE etapa = 0" | sed -n 4p | tr -d '[:space:]')$(ch "SELECT count() FROM liga_sudoers.respostas FINAL WHERE etapa = 0")"
}
matar() {   # matar <seed> <a linha em que ele morre>
  docker compose run --rm seeder python tests/interromper.py "$1" "$2" > "$saida" 2>&1
  [ $? = 9 ] && certo "$1: morreu no meio da carga («$2»)" || { tail -5 "$saida"; fal "$1: não morreu em «$2»"; }
}
echo; echo "== carga interrompida"
responder
matar mongodb/seed_mongo.py "sessoes_checkout"
matar redis/seed_redis.py "alertas de fraude"
matar neo4j/seed_neo4j.py "(:Pessoa)"
matar cassandra/seed_cassandra.py "sessoes (TTL"
matar clickhouse/seed_clickhouse.py "fato_itens"
passo make subir
passo make validar
[ "$(respostas)" = 111 ] && certo "as respostas do MongoDB, do Cassandra e do ClickHouse continuam lá" || fal "sumiu resposta: $(respostas)"
[ -z "$(ls .trilha | grep recarregar)" ] && certo "nenhum banco ficou por carregar" || fal "ficou: $(ls .trilha)"

# o pedido do restaurar-momento nao pode levar a resposta que o aluno gravou depois dele
passo make restaurar-momento SIM=1
redis SET resposta:teste marca >/dev/null
neo4j 'CREATE (:Resposta {etapa: 0, valor: 1})' >/dev/null
passo make subir
for b in redis neo4j; do
  grep -q "há resposta sua gravada, e nada foi apagado" "$saida" && grep -q "make seed-$b\$" "$saida" \
    && certo "$b: o make subir avisa e ensina o make seed-$b" || fal "$b: o make subir não avisou"
done
[ "$(tem Redis)$(tem Neo4j)" = 11 ] && certo "Redis e Neo4j: a resposta gravada depois do pedido continua lá" || fal "o make subir apagou resposta do Redis ou do Neo4j"
passo make seed-redis
passo make seed-neo4j
[ "$(tem Redis)$(tem Neo4j)" = 00 ] && certo "Redis e Neo4j: o make seed, pedido, recarrega" || fal "o make seed não recarregou"
passo make subir
[ "$(grep -c "já carregado" "$saida")" = 5 ] && certo "os cinco bancos completos" || fal "sobrou banco por carregar"
passo make validar

echo
[ "$falhas" = 0 ] && echo "✅ parar e voltar não apaga nada" || echo "❌ $falhas item(ns)"
[ "$falhas" = 0 ]
