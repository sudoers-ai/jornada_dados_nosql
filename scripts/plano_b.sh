#!/usr/bin/env bash
# Plano B do make ferramentas (e do make instalar): o registro de imagens (ghcr.io)
# nao entregou os dados da Liga. Chamado pelo Makefile, que exporta FAMILIA e MOMENTO.
#   1. a caixa de ferramentas e os dados ja estao neste computador? segue com eles;
#   2. senao, constroi a familia da copia local (make liga-construir, do liga.mk);
#   3. confere o que ficou pronto: se deu, monta a caixa; se faltou, diz o que falta
#      e sai com erro.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/comum.sh
BASE="ghcr.io/sudoers-ai/liga-base:$FAMILIA"
DADOS="ghcr.io/sudoers-ai/liga-dados:$MOMENTO"

tem() { docker image inspect "$1" >/dev/null 2>&1; }
faltando() {
  local i
  for i in "$BASE" "$DADOS"; do tem "$i" || echo "$i"; done
}

echo
echo -e "  ${A}⚠️  Não consegui baixar as ferramentas da Jornada${F}: o registro de imagens (ghcr.io)"
echo "     está fora do ar, ou a sua internet caiu."
if tem "$DADOS" && imagem_ok >/dev/null; then
  echo -e "  ${V}✅${F} Elas já estão guardadas neste computador: vou seguir com as que você tem."
  echo
  exit 0
fi

if [ -n "$(faltando)" ]; then
  echo "  Plano B: vou construir da cópia que veio com o curso (ferramentas/familia/)."
  echo "  Leva alguns minutos."
  echo
  make --no-print-directory liga-construir
fi
falta=$(faltando)
echo
if [ -n "$falta" ]; then
  echo -e "  ${R}❌${F} O plano B não deu conta. Ainda falta:"
  for i in $falta; do echo "       $i"; done
  echo "     Sem isso o curso não roda. Nada do que você já fez foi perdido."
  echo -e "     Espere um pouco e tente de novo: ${N}make instalar${F}"
  echo
  exit 1
fi
docker compose build seeder || exit 1
echo -e "  ${V}✅${F} Plano B pronto: a caixa de ferramentas foi montada neste computador."
echo
