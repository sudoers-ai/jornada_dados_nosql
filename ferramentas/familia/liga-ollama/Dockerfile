# liga-ollama:2027.1 - Ollama com os modelos ja baixados NO build, para nao
# baixar na primeira subida. Versao do Ollama fixa (a que o ds_ia_analytics usa
# hoje). Os modelos sao os mesmos do curso: geracao qwen2.5:1.5b e embeddings
# all-minilm (384 dimensoes).
FROM ollama/ollama:0.5.4

LABEL org.opencontainers.image.source=https://github.com/sudoers-ai/jornada_imagens

ARG MODELO_GERACAO=qwen2.5:1.5b-instruct
ARG MODELO_EMBED=all-minilm

# Sobe um servidor temporario no estagio de build, puxa os dois modelos para
# /root/.ollama (que fica embutido na imagem) e desliga o servidor.
RUN set -eu; \
    ollama serve & \
    pid=$!; \
    tries=0; \
    until ollama list >/dev/null 2>&1; do tries=$((tries + 1)); [ "$tries" -ge 60 ] && break; sleep 1; done; \
    ollama pull "${MODELO_GERACAO}"; \
    ollama pull "${MODELO_EMBED}"; \
    ollama list; \
    kill "$pid"; \
    wait "$pid" 2>/dev/null || true
