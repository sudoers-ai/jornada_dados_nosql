# PROPOSTA de imagem da familia 2027.1: liga-nosql
# ========================================================================
# A familia 2027.1 (liga-base / liga-jupyter) NAO traz os drivers dos 5
# paradigmas NoSQL nem o Streamlit/Plotly. Este curso precisa deles. Pela
# regra da unificacao, a imagem NAO deve ser propria do curso: estes pacotes
# devem entrar numa imagem da familia, ghcr.io/sudoers-ai/liga-nosql:2027.1
# (FROM liga-base). Este Dockerfile e a PROPOSTA para o mantenedor da
# familia e, ate a publicacao, o modo de construir a imagem localmente:
#
#   docker build -t ghcr.io/sudoers-ai/liga-nosql:2027.1 ferramentas/liga-nosql
#
# Depois de publicada na familia, "make instalar" baixa pelo registro e este
# arquivo pode sair.
# ========================================================================
ARG FAMILIA=2027.1
# liga-base (nao liga-jupyter): a base nao traz mlflow/cachetools, que entram
# em conflito com o cassandra-driver. A base ja tem pandas/pyarrow/Faker/boto3.
FROM ghcr.io/sudoers-ai/liga-base:${FAMILIA}

LABEL org.opencontainers.image.source=https://github.com/sudoers-ai/jornada_imagens

USER root
COPY requirements.txt /tmp/requirements.txt
# Prende SO os pacotes que definem o universo (determinismo): numpy, Faker,
# pandas e pyarrow nao mudam de versao. packaging/cachetools e afins ficam
# livres para o resolvedor satisfazer os drivers NoSQL e o Streamlit (que
# pedem versoes mais baixas que as da base). pip check confirma o grafo
# consistente no fim.
RUN set -eux; \
    printf '%s\n' 'numpy==2.1.3' 'Faker==33.1.0' 'pandas==2.2.3' 'pyarrow==21.0.0' > /tmp/crit.txt; \
    pip install --no-cache-dir -c /tmp/crit.txt -r /tmp/requirements.txt; \
    pip check; \
    rm -f /tmp/requirements.txt /tmp/crit.txt
USER liga
