#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
conferir_voltar.py - parar e subir de novo apaga alguma coisa do aluno?

Ferramenta de quem MANTEM o repositorio. Roda sem Docker e sem rede, numa copia
do curso com um "docker" de mentira que so anota as chamadas. Confere que:

  - o make subir, o make tudo e o make aula so carregam o banco que precisa
    (--se-preciso), e o make seed, que e o aluno pedindo, recarrega sempre;
  - cada seed, contra um banco de mentira, so diz "ja carregado" quando a carga
    terminou, e nunca apaga resposta do aluno sem ele pedir;
  - o make restaurar-momento deixa o pedido de recarga, e so depois da confirmacao;
  - o make derruba para tambem a replica da etapa 9;
  - a prova da queda (etapa 9) continua valendo depois de religar;
  - todo profile do compose sobe sozinho (um servico nao depende de outro que
    ficou fora do profile).

O mesmo com os bancos de verdade: make testar-voltar SIM=1.

    python3 tests/conferir_voltar.py

Sai com 0 se os casos passam, 1 se nao.
"""
import contextlib
import importlib.util
import io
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


class Apagou(Exception):
    """O seed chegou no comando que apaga: aqui a carga e "interrompida"."""


class Banco:
    """Um banco de mentira, com o que os seeds perguntam antes de apagar. O primeiro
    comando que apaga levanta Apagou, como uma carga que morre logo depois dele."""

    def __init__(self, completo=False, respostas=False, quebrado=False):
        self.completo, self.ha_resposta, self.quebrado = completo, respostas, quebrado

    def olhar(self, sim):
        if self.quebrado:
            raise RuntimeError("o banco caiu no meio da leitura")
        return sim

    def apagar(self, *_, **__):
        raise Apagou

    def close(self):
        pass


class Mongo(Banco):
    def __getitem__(self, _):
        return self                              # o banco e as colecoes: tudo e o mesmo objeto

    def __getattr__(self, nome):
        if nome == "respostas":
            return types.SimpleNamespace(find_one=lambda *_: self.olhar({"_id": "etapa2"} if self.ha_resposta else None))
        return self

    def index_information(self):
        return self.olhar({"_id_": 1, "ttl_7d": 1} if self.completo else {"_id_": 1})

    drop = Banco.apagar


class Redis(Banco):
    def exists(self, chave):
        return self.olhar(int(self.completo and chave == "stream:fraude"))

    def scan_iter(self, match, count=None):
        chaves = {"resposta:*": ["resposta:etapa3"] if self.ha_resposta else [], "carrinho:*": ["carrinho:1"]}
        return iter(self.olhar(chaves[match]))

    flushdb = Banco.apagar


class Neo4j(Banco):
    def session(self):
        return contextlib.nullcontext(self)

    def run(self, consulta, **_):
        if "DELETE" in consulta:
            self.apagar()
        n = int((self.completo and "Pedido" in consulta) or (self.ha_resposta and "Resposta" in consulta))
        return types.SimpleNamespace(single=lambda: self.olhar({"n": n, "sim": bool(n)}))


class Cassandra(Banco):
    cluster = types.SimpleNamespace(shutdown=lambda: None)

    def set_keyspace(self, _):
        pass

    prepare = set_keyspace

    def execute(self, comando, *_):
        if comando.startswith(("DROP", "CREATE")):
            self.apagar()
        if "system_schema" in comando:
            # as tabelas nascem no comeco da carga: existir nao quer dizer carregada
            nomes = ["contador_eventos"] + ["respostas"] * self.ha_resposta
            return self.olhar([types.SimpleNamespace(table_name=t) for t in nomes])
        tem = self.ha_resposta if "respostas" in comando else self.completo
        return types.SimpleNamespace(one=lambda: self.olhar(object() if tem else None))


class ClickHouse(Banco):
    server_version = "0"

    def command(self, comando):
        if not comando.startswith("EXISTS"):
            self.apagar()
        return self.olhar(0 if "respostas" in comando and not self.ha_resposta else 1)

    def query(self, comando):
        tem = self.ha_resposta if "respostas" in comando else self.completo
        return types.SimpleNamespace(result_rows=[[self.olhar(int(tem))]])


MENTIRA = dict(zip(ALVOS, (Mongo, Redis, Neo4j, Cassandra, ClickHouse)))


def carregar_seed(i):
    """O modulo do seed, com os drivers e o gerador trocados por nada (aqui nao ha nenhum instalado)."""
    vazio = lambda nome, **k: sys.modules.__setitem__(nome, types.SimpleNamespace(**k))
    vazio("pymongo", MongoClient=None, ASCENDING=1, DESCENDING=-1, TEXT="text")
    vazio("pymongo.errors", OperationFailure=Exception)
    vazio("redis")
    vazio("neo4j", GraphDatabase=None)
    vazio("cassandra")
    vazio("cassandra.cluster", Cluster=None, NoHostAvailable=Exception)
    vazio("cassandra.connection", ConnectionBusy=Exception)
    vazio("cassandra.query", BatchStatement=None, BatchType=None, ConsistencyLevel=None)
    vazio("clickhouse_connect")
    u = types.SimpleNamespace(semente=42, pedidos=[{"id": 1}, {"id": 2}], eventos=[], pessoas=[], produtos=[], reviews=[])
    vazio("gerador.liga_sudoers_gen", gerar_universo=lambda **_: u)
    spec = importlib.util.spec_from_file_location("seed_" + ALVOS[i], os.path.join(RAIZ, SEEDS[i]))
    modulo = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(modulo)
    if hasattr(modulo, "executar_schema"):       # le o schema.cql de /app, que so existe no container
        modulo.executar_schema = lambda s, _: s.apagar()
    if hasattr(modulo, "aplicar_schema"):
        modulo.aplicar_schema = lambda c, _: c.apagar()
    return modulo


def decidir():
    """Os cinco seeds de verdade, contra os bancos de mentira: quando apagam, quando nao."""
    import comum
    antes, argv = dict(sys.modules), sys.argv
    comum.TRILHA = tempfile.mkdtemp(prefix="conferir_voltar_")

    def rodar(modulo, banco, *args):
        """(o que aconteceu, a saida). "apagou" e a carga interrompida logo depois de apagar."""
        modulo.conectar = lambda *_: banco
        sys.argv = ["seed"] + list(args)
        saida = io.StringIO()
        with contextlib.redirect_stdout(saida):
            try:
                fim = "ficou" if modulo.main() == 0 else "?"
            except Apagou:
                fim = "apagou"
            except (RuntimeError, SystemExit):
                fim = "parou"
        return fim, saida.getvalue()

    try:
        for i, alvo in enumerate(ALVOS):
            Falso, limpa_tudo = MENTIRA[alvo], alvo in ("redis", "neo4j")
            falta = os.path.join(comum.TRILHA, "recarregar-" + alvo)
            modulo = carregar_seed(i)

            def novo():
                if os.path.exists(falta):
                    os.remove(falta)

            novo()
            fim, saida = rodar(modulo, Falso(completo=True, respostas=True), "--se-preciso")
            caso("%s: completo, fica como esta" % alvo, fim == "ficou" and "já carregado" in saida
                 and not os.path.exists(falta), fim)
            fim, _ = rodar(modulo, Falso(), "--se-preciso")
            caso("%s: vazio, carrega, e anota antes de apagar" % alvo, fim == "apagou" and os.path.exists(falta), fim)
            fim, _ = rodar(modulo, Falso(completo=True), "--se-preciso")
            caso("%s: a carga foi interrompida (o banco parece completo): carrega de novo" % alvo, fim == "apagou", fim)

            novo()
            fim, _ = rodar(modulo, Falso(completo=True, respostas=True))
            caso("%s: make seed, o aluno pediu: apaga, e anota antes" % alvo,
                 fim == "apagou" and os.path.exists(falta), fim)
            for quando, completo in (("carga interrompida", False), ("recarga pedida", True)):
                fim, saida = rodar(modulo, Falso(completo=completo, respostas=True), "--se-preciso")
                if limpa_tudo:
                    ok = (fim == "ficou" and "make seed-" + alvo in saida and "já carregado" not in saida
                          and os.path.exists(falta))
                    caso("%s: %s e ha resposta do aluno: avisa e nao apaga" % (alvo, quando), ok, fim)
                else:
                    caso("%s: %s, com resposta do aluno (a carga nao a apaga): carrega" % (alvo, quando),
                         fim == "apagou", fim)
            novo()
            fim, _ = rodar(modulo, Falso(quebrado=True), "--se-preciso")
            caso("%s: nao deu para olhar o banco: para, em vez de apagar" % alvo,
                 fim == "parou" and not os.path.exists(falta), fim)

            comum.carregou(alvo)                 # sem marca nenhuma, nao pode dar erro
            open(falta, "w").close()
            comum.carregou(alvo)
            with open(os.path.join(RAIZ, SEEDS[i]), encoding="utf-8") as f:
                caso("%s: terminou, a marca sai" % alvo,
                     not os.path.exists(falta) and 'carregou("%s"' % alvo in f.read().split("def main()")[1])

        modulo = carregar_seed(0)
        pasta, comum.TRILHA = comum.TRILHA, os.path.join(comum.TRILHA, "arquivo", "sub")
        open(os.path.dirname(comum.TRILHA), "w").close()
        fim, _ = rodar(modulo, Mongo())
        caso("nao deu para anotar: para, em vez de apagar", fim == "parou", fim)
        comum.TRILHA = pasta
    finally:
        sys.argv = argv
        for nome in set(sys.modules) - set(antes):
            del sys.modules[nome]
        sys.modules.update(antes)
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
