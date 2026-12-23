#!/usr/bin/env bash
# O make ferramentas (e o make instalar) nao conseguiu baixar os dados da Liga ou montar a
# caixa de ferramentas: o que dizer ao aluno, e da para seguir? Chamado pelo Makefile, que
# exporta FAMILIA, MOMENTO e LIGA_CAIXA (a versao da caixa que o curso pede).
#   1. o Docker responde? senao, o problema e ele, e nao a internet;
#   2. os dados e a caixa (que nao seja de outra versao) ja estao neste computador? avisa e segue
#      (e diz quais bancos ainda faltam baixar);
#   3. senao, tenta mais uma vez e, se falhar, diz o motivo e para com erro.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/comum.sh
DADOS="ghcr.io/sudoers-ai/liga-dados:$MOMENTO"
BANCOS_DO_CURSO="--profile documento --profile chavevalor --profile grafo --profile widecolumn --profile colunar"

tem() { docker image inspect "$1" >/dev/null 2>&1; }

# a versao gravada na caixa deste computador (vazia: a caixa e de antes da etiqueta)
versao_da_caixa() {
  local proj
  proj=$(docker compose config 2>/dev/null | sed -n 's/^name: *//p' | head -1)
  docker image inspect -f '{{index .Config.Labels "liga.caixa"}}' "${proj:-$(basename "$PWD")}-seeder" 2>/dev/null
}

# ha uma caixa, e ela nao e de outra versao? A de antes da etiqueta vale: quem ja tinha o curso segue
caixa_serve() {
  local versao
  imagem_ok >/dev/null || return 1
  versao=$(versao_da_caixa)
  [ -z "$versao" ] || [ "$versao" = "$LIGA_CAIXA" ]
}

docker_ok || exit 1
if tem "$DADOS" && caixa_serve; then
  echo
  echo -e "  ${A}⚠️  Não consegui baixar as ferramentas da Jornada agora.${F}"
  echo "     Mas elas já estão neste computador: vou seguir com as que você tem."
  faltam=""
  for i in $(docker compose $BANCOS_DO_CURSO config --images 2>/dev/null | sort -u); do
    tem "$i" || faltam="$faltam $i"
  done
  if [ -n "$faltam" ]; then
    echo "     Atenção: estes bancos ainda não foram baixados, e para subi-los você vai precisar de internet:"
    for i in $faltam; do echo "       $i"; done
  fi
  echo
  exit 0
fi

echo
echo "  O download falhou. Tentando mais uma vez..."
log=$(mktemp); trap 'rm -f "$log"' EXIT
{ docker compose pull liga-dados && docker compose build seeder; } 2>&1 | tee "$log" && exit 0

# deu errado de novo: por que?
if grep -qiE 'no space left|not enough space|disk quota' "$log"; then
  echo
  echo -e "  ${R}❌${F} O disco está cheio: as ferramentas da Jornada não couberam."
  echo "     Libere uns 6 GB (lixeira e downloads antigos são um bom começo) e rode de novo: make instalar."
  echo "     Para ver quanto o Docker ocupa: docker system df"
  echo
  exit 1
fi
docker_ok || exit 1
echo
echo -e "  ${R}❌${F} Não consegui baixar as ferramentas da Jornada."
echo "     Confira a sua internet e rode de novo: make instalar."
echo "     Se continuar, avise na Recepção da Liga."
motivo=$(grep -iE 'error|denied|timeout|unknown|failed|not found' "$log" | tail -1 | cut -c1-200)
[ -n "$motivo" ] && echo -e "     ${C}O Docker disse: $motivo${F}"
if imagem_ok >/dev/null && ! caixa_serve; then
  echo "     A caixa de ferramentas que está neste computador é de uma versão anterior, por isso não serve."
fi
echo
exit 1
