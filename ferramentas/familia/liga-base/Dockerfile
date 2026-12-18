# Imagem base da Liga Sudoers (familia 2027.1). Acrescenta a liga-python
# os pacotes de sistema, as bibliotecas Python comuns dos cursos, o cliente
# mc do MinIO e o gerador canonico do universo.
# As demais imagens (liga-jupyter etc.) fazem FROM desta, por tag local.

# A familia entra pelo build-arg FAMILIA (o workflow e o Makefile passam a tag
# do ciclo ou da etiqueta de ensaio); declarada ANTES do primeiro FROM para ser
# um ARG global, usavel no FROM da liga-python mais abaixo. Assim o FROM nunca
# fixa um ciclo.
ARG FAMILIA=2027.1

# o cliente mc vem da mesma imagem travada que o curso de cloud usa hoje
FROM pgsty/minio:RELEASE.2026-08-04T00-00-00Z AS minio

FROM ghcr.io/sudoers-ai/liga-python:${FAMILIA}

LABEL org.opencontainers.image.source=https://github.com/sudoers-ai/jornada_imagens

# Fuso, usuario liga (uid 1000), /trabalho e as variaveis do Python ja vem
# da liga-python. Aqui a liga-base so acrescenta pacotes, bibliotecas e o
# gerador; voltamos a root para instalar e terminamos de novo como liga.
USER root

# ferramentas de sistema: cliente Postgres, make, git, curl
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      postgresql-client make git curl ca-certificates \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# o cliente mc (binario estatico, da versao do servidor; no fork pgsty e mcli)
COPY --from=minio /usr/bin/mcli /usr/local/bin/mc

# bibliotecas Python, versoes todas travadas
COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir -r /tmp/requirements.txt \
 && rm -f /tmp/requirements.txt

# gerador canonico (copia fiel, md5 c3dfeabc...) e o diretorio dos momentos.
# Os momentos entram depois, num passo de juncao: aqui fica so a pasta vazia.
RUN mkdir -p /opt/liga/gerador /opt/liga/momentos \
 && chown -R liga:liga /opt/liga
COPY --chown=liga:liga gerador/liga_sudoers_gen.py /opt/liga/gerador/liga_sudoers_gen.py

USER liga
WORKDIR /trabalho
CMD ["bash"]
