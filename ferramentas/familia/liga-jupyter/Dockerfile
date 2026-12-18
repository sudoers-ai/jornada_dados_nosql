# liga-jupyter:2027.1
# Degrau de caderno da família 2027.1: JupyterLab e a caixa de ciência de dados
# sobre a liga-base. Usuário não-root (liga) herdado da base.
# A família entra pelo build-arg FAMILIA (o workflow e o Makefile passam a tag
# do ciclo ou da etiqueta de ensaio); assim o FROM nunca fixa um ciclo.
ARG FAMILIA=2027.1
FROM ghcr.io/sudoers-ai/liga-base:${FAMILIA}

LABEL org.opencontainers.image.source=https://github.com/sudoers-ai/jornada_imagens

# Instalação do sistema precisa de root; no fim volta para o usuário da base.
USER root

COPY requirements.txt /tmp/requirements.txt

# 1) Congela TUDO o que a base já tem como restrição (-c): assim o pip
#    instala o que falta sem trocar a versão de nenhum pacote da base.
#    Se algum pacote novo exigir uma versão diferente de um da base, o pip
#    falha aqui — é o conflito que queremos ver, não esconder.
# 2) pip check confirma o grafo de dependências consistente.
RUN set -eux; \
    pip freeze > /tmp/base-constraints.txt; \
    pip install --no-cache-dir -c /tmp/base-constraints.txt -r /tmp/requirements.txt; \
    pip check; \
    rm -f /tmp/requirements.txt /tmp/base-constraints.txt

USER liga
