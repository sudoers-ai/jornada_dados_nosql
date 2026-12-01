#!/usr/bin/env bash
# ==========================================================================
# make status - "onde eu parei?"
#
# Mostra os servicos e, para cada etapa da trilha, o que ja foi feito. E o
# comando do comeco de cada aula. So le: nao altera nada.
#
# Funciona nos dois jeitos de estudar: com a stack inteira (make tudo) ou
# com uma aula por vez (make aula a=...). Banco fora do ar nao e erro: e
# "nao esta no ar nesta aula".
#
# O detalhe de uma etapa, item por item:  make conferir e=N
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh

docker_ok || exit 1
coletar_estado

bola() {
  case "$(saude "$1")" in
    healthy|running) echo -ne "${V}●${F}" ;;
    starting)        echo -ne "${A}●${F}" ;;
    ausente)         echo -ne "${C}○${F}" ;;
    *)               echo -ne "${R}●${F}" ;;
  esac
}

echo
bancos_no_ar=0; linha=""; atencao=0
for s in $BANCOS; do
  st=$(saude "$s")
  [ "$st" = healthy ] && bancos_no_ar=$((bancos_no_ar + 1))
  case "$st" in healthy|ausente) ;; *) atencao=1 ;; esac
  linha="$linha${linha:+   }$(bola "$s") $s"
done
extras=""
for s in $EXTRAS; do
  case "$(saude "$s")" in healthy|running|ausente) ;; *) atencao=1 ;; esac
  extras="$extras${extras:+   }$(bola "$s") $s"
done

echo -e "  ${N}serviços${F}  $bancos_no_ar de 5 bancos no ar"
echo -e "   $linha   ${C}|${F}   $extras"
if [ "$atencao" = 1 ]; then
  echo -e "   ${C}● verde: no ar   ● amarelo: iniciando (espere e rode de novo)   ● vermelho: parado ou doente   ○ fora do ar${F}"
  echo -e "   ${C}Vermelho? make logs s=NOME mostra o motivo; a linha da etapa, abaixo, diz como voltar.${F}"
elif [ "$bancos_no_ar" -lt 5 ]; then
  echo -e "   ${C}● no ar   ○ fora do ar (é o normal para quem sobe uma aula por vez: make aula a=...)${F}"
fi
echo

imagem_ok || exit 0

rodar_trilha status
