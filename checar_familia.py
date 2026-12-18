#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
checar_familia.py - sentinela da familia de imagens da Jornada de Dados.

O testar-docs de cada curso chama este arquivo. Ele garante que o curso so
usa as imagens da familia versionada e nao escorrega para 'latest' nem para
um build local escondido. Python puro, sem dependencia fora da biblioteca
padrao (roda em qualquer liga-* e na maquina do aluno).

    python3 checar_familia.py [pasta-do-curso]   (padrao: a pasta atual)

O que confere, na pasta do curso:
  1. liga.versao existe e tem FAMILIA e MOMENTO;
  2. todo 'image:' do(s) compose(s) e da familia (ghcr.io/sudoers-ai/liga-*
     com a tag ${FAMILIA}/${MOMENTO}, ou com padrao ${FAMILIA:-<liga.versao>}/
     ${MOMENTO:-<liga.versao>}, para subir sem .env) ou um terceiro da lista
     fixada; nunca 'latest', nem imagem sem tag, nem padrao diferente do
     liga.versao (em qualquer linha do compose);
  3. nenhum servico usa 'build:' local, exceto os que o curso declarar em
     ferramentas/familia_excecoes.txt (um nome de servico por linha);
  4. a copia fiel em ferramentas/familia/ e o liga.mk batem com os checksums
     gravados em ferramentas/familia/CHECKSUMS.txt (sha256).

Sai com 0 se tudo passa, 1 se algo reprova. Imprime so o nome do item e
aprovado/reprovado - nunca conteudo de arquivo.
"""
import hashlib
import os
import re
import sys

PREFIXO_FAMILIA = "ghcr.io/sudoers-ai/liga-"


def erro(msgs, m):
    msgs.append(m)


# ----------------------------------------------------------------- liga.versao
def ler_versao(pasta):
    caminho = os.path.join(pasta, "liga.versao")
    if not os.path.isfile(caminho):
        return None, None, "liga.versao nao encontrado"
    familia = momento = None
    with open(caminho, encoding="utf-8") as f:
        for linha in f:
            linha = linha.strip()
            if linha.startswith("FAMILIA="):
                familia = linha[len("FAMILIA="):].strip()
            elif linha.startswith("MOMENTO="):
                momento = linha[len("MOMENTO="):].strip()
    if not familia:
        return None, None, "liga.versao sem FAMILIA="
    if not momento:
        return None, None, "liga.versao sem MOMENTO="
    return familia, momento, None


# ------------------------------------------------------------------- terceiros
def _ler_terceiros_local(pasta):
    """Entradas proprias do curso (terceiros.local.txt, na pasta do curso): o
    copiar_familia.sh nunca mexe neste arquivo, entao elas sobrevivem a copia
    do terceiros.txt comum. Mesmo formato do terceiros.txt."""
    repos = set()
    caminho = os.path.join(pasta, "terceiros.local.txt")
    if os.path.isfile(caminho):
        with open(caminho, encoding="utf-8") as f:
            for linha in f:
                linha = linha.strip()
                if not linha or linha.startswith("#"):
                    continue
                token = linha.split()[0]
                ultimo = token.rsplit("/", 1)[-1]
                repos.add(token.rsplit(":", 1)[0] if ":" in ultimo else token)
    return repos


def ler_terceiros(pasta):
    """Repos de terceiros aceitos: do familia-<F>.lock se existir, senao do
    terceiros.txt (ao lado desta sentinela ou na pasta do curso); mais as
    entradas proprias do curso em terceiros.local.txt."""
    return _ler_terceiros_comum(pasta) | _ler_terceiros_local(pasta)


def _ler_terceiros_comum(pasta):
    repos = set()
    locks = [n for n in os.listdir(pasta) if n.startswith("familia-") and n.endswith(".lock")]
    for nome in locks:
        with open(os.path.join(pasta, nome), encoding="utf-8") as f:
            for linha in f:
                linha = linha.strip()
                if not linha or linha.startswith("#"):
                    continue
                token = linha.split()[0]
                repo = token.split("@")[0]
                ultimo = repo.rsplit("/", 1)[-1]
                if ":" in ultimo:
                    repo = repo.rsplit(":", 1)[0]
                if not repo.startswith(PREFIXO_FAMILIA):
                    repos.add(repo)
    if repos:
        return repos
    for base in (os.path.dirname(os.path.abspath(__file__)), pasta):
        caminho = os.path.join(base, "terceiros.txt")
        if os.path.isfile(caminho):
            with open(caminho, encoding="utf-8") as f:
                for linha in f:
                    linha = linha.strip()
                    if not linha or linha.startswith("#"):
                        continue
                    token = linha.split()[0]
                    ultimo = token.rsplit("/", 1)[-1]
                    repos.add(token.rsplit(":", 1)[0] if ":" in ultimo else token)
            break
    return repos


def ler_excecoes(pasta):
    caminho = os.path.join(pasta, "ferramentas", "familia_excecoes.txt")
    servicos = set()
    if os.path.isfile(caminho):
        with open(caminho, encoding="utf-8") as f:
            for linha in f:
                linha = linha.strip()
                if linha and not linha.startswith("#"):
                    servicos.add(linha)
    return servicos


# --------------------------------------------------------------------- compose
def achar_composes(pasta):
    nomes = []
    for n in sorted(os.listdir(pasta)):
        if re.match(r"^(docker-)?compose([.-].+)?\.ya?ml$", n):
            nomes.append(os.path.join(pasta, n))
    return nomes


def parse_servicos(caminho):
    """Leitura simples do compose: devolve {servico: {'image':..., 'build':bool}}.
    Assume a indentacao de 2 espacos dos composes da Jornada."""
    servicos = {}
    em_services = False
    atual = None
    ind_servico = None
    with open(caminho, encoding="utf-8") as f:
        for bruta in f:
            linha = bruta.rstrip("\n")
            sem = linha.strip()
            if not sem or sem.startswith("#"):
                continue
            ind = len(linha) - len(linha.lstrip(" "))
            if ind == 0:
                em_services = sem.rstrip() == "services:"
                atual = None
                ind_servico = None
                continue
            if not em_services:
                continue
            if ind_servico is None or ind == ind_servico:
                m = re.match(r"^([A-Za-z0-9_.-]+):\s*$", sem)
                if m:
                    atual = m.group(1)
                    ind_servico = ind
                    servicos[atual] = {"image": None, "build": False}
                    continue
            if atual is None:
                continue
            if ind > ind_servico:
                mi = re.match(r"^image:\s*(\S+)", sem)
                if mi:
                    servicos[atual]["image"] = mi.group(1).strip('"' + "'")
                    continue
                if re.match(r"^build:", sem):
                    servicos[atual]["build"] = True
    return servicos


def partir_imagem(img):
    repo = img
    digest = None
    if "@" in img:
        repo, digest = img.split("@", 1)
    tag = None
    ultimo = repo.rsplit("/", 1)[-1]
    # O primeiro ':' do ultimo trecho separa a tag; o ':' de dentro de
    # ${VAR:-padrao} fica na tag (a tag comeca depois do primeiro ':').
    if ":" in ultimo:
        antes = ultimo.split(":", 1)[0]
        tag = ultimo.split(":", 1)[1]
        repo = repo[:len(repo) - len(ultimo)] + antes
    return repo, tag, digest


PADRAO_VAR = re.compile(r"\$\{(FAMILIA|MOMENTO):-([^}]*)\}")


def _conferir_padroes(caminho, nome_arq, familia, momento, problemas):
    """Todo ${FAMILIA:-x} / ${MOMENTO:-x} do compose (imagem, ambiente,
    comando) tem de ter o x igual ao do liga.versao; senao o curso subiria sem
    .env com uma versao e leria dados de outra."""
    esperado = {"FAMILIA": familia, "MOMENTO": momento}
    with open(caminho, encoding="utf-8") as f:
        for n, linha in enumerate(f, 1):
            if linha.strip().startswith("#"):
                continue
            for var, valor in PADRAO_VAR.findall(linha):
                if valor != esperado[var]:
                    erro(problemas, "%s: linha %d: padrao de %s diferente do liga.versao"
                         % (nome_arq, n, var))


# ----------------------------------------------------------------- checksums
def conferir_checksums(pasta, problemas):
    caminho = os.path.join(pasta, "ferramentas", "familia", "CHECKSUMS.txt")
    if not os.path.isfile(caminho):
        erro(problemas, "ferramentas/familia/CHECKSUMS.txt nao encontrado (rode copiar_familia.sh)")
        return
    with open(caminho, encoding="utf-8") as f:
        for linha in f:
            linha = linha.strip()
            if not linha or linha.startswith("#"):
                continue
            partes = linha.split(None, 1)
            if len(partes) != 2:
                continue
            esperado, rel = partes[0], partes[1].strip().lstrip("*")
            alvo = os.path.join(pasta, rel)
            if not os.path.isfile(alvo):
                erro(problemas, "copia fiel sumiu: %s" % rel)
                continue
            h = hashlib.sha256()
            with open(alvo, "rb") as g:
                for bloco in iter(lambda: g.read(65536), b""):
                    h.update(bloco)
            if h.hexdigest() != esperado:
                erro(problemas, "copia fiel alterada: %s" % rel)


# ---------------------------------------------------------------------- main
def checar(pasta):
    problemas = []
    familia, momento, err = ler_versao(pasta)
    if err:
        return [err]
    terceiros = ler_terceiros(pasta)
    excecoes = ler_excecoes(pasta)
    tags_ok = {"${FAMILIA}", "${MOMENTO}", familia, momento,
               "${FAMILIA:-%s}" % familia, "${MOMENTO:-%s}" % momento}

    composes = achar_composes(pasta)
    if not composes:
        erro(problemas, "nenhum docker-compose encontrado")
    for caminho in composes:
        nome_arq = os.path.basename(caminho)
        _conferir_padroes(caminho, nome_arq, familia, momento, problemas)
        for servico, info in parse_servicos(caminho).items():
            if info["build"] and servico not in excecoes:
                erro(problemas, "%s: servico '%s' usa build local" % (nome_arq, servico))
            img = info["image"]
            if img is None:
                if not info["build"]:
                    erro(problemas, "%s: servico '%s' sem image nem build" % (nome_arq, servico))
                continue
            repo, tag, digest = partir_imagem(img)
            if tag == "latest":
                erro(problemas, "%s: servico '%s' usa latest" % (nome_arq, servico))
                continue
            if repo.startswith(PREFIXO_FAMILIA):
                if digest is None and tag not in tags_ok:
                    erro(problemas, "%s: servico '%s' usa tag fora da familia (%s)" % (nome_arq, servico, tag))
            elif repo in terceiros:
                if tag is None and digest is None:
                    erro(problemas, "%s: servico '%s' sem tag (%s)" % (nome_arq, servico, repo))
            else:
                erro(problemas, "%s: servico '%s' usa imagem fora da familia (%s)" % (nome_arq, servico, repo))

    conferir_checksums(pasta, problemas)
    return problemas


def main(argv):
    pasta = argv[1] if len(argv) > 1 else "."
    problemas = checar(pasta)
    if problemas:
        for p in problemas:
            print("  X %s" % p)
        print("checar_familia: REPROVADO (%d)" % len(problemas))
        return 1
    print("checar_familia: aprovado")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
