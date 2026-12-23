#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
conferir_atualizar.py - o make atualizar recusa com chamado aberto?

Ferramenta de quem MANTEM o repositorio. Roda sem Docker e sem rede. O make
atualizar (liga.mk) troca a versao e recarrega os dados, e por isso recusa
quando ha um chamado aberto. O liga.mk procura o estado em .cenarios.json, mas
este curso o guarda em .cenarios/<c>.aberto (scripts/cenario.sh); quem olha la
e o guarda-chamados, do Makefile.

O teste roda o make atualizar numa copia, com um "docker" de mentira que so
anota as chamadas: com chamado aberto, ele tem de recusar ANTES de trocar a
versao ou mexer no Docker; sem chamado aberto, tem de seguir; se o download
falhar, tem de deixar a versao como estava.

    python3 tests/conferir_atualizar.py

Sai com 0 se os casos passam, 1 se nao.
"""
import os
import shutil
import subprocess
import sys
import tempfile

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AVISO = "Feche o chamado antes: make cenario c=0"      # ensina a sair
RESSALVA = "o que foi feito no banco para o chamado pode ser apagado"
SEM_REDE = "Nada mudou: o curso segue na versão que você já tinha"
TRAVA = "FAMILIA=2026.1\nMOMENTO=v0-antigo\n"      # a versao que o aluno tinha


def atualizar(aberto, sem_rede=False):
    """Roda o make atualizar; devolve (codigo, saida, a trava depois, as chamadas ao docker que mexem em algo)."""
    tmp = tempfile.mkdtemp(prefix="conferir_atualizar_")
    try:
        for nome in ("Makefile", "liga.mk", "liga.versao"):
            shutil.copy(os.path.join(RAIZ, nome), tmp)
        shutil.copytree(os.path.join(RAIZ, "ferramentas", "liga-nosql"), os.path.join(tmp, "ferramentas", "liga-nosql"))
        with open(os.path.join(tmp, ".liga.lock"), "w", encoding="utf-8") as f:
            f.write(TRAVA)
        os.makedirs(os.path.join(tmp, ".cenarios"))
        with open(os.path.join(tmp, ".cenarios", "j1.aberto" if aberto else "j1.dicas"), "w", encoding="utf-8") as f:
            f.write("1\n")
        os.makedirs(os.path.join(tmp, "bin"))
        docker = os.path.join(tmp, "bin", "docker")
        with open(docker, "w", encoding="utf-8") as f:
            f.write('#!/bin/sh\necho "$*" >> "$CHAMADAS"\n'
                    'case "$SEM_REDE $*" in "1 "*pull*|"1 image inspect"*) exit 1 ;; esac\n')
        os.chmod(docker, 0o755)
        chamadas = os.path.join(tmp, "chamadas")
        env = {k: v for k, v in os.environ.items() if k not in ("FAMILIA", "MOMENTO", "MAKEFLAGS", "MAKELEVEL")}
        env.update(PATH=os.path.join(tmp, "bin") + os.pathsep + env["PATH"], CHAMADAS=chamadas,
                   SEM_REDE="1" if sem_rede else "")
        p = subprocess.run(["make", "atualizar"], cwd=tmp, env=env, stdin=subprocess.DEVNULL,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        with open(os.path.join(tmp, ".liga.lock"), encoding="utf-8") as f:
            trava = f.read()
        mexeu = []
        if os.path.isfile(chamadas):
            with open(chamadas, encoding="utf-8") as f:
                mexeu = [l.strip() for l in f if l.strip() != "compose config"]
        return p.returncode, p.stdout, trava, mexeu
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    falhas = 0
    rc, saida, trava, mexeu = atualizar(aberto=True)
    segue = atualizar(aberto=False)
    caiu = atualizar(aberto=False, sem_rede=True)
    for nome, ok in (
            ("com chamado aberto: recusa e ensina a sair", rc != 0 and AVISO in saida and RESSALVA in saida),
            ("com chamado aberto: nao troca a versao nem mexe no Docker", trava == TRAVA and not mexeu),
            ("download falhou: diz isso e nao troca a versao", caiu[0] != 0 and SEM_REDE in caiu[1] and caiu[2] == TRAVA),
            ("sem chamado aberto: atualiza", segue[0] == 0 and AVISO not in segue[1] and segue[2] != TRAVA and segue[3])):
        print("  %s %s" % ("OK" if ok else "X ", nome))
        falhas += not ok
    print("conferir_atualizar: %s" % ("REPROVADO" if falhas else "aprovado"))
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
