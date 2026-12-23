# -*- coding: utf-8 -*-
"""
Utilidades compartilhadas pelos seeds.

Existe por um motivo so: quando o aluno roda o seed antes de o banco
terminar de subir, ele NAO pode receber um traceback de 30 linhas. Ele
precisa receber "esperando o Cassandra... (12s)" e, se falhar mesmo, uma
mensagem que diga exatamente o que fazer.
"""
import glob
import os
import sys
import time

V, A, R, C, F = "\033[92m", "\033[93m", "\033[91m", "\033[90m", "\033[0m"

# Quanto esperar cada banco. O Cassandra e disparado o mais lento para subir.
LIMITES = {
    "MongoDB": 90,
    "Redis": 30,
    "Neo4j": 120,
    "Cassandra": 300,
    "ClickHouse": 90,
    "PostgreSQL": 60,
    "MinIO": 60,
}

# banco -> (profile do compose, nome do servico)
AJUDA = {
    "MongoDB":    ("documento",  "mongodb"),
    "Redis":      ("chavevalor", "redis"),
    "Neo4j":      ("grafo",      "neo4j"),
    "Cassandra":  ("widecolumn", "cassandra"),
    "ClickHouse": ("colunar",    "clickhouse"),
}


def conectar(banco, tentar, limite=None):
    """Tenta conectar ate dar certo ou estourar o tempo.

    `tentar` e uma funcao sem argumentos que conecta e devolve o cliente.
    Qualquer excecao dela e tratada como "ainda nao esta pronto".
    """
    limite = limite or LIMITES.get(banco, 90)
    inicio = time.time()
    ultimo_erro = None
    avisou = False

    while time.time() - inicio < limite:
        try:
            cliente = tentar()
            if avisou:
                print("\r  %s✅%s %s respondeu depois de %ds%s"
                      % (V, F, banco, int(time.time() - inicio), " " * 20))
            return cliente
        except Exception as e:                       # noqa: BLE001
            ultimo_erro = e
            if not avisou:
                print("  %s⏳%s %s ainda nao esta pronto. Esperando (ate %ds)..."
                      % (A, F, banco, limite), flush=True)
                avisou = True
            print("\r     %s%ds%s" % (C, int(time.time() - inicio), F),
                  end="", flush=True)
            time.sleep(3)

    # ------------------------------------------------ desistiu: explique bem
    print("\r%s\r" % (" " * 40), end="")
    print("\n  %s❌ Nao consegui falar com o %s em %ds.%s\n" % (R, banco, limite, F))
    perfil, servico = AJUDA.get(banco, (None, None))
    print("  %sO que costuma ser:%s" % (C, F))
    if perfil:
        print("    1. o banco nao esta no ar. Suba com:")
        print("         docker compose --profile %s up -d" % perfil)
        print("    2. ele ainda esta subindo. Veja o estado:")
        print("         make status")
        print("    3. ele subiu com erro. Veja o log:")
        print("         make logs s=%s" % servico)
    else:
        print("    1. o servico do jornada_dados nao esta no ar")
        print("    2. voce esqueceu o overlay de rede:")
        print("         -f docker-compose.yml -f docker-compose.lake.yml")
    print("\n  %sDetalhe tecnico: %s: %s%s\n"
          % (C, type(ultimo_erro).__name__, str(ultimo_erro)[:160], F))
    sys.exit(1)


# --------------------------------------------------------------------------
# Parar e voltar nao apaga nada
#
# O seed limpa o banco antes de gravar. Isso e certo quando o aluno PEDE
# (make seed-<banco>), e errado quando ele so religou o ambiente: a resposta
# que ele gravou iria junto. Por isso o make subir, o make tudo e o make aula
# chamam os seeds com --se-preciso, que deixa em paz o banco ja carregado.
#
# "Falta carregar" e um arquivo, .trilha/recarregar-<alvo>. O seed o cria ANTES
# de apagar e so o tira quando termina: carga interrompida, em qualquer ponto,
# nunca passa por completa. O make restaurar-momento (e o atualizar) cria os
# cinco, para os bancos recarregarem no proximo make subir, tudo ou aula.
# --------------------------------------------------------------------------
TRILHA = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".trilha")


def manter(banco, alvo, completo, resposta=None):
    """Verdadeiro quando o seed deve deixar o banco como esta. Se devolve falso, a
    marca de "falta carregar" ja foi gravada e o seed pode apagar.

    `completo` olha o que o seed grava por ULTIMO. `resposta` diz se ha resposta
    do aluno que a carga apagaria (so o Redis e o Neo4j, que limpam o banco inteiro;
    nos outros a tabela respostas fica): sem o aluno pedir, ela nao se apaga nunca.
    Se uma das duas der erro, o seed para: na duvida, nao se apaga nada.
    """
    falta = os.path.join(TRILHA, "recarregar-" + alvo)
    if "--se-preciso" in sys.argv[1:]:
        if not os.path.exists(falta) and completo():
            print("  ✅ %s já carregado: nada foi apagado. (make seed-%s apaga e carrega de novo.)" % (banco, alvo))
            return True
        if resposta and resposta():
            print("  ⚠️  %s: falta recarregar os dados do curso, mas há resposta sua gravada, e nada foi apagado."
                  "\n     Para recarregar (a resposta sai junto, e você grava de novo): make seed-%s" % (banco, alvo))
            return True
    try:
        if not os.path.exists(falta):
            os.makedirs(TRILHA, exist_ok=True)
            open(falta, "w").close()
    except OSError as e:
        sys.exit("\n  ❌ %s: nada foi apagado nem carregado, porque não consegui gravar na pasta .trilha (%s)."
                 "\n     Rode pelo make, que acerta a permissão: make seed-%s\n" % (banco, e.strerror, alvo))
    return False


def carregou(alvo, *marcas):
    """No fim da carga: a marca de "falta carregar" (e as que dependiam dos dados antigos) sai."""
    for nome in ("recarregar-" + alvo,) + marcas:
        for caminho in glob.glob(os.path.join(TRILHA, nome)):
            os.remove(caminho)


def parametros():
    """Tamanho do universo, lido do ambiente com os mesmos padroes do .env."""
    return dict(
        semente=int(os.getenv("SEMENTE", 42)),
        n_pessoas=int(os.getenv("N_PESSOAS", 500)),
        n_produtos=int(os.getenv("N_PRODUTOS", 200)),
        n_pedidos=int(os.getenv("N_PEDIDOS", 5000)),
    )
