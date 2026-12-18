# liga-airflow: orquestrador da Liga Sudoers.
# Apache Airflow 2.9.3 (Python 3.11) com o dbt (dbt-postgres) instalado num
# ambiente isolado, para nao brigar com as dependencias do Airflow. E a mesma
# receita que o curso dataops usa hoje; aqui as versoes do pip ficam travadas.
FROM apache/airflow:2.9.3-python3.11

LABEL org.opencontainers.image.source=https://github.com/sudoers-ai/jornada_imagens

USER root
RUN apt-get update \
 && apt-get install -y --no-install-recommends git postgresql-client curl \
 && rm -rf /var/lib/apt/lists/*

# dbt num venv proprio (chamado por caminho absoluto: /opt/dbt-venv/bin/dbt).
# requirements.txt traz dbt-postgres 1.8.2 com toda a arvore de dependencias
# travada (==).
COPY requirements.txt /tmp/dbt-requirements.txt
RUN python -m venv /opt/dbt-venv \
 && /opt/dbt-venv/bin/pip install --no-cache-dir -r /tmp/dbt-requirements.txt \
 && /opt/dbt-venv/bin/pip check \
 && chown -R airflow: /opt/dbt-venv \
 && rm -f /tmp/dbt-requirements.txt

ENV TZ=America/Sao_Paulo \
    DBT=/opt/dbt-venv/bin/dbt

USER airflow
