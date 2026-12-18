# ==========================================================================
# liga-linux: a imagem do curso Linux do Zero da Jornada de Dados.
#
# Parte de um Debian slim e acrescenta o que o curso usa e a imagem enxuta nao
# traz: ps/top (procps), o crontab (cron), o editor nano, o less para ler
# arquivo grande e o git (a conferencia dos Primeiros Passos pode rodar aqui).
# Nada disso abre porta na maquina do aluno.
#
# A base e travada por digest: "debian:stable-slim" muda sozinho com o tempo,
# o digest nao. O digest abaixo e o Debian 13 (trixie) slim de 2026-11-23.
# ==========================================================================
FROM debian:stable-slim@sha256:a64d9dbf633e2a2503afac76be521dc25d9b5765150b30d31a3914d4ae969cab

LABEL org.opencontainers.image.source=https://github.com/sudoers-ai/jornada_imagens

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      procps cron nano less git ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# a mesma pasta de trabalho do curso (um volume do Docker guarda o trabalho)
RUN mkdir -p /trabalho
WORKDIR /trabalho
