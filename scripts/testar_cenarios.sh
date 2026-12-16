#!/usr/bin/env bash
# ==========================================================================
# (manutencao) testa os chamados do dia a dia, do jeito que o aluno faria:
#
#   make testar-cenarios            abre, reprova, pede as 3 dicas e desfaz cada chamado
#   make testar-cenarios s=PASTA    e tambem roda PASTA/<c>.sh (a solucao) e confere que passa
#
# As solucoes NAO ficam neste repositorio, que e publico. O estado do aluno
# (.cenarios/ e chamados/) e guardado antes e devolvido no fim. Os chamados
# pedem as etapas 2 a 4 feitas (MongoDB, Redis e Neo4j no ar e populados).
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.."
S="${1:-}"
[ -z "$S" ] || S=$(cd "$S" && pwd)
guarda=$(mktemp -d)
for x in .cenarios chamados; do [ -e "$x" ] && cp -a "$x" "$guarda/"; done
falhas=0
fal() { echo "  ❌ $*"; falhas=$((falhas + 1)); }
ultima() { sed 's/\x1b\[[0-9;]*m//g' | grep -v '^make' | grep -v '^\s*$' | tail -1; }

bash scripts/cenario.sh abrir 0 >/dev/null
for c in j1 j2 j3 p1 p2 p3 s1 s2 s3; do
  [ -d "cenarios/$c" ] || continue
  for f in chamado.md dica1.md dica2.md dica3.md abrir.sh desfazer.sh conferir.sh; do
    [ -f "cenarios/$c/$f" ] || fal "$c: falta cenarios/$c/$f"
  done
  grep -q '^\*\*De:\*\*' "cenarios/$c/chamado.md" || fal "$c: o chamado.md não tem **De:**"
  bash scripts/cenario.sh conferir "$c" >/dev/null 2>&1 && fal "$c: a conferência passou com o chamado fechado"
  if ! saida=$(bash scripts/cenario.sh abrir "$c" 2>&1); then fal "$c: não abriu: $(echo "$saida" | ultima)"; continue; fi
  if saida=$(bash scripts/cenario.sh conferir "$c" 2>&1); then fal "$c: a conferência passou sem resolver"
  else echo "  ✅ $c reprova o problema: $(echo "$saida" | ultima)"; fi
  for n in 1 2 3; do bash scripts/cenario.sh dica "$c" >/dev/null || fal "$c: make dica falhou na dica $n"; done
  if [ -n "$S" ]; then
    if [ ! -f "$S/$c.sh" ]; then fal "$c: sem solução em $S/$c.sh"; continue; fi
    ( . "$S/$c.sh" )
    if saida=$(bash scripts/cenario.sh conferir "$c" 2>&1); then echo "  ✅ $c aprova a solução"
    else fal "$c: a solução não passou: $(echo "$saida" | ultima)"; fi
    [ -f "$S/$c.limpar.sh" ] && ( . "$S/$c.limpar.sh" )   # o que a solucao deixou e impediria reabrir
  fi
done
bash scripts/cenario.sh abrir 0 >/dev/null

rm -rf .cenarios chamados
cp -a "$guarda/." . 2>/dev/null
rm -rf "$guarda"
echo
if [ "$falhas" -gt 0 ]; then echo "❌ $falhas problema(s) nos chamados."; exit 1; fi
echo "✅ chamados testados${S:+ com as soluções}."
