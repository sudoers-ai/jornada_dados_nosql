#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
conferir_plano_b.py - quando o download falha, o make instalar diz a coisa certa?

Ferramenta de quem MANTEM o repositorio. Roda sem Docker e sem rede: monta uma
copia do curso com um "docker" de mentira. Ele so entrega as imagens do CATALOGO
(uma imagem que nao existe falha, como no registro de verdade), so acha no
computador as que cada caso guardou la, e recusa qualquer outro comando.

    python3 tests/conferir_plano_b.py

Sai com 0 se os casos passam, 1 se nao.
"""
import os
import shutil
import subprocess
import sys
import tempfile

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# As imagens publicadas que o curso usa. Trocou uma no docker-compose.yml? Confira que ela
# existe no registro e troque aqui.
BASE, DADOS = "ghcr.io/sudoers-ai/liga-base:2027.1", "ghcr.io/sudoers-ai/liga-dados:v1-padrao-2026-09"
OUTRAS = ["docker.io/mongo:7", "docker.io/mongo-express:1.0.2", "docker.io/redis:7-alpine", "docker.io/neo4j:5-community",
          "docker.io/cassandra:5.0", "docker.io/clickhouse/clickhouse-server:24.8"]
CAIXA = "curso-seeder"          # a imagem montada pelo "docker compose build seeder"
CATALOGO = [BASE, DADOS] + OUTRAS

INTERNET = "Confira a sua internet e rode de novo: make instalar."
RECEPCAO = "Se continuar, avise na Recepção da Liga."
SEGUE = "vou seguir com"

DOCKER = r'''#!/usr/bin/env python3
"""docker de mentira: so conhece as imagens do catalogo e as que "estao" no computador."""
import os, re, sys
E, C, a = os.environ["ESTADO"], os.environ["CASO"], sys.argv[1:]

def ler(n):
    with open(os.path.join(E, n), encoding="utf-8") as f:
        return dict((l.rstrip("\n").split(" ", 1) + [""])[:2] for l in f)

def guardar(img, etiqueta=""):
    d = ler("local"); d[img] = etiqueta
    with open(os.path.join(E, "local"), "w", encoding="utf-8") as f:
        f.writelines("%s %s\n" % x for x in d.items())

def sair(rc, texto=""):
    if texto:
        print(texto, file=sys.stderr if rc else sys.stdout)
    sys.exit(rc)

def rede(img):
    if C == "fora": sair(1, "Error response from daemon: Get https://ghcr.io/v2/: i/o timeout")
    if C == "disco": sair(1, "failed to register layer: write /usr/lib/x: no space left on device")
    if img not in ler("catalogo"): sair(1, "Error response from daemon: manifest unknown: " + img)

def servicos():
    s, nome, dentro = {}, None, False
    for l in open("docker-compose.yml", encoding="utf-8"):
        if re.match(r"[^\s#]", l): dentro = l.startswith("services:")
        m = re.match(r"  ([\w-]+):", l)
        if dentro and m: nome = m.group(1); s[nome] = [None, []]
        m = re.match(r"    image: (\S+)", l)
        if dentro and m:
            s[nome][0] = re.sub(r"\$\{(\w+):-([^}]*)\}", lambda v: os.environ.get(v.group(1)) or v.group(2), m.group(1))
        m = re.match(r"    profiles: \[(.*)\]", l)
        if dentro and m: s[nome][1] = re.findall(r"[\w-]+", m.group(1))
    return s

with open(os.path.join(E, "chamadas"), "a", encoding="utf-8") as f:
    f.write(" ".join(a) + "\n")
if C == "sem_docker" and a != ["compose", "config"]:
    sair(1, "Cannot connect to the Docker daemon")
if a[0] == "info": sair(0)
if a[:2] == ["image", "inspect"]:
    d = ler("local")
    sair(0, d[a[-1]] if "-f" in a else "[]") if a[-1] in d else sair(1, "No such image: " + a[-1])
if a[0] == "compose":
    a, perfis = a[1:], []
    while a[0] == "--profile": perfis.append(a[1]); a = a[2:]
    ativos = [i for i, p in servicos().values() if i and (not p or set(p) & set(perfis))]
    if a == ["config"]: sair(0, "name: curso")
    if a == ["config", "--images"]: sair(0, "\n".join(ativos))
    if a[0] == "pull":
        for i in [servicos()[n][0] for n in a[1:]] or ativos: rede(i); guardar(i)
        sair(0)
    if a == ["build", "seeder"]:
        rede("ghcr.io/sudoers-ai/liga-base:" + os.environ["FAMILIA"])
        guardar("curso-seeder", os.environ.get("LIGA_CAIXA", "")); sair(0)
sair(2, "comando que o make instalar nao deveria usar: docker " + " ".join(a))
'''


def instalar(caso, local=(), versao=None):
    """Roda o make instalar; local: imagens (ou pares imagem, etiqueta) que ja estao no computador."""
    tmp = tempfile.mkdtemp(prefix="conferir_plano_b_")
    try:
        for nome in ("Makefile", "liga.mk", "liga.versao", ".env.example", "docker-compose.yml"):
            shutil.copy(os.path.join(RAIZ, nome), tmp)
        for nome in ("scripts", "ferramentas"):
            shutil.copytree(os.path.join(RAIZ, nome), os.path.join(tmp, nome))
        if versao:
            with open(os.path.join(tmp, "liga.versao"), "w", encoding="utf-8") as f:
                f.write(versao)
        os.makedirs(os.path.join(tmp, "bin"))
        docker = os.path.join(tmp, "bin", "docker")
        for destino, texto in ((docker, DOCKER), (os.path.join(tmp, "chamadas"), ""),
                               (os.path.join(tmp, "catalogo"), "".join(i + "\n" for i in CATALOGO)),
                               (os.path.join(tmp, "local"),
                                "".join("%s %s\n" % (i if isinstance(i, tuple) else (i, "")) for i in local))):
            with open(destino, "w", encoding="utf-8") as f:
                f.write(texto)
        os.chmod(docker, 0o755)
        env = {k: v for k, v in os.environ.items()
               if k not in ("FAMILIA", "MOMENTO", "LIGA_CAIXA", "LIGA_CONSTRUIR", "MAKEFLAGS", "MAKELEVEL")}
        env.update(PATH=os.path.join(tmp, "bin") + os.pathsep + env["PATH"], ESTADO=tmp, CASO=caso)
        p = subprocess.run(["make", "instalar"], cwd=tmp, env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, universal_newlines=True)
        with open(os.path.join(tmp, "local"), encoding="utf-8") as f:
            ficou = dict(l.rstrip("\n").split(" ", 1) for l in f)
        return p.returncode, p.stdout, ficou
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    falhas = []

    def caso(nome, ok, saida):
        print("  %s %s" % ("OK" if ok else "X ", nome))
        if not ok:
            falhas.append(nome)
            print("\n".join("      | " + l for l in saida.splitlines()[-12:]))

    def parou(rc, s):
        """Parou com erro, sem prometer seguir e sem tentar construir a familia."""
        return rc != 0 and SEGUE not in s and "Construindo" not in s and "nao deveria usar" not in s

    rc, s, ficou = instalar("ok")
    etiqueta = ficou.get(CAIXA, "")
    caso("tudo no ar: baixa os dados e monta a caixa, com a versao gravada nela",
         rc == 0 and DADOS in ficou and etiqueta.startswith("2027.1-") and "❌" not in s, s)

    rc, s, _ = instalar("fora", [DADOS, (CAIXA, etiqueta)] + OUTRAS)
    caso("sem download, tudo ja no computador: avisa e segue",
         rc == 0 and SEGUE in s and "ainda não foram baixados" not in s and "❌" not in s, s)

    rc, s, _ = instalar("fora", [DADOS, (CAIXA, etiqueta)] + OUTRAS[1:])
    caso("sem download, falta um banco: segue so com as ferramentas e diz o que falta",
         rc == 0 and "ainda não foram baixados" in s and OUTRAS[0] in s and OUTRAS[1] not in s, s)

    rc, s, _ = instalar("fora", [DADOS, (CAIXA, "")] + OUTRAS)
    caso("sem download, caixa sem etiqueta (quem ja tinha o curso): avisa e segue", rc == 0 and SEGUE in s and "❌" not in s, s)

    rc, s, _ = instalar("fora", [DADOS, (CAIXA, "2026.1-1")] + OUTRAS)
    caso("sem download, caixa com etiqueta de outra versao: nao passa como boa",
         parou(rc, s) and INTERNET in s and "é de uma versão anterior" in s, s)

    rc, s, _ = instalar("fora", [DADOS] + OUTRAS)
    caso("sem download, sem caixa nenhuma: para, sem falar em versao anterior",
         parou(rc, s) and INTERNET in s and "versão anterior" not in s, s)

    rc, s, _ = instalar("fora")
    caso("sem download e sem imagens: para e diz o que fazer", parou(rc, s) and INTERNET in s and RECEPCAO in s, s)

    rc, s, _ = instalar("sem_docker", CATALOGO)
    caso("Docker fechado: fala do Docker, e nao da internet",
         parou(rc, s) and "O Docker não está respondendo" in s and INTERNET not in s, s)

    rc, s, _ = instalar("disco")
    caso("disco cheio: fala do disco, e nao da internet", parou(rc, s) and "O disco está cheio" in s and INTERNET not in s, s)

    for versao in ("FAMILIA=2099.1\nMOMENTO=v1-padrao-2026-09\n", "FAMILIA=2027.1\nMOMENTO=v9-inventado\n"):
        rc, s, _ = instalar("ok", versao=versao)
        caso("imagem que nao existe (%s): reprova" % versao.replace("\n", " ").strip(), parou(rc, s) and "manifest unknown" in s, s)

    print("conferir_plano_b: %s" % ("REPROVADO" if falhas else "aprovado"))
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
