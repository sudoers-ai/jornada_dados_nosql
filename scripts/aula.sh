#!/usr/bin/env bash
# ==========================================================================
# Prepara UMA aula: sobe so o profile do dia, popula e imprime o roteiro.
#
#   make aula a=grafo
#
# Existe para turma com maquina modesta. Em vez de subir 6 GB de stack para
# usar um banco so, o aluno sobe o do dia, faz a aula, e derruba no fim.
# ==========================================================================
set -uo pipefail

V="\033[92m"; A="\033[93m"; N="\033[1m"; C="\033[90m"; F="\033[0m"

AULA="${1:-}"

# Um `case`, e nao `declare -A`: o bash que vem no Mac (3.2) nao tem arrays associativos.
PROFILE=""; SEED=""; ALVO_Q=""; ETAPA=""; PASTA=""; TITULO=""; IDEIA=""; UI=""
dados_da_aula() {
  case "$1" in
    documento)
      PROFILE=documento; SEED=mongodb/seed_mongo.py; ALVO_Q=q-mongo; ETAPA=2; PASTA=mongodb
      TITULO="📄 Documento — MongoDB"
      IDEIA="Atributos que variam por categoria de produto. Um livro tem ISBN;
     um eletrônico tem voltagem. Nenhuma tabela acomoda isso bem."
      UI="Mongo Express: http://localhost:8091  (sudoers / sudoers)" ;;
    chavevalor)
      PROFILE=chavevalor; SEED=redis/seed_redis.py; ALVO_Q=q-redis; ETAPA=3; PASTA=redis
      TITULO="🔑 Chave-valor — Redis"
      IDEIA="O estado quente da decisão antifraude. Saber, em menos de 1 ms
     durante o checkout, se o cliente trocou de aparelho."
      UI="Sem UI — a aula é no redis-cli, e é melhor assim." ;;
    grafo)
      PROFILE=grafo; SEED=neo4j/seed_neo4j.py; ALVO_Q=q-neo4j; ETAPA=4; PASTA=neo4j
      TITULO="🕸️  Grafo — Neo4j"
      IDEIA="O anel de fraude. Cinco contas, cinco CPFs, o mesmo aparelho físico.
     Nenhuma regra de linha pega — a informação está na LIGAÇÃO."
      UI="Neo4j Browser: http://localhost:7474  (neo4j / sudoers123)  <- o 'aha' da aula" ;;
    widecolumn)
      PROFILE=widecolumn; SEED=cassandra/seed_cassandra.py; ALVO_Q=q-cassandra; ETAPA=5; PASTA=cassandra
      TITULO="🏛️  Wide-column — Cassandra"
      IDEIA="Modelagem por consulta. Você não modela os dados, modela as
     perguntas: uma tabela para cada uma."
      UI="Sem UI — a aula é no cqlsh." ;;
    colunar)
      PROFILE=colunar; SEED=clickhouse/seed_clickhouse.py; ALVO_Q=q-clickhouse; ETAPA=6; PASTA=clickhouse
      TITULO="📈 Colunar — ClickHouse"
      IDEIA="Agregação sobre tudo, em milissegundos. E por que 'colunar' aqui
     não é a mesma coisa que o Cassandra."
      UI="ClickHouse Play: http://localhost:8123/play  (sudoers / sudoers)" ;;
    *) PROFILE="" ;;
  esac
}
dados_da_aula "$AULA"

if [ -z "$PROFILE" ]; then
  echo
  echo "  Uso:  make aula a=<nome>"
  echo
  echo "  Aulas disponíveis:"
  for k in documento chavevalor grafo widecolumn colunar; do
    dados_da_aula "$k"
    printf "    %-12s %s\n" "$k" "$TITULO"
  done
  echo
  echo "  Exemplo:  make aula a=grafo"
  echo
  [ -n "$AULA" ] && { echo "  (aula '$AULA' não existe)"; echo; exit 1; }
  exit 0
fi

echo
printf "${N}═══ AULA: %s ═══${F}\n" "$TITULO"
echo
printf "${C}  A ideia do dia:${F}\n"
printf "     %s\n" "$IDEIA"
echo

# ---------------------------------------------------------------- preparar
printf "${N}1. Verificando o ambiente${F}\n"
bash scripts/verificar.sh rapido >/dev/null 2>&1 \
  && printf "   ${V}✅${F} Docker e Compose ok\n" \
  || { bash scripts/verificar.sh rapido; exit 1; }

printf "${N}2. Subindo só o profile '%s'${F}\n" "$PROFILE"
docker compose --profile "$PROFILE" up -d 2>&1 | grep -E "Creat|Start|Error" | sed 's/^/   /'

printf "${N}3. Esperando ficar pronto${F}\n"
bash scripts/esperar.sh || exit 1

printf "${N}4. Populando${F}\n"
# --se-preciso: quem volta para a aula continua com o que gravou (comum.py)
docker compose run --rm seeder python "$SEED" --se-preciso 2>&1 | grep -E "✅|❌|⚠️|make seed-|\.\.\.\.|⏳" | sed 's/^/   /'

# ----------------------------------------------------------------- roteiro
echo
printf "${N}═══ ROTEIRO DA AULA ═══${F}\n"
echo
printf "  ${N}Leitura${F} (comece por aqui)\n"
printf "     %s/README.md\n" "$PASTA"
echo
printf "  ${N}Consultas guiadas${F}\n"
printf "     make %s\n" "$ALVO_Q"
echo
printf "  ${N}Interface${F}\n"
printf "     %s\n" "$UI"
echo
printf "  ${N}Conferir que deu certo${F}\n"
printf "     make conferir e=%s   ${C}(a etapa desta aula, item por item)${F}\n" "$ETAPA"
printf "     make status         ${C}(o resumo da trilha inteira: onde você está)${F}\n"
echo
printf "  ${N}No fim da aula${F}\n"
printf "     docker compose --profile %s down   ${C}(libera a memória; os dados ficam)${F}\n" "$PROFILE"
echo
printf "  ${C}Travou?  make diagnostico   |   Erro conhecido?  docs/faq.md${F}\n"
echo
