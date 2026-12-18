#!/usr/bin/env bash
# ==========================================================================
# Os chamados do dia a dia: um problema de verdade, criado no seu ambiente.
#
#   make cenario c=j1     abre o chamado j1 (cria o problema e mostra o pedido)
#   make dica c=j1        a proxima dica (sao 3: onde olhar, o que esta errado,
#                         como resolver)
#   make conferir c=j1    resolveu? sem estragar o resto?
#   make cenarios         os chamados: abertos, resolvidos e as dicas vistas
#   make cenario c=0      desfaz os chamados abertos (os seus arquivos ficam)
#
# Cada chamado e uma pasta em cenarios/<c>/ (veja cenarios/README.md). O
# estado fica em .cenarios/, fora do git. O repositorio nao sabe de moedas:
# o relogio e as moedas sao da Jornada.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh

ESTADO=.cenarios
ORDEM="j1 j2 j3 p1 p2 p3 s1 s2 s3"
mkdir -p "$ESTADO"

# negrito de verdade (bytes), para o sed do md(); \140 e a crase
NB=$(printf '\033[1m'); NF=$(printf '\033[0m'); CRASE=$(printf '\140')

existentes() { local c; for c in $ORDEM; do [ -f "cenarios/$c/chamado.md" ] && echo "$c"; done; return 0; }
existe()     { [ -n "$1" ] && [ -f "cenarios/$1/chamado.md" ]; }
titulo()     { sed -n 's/^# //p' "cenarios/$1/chamado.md" | head -1; }
agora()      { date +%Y-%m-%dT%H:%M:%S; }
md() {   # markdown simples, legivel no terminal
  sed -E -e '/^[[:space:]]*<!--.*-->[[:space:]]*$/d' -e "s/^#+ (.*)/${NB}\1${NF}/" -e "s/\*\*([^*]+)\*\*/${NB}\1${NF}/g" \
         -e 's/^>/│/' -e 's/^/  /' "$1" | tr -d "$CRASE"
}
desconhecido() {
  echo -e "${R}❌ Chamado desconhecido: ${1:-(vazio)}.${F} Os que existem: $(existentes | tr '\n' ' ')"
  exit 1
}

# ---- o que os scripts de cada chamado (abrir.sh, desfazer.sh, conferir.sh) usam
FALHAS=""
passou() { echo -e "  ${V}✅${F} $*"; }
falhou() { echo -e "  ${R}❌${F} $*"; [ -n "$FALHAS" ] || FALHAS="$*"; }
recusa() { echo; echo -e "${R}❌ $*${F}"; exit 1; }          # falta um pre-requisito
perfil() { case "$1" in mongodb) echo documento ;; redis) echo chavevalor ;; neo4j) echo grafo ;; cassandra) echo widecolumn ;; *) echo tudo ;; esac; }
precisa_no_ar() {   # servicos do comum.sh: mongodb, redis, neo4j...
  local s e fora="" subir=""
  for s in "$@"; do
    e=$(saude "$s"); [ "$e" = healthy ] || [ "$e" = running ] || { fora="$fora $s"; subir="$subir make $(perfil "$s");"; }
  done
  [ -z "$fora" ] || recusa "Fora do ar:$fora. Suba com:${subir%;}   (e veja: make status)"
}
# os tres bancos dos chamados, com as senhas do docker-compose.yml
SENHA="${SUDOERS_PASS:-sudoers}"; NEO="${NEO4J_AUTH:-neo4j/sudoers123}"
redis_cmd() { docker exec sudoers_redis redis-cli -a "$SENHA" --no-auth-warning "$@" 2>/dev/null; }
mongo_js()  { docker exec sudoers_mongo mongosh --quiet -u "${SUDOERS_USER:-sudoers}" -p "$SENHA" --authenticationDatabase admin liga_sudoers --eval "$1" 2>/dev/null; }
cypher()    { docker exec sudoers_neo4j cypher-shell -u "${NEO%%/*}" -p "${NEO#*/}" --format plain "$1" 2>/dev/null | tail -n +2 | tr -d '"'; }
# o Cassandra (Senior): cql devolve a saida do cqlsh, com o erro; cql_json, as linhas de um SELECT JSON;
# cql_csv "ks.tabela (col1, col2)", a tabela inteira em CSV (o COPY do cqlsh, sem cabecalho)
cql()       { docker exec sudoers_cassandra cqlsh -e "$1" 2>&1; }
cql_json()  { cql "$1" | sed -n 's/^ *\({.*}\) *$/\1/p'; }
cql_csv()   { docker exec sudoers_cassandra sh -c "cqlsh -e \"COPY $1 TO '/tmp/cenario.csv'\" >/dev/null 2>&1 && cat /tmp/cenario.csv; rm -f /tmp/cenario.csv" | tr -d '\r'; }
cql_trilha() {   # as contagens das tabelas da etapa 5, para conferir que o chamado nao estragou a trilha
  local t n
  for t in pedidos_por_pessoa eventos_por_pessoa eventos_por_dia; do
    n=$(cql_json "SELECT JSON count(*) AS n FROM liga_sudoers.$t" | grep -oE '[0-9]+')
    printf '%s=%s ' "$t" "${n:-?}"
  done
}
# um arquivo do aluno em chamados/: guarda a versao anterior, se for diferente
entregar() {   # entregar <arquivo> <conteudo>
  mkdir -p chamados
  if [ -f "$1" ] && [ "$(cat "$1")" != "$2" ]; then
    cp "$1" "${1%.*}.anterior.${1##*.}"
    echo -e "  ${C}A versão que você tinha de $1 ficou em ${1%.*}.anterior.${1##*.}${F}"
  fi
  printf '%s\n' "$2" > "$1"
}

# -------------------------------------------------------------- comandos
abrir() {
  local c="$1" x feitos=""
  if [ "$c" = 0 ]; then
    for x in $(existentes); do
      [ -f "$ESTADO/$x.aberto" ] || continue
      ( CHAMADO=$x; . "cenarios/$x/desfazer.sh" )
      rm -f "$ESTADO/$x.aberto"; feitos="$feitos $x"
    done
    if [ -z "$feitos" ]; then echo "  Nenhum chamado aberto. Para ver todos: make cenarios"; return 0; fi
    echo -e "${V}✅ Desfeito(s):$feitos.${F} Os seus arquivos em chamados/ continuam lá."
    return 0
  fi
  existe "$c" || desconhecido "$c"
  if [ -f "cenarios/$c/consulta.sql" ]; then
    mkdir -p chamados
    if [ -f "chamados/$c.sql" ] && ! cmp -s "chamados/$c.sql" "cenarios/$c/consulta.sql"; then
      cp "chamados/$c.sql" "chamados/$c.anterior.sql"
      echo -e "  ${C}A versão que você tinha de chamados/$c.sql ficou em chamados/$c.anterior.sql${F}"
    fi
    cp "cenarios/$c/consulta.sql" "chamados/$c.sql"
  fi
  ( CHAMADO=$c; . "cenarios/$c/abrir.sh" ) || exit 1
  agora > "$ESTADO/$c.aberto"
  rm -f "$ESTADO/$c.resolvido"
  echo
  md "cenarios/$c/chamado.md"
  echo
  echo -e "  ${N}✅ Conferir:${F} make conferir c=$c      ${N}💡 Travou?${F} make dica c=$c"
  echo
  echo -e "${V}✅ Chamado $c aberto.${F}"
}

dica() {
  local c="$1" n i
  existe "$c" || desconhecido "$c"
  if [ ! -f "$ESTADO/$c.aberto" ] && [ ! -f "$ESTADO/$c.resolvido" ]; then
    echo -e "${R}❌ Abra o chamado primeiro:${F} make cenario c=$c"; exit 1
  fi
  n=$(cat "$ESTADO/$c.dicas" 2>/dev/null || echo 0)
  if [ "$n" -ge 3 ]; then
    echo "  Você já viu as 3 dicas. Aqui estão de novo:"; echo
    for i in 1 2 3; do md "cenarios/$c/dica$i.md"; echo; done
    return 0
  fi
  n=$((n + 1))
  echo; md "cenarios/$c/dica$n.md"; echo
  echo "$n" > "$ESTADO/$c.dicas"
  if [ "$n" -lt 3 ]; then echo -e "  ${C}(dica $n de 3; a próxima: make dica c=$c)${F}"; else echo -e "  ${C}(dica 3 de 3)${F}"; fi
}

listar() {
  local nivel l nome deste c s d
  echo; echo -e "  ${N}Chamados do dia a dia${F}  ${C}(abra um com: make cenario c=j1)${F}"
  for nivel in "j:🟢 Júnior" "p:🟡 Pleno" "s:🔴 Sênior"; do
    l=${nivel%%:*}; nome=${nivel#*:}; echo
    deste=$(existentes | grep "^$l" || true)
    if [ -z "$deste" ]; then echo -e "  $nome  ${C}(ainda não chegaram)${F}"; continue; fi
    echo "  $nome"
    for c in $deste; do
      if [ -f "$ESTADO/$c.resolvido" ]; then s="${V}✅ resolvido${F}"
      elif [ -f "$ESTADO/$c.aberto" ]; then s="${A}⏳ aberto${F}"
      else s="${C}—${F}"; fi
      d=$(cat "$ESTADO/$c.dicas" 2>/dev/null || echo 0)
      [ "$d" -gt 0 ] && s="$s ${C}· $d dica(s)${F}"
      echo -e "    $c  $(titulo "$c")  $s"
    done
  done
  echo
}

conferir() {
  local c="$1"
  existe "$c" || desconhecido "$c"
  if [ ! -f "$ESTADO/$c.aberto" ]; then
    echo -e "${R}❌ O chamado $c não está aberto. Abra com: make cenario c=$c${F}"; exit 1
  fi
  echo; echo -e "  ${N}$c${F} — $(titulo "$c")"
  CHAMADO=$c
  . "cenarios/$c/conferir.sh"
  echo
  if [ -n "$FALHAS" ]; then echo -e "${R}❌ Ainda não: $FALHAS${F}"; exit 1; fi
  agora > "$ESTADO/$c.resolvido"
  echo -e "${V}✅ Chamado $c resolvido.${F}"
}

case "${1:-}" in
  abrir|conferir)
    docker info >/dev/null 2>&1 || { echo -e "${R}❌ O Docker não está respondendo. Ele está aberto? (make verificar)${F}"; exit 1; }
    "$1" "$(echo "${2:-}" | tr 'A-Z' 'a-z')" ;;
  dica)   dica "$(echo "${2:-}" | tr 'A-Z' 'a-z')" ;;
  listar) listar ;;
  *) echo "uso: bash scripts/cenario.sh abrir|dica|conferir <c>   |   bash scripts/cenario.sh listar"; exit 2 ;;
esac
