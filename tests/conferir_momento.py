#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
conferir_momento.py - confere que o momento entregue (imagem liga-dados) bate
com o universo que este curso gera.

O momento chega numa imagem so de dados (ghcr.io/sudoers-ai/liga-dados:<MOMENTO>),
e entregue em /momento e descrito em MOMENTO.json. Este curso popula os 5 bancos
a partir do gerador canonico (gerador/liga_sudoers_gen.py), que e copia fiel do
mesmo gerador que congelou o momento. Aqui conferimos que os dois contam a mesma
coisa: pessoas, produtos, pedidos, itens, eventos, reviews, aneis e fraude.

Chamado por:  make conferir-momento  (via liga.mk)
    python tests/conferir_momento.py          -> confere os numeros, 0 se batem
    python tests/conferir_momento.py --nome    -> imprime so o nome do momento

So LE. Nao altera nenhum banco. Imprime nome do item e OK/divergente (os
numeros do momento sao os numeros-ancora publicos da Liga, nao segredo).
"""
import glob
import json
import os
import sys

sys.path.insert(0, "/app")
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

V, R, A, F = "\033[92m", "\033[91m", "\033[93m", "\033[0m"

# chaves do resumo que comparamos entre o MOMENTO.json e o gerador
CHAVES = (
    "semente", "categorias", "produtos", "pessoas", "dispositivos",
    "pedidos", "itens_pedidos", "eventos_clickstream", "reviews",
    "pedidos_fraudulentos", "taxa_fraude_pct", "aneis_fraude",
    "fraude_por_motivo",
)


def achar_momento_json():
    base = os.getenv("LIGA_MOMENTO_DIR", "/momento")
    momento = os.getenv("MOMENTO", "")
    candidatos = []
    if momento:
        candidatos.append(os.path.join(base, momento, "MOMENTO.json"))
    candidatos += sorted(glob.glob(os.path.join(base, "*", "MOMENTO.json")))
    for c in candidatos:
        if os.path.isfile(c):
            return c
    return None


def main(argv):
    so_nome = "--nome" in argv
    caminho = achar_momento_json()
    if not caminho:
        if not so_nome:
            print("  %sX nao achei o momento em /momento. A imagem liga-dados subiu? (make instalar)%s" % (R, F))
        return 1
    with open(caminho, encoding="utf-8") as fh:
        mj = json.load(fh)

    if so_nome:
        print(mj.get("nome", ""))
        return 0

    from gerador.liga_sudoers_gen import gerar_universo
    u = gerar_universo(
        semente=int(os.getenv("SEMENTE", 42)),
        n_pessoas=int(os.getenv("N_PESSOAS", 500)),
        n_produtos=int(os.getenv("N_PRODUTOS", 200)),
        n_pedidos=int(os.getenv("N_PEDIDOS", 5000)),
    )
    rg = u.resumo()
    rm = mj.get("resumo", {})

    falhas = 0
    print("  momento %s (semente %s)" % (mj.get("nome", "?"), mj.get("semente", "?")))
    for k in CHAVES:
        if k not in rm or k not in rg:
            continue
        ok = rm[k] == rg[k]
        marca = "%s OK %s" % (V, F) if ok else "%sX  %s" % (R, F)
        print("    %s %s" % (marca, k))
        if not ok:
            falhas += 1
    if falhas:
        print("  %sX o momento entregue nao bate com o gerador do curso (%d item(ns)).%s" % (R, falhas, F))
        return 1
    print("  %sOK o momento %s bate com o gerador do curso.%s" % (V, mj.get("nome", "?"), F))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
