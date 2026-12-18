#!/usr/bin/env bash
# ==========================================================================
# make conferir e=N - "fiz certo?"
#
# Confere UMA etapa da trilha, item por item, olhando o ESTADO do ambiente
# (o que esta gravado nos bancos), e nao o que voce digitou. So le: nao
# altera nada. Cada ❌ diz, entre parenteses, qual trecho do roteiro resolve.
#
#   scripts/conferir.sh 0   ambiente                  (README.md)
#   scripts/conferir.sh 1   gerador                   (gerador/README.md)
#   scripts/conferir.sh 2   MongoDB, documento        (mongodb/README.md)
#   scripts/conferir.sh 3   Redis, chave-valor        (redis/README.md)
#   scripts/conferir.sh 4   Neo4j, grafo              (neo4j/README.md)
#   scripts/conferir.sh 5   Cassandra, wide-column    (cassandra/README.md)
#   scripts/conferir.sh 6   ClickHouse, colunar       (clickhouse/README.md)
#   scripts/conferir.sh 7   integracao (opcional)     (integracao/README.md)
#   scripts/conferir.sh 8   dataviz                   (viz/README.md)
#   scripts/conferir.sh 9   réplica e consistência    (replica/README.md)
#
# As conferencias em si estao em tests/trilha.py, que reaproveita as do
# `make validar` (tests/validar.py), banco por banco.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh

e="${1:-}"
case "$e" in
  [0-9]) ;;
  *)
    echo "uso: make conferir e=N   (N é a etapa, de 0 a 9)"
    echo "     0 ambiente | 1 gerador | 2 mongodb | 3 redis | 4 neo4j"
    echo "     5 cassandra | 6 clickhouse | 7 integração (opcional) | 8 dataviz"
    echo "     9 réplica e consistência (Redis)"
    exit 1 ;;
esac

docker_ok || exit 1
imagem_ok || exit 1

# O banco da etapa acabou de subir (ou de reiniciar) e ainda esta iniciando?
# Espera por ele, em vez de reprovar a etapa por alguns segundos de diferenca.
case "$e" in 2) alvo=mongodb ;; 3) alvo=redis ;; 4) alvo=neo4j ;; 5) alvo=cassandra ;; 6) alvo=clickhouse ;; *) alvo="" ;; esac
if [ -n "$alvo" ] && [ "$(saude "$alvo")" = starting ]; then
  inicio=$(date +%s)
  while [ "$(saude "$alvo")" = starting ] && [ $(( $(date +%s) - inicio )) -lt "${LIMITE:-240}" ]; do
    echo -ne "\r  ${A}⏳${F} esperando o $alvo ficar pronto ... ${C}$(( $(date +%s) - inicio ))s${F}   "
    sleep 2
  done
  echo -e "\r                                                        \r\c"
fi

coletar_estado

rodar_trilha conferir "$e"
