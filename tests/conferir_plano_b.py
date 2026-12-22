#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
conferir_plano_b.py - com o registro de imagens fora do ar, o make instalar
chega ao plano B e avisa o aluno?

Ferramenta de quem MANTEM o repositorio. Roda sem Docker e sem rede: monta uma
copia do curso com um "docker" de mentira, que recusa baixar do ghcr.io e guarda
num arquivo as imagens que "existem" no computador.

    python3 tests/conferir_plano_b.py

Sai com 0 se os casos passam, 1 se nao.
"""
import os
import shutil
import subprocess
import sys
import tempfile

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE, DADOS = "ghcr.io/sudoers-ai/liga-base:2027.1", "ghcr.io/sudoers-ai/liga-dados:v1-padrao-2026-09"
CAIXA = "curso-seeder"          # a imagem montada pelo "docker compose build seeder"
AVISO = "Não consegui baixar as ferramentas da Jornada"

# FORA=1: o registro nao responde. CONSTROI=1: o docker build funciona.
DOCKER = r"""#!/bin/sh
echo "$*" >> "$ESTADO/chamadas"
case "$*" in
  "compose config") echo "name: curso" ;;
  *pull*liga-dados*) [ "$FORA" = 1 ] && { echo "Error: ghcr.io: i/o timeout" >&2; exit 1; }; exit 0 ;;
  "image inspect "*) grep -qxF "$3" "$ESTADO/imagens" ;;
  "build -t "*) [ "$CONSTROI" = 1 ] || exit 1; echo "$3" >> "$ESTADO/imagens" ;;
esac
"""


def instalar(imagens, fora, constroi):
    tmp = tempfile.mkdtemp(prefix="conferir_plano_b_")
    try:
        for nome in ("Makefile", "liga.mk", "liga.versao", ".env.example"):
            shutil.copy(os.path.join(RAIZ, nome), tmp)
        for nome in ("scripts", os.path.join("ferramentas", "familia")):
            shutil.copytree(os.path.join(RAIZ, nome), os.path.join(tmp, nome))
        os.makedirs(os.path.join(tmp, "bin"))
        docker = os.path.join(tmp, "bin", "docker")
        with open(docker, "w", encoding="utf-8") as f:
            f.write(DOCKER)
        os.chmod(docker, 0o755)
        with open(os.path.join(tmp, "imagens"), "w", encoding="utf-8") as f:
            f.write("".join(i + "\n" for i in imagens))
        env = {k: v for k, v in os.environ.items() if k not in ("FAMILIA", "MOMENTO", "MAKEFLAGS", "MAKELEVEL")}
        env.update(PATH=os.path.join(tmp, "bin") + os.pathsep + env["PATH"], ESTADO=tmp,
                   FORA="1" if fora else "0", CONSTROI="1" if constroi else "0")
        p = subprocess.run(["make", "instalar"], cwd=tmp, env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, universal_newlines=True)
        with open(os.path.join(tmp, "chamadas"), encoding="utf-8") as f:
            return p.returncode, p.stdout, f.read()
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    falhas = []

    def caso(nome, ok, saida):
        print("  %s %s" % ("OK" if ok else "X ", nome))
        if not ok:
            falhas.append(nome)
            print("\n".join("      | " + l for l in saida.splitlines()[-12:]))

    rc, s, c = instalar([], fora=False, constroi=False)
    caso("registro no ar: instala sem falar em plano B", rc == 0 and AVISO not in s, s)

    rc, s, c = instalar([DADOS, CAIXA], fora=True, constroi=False)
    caso("registro fora, imagens ja no computador: avisa e segue",
         rc == 0 and AVISO in s and "vou seguir com as que você tem" in s and "build -t" not in c, s)

    rc, s, c = instalar([DADOS], fora=True, constroi=True)
    caso("registro fora, falta a caixa: constroi da copia local e termina bem",
         rc == 0 and AVISO in s and "build -t " + BASE in c and "compose build seeder" in c and "Plano B pronto" in s, s)

    rc, s, c = instalar([], fora=True, constroi=False)
    caso("registro fora e a construcao falha: diz o que falta e sai com erro",
         rc != 0 and "build -t" in c and "O plano B não deu conta" in s and DADOS in s and "Plano B pronto" not in s, s)

    print("conferir_plano_b: %s" % ("REPROVADO" if falhas else "aprovado"))
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
