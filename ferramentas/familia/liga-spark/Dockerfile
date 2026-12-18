# liga-spark:2027.1 - PySpark + JRE sobre a liga-jupyter.
# A VERSAO DO SPARK e decisao do dono, ainda aberta (3.5.x ou 4.x). Ela chega
# como build-arg SPARK_VERSION (sem padrao): sem ela o build falha de proposito,
# e o workflow pula esta imagem enquanto familia.env nao tiver SPARK_VERSION.
ARG FAMILIA=2027.1
FROM ghcr.io/sudoers-ai/liga-jupyter:${FAMILIA}

LABEL org.opencontainers.image.source=https://github.com/sudoers-ai/jornada_imagens

ARG SPARK_VERSION

USER root
# JRE 17 headless (o default-jre do bookworm e o 17), o que o PySpark 3.5 e 4.x
# pedem; procps para as ferramentas do Spark. O symlink default-java nao depende
# da arquitetura (amd64/arm64).
RUN apt-get update \
 && apt-get install -y --no-install-recommends default-jre-headless procps \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# A versao e obrigatoria: sem ela, para aqui com mensagem clara.
RUN test -n "${SPARK_VERSION}" \
 || { echo "SPARK_VERSION vazio: a versao do Spark ainda e decisao do dono" >&2; exit 1; }
RUN pip install --no-cache-dir "pyspark==${SPARK_VERSION}"

ENV JAVA_HOME=/usr/lib/jvm/default-java \
    PYSPARK_PYTHON=python3 \
    PYSPARK_DRIVER_PYTHON=python3

USER liga
