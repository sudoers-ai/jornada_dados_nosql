# liga-python:2027.1 - degrau 0 da familia de imagens 2027.1
# Base travada no patch mais recente de Python 3.11 sobre Debian bookworm.
FROM python:3.11.18-slim-bookworm

LABEL org.opencontainers.image.source=https://github.com/sudoers-ai/jornada_imagens

# Fuso horario, idioma e comportamento do Python/pip.
ENV TZ=America/Sao_Paulo \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# tzdata para que o relogio do container mostre America/Sao_Paulo.
RUN apt-get update \
 && apt-get install -y --no-install-recommends tzdata \
 && ln -snf /usr/share/zoneinfo/${TZ} /etc/localtime \
 && echo ${TZ} > /etc/timezone \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# Usuario nao-root liga (uid/gid 1000) com HOME proprio e a pasta de trabalho.
RUN groupadd --gid 1000 liga \
 && useradd --uid 1000 --gid 1000 --create-home --shell /bin/bash liga \
 && mkdir -p /trabalho \
 && chown liga:liga /trabalho

ENV HOME=/home/liga
WORKDIR /trabalho
USER liga
