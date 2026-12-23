#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Onde eu parei? Fiz certo?

    python tests/trilha.py status         -> make status
        O resumo de cada etapa da trilha: o banco dela esta no ar? esta
        populado e igual ao gerador? E qual etapa estudar ou subir agora.

    python tests/trilha.py conferir N     -> make conferir e=N
        O detalhe de UMA etapa (0 a 9), item por item. Cada ❌ diz, entre
        parenteses, qual trecho do roteiro resolve.

Os dois olham o ESTADO do ambiente (o que esta gravado nos bancos), e nao o
que voce digitou. Eles so LEEM: nada e alterado.

Este script nao inventa regra nova: "o banco esta certo" quer dizer o mesmo
que no `make validar`. Ele chama as funcoes de tests/validar.py, uma por
banco, e so organiza o resultado por etapa da trilha.

Daqui de dentro do container nao se enxerga o Docker. O estado dos
containers vem de fora, pelas variaveis TRILHA_* que scripts/comum.sh
preenche (veja `rodar_trilha`).
"""
import contextlib
import glob
import io
import os
import re
import subprocess
import sys
import time
import urllib.request

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, RAIZ)
sys.path.insert(0, os.path.join(RAIZ, "tests"))

import validar                                                      # noqa: E402

V, A, R, C, N, F = "\033[92m", "\033[93m", "\033[91m", "\033[90m", "\033[1m", "\033[0m"

# (numero, nome curto, titulo, roteiro)
ETAPAS = [
    (0, "ambiente",   "Ambiente",                    "README.md"),
    (1, "gerador",    "Gerador, o universo compartilhado", "gerador/README.md"),
    (2, "mongodb",    "MongoDB, documento",          "mongodb/README.md"),
    (3, "redis",      "Redis, chave-valor",          "redis/README.md"),
    (4, "neo4j",      "Neo4j, grafo",                "neo4j/README.md"),
    (5, "cassandra",  "Cassandra, wide-column",      "cassandra/README.md"),
    (6, "clickhouse", "ClickHouse, colunar",         "clickhouse/README.md"),
    (7, "integração", "Integração com o jornada_dados (opcional)", "integracao/README.md"),
    (8, "dataviz",    "Dataviz, o painel comparativo", "viz/README.md"),
    (9, "replica",    "Réplica e consistência (Redis)", "replica/README.md"),
]
DESAFIOS = "desafios/desafios.md"

# etapa -> o banco dela. `chave` e o nome usado em tests/validar.py;
# `servico` e o nome no docker-compose.yml (o de `make logs s=NOME`).
BANCOS = {
    2: dict(chave="mongo",      servico="mongodb",    nome="MongoDB",    perfil="documento",
            seed="mongodb/seed_mongo.py",       funcao=validar.validar_mongo),
    3: dict(chave="redis",      servico="redis",      nome="Redis",      perfil="chavevalor",
            seed="redis/seed_redis.py",         funcao=validar.validar_redis),
    4: dict(chave="neo4j",      servico="neo4j",      nome="Neo4j",      perfil="grafo",
            seed="neo4j/seed_neo4j.py",         funcao=validar.validar_neo4j),
    5: dict(chave="cassandra",  servico="cassandra",  nome="Cassandra",  perfil="widecolumn",
            seed="cassandra/seed_cassandra.py", funcao=validar.validar_cassandra),
    6: dict(chave="clickhouse", servico="clickhouse", nome="ClickHouse", perfil="colunar",
            seed="clickhouse/seed_clickhouse.py", funcao=validar.validar_clickhouse),
}
ETAPA_VIZ = 8

# Etapas que CONTAM para a disciplina e as EXTRA (opcionais, aprofundam o
# assunto). As de leitura/preparacao (0 e 1) nao entram nessa conta. Esta e a
# unica regra de "trilha concluida": basta ter feito as que contam.
CONTA = {2, 3, 4, 5, 9}
EXTRA = {6, 7, 8}
MARCA = {0: "leitura", 1: "leitura", 2: "conta", 3: "conta", 4: "conta",
         5: "conta", 6: "extra", 7: "extra", 8: "extra", 9: "conta"}

falhas = avisos = 0


# --------------------------------------------------------------------------
# O que veio de fora (scripts/comum.sh)
# --------------------------------------------------------------------------
def _pares(variavel):
    texto = os.getenv(variavel, "")
    return dict(p.split("=", 1) for p in texto.split(",") if "=" in p)


def _lista(variavel):
    return [x for x in os.getenv(variavel, "").split(",") if x]


ESTADOS = _pares("TRILHA_ESTADOS")        # servico -> healthy | starting | unhealthy | running | exited | ausente
COM_VOLUME = _lista("TRILHA_VOLUMES")     # servicos que ja tem dados guardados em volume
SEM_REDE = _lista("TRILHA_SEM_REDE")      # servicos no ar, mas sem rede Docker
LAKE = os.getenv("TRILHA_LAKE", "fora")   # a rede do jornada_dados existe? no_ar | fora
NA_REDE_DO_LAKE = _lista("TRILHA_LAKE_LIGADOS")   # servicos ligados a rede do jornada_dados, com apelido


def estado(servico):
    return ESTADOS.get(servico, "ausente")


def no_ar(servico):
    return estado(servico) in ("healthy", "running")


# --------------------------------------------------------------------------
# Saida
# --------------------------------------------------------------------------
def passou(texto):
    print("  %s✅%s %s" % (V, F, texto))


def falhou(texto):
    global falhas
    falhas += 1
    print("  %s❌%s %s" % (R, F, texto))


def lembrete(texto):
    global avisos
    avisos += 1
    print("  %s⚠️ %s %s" % (A, F, texto))


def nota(*linhas):
    """Explicacao que nao e conferencia: nao conta como acerto nem como erro."""
    for linha in linhas:
        print("  %s%s%s" % (C, linha, F))


def detalhe(*linhas):
    for linha in linhas:
        print("       %s%s%s" % (C, linha, F))


def lista(nomes):
    return ", ".join(nomes)


def roteiro(e):
    return ETAPAS[e][3]


def subir(b):
    """Como por um banco no ar, nos dois jeitos que a trilha ensina."""
    return "docker compose --profile %s up -d; ou a aula inteira, make aula a=%s" % (b["perfil"], b["perfil"])


def como_subir(e):
    """O comando que sobe o banco/serviço da etapa (para o 'faça agora')."""
    if e in BANCOS:
        return "make aula a=%s" % BANCOS[e]["perfil"]
    if e == ETAPA_VIZ:
        return "docker compose --profile viz up -d"
    if e == 9:
        return "make replica"
    return "make tudo"


# --------------------------------------------------------------------------
# Leitura do ambiente (tudo aqui so le)
# --------------------------------------------------------------------------
_universo = None


def universo():
    global _universo
    if _universo is None:
        _universo = validar.universo()
    return _universo


def olhar_banco(e):
    """Roda, em silencio, as conferencias do `make validar` para o banco da etapa.

    Devolve um dicionario:
        itens       [(o que, ok, obtido, esperado)]  uma linha por conferencia
        erro        texto do erro, se o banco nao respondeu ou esta sem os dados
        populado    o seed ja rodou? (ha dado do gerador gravado)
        certo       populado e todas as conferencias passaram
    """
    b = BANCOS[e]
    u, r = universo()
    validar.resultados.clear()
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
        b["funcao"](u, r)
    itens, erro = [], None
    for banco, o_que, ok, obtido, esperado in validar.resultados:
        if ok is None:
            erro = obtido
        else:
            itens.append((o_que, ok, obtido, esperado))
    # sem dados: a primeira contagem veio zerada, ou o banco/keyspace nem existe
    populado = bool(itens) and itens[0][2] not in (0, None) and not (erro and not any(i[1] for i in itens))
    return dict(itens=itens, erro=erro, populado=populado,
                certo=populado and erro is None and all(i[1] for i in itens))


# o Redis zera essa contagem quando reinicia: sem a anotacao, quem ja provou a
# queda e parou o ambiente (make derruba) teria de fazer o experimento outra vez.
# O make seed-redis e o make limpar tiram a anotacao.
QUEDA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), ".trilha", "etapa9-queda")


def queda_da_replica(prim):
    """(sincronizacoes contadas agora, a queda esta provada?)

    Cada (re)sincronizacao conta em sync_full/sync_partial_ok no primario: so a
    inicial da 1, a volta depois da queda leva o total a >= 2."""
    stats = prim.info("stats")
    syncs = int(stats.get("sync_full", 0)) + int(stats.get("sync_partial_ok", 0))
    if syncs >= 2:
        try:
            os.makedirs(os.path.dirname(QUEDA), exist_ok=True)
            open(QUEDA, "w").close()
        except OSError:
            pass                                 # sem a anotacao, vale so a contagem de agora
        return syncs, True
    return syncs, os.path.exists(QUEDA)


def olhar_replica():
    """Estado da etapa 9 (replica) para o placar. So le. Devolve a situacao:
    "feita" (replica no ar, sincronizada, a queda provada e a conclusao gravada),
    "pendente" (no ar, mas falta sincronizar, provar a queda ou gravar a resposta)
    ou "nova" (a replica nem subiu)."""
    import redis
    if not no_ar(BANCOS[3]["servico"]):          # sem o Redis primario nao ha replica
        return "nova"
    senha = os.getenv("REDIS_PASS", "sudoers")
    try:
        prim = redis.Redis(host=os.getenv("REDIS_HOST", "redis"), password=senha,
                           decode_responses=True, socket_timeout=5)
        info_prim = prim.info("replication")
        rep = redis.Redis(host=os.getenv("REDIS_REPLICA_HOST", "redis_replica"),
                          password=senha, decode_responses=True, socket_timeout=5)
        info_rep = rep.info("replication")
    except Exception:                            # noqa: BLE001
        return "nova"                            # a replica ainda nao subiu
    sincronizada = (info_rep.get("role") == "slave" and info_rep.get("master_link_status") == "up"
                    and info_prim.get("connected_slaves", 0) >= 1)
    if not sincronizada:
        return "pendente"
    # a etapa so esta "feita" com a mesma prova do make conferir e=9: a queda e a
    # volta (sync_full + sync_partial_ok >= 2), o contador gravado na queda na
    # replica, e a conclusao do aluno (resposta:etapa9) conferindo.
    try:
        _, provada = queda_da_replica(prim)
        contador = int(rep.get("etapa9:contador") or 0)
        resp = prim.hgetall("resposta:etapa9")
    except Exception:                            # noqa: BLE001
        return "pendente"
    conclusao_ok = (str(resp.get("acks_no_ar", "")).strip() == "1"
                    and str(resp.get("acks_na_queda", "")).strip() == "0")
    if provada and contador > 0 and conclusao_ok:
        return "feita"
    return "pendente"


def responde(url, esperado=None, limite=5, insistir=0, aviso=None):
    """A pagina responde? Com `insistir`, tenta de novo por ate N segundos (servico subindo)."""
    inicio = time.time()
    avisou = False
    while True:
        try:
            with urllib.request.urlopen(url, timeout=limite) as resp:
                corpo = resp.read(200).decode("utf-8", "replace")
                if resp.status == 200 and (esperado is None or esperado in corpo):
                    return True
        except Exception:                               # noqa: BLE001
            pass
        if time.time() - inicio >= insistir:
            return False
        if aviso and not avisou:
            print("  %s⏳ %s%s" % (A, aviso, F), flush=True)
            avisou = True
        time.sleep(3)


def painel_headless():
    """Roda o teste headless do roteiro (tests/teste_viz.py). Devolve (excecoes, abas) ou None."""
    try:
        proc = subprocess.run([sys.executable, os.path.join(RAIZ, "tests", "teste_viz.py")],
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=240)
    except Exception:                                   # noqa: BLE001
        return None
    excecoes = re.search(r"exceptions: (\d+)", proc.stdout)
    abas = re.search(r"tabs: (\d+)", proc.stdout)
    if not excecoes:
        return None
    return int(excecoes.group(1)), int(abas.group(1)) if abas else 0


def mostra(valor):
    if valor is True:
        return "sim"
    if valor is False:
        return "não"
    return str(valor)


# --------------------------------------------------------------------------
# As etapas
# --------------------------------------------------------------------------
def etapa0():
    passou("Docker e Docker Compose v2 respondendo")

    faltam = []
    for modulo in ("pymongo", "redis", "neo4j", "cassandra", "clickhouse_connect"):
        try:
            __import__(modulo)
        except Exception:                               # noqa: BLE001
            faltam.append(modulo)
    if not faltam:
        passou("caixa de ferramentas pronta: a imagem tem os drivers dos 5 bancos")
    else:
        falhou("a caixa de ferramentas está sem o(s) driver(s) %s (reconstrua: make ferramentas)" % lista(faltam))

    u, r = universo()
    passou("gerador responde: semente %s, %d pessoas, %d produtos, %d pedidos"
           % (u.semente, r["pessoas"], r["produtos"], r["pedidos"]))

    servicos = [BANCOS[e]["servico"] for e in sorted(BANCOS)]
    prontos = [s for s in servicos if estado(s) == "healthy"]
    for s in servicos:
        est = estado(s)
        if est == "starting":
            falhou("%s ainda está iniciando: espere e confira de novo (o Cassandra leva cerca de 1 minuto)" % s)
        elif est == "unhealthy":
            falhou("%s está no ar, mas doente (unhealthy). Veja o motivo com make logs s=%s; a causa "
                   "mais comum é memória (docs/faq.md, item 4)" % (s, s))
        elif est not in ("healthy", "ausente"):
            perfil = next(b["perfil"] for b in BANCOS.values() if b["servico"] == s)
            falhou("%s está parado (%s). Para voltar: docker compose --profile %s up -d" % (s, est, perfil))
    for s in SEM_REDE:
        falhou("%s subiu, mas não está ligado a nenhuma rede Docker (docs/faq.md, item 2: make consertar)" % s)

    fora = [s for s in servicos if estado(s) == "ausente"]
    if prontos:
        passou("bancos no ar e saudáveis: %s" % lista(prontos))
        if fora:
            nota("Fora do ar: %s. É o normal para quem sobe uma aula por vez (make aula a=...)." % lista(fora))
    elif not falhas:
        falhou("nenhum banco no ar (Começando em 5 minutos: make tudo sobe os cinco; "
               "make aula a=documento sobe só o da aula)")


def etapa1():
    u, r = universo()
    passou("o gerador roda e devolve o universo da semente %s: %d pessoas, %d produtos, %d pedidos, "
           "%d fraudes, %d anéis" % (u.semente, r["pessoas"], r["produtos"], r["pedidos"],
                                     r["pedidos_fraudulentos"], r["aneis_fraude"]))
    if str(u.semente) != "42" or (r["pessoas"], r["produtos"], r["pedidos"]) != (500, 200, 5000):
        lembrete("o seu .env não está com os valores padrão (semente 42, 500 pessoas, 200 produtos, "
                 "5000 pedidos): os números dos roteiros não vão bater com os seus, e todos os bancos "
                 "precisam ser populados com os MESMOS valores (make seed)")

    saida = os.path.join(RAIZ, "saida")
    jsons = [a for a in glob.glob(os.path.join(saida, "*.json"))]
    if jsons:
        passou("arquivos JSON gerados em saida/: %d arquivos" % len(jsons))
    else:
        lembrete("ainda não há arquivos JSON em saida/ (seção Usando: o comando com --formato json)")
    if os.path.exists(os.path.join(saida, "carga_oltp.sql")):
        passou("carga para o Postgres gerada: saida/carga_oltp.sql")
    else:
        lembrete("ainda não há saida/carga_oltp.sql (seção Usando: o comando com --formato sql)")

    print()
    nota("O resto desta etapa é leitura e um experimento (gerar duas vezes e comparar): não deixam",
         "rastro no ambiente. Se você sabe dizer por que a semente tem de ser a mesma nos cinco",
         "bancos, pode seguir.")


def etapa_banco(e):
    b = BANCOS[e]
    s = b["servico"]
    est = estado(s)

    if est == "ausente":
        if s in COM_VOLUME:
            falhou("o %s não está no ar agora. Os dados dele continuam guardados; para conferir, "
                   "suba de novo (seção Subindo: %s)" % (b["nome"], subir(b)))
        else:
            falhou("o %s ainda não subiu (seção Subindo: %s)" % (b["nome"], subir(b)))
        return
    if est == "starting":
        falhou("o %s ainda está iniciando: espere e confira de novo (acompanhe com make status)" % b["nome"])
        return
    if est == "unhealthy":
        falhou("o %s está no ar, mas doente (unhealthy). Veja o motivo com make logs s=%s "
               "(docs/faq.md, item 4)" % (b["nome"], s))
        return
    if est != "healthy":
        falhou("o %s está parado (%s). Para voltar: docker compose --profile %s up -d" % (b["nome"], est, b["perfil"]))
        return
    if s in SEM_REDE:
        falhou("o %s subiu, mas não está ligado a nenhuma rede Docker (docs/faq.md, item 2: make consertar)"
               % b["nome"])
        return
    passou("%s no ar e saudável" % b["nome"])

    olhado = olhar_banco(e)
    comando_seed = "docker compose run --rm seeder python %s" % b["seed"]
    if not olhado["populado"]:
        falhou("o %s está vazio: o seed ainda não rodou (seção Subindo: %s)" % (b["nome"], comando_seed))
        detalhe("Se o seed também falhar, o motivo aparece em: make logs s=%s" % s)
        return

    nota("Comparando com o gerador (as mesmas conferências do make validar):")
    ruins = 0
    for o_que, ok, obtido, esperado in olhado["itens"]:
        if ok:
            passou("%s: %s" % (o_que, mostra(obtido)))
        else:
            ruins += 1
            falhou("%s: %s, e o gerador diz %s (seção Subindo: rode o seed de novo)"
                   % (o_que, mostra(obtido), mostra(esperado)))
    if olhado["erro"]:
        ruins += 1
        falhou("o %s parou de responder no meio da conferência: %s (make logs s=%s)" % (b["nome"], olhado["erro"], s))
    if ruins:
        detalhe("O seed apaga e grava tudo de novo: %s" % comando_seed,
                "Se a diferença veio de um exercício seu (um documento a mais, por exemplo), ela é",
                "esperada: o seed devolve o banco ao estado do gerador.")

    if e == 2:
        mudanca_no_mongo()
    pergunta_do_aluno(e)


def mudanca_no_mongo():
    """O experimento de Change Stream do roteiro altera o pedido 1: da para ver."""
    try:
        from pymongo import MongoClient
        db = MongoClient(os.getenv("MONGO_URI"), serverSelectionTimeoutMS=8000)["liga_sudoers"]
        pedido = db.pedidos.find_one({"_id": 1}, {"valor_total": 1}) or {}
        estado_rs = db.client.admin.command("replSetGetStatus")["members"][0]["stateStr"]
    except Exception:                                   # noqa: BLE001
        return
    if estado_rs == "PRIMARY":
        passou("replica set iniciado (o nó é PRIMARY): é o que permite o Change Stream")
    else:
        falhou("o replica set não está PRIMARY (%s): o Change Stream não funciona (make consertar)" % estado_rs)
    if pedido.get("valor_total") == 99999.99:
        passou("Change Stream exercitado: o pedido 1 está com o valor_total que o roteiro manda gravar (99999.99)")
    else:
        lembrete("o experimento de Change Stream ainda não foi feito: o pedido 1 continua com o valor "
                 "original (seção Change Streams: os dois terminais)")



ONDE_RESPOSTA = {
    2: "respostas (_id: etapa2)",
    3: "resposta:etapa3",
    4: "no (:Resposta {etapa: 4})",
    5: "tabela respostas (etapa = 5)",
    6: "tabela respostas (etapa = 6)",
}


def _mesma_resposta(obtido, esperado):
    """Compara a resposta do aluno com a esperada TOLERANDO o tipo numerico:
    o mongosh grava numero como double (9 vira 9.0), o cqlsh como int. Assim
    9, 9.0 e "9" conferem entre si; fora de numero, compara texto."""
    def num(x):
        try:
            f = float(x)
        except (TypeError, ValueError):
            return None
        return int(f) if f == int(f) else f
    a, b = num(obtido), num(esperado)
    if a is not None and b is not None:
        return a == b
    return str(obtido).strip() == str(esperado).strip()


def resposta_confere(e):
    """Le, EM SILENCIO, a resposta que SO o aluno grava (o mesmo leitor do
    pergunta_do_aluno) para o make status. True = conferiu; False = falta,
    nao bate, ou nao deu para ler. Etapa sem resposta propria conta como OK."""
    leitor = {
        2: _resp_mongo, 3: _resp_redis, 4: _resp_neo4j,
        5: _resp_cassandra, 6: _resp_clickhouse,
    }.get(e)
    if leitor is None:
        return True
    u, r = universo()
    try:
        _pergunta, _onde, obtido, esperado = leitor(u, r)
    except Exception:                                   # noqa: BLE001
        return False
    return obtido is not None and _mesma_resposta(obtido, esperado)


def pergunta_do_aluno(e):
    """A etapa so passa com um resultado que SO o aluno grava.

    Cada banco pede a resposta de uma consulta que o aluno escreve e grava
    num lugar proprio (uma colecao, uma chave, um no, uma tabela). O valor
    certo e recalculado aqui, na hora, a partir do universo do gerador - o
    mesmo que o seed carregou. Assim a etapa nao passa so por o banco estar
    populado: passa quando o aluno fez a consulta e gravou a resposta certa.

    De proposito, quando a resposta esta errada, NAO mostramos o valor certo:
    isso e o gabarito, e a graca do exercicio e voce chegar nele.
    """
    leitor = {
        2: _resp_mongo, 3: _resp_redis, 4: _resp_neo4j,
        5: _resp_cassandra, 6: _resp_clickhouse,
    }.get(e)
    if leitor is None:
        return
    onde = ONDE_RESPOSTA.get(e, "o lugar da sua resposta")
    u, r = universo()
    try:
        pergunta, onde, obtido, esperado = leitor(u, r)
    except Exception as exc:                            # noqa: BLE001
        # ler a resposta falhou (banco caiu, tabela sumiu): isso REPROVA a
        # etapa - sem ler nao da para dizer que o aluno respondeu certo.
        falhou("não consegui ler a sua resposta em %s: %s" % (onde, str(exc)[:80]))
        return
    nota("A sua vez (secao «Sua vez: grave a sua resposta» do roteiro):")
    if obtido is None:
        falhou("%s: voce ainda nao gravou a sua resposta em %s. Escreva a consulta, "
               "rode e grave o resultado (secao «Sua vez: grave a sua resposta»)" % (pergunta, onde))
    elif _mesma_resposta(obtido, esperado):
        passou("%s: a sua resposta (%s) confere" % (pergunta, obtido))
    else:
        falhou("%s: a resposta gravada em %s (%s) nao confere. Revise a sua consulta e grave de "
               "novo (secao «Sua vez: grave a sua resposta»)" % (pergunta, onde, obtido))


def _resp_mongo(u, r):
    """Quantos produtos tem atributos.voltagem = 'Bivolt'? (indice esparso)"""
    from pymongo import MongoClient
    db = MongoClient(os.getenv("MONGO_URI"), serverSelectionTimeoutMS=8000)["liga_sudoers"]
    doc = db.respostas.find_one({"_id": "etapa2"})
    obtido = doc.get("valor") if doc else None
    esperado = sum(1 for p in u.produtos if p["atributos"].get("voltagem") == "Bivolt")
    return ("produtos com voltagem Bivolt", "respostas (_id: etapa2)", obtido, esperado)


def _resp_redis(u, r):
    """Quantas pessoas usaram mais de um dispositivo (device:hist com +1 item)?"""
    import redis
    rd = redis.Redis(host=os.getenv("REDIS_HOST", "redis"),
                     password=os.getenv("REDIS_PASS", "sudoers"),
                     decode_responses=True, socket_timeout=8)
    rd.ping()
    obtido = rd.get("resposta:etapa3")
    # o esperado vem do PROPRIO Redis (SCAN + SCARD), como o roteiro manda contar.
    # Assim quem resolveu o chamado j1 - que acerta um device:hist no Redis - nao
    # e reprovado por uma diferenca que vive no Redis e nao no universo do gerador.
    esperado = sum(1 for k in rd.scan_iter(match="device:hist:*", count=500)
                   if rd.scard(k) > 1)
    return ("pessoas que usaram mais de um dispositivo", "resposta:etapa3", obtido, esperado)


def _resp_neo4j(u, r):
    """Quantas pessoas estao ligadas a um dispositivo compartilhado (anel)?"""
    from neo4j import GraphDatabase
    drv = GraphDatabase.driver(os.getenv("NEO4J_URI", "bolt://neo4j:7687"),
                               auth=(os.getenv("NEO4J_USER", "neo4j"),
                                     os.getenv("NEO4J_PASS", "sudoers123")))
    with drv.session() as s:
        reg = s.run("MATCH (r:Resposta {etapa: 4}) RETURN r.valor AS v").single()
    drv.close()
    obtido = reg["v"] if reg else None
    dev_pes = {}
    for ped in u.pedidos:
        dev_pes.setdefault(ped["auditoria"]["device_id"], set()).add(ped["id_pessoa"])
    pessoas = set()
    for pes in dev_pes.values():
        if len(pes) > 1:
            pessoas |= pes
    esperado = len(pessoas)
    return ("pessoas ligadas a um dispositivo compartilhado", "no (:Resposta {etapa: 4})", obtido, esperado)


def _resp_cassandra(u, r):
    """Quantos pedidos a pessoa 1 fez? (consulta pela partition key)"""
    from cassandra.cluster import Cluster
    cs = Cluster([os.getenv("CASSANDRA_HOST", "cassandra")], connect_timeout=25).connect("liga_sudoers")
    try:
        linha = cs.execute("SELECT valor FROM respostas WHERE etapa = 5").one()
        obtido = linha.valor if linha else None
    except Exception:                                   # noqa: BLE001
        obtido = None          # a tabela respostas ainda nao existe
    esperado = sum(1 for p in u.pedidos if p["id_pessoa"] == 1)
    return ("pedidos da pessoa 1", "tabela respostas (etapa = 5)", obtido, esperado)


def _resp_clickhouse(u, r):
    """Quantos pedidos sao da UF 'SP'? (agregacao colunar)"""
    import clickhouse_connect
    ch = clickhouse_connect.get_client(host=os.getenv("CLICKHOUSE_HOST", "clickhouse"),
                                       username=os.getenv("CLICKHOUSE_USER", "sudoers"),
                                       password=os.getenv("CLICKHOUSE_PASS", "sudoers"))
    try:
        linhas = ch.query("SELECT valor FROM liga_sudoers.respostas FINAL WHERE etapa = 6").result_rows
        obtido = linhas[0][0] if linhas else None
    except Exception:                                   # noqa: BLE001
        obtido = None          # a tabela respostas ainda nao existe
    esperado = sum(1 for p in u.pedidos if p["auditoria"]["uf"] == "SP")
    return ("pedidos da UF SP", "tabela respostas (etapa = 6)", obtido, esperado)


def etapa7():
    if LAKE != "no_ar":
        nota("Esta etapa é OPCIONAL e depende do outro repositório: os containers do jornada_dados",
             "precisam estar no ar (a rede jornada_dados_app_network não existe agora).",
             "Sem ele não há o que conferir. Se você não vai fazer a integração, siga para a etapa 8.")
        return False

    passou("o jornada_dados está no ar (a rede jornada_dados_app_network existe)")
    no_ar_agora = [BANCOS[e]["servico"] for e in sorted(BANCOS) if no_ar(BANCOS[e]["servico"])]
    if not no_ar_agora:
        falhou("nenhum banco deste repositório está no ar para ser ligado (make tudo, ou o profile que você vai usar)")
        return True
    fora_da_rede = [s for s in no_ar_agora if s not in NA_REDE_DO_LAKE]
    if not fora_da_rede:
        passou("Ponte 0: os bancos no ar estão na rede do jornada_dados, com o apelido certo (%s)" % lista(no_ar_agora))
    else:
        falhou("Ponte 0: %s ainda não está(ão) na rede do jornada_dados com o apelido de serviço "
               "(Ponte 0 — a rede: make lake-conectar)" % lista(fora_da_rede))
    print()
    nota("As pontes 1, 2 e 3 gravam do lado de lá (Postgres, MinIO e Kafka do jornada_dados).",
         "A prova de cada uma está no próprio roteiro, logo depois do comando: a contagem no",
         "Postgres, a lista de objetos na zona raw e os tópicos do conector.")
    return True


def etapa8():
    viz = estado("streamlit")
    if viz == "ausente":
        falhou("o painel ainda não subiu (1. Painel Streamlit: docker compose --profile viz up -d)")
    elif viz not in ("running", "healthy"):
        falhou("o painel está parado (%s). Para voltar: docker compose --profile viz up -d" % viz)
    elif responde("http://streamlit:8501/_stcore/health", "ok", insistir=30,
                  aviso="esperando o painel abrir (alguns segundos)..."):
        passou("painel Streamlit no ar e respondendo (http://localhost:8501)")
        teste = painel_headless()
        if teste is None:
            lembrete("não consegui rodar o teste headless do painel (Testando o painel sem abrir o "
                     "navegador: docker compose run --rm seeder python tests/teste_viz.py)")
        elif teste[0] == 0:
            passou("o painel inteiro executa sem exceção: %d abas (o mesmo teste headless do roteiro)" % teste[1])
        else:
            falhou("o painel levantou %d exceção(ões) (Testando o painel sem abrir o navegador: "
                   "docker compose run --rm seeder python tests/teste_viz.py mostra quais)" % teste[0])
    else:
        falhou("o container do painel está no ar, mas a página não respondeu em 30 segundos (make logs s=streamlit)")

    com_dados, sem = [], []
    for e in sorted(BANCOS):
        b = BANCOS[e]
        if estado(b["servico"]) == "healthy" and olhar_banco(e)["populado"]:
            com_dados.append(b["nome"])
        else:
            sem.append(b["nome"])
    if com_dados:
        passou("bancos no ar e populados para as abas do painel: %s" % lista(com_dados))
    if sem:
        lembrete("sem %s no ar e populado(s), a aba correspondente mostra um aviso em vez dos dados, e a aba "
                 "Comparativo fica incompleta (make tudo sobe e popula os cinco)" % lista(sem))

    mb = estado("metabase")
    driver = os.path.exists(os.path.join(RAIZ, "metabase", "plugins", "clickhouse.metabase-driver.jar"))
    if mb == "ausente":
        lembrete("o Metabase não está no ar: a seção 3 (BI para você montar sozinho) ainda não foi feita (make bi)")
    elif mb not in ("healthy", "starting"):
        falhou("o Metabase está parado ou doente (%s): make logs s=metabase" % mb)
    elif not responde("http://metabase:3000/api/health", "ok", insistir=180 if mb == "starting" else 0,
                      aviso="esperando o Metabase abrir (ele leva de 1 a 2 minutos)..."):
        falhou("o Metabase não respondeu: espere mais um pouco e confira de novo (make logs s=metabase)")
    else:
        passou("Metabase no ar (http://localhost:3010)")
        if driver:
            passou("driver do ClickHouse baixado em metabase/plugins/")
        else:
            falhou("falta o driver do ClickHouse em metabase/plugins/: o ClickHouse não aparece na "
                   "lista de bancos (3. Metabase: suba com make bi, que baixa o driver)")

    print()
    nota("Abrir as 7 abas, ver o mapa e montar o dashboard no Metabase é com você: confira pela",
         "lista do docs/checklist.md (item Dataviz).")


def etapa9():
    import redis
    senha = os.getenv("REDIS_PASS", "sudoers")
    try:
        prim = redis.Redis(host=os.getenv("REDIS_HOST", "redis"), password=senha,
                           decode_responses=True, socket_timeout=8)
        prim.ping()
    except Exception as e:                              # noqa: BLE001
        falhou("o Redis da etapa 3 não está no ar (suba com docker compose --profile chavevalor up -d): %s"
               % str(e)[:80])
        return

    rep_host = os.getenv("REDIS_REPLICA_HOST", "redis_replica")
    try:
        rep = redis.Redis(host=rep_host, password=senha, decode_responses=True, socket_timeout=8)
        info_rep = rep.info("replication")
    except Exception:                                   # noqa: BLE001
        info_rep = None
    info_prim = prim.info("replication")

    if info_rep is None:
        falhou("a réplica ainda não subiu (1. Subindo a réplica: make replica). Sem ela não há o que conferir")
        return
    if (info_rep.get("role") == "slave" and info_rep.get("master_link_status") == "up"
            and info_prim.get("connected_slaves", 0) >= 1):
        passou("a réplica está no ar e sincronizada com o primário (master_link_status: up)")
    else:
        falhou("a réplica subiu, mas não está sincronizada com o primário (master_link_status: %s). "
               "Veja make logs e o replicaof (1. Subindo a réplica)" % info_rep.get("master_link_status"))
        return

    # o que volta quando o nó retorna: a réplica confirma as gravações de novo
    try:
        acks = int(prim.execute_command("WAIT", 1, 300))
    except Exception:                                   # noqa: BLE001
        acks = 0
    if acks >= 1:
        passou("WAIT 1 confirma a gravação na réplica agora: %d (é o que volta quando o nó retorna)" % acks)
    else:
        falhou("WAIT 1 devolveu 0: a réplica não está confirmando as gravações (ela voltou mesmo? make logs)")

    # a chave de prova escrita no primário chegou à réplica (consistência eventual)
    prova_prim = prim.get("etapa9:prova")
    prova_rep = rep.get("etapa9:prova")
    if prova_prim is not None and prova_prim == prova_rep:
        passou("a chave etapa9:prova escrita no primário chegou à réplica (replicação / consistência eventual)")
    else:
        falhou("a chave etapa9:prova não está igual nos dois nós (2. Replicação em ação: escreva etapa9:prova "
               "no primário e confira na réplica)")

    # prova de que a réplica REALMENTE caiu e voltou (queda_da_replica). E o que
    # foi gravado durante a queda (o INCR etapa9:contador) tem de aparecer na
    # réplica quando ela ressincroniza.
    syncs, provada = queda_da_replica(prim)
    if syncs >= 2:
        passou("a réplica caiu e ressincronizou: sync_full + sync_partial_ok = %d no primário" % syncs)
    elif provada:
        passou("a réplica caiu e ressincronizou: você já provou isso antes de religar o ambiente")
    else:
        falhou("não há prova da queda: sync_full + sync_partial_ok = %d no primário (esperado ≥ 2). Derrube "
               "a réplica e religue-a (3. A réplica cai no meio da gravação)" % syncs)
    try:
        contador = int(rep.get("etapa9:contador") or 0)
    except Exception:                                   # noqa: BLE001
        contador = 0
    if contador > 0:
        passou("o que foi gravado durante a queda chegou à réplica quando ela voltou: etapa9:contador = %d" % contador)
    else:
        falhou("etapa9:contador não chegou à réplica (3. A réplica cai: deixe o INCR etapa9:contador rodando "
               "durante a queda e religue a réplica)")

    # a conclusão do aluno sobre o nível de consistência quando a réplica cai
    nota("A sua vez (seção «Sua vez: grave a conclusão» do roteiro):")
    resp = prim.hgetall("resposta:etapa9")
    if not resp:
        falhou("você ainda não gravou a conclusão em resposta:etapa9 (seção «Sua vez: grave a conclusão»)")
        return
    # o certo vem da semântica da replicação: com a réplica no ar, WAIT 1 = 1;
    # com ela derrubada, nenhuma réplica confirma, WAIT 1 = 0. Quando erra, não
    # dizemos o valor certo (é o gabarito).
    esperado = {"acks_no_ar": "1", "acks_na_queda": "0"}
    errou = [c for c, v in esperado.items() if str(resp.get(c, "")).strip() != v]
    if not errou:
        passou("conclusão conferida: WAIT 1 devolveu %s com a réplica no ar e %s com ela derrubada"
               % (resp.get("acks_no_ar"), resp.get("acks_na_queda")))
    else:
        falhou("a sua conclusão em resposta:etapa9 não confere (campos: %s). Refaça o experimento e grave de "
               "novo (seção «Sua vez: grave a conclusão»)" % ", ".join(errou))


# --------------------------------------------------------------------------
# make conferir e=N
# --------------------------------------------------------------------------
def cmd_conferir(e):
    numero, _, titulo, arquivo = ETAPAS[e]
    print()
    print("%sConferindo a etapa %d - %s%s (%s)" % (N, numero, titulo, F, arquivo))
    print()

    tem_o_que_conferir = True
    if e == 0:
        etapa0()
    elif e == 1:
        etapa1()
    elif e in BANCOS:
        etapa_banco(e)
    elif e == 7:
        tem_o_que_conferir = etapa7()
    elif e == 8:
        etapa8()
    elif e == 9:
        etapa9()

    seguinte = roteiro(e + 1) if e + 1 < len(ETAPAS) else DESAFIOS
    print()
    if falhas:
        print("%s%d %s a corrigir.%s O texto entre parênteses diz como resolver. Roteiro desta etapa: %s"
              % (R, falhas, "item" if falhas == 1 else "itens", F, arquivo))
        print()
        return 1
    if not tem_o_que_conferir:
        print("%sEtapa %d: nada a conferir no ambiente.%s Roteiro seguinte: %s" % (N, numero, F, seguinte))
    elif avisos:
        print("%s✅ Etapa %d conferida.%s %sVeja %s acima (⚠️).%s Roteiro seguinte: %s"
              % (V, numero, F, A, "o lembrete" if avisos == 1 else "os %d lembretes" % avisos, F, seguinte))
    else:
        print("%s✅ Etapa %d conferida.%s Roteiro seguinte: %s" % (V, numero, F, seguinte))
    print()
    return 0


# --------------------------------------------------------------------------
# make status
# --------------------------------------------------------------------------
def item(feito, texto):
    return "%s %s" % ("%s✅%s" % (V, F) if feito else "%s⬜%s" % (C, F), texto)


def cmd_status():
    linhas = {}
    # situacao de cada etapa que deixa rastro:
    #   feita | pendente (da para ver e falta algo) | nova (nunca subiu) | guardada (fora do ar, com dados)
    situacao = {}

    u, r = universo()
    linhas[0] = "   ".join([item(True, "Docker"), item(True, "caixa de ferramentas"),
                            item(True, "gerador (semente %s)" % u.semente)])
    linhas[1] = "%se experimentos: confira pelo roteiro (e por make conferir e=1)%s" % (C, F)

    for e in sorted(BANCOS):
        b = BANCOS[e]
        s = b["servico"]
        est = estado(s)
        if est == "healthy" and s not in SEM_REDE:
            olhado = olhar_banco(e)
            n = len(olhado["itens"])
            if olhado["certo"] and resposta_confere(e):
                situacao[e] = "feita"
                linhas[e] = "   ".join([item(True, "no ar"),
                                        item(True, "populado, igual ao gerador (%d conferências)" % n),
                                        item(True, "sua resposta (seção Sua vez)")])
            elif olhado["certo"]:
                situacao[e] = "pendente"
                linhas[e] = "   ".join([item(True, "no ar"),
                                        item(True, "populado, igual ao gerador (%d conferências)" % n),
                                        item(False, "falta a sua resposta (seção Sua vez)")])
            elif olhado["populado"]:
                situacao[e] = "pendente"
                ruins = sum(1 for i in olhado["itens"] if not i[1]) + (1 if olhado["erro"] else 0)
                linhas[e] = "   ".join([item(True, "no ar"),
                                        item(False, "populado, mas diferente do gerador em %d de %d conferências" % (ruins, n))])
            else:
                situacao[e] = "pendente"
                linhas[e] = "   ".join([item(True, "no ar"), item(False, "populado (o seed ainda não rodou)")])
        elif est == "ausente":
            if s in COM_VOLUME:
                situacao[e] = "guardada"
                linhas[e] = "%sfora do ar agora; os dados estão guardados (para ver: make aula a=%s)%s" % (C, b["perfil"], F)
            else:
                situacao[e] = "nova"
                linhas[e] = "%s   %s(para subir só este banco: make aula a=%s)%s" % (item(False, "ainda não subiu"), C, b["perfil"], F)
        else:
            situacao[e] = "pendente"
            motivo = {"starting": "iniciando: espere e rode de novo", "unhealthy": "doente (unhealthy): make logs s=%s" % s}
            if s in SEM_REDE:
                texto = "sem rede Docker: make consertar"
            else:
                texto = motivo.get(est, "parado: docker compose --profile %s up -d" % b["perfil"])
            linhas[e] = "%s   %s(%s)%s" % (item(False, "no ar"), C, texto, F)

    if LAKE == "no_ar":
        no_ar_agora = [BANCOS[e]["servico"] for e in sorted(BANCOS) if no_ar(BANCOS[e]["servico"])]
        ligados = bool(no_ar_agora) and all(s in NA_REDE_DO_LAKE for s in no_ar_agora)
        linhas[7] = "%sopcional%s   %s" % (C, F, item(ligados, "bancos ligados à rede do jornada_dados (Ponte 0)"))
    else:
        linhas[7] = "%sopcional: precisa do repositório jornada_dados no ar%s" % (C, F)

    viz = estado("streamlit")
    painel = viz in ("running", "healthy") and responde("http://streamlit:8501/_stcore/health", "ok")
    mb = estado("metabase") == "healthy"
    situacao[ETAPA_VIZ] = "feita" if painel else ("nova" if viz == "ausente" else "pendente")
    linhas[ETAPA_VIZ] = "   ".join([item(painel, "painel Streamlit no ar"), item(mb, "Metabase no ar")])

    rep = olhar_replica()
    situacao[9] = rep
    if rep == "feita":
        linhas[9] = "   ".join([item(True, "réplica no ar"),
                                item(True, "sincronizada; queda provada e conclusão gravada")])
    elif rep == "pendente":
        linhas[9] = "   ".join([item(True, "réplica no ar"),
                                item(False, "falta sincronizar, provar a queda ou a sua resposta (seção Sua vez)")])
    else:
        linhas[9] = "%sréplica e consistência: suba a réplica (make replica) e confira (make conferir e=9)%s" % (C, F)

    for e, nome, _, _ in ETAPAS:
        print("  %s%d %-11s%s %s%-7s%s %s" % (N, e, nome, F, C, MARCA[e], F, linhas[e]))
    print("  %scontam para a disciplina: etapas 2 a 5 e 9.   extra (opcional, aprofunda o assunto): 6, 7 e 8.%s"
          % (C, F))
    print()

    # ------------------------------------------------------------------
    # O que fazer agora. Aqui o ambiente so sabe dizer se o banco da etapa
    # esta no ar e populado, e nao ate onde o aluno LEU o roteiro (o seed
    # roda no comeco da aula). Por isso a ultima palavra e do roteiro.
    # ------------------------------------------------------------------
    def e_lista(etapas):
        etapas = [str(e) for e in etapas]
        return etapas[0] if len(etapas) == 1 else "%s e %s" % (", ".join(etapas[:-1]), etapas[-1])

    # A conclusao da trilha olha SO as etapas que contam (2 a 5 e 9). As extras
    # (6, 7 e 8) aparecem marcadas, mas nao prendem a conclusao.
    conta = {e: situacao[e] for e in situacao if e in CONTA}
    pendentes = [e for e in sorted(conta) if conta[e] == "pendente"]
    prontas = [e for e in sorted(conta) if conta[e] == "feita"]
    novas = [e for e in sorted(conta) if conta[e] == "nova"]
    guardadas = [e for e in sorted(conta) if conta[e] == "guardada"]
    detalhar = None

    if not pendentes and not prontas and not guardadas:
        print("  %s➡️  Você está no começo da trilha.%s A etapa 1 é de leitura e não precisa de banco no ar:" % (N, F))
        print("     se ainda não fez, comece por %s" % roteiro(1))
        print("     se já fez, a próxima é a etapa 2 - %s: %s" % (ETAPAS[2][2], roteiro(2)))
        detalhar = 2
    elif pendentes:
        e = pendentes[0]
        print("  %s➡️  Continue na etapa %d - %s:%s %s" % (N, e, ETAPAS[e][2], F, roteiro(e)))
        print("     %sO banco dela está no ar, mas falta algo (a linha acima diz o quê).%s" % (C, F))
        detalhar = e
    elif prontas:
        if len(prontas) == 1:
            e = prontas[0]
            print("  %s➡️  No ar e pronta para estudar: etapa %d - %s:%s %s" % (N, e, ETAPAS[e][2], F, roteiro(e)))
        else:
            print("  %s➡️  No ar e prontas para estudar: etapas %s.%s" % (N, e_lista(prontas), F))
            print("     Siga os roteiros na ordem da trilha: %s (etapa 1, de leitura), depois %s, e assim por diante."
                  % (roteiro(1), roteiro(prontas[0])))
        print("     %sO ambiente mostra que o banco está no ar e populado, e não até onde você leu:%s" % (C, F))
        print("     %so roteiro é quem guia, e cada um termina com o make conferir e=N da etapa.%s" % (C, F))
        if novas:
            e = novas[0]
            como = como_subir(e)
            print("     Depois, a próxima a subir é a etapa %d - %s: %s (%s)" % (e, ETAPAS[e][2], roteiro(e), como))
        elif not guardadas:
            print("     %s🏁 Trilha concluída: as etapas que contam para a disciplina (2 a 5 e 9) estão feitas.%s"
                  % (V, F))
            print("     %sAs extras (6, 7 e 8) são opcionais e aprofundam o assunto; não prendem a conclusão.%s"
                  % (C, F))
            print("     Terminou os roteiros? Agora são os desafios: %s" % DESAFIOS)
        detalhar = prontas[0]
    else:
        print("  %s➡️  Nenhum banco no ar agora.%s" % (N, F))
        if novas:
            e = novas[0]
            como = como_subir(e)
            print("     A próxima etapa que ainda não subiu é a %d - %s: %s (%s)" % (e, ETAPAS[e][2], roteiro(e), como))
            detalhar = e
        else:
            print("     Para voltar a uma etapa, suba o banco dela (make aula a=...) ou a stack inteira (make tudo).")
            detalhar = guardadas[0]

    if len(guardadas) == 1:
        e = guardadas[0]
        print("  %sNão deu para olhar a etapa %d: o banco dela está fora do ar (os dados ficam guardados).%s" % (C, e, F))
        print("  %sPara conferir, suba o banco (make aula a=%s) e rode make conferir e=%d.%s"
              % (C, BANCOS[e]["perfil"], e, F))
    elif guardadas:
        print("  %sNão deu para olhar as etapas %s: os bancos delas estão fora do ar (os dados ficam guardados).%s"
              % (C, e_lista(guardadas), F))
        print("  %sPara conferir uma delas, suba o banco (make aula a=...) e rode make conferir e=N.%s" % (C, F))
    print("  %sO detalhe de uma etapa, item por item: make conferir e=%d   (de 0 a 9)%s" % (C, detalhar, F))
    print()
    return 0


# --------------------------------------------------------------------------
def main():
    args = sys.argv[1:]
    if args[:1] == ["status"]:
        return cmd_status()
    if args[:1] == ["conferir"] and len(args) >= 2 and args[1].isdigit() and int(args[1]) < len(ETAPAS):
        return cmd_conferir(int(args[1]))
    print("uso: python tests/trilha.py status")
    print("     python tests/trilha.py conferir N        (N de 0 a %d)" % (len(ETAPAS) - 1))
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
