#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
conferir_voltar.py - parar e subir de novo apaga alguma coisa do aluno?

Ferramenta de quem MANTEM o repositorio. Roda sem Docker e sem rede, numa copia
do curso com um "docker" de mentira que so anota as chamadas. Confere que:

  - o make subir, o make tudo e o make aula so carregam o banco que precisa
    (--se-preciso), e o make seed, que e o aluno pedindo, recarrega sempre;
  - o make restaurar-momento deixa o pedido de recarga, e so depois da confirmacao;
  - o make derruba para tambem a replica da etapa 9;
  - a prova da queda (etapa 9) continua valendo depois de religar;
  - todo profile do compose sobe sozinho (um servico nao depende de outro que
    ficou fora do profile).

O mesmo com os bancos de verdade: make testar-voltar SIM=1.

    python3 tests/conferir_voltar.py

Sai com 0 se os casos passam, 1 se nao.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import types

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [RAIZ, os.path.join(RAIZ, "tests")]
sys.dont_write_bytecode = True

SEEDS = ["mongodb/seed_mongo.py", "redis/seed_redis.py", "neo4j/seed_neo4j.py",
         "cassandra/seed_cassandra.py", "clickhouse/seed_clickhouse.py"]
ALVOS = ["mongo", "redis", "neo4j", "cassandra", "clickhouse"]
falhas = 0


def caso(nome, ok, detalhe=""):
    global falhas
    print("  %s %s%s" % ("OK" if ok else "X ", nome, "" if ok or not detalhe else "\n       " + detalhe))
    falhas += not ok


class Copia:
    """Uma copia do curso com o docker de mentira na frente do PATH."""

    def __enter__(self):
        self.tmp = tempfile.mkdtemp(prefix="conferir_voltar_")
        self.pasta = os.path.join(self.tmp, "curso")
        shutil.copytree(RAIZ, self.pasta, ignore=shutil.ignore_patterns(
            ".git", ".env", ".liga.lock", ".trilha", ".cenarios", "chamados", "__pycache__", "saida"))
        # nada de olhar as portas desta maquina nem de baixar o driver do Metabase
        self.escrever("curso/scripts/verificar.sh", "exit 0\n")
        self.escrever("curso/metabase/plugins/clickhouse.metabase-driver.jar", "")
        os.mkdir(os.path.join(self.tmp, "bin"))
        self.escrever("bin/docker", '#!/bin/sh\necho "$*" >> "$CHAMADAS"\n')
        os.chmod(os.path.join(self.tmp, "bin", "docker"), 0o755)
        return self

    def __exit__(self, *_):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def escrever(self, nome, texto):
        with open(os.path.join(self.tmp, nome), "w", encoding="utf-8") as f:
            f.write(texto)

    def make(self, *args, entrada=""):
        """Roda o make; devolve (codigo, saida, as chamadas ao docker)."""
        chamadas = os.path.join(self.tmp, "chamadas")
        open(chamadas, "w").close()
        env = {k: v for k, v in os.environ.items()
               if k not in ("FAMILIA", "MOMENTO", "SIM", "SEED_ARGS", "MAKEFLAGS", "MAKELEVEL", "MFLAGS")}
        env.update(PATH=os.path.join(self.tmp, "bin") + os.pathsep + env["PATH"], CHAMADAS=chamadas)
        p = subprocess.run(["make"] + list(args), cwd=self.pasta, env=env, input=entrada,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        with open(chamadas, encoding="utf-8") as f:
            return p.returncode, p.stdout, f.read().splitlines()

    def pedidos(self):
        pasta = os.path.join(self.pasta, ".trilha")
        return sorted(os.listdir(pasta)) if os.path.isdir(pasta) else []


def cargas(chamadas):
    """[(seed, so se precisa?)] na ordem em que o docker foi chamado."""
    return [(m.group(1), "--se-preciso" in l.split()) for l in chamadas
            for m in [re.search(r"python (\S+/seed_\w+\.py)", l)] if m]


def servicos():
    """{servico: (profiles, de quem depende)} do docker-compose.yml, sem precisar de um leitor de YAML."""
    s, nome, secao, dentro = {}, None, None, False
    with open(os.path.join(RAIZ, "docker-compose.yml"), encoding="utf-8") as f:
        for l in f:
            if re.match(r"\S", l) and not l.startswith("#"):
                dentro = l.startswith("services:")
            if not dentro or l.lstrip().startswith("#"):
                continue
            m = re.match(r"  ([\w-]+):\s*$", l)
            if m:
                nome, secao = m.group(1), None
                s[nome] = (set(), set())
                continue
            m = re.match(r"    ([\w-]+):(.*)", l)
            if m:
                secao = m.group(1)
                if secao == "profiles":
                    s[nome][0].update(re.findall(r'"([\w-]+)"', m.group(2)))
                continue
            m = re.match(r"      (?:- )?([\w-]+):?\s*$", l)
            if m and secao == "depends_on":
                s[nome][1].add(m.group(1))
    return s


def ligar():
    todos = [(s, True) for s in SEEDS]
    with Copia() as c:
        for alvo, esperado in ((["subir"], todos), (["tudo"], todos), (["aula", "a=grafo"], [(SEEDS[2], True)])):
            rc, saida, ch = c.make(*alvo)
            caso("make %s: so carrega o banco que precisa" % " ".join(alvo), rc == 0 and cargas(ch) == esperado,
                 "codigo %s, cargas %s" % (rc, cargas(ch)))
        rc, saida, ch = c.make("seed")
        caso("make seed: o aluno pediu, recarrega os cinco", rc == 0 and cargas(ch) == [(s, False) for s in SEEDS])
        rc, saida, ch = c.make("derruba")
        caso("make derruba: para tambem a replica", any("--profile replica" in l and l.endswith(" down") for l in ch))


def restaurar():
    tudo = sorted("recarregar-" + a for a in ALVOS)
    with Copia() as c:
        rc, saida, ch = c.make("restaurar-momento", entrada="nao\n")
        caso("make restaurar-momento, sem confirmar: nenhum pedido de recarga e nada apagado",
             rc != 0 and not c.pedidos() and not any("volume rm" in l for l in ch), "%s %s" % (rc, c.pedidos()))
        rc, saida, ch = c.make("restaurar-momento", entrada="SIM\n")
        caso("make restaurar-momento, confirmado: pergunta uma vez e pede a recarga dos cinco",
             rc == 0 and c.pedidos() == tudo and saida.count("digite SIM") == 1, "%s %s" % (rc, c.pedidos()))
    with Copia() as c:
        rc, saida, ch = c.make("atualizar")
        caso("make atualizar: pede a recarga dos cinco", rc == 0 and c.pedidos() == tudo, "%s %s" % (rc, c.pedidos()))


def decidir():
    import comum
    if not hasattr(comum, "manter"):
        return caso("o seed sabe deixar o banco como esta (comum.manter)", False)
    argv, comum.TRILHA = sys.argv, tempfile.mkdtemp(prefix="conferir_voltar_")
    pedido = os.path.join(comum.TRILHA, "recarregar-redis")

    def quebra():
        raise RuntimeError("o banco caiu no meio da leitura")
    try:
        sys.argv = ["seed", "--se-preciso"]
        caso("banco ja carregado: fica como esta", comum.manter("Redis", "redis", lambda: True) is True)
        caso("banco vazio ou com a carga interrompida: carrega", comum.manter("Redis", "redis", lambda: False) is False)
        try:
            comum.manter("Redis", "redis", quebra)
            parou = False
        except RuntimeError:
            parou = True
        caso("nao deu para olhar o banco: para, em vez de apagar", parou)
        open(pedido, "w").close()
        caso("com pedido de recarga: carrega", comum.manter("Redis", "redis", lambda: True) is False)
        comum.carregou("redis")
        caso("carregou: o pedido sai", not os.path.exists(pedido) and comum.manter("Redis", "redis", lambda: True) is True)
        sys.argv = ["seed"]
        caso("sem --se-preciso (make seed-redis): carrega", comum.manter("Redis", "redis", lambda: True) is False)
    finally:
        sys.argv = argv
        shutil.rmtree(comum.TRILHA, ignore_errors=True)


def queda():
    # o trilha.py importa o gerador, que pede a Faker; aqui so interessa a queda
    gerador = types.ModuleType("gerador.liga_sudoers_gen")
    gerador.gerar_universo = None
    sys.modules["gerador.liga_sudoers_gen"] = gerador
    import trilha
    if not hasattr(trilha, "queda_da_replica"):
        return caso("etapa 9: a prova da queda vale depois de religar (trilha.queda_da_replica)", False)

    class Primario:
        def __init__(self, n):
            self.n = n

        def info(self, _):
            return {"sync_full": self.n}
    tmp = tempfile.mkdtemp(prefix="conferir_voltar_")
    trilha.QUEDA = os.path.join(tmp, ".trilha", "etapa9-queda")
    try:
        caso("etapa 9: sem queda, sem prova", trilha.queda_da_replica(Primario(1)) == (1, False))
        caso("etapa 9: caiu e voltou, provado", trilha.queda_da_replica(Primario(2)) == (2, True))
        caso("etapa 9: religou o ambiente (a contagem zerou), continua provado",
             trilha.queda_da_replica(Primario(1)) == (1, True))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def profiles():
    s = servicos()
    faltam = ["--profile %s: %s depende de %s" % (p, nome, d) for nome, (perfis, deps) in sorted(s.items())
              for d in sorted(deps) for p in sorted(perfis - s[d][0]) if s[d][0]]
    caso("todo profile do compose sobe sozinho", bool(s) and not faltam, "; ".join(faltam))


def main():
    ligar()
    restaurar()
    decidir()
    queda()
    profiles()
    print("conferir_voltar: %s" % ("REPROVADO" if falhas else "aprovado"))
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
