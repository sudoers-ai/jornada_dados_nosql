#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
gerar_videos.py - monta as secoes de video de um curso da Jornada a partir do
videos.yml (so ids) e do catalogo do canal. Peca comum da familia: e copia
fiel (a sentinela confere o checksum). NAO edite dentro do curso: mude em
comum/ e copie de novo.

    python3 gerar_videos.py [pasta-do-curso]             reescreve as secoes
    python3 gerar_videos.py --conferir [pasta-do-curso]  so confere (nao grava)

Em modo --conferir sai com 1 se:
  - algum id do videos.yml nao esta no catalogo; ou
  - alguma secao gerada esta diferente do que o gerador produziria agora
    (alguem editou a mao entre os marcadores, ou os dados mudaram).

Sem videos.yml na pasta, nao faz nada e sai com 0.

Python puro (stdlib): o runner nao instala PyYAML, entao este arquivo le um
SUBCONJUNTO SIMPLES de YAML - mapeamentos aninhados e listas de escalares,
indentacao por espacos (2), comentarios em linhas iniciadas por '#'. Nada de
fluxo ([..], {..}), ancoras, multilinha nem tipos. Exemplo de videos.yml:

    canal: "@TalkSudoers"            # so referencia, nao e usado no link
    catalogo: ferramentas/familia/videos/canal_2026-12-18.tsv
    curso_readme: README.md
    etapas_glob: trilha/*/README.md  # ordenado por nome
                                     # ou uma lista de padroes (etapas em
                                     # pastas diferentes):
                                     #   etapas_glob:
                                     #     - modelagem/*/README.md
                                     #     - etl/README.md
    chamados_path: cenarios/{c}/chamado.md   # {c} = a chave do chamado
    etapas:                          # chave: nome da pasta (recomendado) ou N
      05_proveniencia:
        - kWVAAT_fgEs
    chamados:
      j1:
        - Hg0D4-jEIWA
    apoio_titulo: "## 🎬 Cortes de apoio"    # opcional; padrao: "## 📚 Material de apoio"
    apoio_intro: "Texto opcional da secao de apoio."   # sem o campo, generico
    apoio:
      Tema do dia a dia:
        - YoMq30qhiK8
    aprofundar_titulo: "## Aulas para ir além"  # opcional; padrao: "## Para aprofundar"
    aprofundar_intro: "Texto opcional de aprofundar."  # sem o campo, generico
    aprofundar:
      Tema para ir alem:
        - 3pznlvdPDis

So ids. O titulo vem SEMPRE do catalogo, verbatim. Nunca inventar id/titulo.
Link por origem no catalogo:
    aula  (videos/playlist) -> https://www.youtube.com/watch?v=<id>
    corte (shorts)          -> https://www.youtube.com/shorts/<id>
Um corte dentro de etapa ou chamado aparece marcado como "corte rapido".

As secoes ficam entre marcadores; rodar de novo nao muda nada (idempotente):
    <!-- videos:inicio -->              etapa e chamado (uma regiao por arquivo)
    <!-- videos:fim -->
    <!-- videos:inicio apoio -->        no README do curso
    <!-- videos:fim apoio -->
    <!-- videos:inicio aprofundar -->
    <!-- videos:fim aprofundar -->
Onde nao houver o par de marcadores, a secao e criada no fim do arquivo.
"""
import glob
import os
import re
import sys


# --------------------------------------------------------- subconjunto de YAML
def _escalar(s):
    s = s.strip()
    if len(s) >= 2 and s[0] == s[-1] and s[0] in "\"'":
        return s[1:-1]
    return s


def ler_yaml(caminho):
    """Devolve um dict aninhado (ordem de insercao preservada)."""
    raiz = {}
    pilha = [{"indent": -1, "parent": None, "key": None, "cont": raiz}]

    def materializar(frame, tipo):
        if frame["cont"] is None:
            frame["cont"] = tipo()
            frame["parent"][frame["key"]] = frame["cont"]
        return frame["cont"]

    with open(caminho, encoding="utf-8") as f:
        for num, bruta in enumerate(f, 1):
            linha = bruta.rstrip("\n")
            sem = linha.strip()
            if not sem or sem.startswith("#"):
                continue
            indent = len(linha) - len(linha.lstrip(" "))
            while len(pilha) > 1 and indent <= pilha[-1]["indent"]:
                pilha.pop()
            frame = pilha[-1]
            if sem.startswith("- "):
                cont = materializar(frame, list)
                if not isinstance(cont, list):
                    raise ValueError("videos.yml linha %d: lista fora de lugar" % num)
                cont.append(_escalar(sem[2:]))
                continue
            chave, sep, resto = sem.partition(":")
            if sep != ":":
                raise ValueError("videos.yml linha %d: esperava 'chave:'" % num)
            cont = materializar(frame, dict)
            if not isinstance(cont, dict):
                raise ValueError("videos.yml linha %d: chave dentro de lista" % num)
            chave = chave.strip()
            if resto.strip() == "":
                cont[chave] = None
                pilha.append({"indent": indent, "parent": cont, "key": chave, "cont": None})
            else:
                cont[chave] = _escalar(resto)
    return raiz


# ------------------------------------------------------------------- catalogo
def ler_catalogo(caminho):
    """id -> (titulo, origem). TSV de tres colunas: id, titulo, origem."""
    cat = {}
    with open(caminho, encoding="utf-8") as f:
        for bruta in f:
            linha = bruta.rstrip("\n")
            if not linha:
                continue
            partes = linha.split("\t")
            if len(partes) < 3:
                continue
            cat[partes[0]] = (partes[1], partes[2])
    return cat


# ------------------------------------------------------------- renderizacao
def _eh_corte(origem):
    return origem.strip().lower() == "shorts"


def _link(vid, origem):
    if _eh_corte(origem):
        return "https://www.youtube.com/shorts/%s" % vid
    return "https://www.youtube.com/watch?v=%s" % vid


def _item(vid, cat, marcar_corte):
    titulo, origem = cat[vid]
    linha = "- [%s](%s)" % (titulo, _link(vid, origem))
    if marcar_corte and _eh_corte(origem):
        linha += " — corte rápido"
    return linha


def _corpo(ids, cat, marcar_corte):
    return "\n".join(_item(v, cat, marcar_corte) for v in (ids or []))


def secao_etapa(ids, cat):
    return "## 🎬 Vídeos desta etapa\n\n" + _corpo(ids, cat, True)


def secao_chamado(ids, cat):
    return "## 🎬 Vídeos que ajudam neste chamado\n\n" + _corpo(ids, cat, True)


# Introducoes genericas das secoes de video; o videos.yml pode trocar cada uma
# pelos campos opcionais apoio_intro / aprofundar_intro.
APOIO_TITULO_PADRAO = "## 📚 Material de apoio"
APROFUNDAR_TITULO_PADRAO = "## Para aprofundar"
APOIO_INTRO_PADRAO = "Cortes rápidos que ajudam no dia a dia."
APROFUNDAR_INTRO_PADRAO = "Aulas mais longas, para quem quer ir além da trilha."


def _secao_temas(titulo, intro, temas, cat):
    partes = [titulo, "", intro]
    for tema, ids in temas.items():
        partes += ["", "**%s**" % tema, "", _corpo(ids, cat, False)]
    return "\n".join(partes)


def secao_apoio(temas, cat, intro=None, titulo=None):
    return _secao_temas(
        titulo or APOIO_TITULO_PADRAO,
        intro or APOIO_INTRO_PADRAO,
        temas, cat)


def secao_aprofundar(temas, cat, intro=None, titulo=None):
    return _secao_temas(
        titulo or APROFUNDAR_TITULO_PADRAO,
        intro or APROFUNDAR_INTRO_PADRAO,
        temas, cat)


# ------------------------------------------------------------- marcadores
def aplicar_regiao(texto, rotulo, body):
    suf = (" " + rotulo) if rotulo else ""
    ini = "<!-- videos:inicio%s -->" % suf
    fim = "<!-- videos:fim%s -->" % suf
    bloco = ini + "\n" + body + "\n" + fim
    if ini in texto and fim in texto:
        padrao = re.escape(ini) + r".*?" + re.escape(fim)
        return re.sub(padrao, lambda m: bloco, texto, count=1, flags=re.S)
    sep = "" if texto.endswith("\n\n") else ("\n" if texto.endswith("\n") else "\n\n")
    return texto + sep + bloco + "\n"


# ------------------------------------------------------------------- driver
def _ids_de(mapa):
    for ids in (mapa or {}).values():
        for v in (ids or []):
            yield v


def _padroes_etapas(dados):
    """etapas_glob pode ser um padrao (texto) ou uma lista de padroes."""
    bruto = dados.get("etapas_glob") or "trilha/*/README.md"
    if isinstance(bruto, str):
        return [bruto]
    if isinstance(bruto, list):
        return bruto
    raise ValueError("videos.yml: etapas_glob deve ser um padrao ou uma lista de padroes")


def processar(pasta, conferir):
    vcaminho = os.path.join(pasta, "videos.yml")
    if not os.path.isfile(vcaminho):
        print("gerar_videos: sem videos.yml, nada a fazer")
        return 0
    dados = ler_yaml(vcaminho)
    catalogo_rel = dados.get("catalogo")
    if not catalogo_rel:
        print("  X videos.yml sem 'catalogo'")
        return 1
    cat_caminho = os.path.join(pasta, catalogo_rel)
    if not os.path.isfile(cat_caminho):
        print("  X catalogo nao encontrado: %s" % catalogo_rel)
        return 1
    cat = ler_catalogo(cat_caminho)

    # 1) todo id tem de estar no catalogo (nunca inventar)
    todos = (list(_ids_de(dados.get("etapas"))) + list(_ids_de(dados.get("chamados")))
             + list(_ids_de(dados.get("apoio"))) + list(_ids_de(dados.get("aprofundar"))))
    faltando = [v for v in todos if v not in cat]
    if faltando:
        for v in faltando:
            print("  X id fora do catalogo: %s" % v)
        print("gerar_videos: REPROVADO (%d id(s) fora do catalogo)" % len(faltando))
        return 1

    # 2) monta as edicoes: caminho -> [(rotulo, body)]
    edicoes = {}
    padroes = _padroes_etapas(dados)
    # cada padrao e ordenado por nome; os padroes seguem a ordem do videos.yml
    # e um arquivo que casa com dois padroes conta uma vez so.
    arquivos_etapa = []
    for padrao in padroes:
        for a in sorted(glob.glob(os.path.join(pasta, padrao))):
            if a not in arquivos_etapa:
                arquivos_etapa.append(a)
    # chave da etapa: o nome da pasta (ex.: 05_proveniencia, recomendado) ou,
    # como antes, a posicao N do N-esimo README ordenado (so com um padrao).
    etapa_por_nome = {}
    for a in arquivos_etapa:
        nome = os.path.basename(os.path.dirname(a))
        if nome in etapa_por_nome:
            print("  X duas etapas com o mesmo nome de pasta '%s' (%s e %s)"
                  % (nome, os.path.relpath(etapa_por_nome[nome], pasta), os.path.relpath(a, pasta)))
            return 1
        etapa_por_nome[nome] = a
    for chave, ids in (dados.get("etapas") or {}).items():
        schave = str(chave)
        if schave in etapa_por_nome:
            alvo = etapa_por_nome[schave]
        else:
            try:
                n = int(schave)
            except ValueError:
                print("  X etapa '%s' nao e um numero nem nome de pasta de etapa" % chave)
                return 1
            if len(padroes) > 1:
                print("  X etapa '%s': com mais de um padrao em etapas_glob so vale o nome da pasta" % chave)
                return 1
            if not 1 <= n <= len(arquivos_etapa):
                print("  X etapa %s nao existe (ha %d etapas)" % (chave, len(arquivos_etapa)))
                return 1
            alvo = arquivos_etapa[n - 1]
        edicoes.setdefault(alvo, []).append(("", secao_etapa(ids, cat)))

    cham_path = dados.get("chamados_path", "cenarios/{c}/chamado.md")
    for chave, ids in (dados.get("chamados") or {}).items():
        rel = cham_path.replace("{c}", str(chave))
        caminho = os.path.join(pasta, rel)
        if not os.path.isfile(caminho):
            print("  X chamado %s: arquivo nao existe (%s)" % (chave, rel))
            return 1
        edicoes.setdefault(caminho, []).append(("", secao_chamado(ids, cat)))

    curso_readme = os.path.join(pasta, dados.get("curso_readme", "README.md"))
    if dados.get("apoio"):
        edicoes.setdefault(curso_readme, []).append(
            ("apoio", secao_apoio(dados["apoio"], cat, dados.get("apoio_intro"), dados.get("apoio_titulo"))))
    if dados.get("aprofundar"):
        edicoes.setdefault(curso_readme, []).append(
            ("aprofundar", secao_aprofundar(dados["aprofundar"], cat, dados.get("aprofundar_intro"), dados.get("aprofundar_titulo"))))

    # 3) aplica (ou confere)
    desatualizados = []
    for caminho, regioes in edicoes.items():
        with open(caminho, encoding="utf-8") as f:
            original = f.read()
        novo = original
        for rotulo, body in regioes:
            novo = aplicar_regiao(novo, rotulo, body)
        if novo == original:
            continue
        if conferir:
            desatualizados.append(os.path.relpath(caminho, pasta))
        else:
            with open(caminho, "w", encoding="utf-8") as f:
                f.write(novo)

    if conferir:
        if desatualizados:
            for p in desatualizados:
                print("  X secao de video desatualizada: %s" % p)
            print("gerar_videos: REPROVADO (%d arquivo(s); rode 'python3 gerar_videos.py')" % len(desatualizados))
            return 1
        print("gerar_videos: aprovado (secoes de video conferem com o catalogo)")
        return 0
    print("gerar_videos: secoes de video atualizadas")
    return 0


def main(argv):
    args = [a for a in argv[1:] if a != "--conferir"]
    conferir = "--conferir" in argv[1:]
    pasta = args[0] if args else "."
    try:
        return processar(pasta, conferir)
    except (ValueError, OSError) as e:
        print("  X %s" % e)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
