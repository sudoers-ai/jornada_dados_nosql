#!/usr/bin/env bash
# Cores e funcoes usadas pelo status.sh e pelo conferir.sh.
# Tudo aqui so LE o ambiente: nenhum container e criado, parado ou alterado.
V="\033[92m"; A="\033[93m"; R="\033[91m"; C="\033[90m"; N="\033[1m"; F="\033[0m"

# servicos do docker-compose.yml (o nome usado em `make logs s=NOME`)
BANCOS="mongodb redis neo4j cassandra clickhouse"
EXTRAS="streamlit metabase"
REDE_LAKE="${REDE_LAKE:-jornada_dados_app_network}"   # a rede do outro repositorio (integracao/)

container() {
  case "$1" in
    mongodb)    echo sudoers_mongo ;;
    redis)      echo sudoers_redis ;;
    neo4j)      echo sudoers_neo4j ;;
    cassandra)  echo sudoers_cassandra ;;
    clickhouse) echo sudoers_clickhouse ;;
    streamlit)  echo sudoers_viz ;;
    metabase)   echo sudoers_metabase ;;
  esac
}

# o volume onde cada banco guarda os dados (nome dado no docker-compose.yml)
volume() {
  case "$1" in
    mongodb) echo mongo_data ;; redis) echo redis_data ;; neo4j) echo neo4j_data ;;
    cassandra) echo cassandra_data ;; clickhouse) echo clickhouse_data ;;
  esac
}

# estado de um servico:
#   healthy   no ar e saudavel          starting  ainda iniciando
#   unhealthy no ar, mas doente         running   no ar (servico sem healthcheck)
#   exited    parado                    ausente   nao existe (nunca subiu, ou foi derrubado)
saude() {
  local e
  e=$(docker inspect -f '{{if eq .State.Status "running"}}{{if .State.Health}}{{.State.Health.Status}}{{else}}running{{end}}{{else}}{{.State.Status}}{{end}}' "$(container "$1")" 2>/dev/null | tr -d '[:space:]')
  echo "${e:-ausente}"
}

# o container esta no ar, mas sem nenhuma rede Docker? (docs/faq.md, item 2)
sem_rede() {
  local redes
  redes=$(docker inspect -f '{{range $k,$v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$(container "$1")" 2>/dev/null)
  [ -z "${redes// }" ]
}

# o banco esta ligado a rede do jornada_dados COM o apelido de servico? (integracao/)
ligado_ao_lake() {
  docker inspect -f "{{with index .NetworkSettings.Networks \"$REDE_LAKE\"}}{{range .Aliases}}{{.}} {{end}}{{end}}" \
    "$(container "$1")" 2>/dev/null | tr ' ' '\n' | grep -qx "$1"
}

# Junta o que so se enxerga daqui de fora (o Docker) nas variaveis TRILHA_*,
# que o tests/trilha.py le la de dentro do container de ferramentas.
coletar_estado() {
  local s projeto
  TRILHA_ESTADOS=""; TRILHA_VOLUMES=""; TRILHA_SEM_REDE=""; TRILHA_LAKE_LIGADOS=""; TRILHA_LAKE="fora"
  NO_AR=0
  projeto=$(docker compose config 2>/dev/null | sed -n 's/^name: *//p' | head -1)
  for s in $BANCOS $EXTRAS; do
    st=$(saude "$s")
    TRILHA_ESTADOS="$TRILHA_ESTADOS${TRILHA_ESTADOS:+,}$s=$st"
    case "$st" in
      ausente) ;;
      *) NO_AR=$((NO_AR + 1))
         case "$st" in healthy|running|starting|unhealthy) sem_rede "$s" && TRILHA_SEM_REDE="$TRILHA_SEM_REDE${TRILHA_SEM_REDE:+,}$s" ;; esac ;;
    esac
  done
  for s in $BANCOS; do
    if [ -n "$(docker volume ls -q --filter "label=com.docker.compose.project=$projeto" \
                 --filter "label=com.docker.compose.volume=$(volume "$s")" 2>/dev/null)" ]; then
      TRILHA_VOLUMES="$TRILHA_VOLUMES${TRILHA_VOLUMES:+,}$s"
    fi
  done
  if docker network inspect "$REDE_LAKE" >/dev/null 2>&1; then
    TRILHA_LAKE="no_ar"
    for s in $BANCOS; do
      ligado_ao_lake "$s" && TRILHA_LAKE_LIGADOS="$TRILHA_LAKE_LIGADOS${TRILHA_LAKE_LIGADOS:+,}$s"
    done
  fi
}

docker_ok() {
  docker info >/dev/null 2>&1 && return 0
  echo; echo -e "  ${R}❌${F} O Docker não está respondendo. Ele está aberto? (make verificar)"; echo
  return 1
}

imagem_ok() {
  local proj
  proj=$(docker compose config 2>/dev/null | sed -n 's/^name: *//p' | head -1)
  proj=${proj:-$(basename "$PWD")}
  docker image inspect "${proj}-seeder" >/dev/null 2>&1 && return 0
  docker image inspect "${proj}_seeder" >/dev/null 2>&1 && return 0
  echo
  echo -e "  ${R}❌${F} A caixa de ferramentas ainda não foi baixada. Rode ${N}make instalar${F} (uma vez só)"
  echo -e "     ${C}É a imagem com os drivers dos cinco bancos; o make subir e o make tudo também a baixam.${F}"
  echo
  return 1
}

# roda o tests/trilha.py no container de ferramentas (o mesmo do make validar)
rodar_trilha() {
  local quieto=""
  docker compose --progress quiet version >/dev/null 2>&1 && quieto="--progress quiet"
  # shellcheck disable=SC2086
  docker compose $quieto run --rm \
    -e TRILHA_ESTADOS="$TRILHA_ESTADOS" -e TRILHA_VOLUMES="$TRILHA_VOLUMES" \
    -e TRILHA_SEM_REDE="$TRILHA_SEM_REDE" -e TRILHA_LAKE="$TRILHA_LAKE" \
    -e TRILHA_LAKE_LIGADOS="$TRILHA_LAKE_LIGADOS" \
    seeder python tests/trilha.py "$@"
}
