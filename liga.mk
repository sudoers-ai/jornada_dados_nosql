# ==========================================================================
# liga.mk - peca comum da Jornada de Dados
#
# O curso faz, no topo do seu Makefile:
#     include liga.mk
#
# Esta peca fixa a FAMILIA de imagens e o MOMENTO de dados da Liga, lendo
# o arquivo liga.versao, e exporta as duas variaveis para o docker compose.
# NAO altere este arquivo no curso: ele e copia fiel e a sentinela confere
# o checksum (veja checar_familia.py).
#
# Alvos oferecidos: instalar, atualizar, restaurar-momento, conferir-momento,
# liga-momento-instalado, liga-env. O curso continua dono de subir, derruba, etc.
# O liga-env grava FAMILIA e MOMENTO no .env do curso (de forma idempotente)
# para o "docker compose" cru, escrito nos READMEs, funcionar num shell limpo;
# instalar, subir e restaurar-momento ja o chamam.
# ==========================================================================

# --- o curso pode sobrescrever ANTES do include ---
DC                        ?= docker compose
LIGA_SERVICO_BANCO        ?= db
LIGA_SERVICO_DADOS        ?= liga-dados
LIGA_VOLUME_BANCO         ?= pgdata
LIGA_DB_USER              ?= sudoers
LIGA_DB_NAME              ?= liga_sudoers_dw
# comando que imprime o momento gravado no banco carregado (so o nome):
LIGA_CMD_MOMENTO          ?= $(DC) exec -T $(LIGA_SERVICO_BANCO) psql -tAqX -U $(LIGA_DB_USER) -d $(LIGA_DB_NAME) -c "SELECT momento FROM liga.momento LIMIT 1"
# comando que sai com 0 se o banco esta no ar e responde (mesmo sem a tabela
# liga.momento); serve para distinguir "banco fora do ar" de "base antiga":
LIGA_CMD_BANCO_RESPONDE   ?= $(DC) exec -T $(LIGA_SERVICO_BANCO) psql -tAqX -U $(LIGA_DB_USER) -d $(LIGA_DB_NAME) -c "SELECT 1" >/dev/null 2>&1
# comando opcional que confere tabela por tabela contra o MOMENTO.json
# (exporta cada tabela ordenada pela chave, compara o sha256); vazio = so
# confere o nome do momento:
LIGA_CMD_CONFERIR         ?=

# --- le liga.versao (o que o repositorio declara) ---
ifeq ($(wildcard liga.versao),)
$(error liga.versao nao encontrado. Crie com duas linhas: FAMILIA=... e MOMENTO=...)
endif
FAMILIA_DECL := $(strip $(shell sed -n 's/^FAMILIA=//p' liga.versao))
MOMENTO_DECL := $(strip $(shell sed -n 's/^MOMENTO=//p' liga.versao))

# --- trava local: depois do primeiro instalar/subir, vale o .liga.lock ---
# (fica fora do git; um git pull que traga outro liga.versao NAO troca sozinho)
ifneq ($(wildcard .liga.lock),)
FAMILIA := $(strip $(shell sed -n 's/^FAMILIA=//p' .liga.lock))
MOMENTO := $(strip $(shell sed -n 's/^MOMENTO=//p' .liga.lock))
else
FAMILIA := $(FAMILIA_DECL)
MOMENTO := $(MOMENTO_DECL)
endif
export FAMILIA
export MOMENTO

# nome do projeto compose (para achar o volume do banco); so e lido quando usado
LIGA_PROJETO = $(shell $(DC) config 2>/dev/null | sed -n 's/^name: *//p' | head -1)

.PHONY: instalar atualizar restaurar-momento conferir-momento liga-momento-instalado liga-aviso liga-construir conferir-videos liga-env

# O "subir" e do curso, mas acrescentamos liga-env como pre-requisito para que
# o .env ganhe FAMILIA e MOMENTO antes de qualquer "docker compose" cru.
subir: liga-env

# --- grava a trava no primeiro uso ---
.liga.lock:
	@printf 'FAMILIA=%s\nMOMENTO=%s\n' '$(FAMILIA_DECL)' '$(MOMENTO_DECL)' > .liga.lock
	@echo "  Versao fixada neste computador: familia $(FAMILIA_DECL), momento $(MOMENTO_DECL)."
	@echo "  (gravado em .liga.lock; um git pull nao troca sozinho - use make atualizar)"

# --- avisa, em uma linha, quando ha versao nova no liga.versao ---
liga-aviso:
	@if [ -f .liga.lock ] && { [ "$(FAMILIA)" != "$(FAMILIA_DECL)" ] || [ "$(MOMENTO)" != "$(MOMENTO_DECL)" ]; }; then \
	  echo "  Aviso: ha versao nova (familia $(FAMILIA_DECL), momento $(MOMENTO_DECL)). Para trocar: make atualizar"; \
	fi

instalar: .liga.lock liga-aviso liga-env ## baixa as imagens da familia fixada (ou constroi da copia local)
	@if [ "$(LIGA_CONSTRUIR)" = "1" ]; then \
	  $(MAKE) --no-print-directory liga-construir; \
	else \
	  echo "  Baixando as imagens da familia $(FAMILIA)..."; \
	  if ! $(DC) pull; then \
	    echo "  Nao consegui baixar do registro; vou construir da copia local (ferramentas/familia/)..."; \
	    $(MAKE) --no-print-directory liga-construir; \
	  fi; \
	fi

liga-construir: ## (plano B) constroi a familia da copia fiel em ferramentas/familia/
	@test -d ferramentas/familia || { echo "  Sem ferramentas/familia/: rode copiar_familia.sh."; exit 1; }
	@for d in ferramentas/familia/*/; do \
	  nome=$$(basename "$$d"); \
	  test -f "$$d/Dockerfile" || continue; \
	  echo "  Construindo ghcr.io/sudoers-ai/$$nome:$(FAMILIA) ..."; \
	  docker build -t "ghcr.io/sudoers-ai/$$nome:$(FAMILIA)" "$$d" || exit 1; \
	done

atualizar: ## troca para a versao nova do liga.versao (recusa com chamado aberto)
	@abertos=''; \
	if [ -f .cenarios.json ]; then \
	  abertos=$$(tr -d ' \t\n' < .cenarios.json | sed -n 's/.*"abertos":{\([^}]*\)}.*/\1/p'); \
	fi; \
	if [ -n "$$abertos" ]; then \
	  echo "  Feche ou desfaca os chamados abertos antes de atualizar."; \
	  exit 1; \
	fi
	@printf 'FAMILIA=%s\nMOMENTO=%s\n' '$(FAMILIA_DECL)' '$(MOMENTO_DECL)' > .liga.lock
	@echo "  Versao fixada: familia $(FAMILIA_DECL), momento $(MOMENTO_DECL)."
	@FAMILIA='$(FAMILIA_DECL)' MOMENTO='$(MOMENTO_DECL)' $(DC) pull
	@$(MAKE) --no-print-directory restaurar-momento SIM=1

restaurar-momento: liga-env ## recarrega o momento (APAGA o banco; SIM=1 pula a confirmacao)
	@if [ "$(SIM)" != "1" ]; then \
	  echo "  Isto APAGA o banco e recarrega o momento $(MOMENTO)."; \
	  printf "  Para confirmar, digite SIM: "; read r; \
	  [ "$$r" = "SIM" ] || { echo "  Cancelado."; exit 1; }; \
	fi
	@$(DC) rm -sfv $(LIGA_SERVICO_BANCO) >/dev/null 2>&1 || true
	@proj='$(LIGA_PROJETO)'; proj=$${proj:-$$(basename "$$PWD")}; \
	 docker volume rm -f "$${proj}_$(LIGA_VOLUME_BANCO)" >/dev/null 2>&1 || true
	@$(DC) up -d $(LIGA_SERVICO_BANCO)
	@echo "  Momento $(MOMENTO) sera recarregado na subida do banco."

liga-momento-instalado: ## imprime o momento que o banco carregado guarda
	@$(LIGA_CMD_MOMENTO) 2>/dev/null | tr -d ' \r\n' || true

conferir-momento: ## confere se o banco carregado bate com o momento do curso
	@inst=$$($(MAKE) --no-print-directory liga-momento-instalado); \
	if [ -z "$$inst" ]; then \
	  if $(LIGA_CMD_BANCO_RESPONDE) >/dev/null 2>&1; then \
	    echo "  Sua base e de antes do momento: rode make restaurar-momento"; \
	  else \
	    echo "  Nao consegui ler o momento do banco. Ele esta no ar? (make subir)"; \
	  fi; \
	  exit 1; \
	fi; \
	if [ "$$inst" != "$(MOMENTO)" ]; then \
	  echo "  Este banco e do momento $$inst, o curso esta no $(MOMENTO):"; \
	  echo "  rode make atualizar ou make restaurar-momento."; \
	  exit 1; \
	fi; \
	conf='$(LIGA_CMD_CONFERIR)'; \
	if [ -n "$$conf" ]; then \
	  eval "$$conf" || { echo "  X o banco nao bate com o momento $(MOMENTO)."; exit 1; }; \
	fi; \
	echo "  OK banco confere com o momento $(MOMENTO)."

# --- confere as secoes de video (etapas, chamados, apoio, aprofundar) ---
# roda o gerador em modo conferencia; so faz algo se o curso tiver videos.yml.
# o testar-docs do curso chama este alvo. Peca comum: nao edite no curso.
conferir-videos: ## confere que as secoes de video batem com o catalogo (so com videos.yml)
	@if [ -f videos.yml ]; then \
	  python3 gerar_videos.py --conferir; \
	else \
	  echo "  (sem videos.yml: nada a conferir)"; \
	fi

# --- grava FAMILIA e MOMENTO no .env (para o "docker compose" cru dos READMEs)
# Idempotente: reescreve o .env sem a linha antiga e poe a nova no fim (num
# arquivo temporario + mv; sem "sed -i", que no Mac/BSD pede sufixo), nao
# duplica e nao mexe nas outras linhas. Cria o .env do .env.example (ou vazio)
# quando ainda nao ha um. Chamado por instalar, subir e restaurar-momento.
liga-env: ## grava FAMILIA e MOMENTO no .env para o docker compose cru funcionar
	@if [ ! -f .env ]; then \
	  if [ -f .env.example ]; then cp .env.example .env; else : > .env; fi; \
	fi
	@for par in 'FAMILIA=$(FAMILIA)' 'MOMENTO=$(MOMENTO)'; do \
	  chave=$${par%%=*}; tmp=".env.liga.$$$$"; \
	  { grep -v "^$$chave=" .env || [ $$? -eq 1 ]; printf '%s\n' "$$par"; } > "$$tmp" \
	    && mv "$$tmp" .env || { rm -f "$$tmp"; exit 1; }; \
	done
