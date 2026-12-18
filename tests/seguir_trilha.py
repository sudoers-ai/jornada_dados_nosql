# -*- coding: utf-8 -*-
"""
Segue a trilha EXATAMENTE como esta escrita nos READMEs.

Ferramenta de quem MANTEM o repositorio (o aluno nao precisa dela). Ela le
os READMEs na ordem da trilha e executa cada bloco de codigo marcado:

    <!-- rodar: shell -->   comando de terminal, na raiz do repositorio

Bloco sem marca (saida esperada, comando interativo, exemplo, consulta para
colar no shell do banco) e ignorado.
`<!-- rodar: shell falha-esperada -->` = o comando DEVE falhar.

`<!-- teste: comando -->` = comando que so este script roda, no lugar de um
trecho que o aluno faz de forma interativa (um shell aberto, dois terminais,
uma tela no navegador).

O caminho seguido e o da stack inteira (`make tudo`, a Opcao A do README).
A etapa 7 (integracao) depende do repositorio jornada_dados no ar e fica de
fora: os blocos dela nao sao marcados.

Se a documentacao mandar o aluno fazer algo que nao funciona, este script
quebra. E assim que se garante que o passo a passo nao envelhece.

Uso (roda na SUA maquina, nao no container - ele chama docker e make):
    python3 tests/seguir_trilha.py                 # a trilha inteira
    python3 tests/seguir_trilha.py --listar        # so mostra os blocos
    python3 tests/seguir_trilha.py --de 3 --ate 4  # so as etapas 3 e 4
    python3 tests/seguir_trilha.py --comparar      # avisa onde a saida real
                                                   # difere da escrita no roteiro
    python3 tests/seguir_trilha.py --respostas P   # roda P/eN.sh (a resposta que
                                                   # so o aluno grava, fora deste
                                                   # repo publico) antes de cada
                                                   # make conferir e=N
    python3 tests/seguir_trilha.py --autoteste     # testes do mantenedor:
                                                   # a etapa 9 reprova sem a queda,
                                                   # e pergunta_do_aluno reprova
                                                   # quando o leitor lanca excecao

Comece SEMPRE de um ambiente limpo:  make limpar SIM=1 && python3 tests/seguir_trilha.py
(a stack inteira pede ~6 GB de RAM livres)
"""
import argparse
import os
import re
import subprocess
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (numero da etapa, arquivo)
TRILHA = [
    (0, "README.md"),
    (1, "gerador/README.md"),
    (2, "mongodb/README.md"),
    (3, "redis/README.md"),
    (4, "neo4j/README.md"),
    (5, "cassandra/README.md"),
    (6, "clickhouse/README.md"),
    (7, "integracao/README.md"),
    (8, "viz/README.md"),
    (9, "replica/README.md"),
]

MARCA = re.compile(r"<!--\s*rodar:\s*(\w+)([^>]*?)-->\s*\n```[\w]*\n(.*?)\n```"
                   r"|<!--\s*teste:\s*(.+?)\s*-->", re.S)
V, A, R, C, N, F = "\033[92m", "\033[93m", "\033[91m", "\033[90m", "\033[1m", "\033[0m"


SAIDA = re.compile(r"\A\s*(?:[^\n`<#]*\n){0,6}?\s*```\n(.*?)\n```", re.S)


def blocos_de(arquivo):
    with open(os.path.join(RAIZ, arquivo), encoding="utf-8") as fh:
        texto = fh.read()
    achados = list(MARCA.finditer(texto))
    for i, m in enumerate(achados):
        linha = texto.count("\n", 0, m.start()) + 1
        if m.group(4):      # <!-- teste: comando --> : substitui um trecho manual (cliques)
            yield {"tipo": "shell", "opcoes": ["so-no-teste"], "codigo": m.group(4), "linha": linha,
                   "esperado": None}
            continue
        # a "saida esperada" e o bloco SEM linguagem que vem logo depois do comando
        fim = achados[i + 1].start() if i + 1 < len(achados) else len(texto)
        s = SAIDA.match(texto[m.end():fim])
        yield {"tipo": m.group(1), "opcoes": m.group(2).split(), "codigo": m.group(3), "linha": linha,
               "esperado": s.group(1) if s else None}


def limpar(texto):
    texto = re.sub(r"\x1b\[[0-9;]*m", "", texto)
    return [re.sub(r"\s+", " ", l).strip() for l in texto.splitlines() if l.strip()]


def comparar(esperado, real):
    """Devolve None se a saida real contem a esperada; senao, a 1a linha que nao bateu.

    Uma linha so com "..." no esperado vale como "qualquer coisa aqui".
    """
    real = limpar(real)
    pos = 0
    for linha in limpar(esperado):
        if linha == "...":
            continue
        try:
            pos = real.index(linha, pos) + 1
        except ValueError:
            return linha
    return None


def executar(bloco, mostrar):
    if bloco["tipo"] != "shell":
        raise SystemExit("tipo de bloco desconhecido em %s: %s" % (bloco["linha"], bloco["tipo"]))
    proc = subprocess.run(["bash", "-eo", "pipefail", "-c", bloco["codigo"]], cwd=RAIZ,
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    falhou = proc.returncode != 0
    esperava_falha = "falha-esperada" in bloco["opcoes"]
    ok = falhou == esperava_falha
    if mostrar or not ok:
        saida = proc.stdout.rstrip()
        if saida:
            print("\n".join("      " + linha for linha in saida.splitlines()[-mostrar if mostrar else -40:]))
    bloco["saida"] = proc.stdout
    return ok


def rodar_resposta(pasta, codigo):
    """Com --respostas, antes de um 'make conferir e=N' roda PASTA/eN.sh - a
    resposta que SO o aluno grava (ela nao fica neste repositorio publico).
    Devolve True se nao havia o que rodar ou o script passou."""
    m = re.search(r"make conferir e=(\d+)", codigo)
    if not m:
        return True
    script = os.path.join(pasta, "e%s.sh" % m.group(1))
    if not os.path.exists(script):
        return True
    print("   %s↳ resposta e%s.sh%s" % (C, m.group(1), F), flush=True)
    proc = subprocess.run(["bash", script], cwd=RAIZ, stdin=subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if proc.returncode != 0:
        print("\n".join("      " + l for l in proc.stdout.rstrip().splitlines()[-20:]))
    return proc.returncode == 0


def _make(alvo):
    return subprocess.run(["bash", "-c", "make " + alvo], cwd=RAIZ, stdin=subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def teste_leitor_que_quebra():
    """Teste unitario do pergunta_do_aluno: quando o leitor da resposta lanca
    excecao, a etapa tem de REPROVAR (uma falha), nunca passar calada. Roda no
    container de ferramentas, onde o tests/trilha.py vive."""
    codigo = (
        "import io, contextlib, sys; sys.path.insert(0, 'tests'); import trilha\n"
        "trilha.falhas = 0\n"
        "trilha.universo = lambda: (None, None)\n"
        "def quebra(u, r):\n"
        "    raise RuntimeError('o banco caiu no meio da leitura')\n"
        "trilha._resp_redis = quebra\n"
        "with contextlib.redirect_stdout(io.StringIO()):\n"
        "    trilha.pergunta_do_aluno(3)\n"
        "assert trilha.falhas == 1, 'esperava 1 falha, veio %d' % trilha.falhas\n"
        "print('OK')\n"
    )
    proc = subprocess.run(["docker", "compose", "run", "--rm", "-T", "seeder", "python", "-c", codigo],
                          cwd=RAIZ, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True)
    return proc.returncode == 0 and "OK" in proc.stdout, proc.stdout.rstrip()


def autoteste():
    """Guardrails do mantenedor. Rode com a stack no ar e 'make replica' feito,
    mas SEM o experimento da queda: a etapa 9 tem de reprovar e o make status
    NAO pode dizer 'Trilha concluida'."""
    falhas = 0

    p = _make("conferir e=9")
    if p.returncode == 0:
        print("%s❌ make conferir e=9 passou SEM a queda da replica%s" % (R, F)); falhas += 1
    else:
        print("%s✅ make conferir e=9 reprova sem a queda da replica%s" % (V, F))

    s = _make("status")
    if "Trilha conclu" in s.stdout:
        print("%s❌ make status disse 'Trilha concluida' sem a resposta da etapa 9%s" % (R, F)); falhas += 1
    else:
        print("%s✅ make status nao declara a trilha concluida sem a etapa 9%s" % (V, F))

    ok, saida = teste_leitor_que_quebra()
    if ok:
        print("%s✅ pergunta_do_aluno reprova quando o leitor lanca excecao%s" % (V, F))
    else:
        print("%s❌ pergunta_do_aluno NAO reprovou com um leitor que lanca excecao%s" % (R, F))
        print("\n".join("      " + l for l in saida.splitlines()[-10:])); falhas += 1

    print()
    if falhas:
        print("%s❌ %d teste(s) de maintainer falhou(aram).%s" % (R, falhas, F)); return 1
    print("%s✅ testes de maintainer OK.%s" % (V, F)); return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--de", type=int, default=0)
    ap.add_argument("--ate", type=int, default=99)
    ap.add_argument("--listar", action="store_true")
    ap.add_argument("--mostrar", type=int, default=0, help="mostra as ultimas N linhas da saida de cada bloco")
    ap.add_argument("--comparar", action="store_true",
                    help="avisa quando a saida real difere da 'saida esperada' escrita no roteiro")
    ap.add_argument("--respostas", metavar="PASTA",
                    help="PASTA com eN.sh (a resposta que so o aluno grava); roda cada um antes do make conferir e=N")
    ap.add_argument("--autoteste", action="store_true",
                    help="testes do mantenedor (precisa da stack + make replica, SEM a queda feita)")
    args = ap.parse_args()

    if args.autoteste:
        return autoteste()

    total = diferentes = 0
    for etapa, arquivo in TRILHA:
        if not (args.de <= etapa <= args.ate):
            continue
        if not os.path.exists(os.path.join(RAIZ, arquivo)):
            print("%s(falta o arquivo %s)%s" % (R, arquivo, F))
            return 1
        print()
        print("%s== etapa %d: %s%s" % (N, etapa, arquivo, F))
        for b in blocos_de(arquivo):
            total += 1
            resumo = b["codigo"].strip().splitlines()[0][:90]
            rotulo = "%s:%d [%s%s]" % (arquivo, b["linha"], b["tipo"],
                                        " " + " ".join(b["opcoes"]) if b["opcoes"] else "")
            if args.listar:
                print("   %s%s%s  %s" % (C, rotulo, F, resumo))
                continue
            print("   %s▶ %s%s  %s" % (C, rotulo, F, resumo), flush=True)
            if args.respostas and not rodar_resposta(args.respostas, b["codigo"]):
                print()
                print("%s❌ a resposta de maintainer falhou antes de %s%s" % (R, rotulo, F))
                return 1
            if not executar(b, args.mostrar):
                print()
                print("%s❌ A trilha quebrou em %s%s" % (R, rotulo, F))
                print("   bloco:\n" + "\n".join("      " + l for l in b["codigo"].splitlines()[:15]))
                return 1
            if args.comparar and b["esperado"]:
                nao_bateu = comparar(b["esperado"], b["saida"])
                if nao_bateu:
                    diferentes += 1
                    print("      %s≠ a saida real nao tem esta linha do roteiro:%s %s" % (A, F, nao_bateu[:120]))
    print()
    if not args.listar:
        print("%s✅ %d blocos executados sem erro.%s" % (V, total, F))
        if args.comparar:
            print("   %d bloco(s) com saida diferente da escrita no roteiro "
                  "(esperado onde ha sorteio ou data; revise os demais)." % diferentes)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
