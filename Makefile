# ==========================================================================
# Liga Sudoers NoSQL - atalhos
#
#   make ajuda      lista tudo
#   make tudo       sobe a stack inteira e popula
#
# Nada aqui e obrigatorio: todo comando `make` corresponde a um
# `docker compose` que esta escrito no README da pasta correspondente.
# O Makefile so poupa digitacao.
#
# Dois atalhos acompanham a trilha inteira:
#   make status          onde eu parei?  (os servicos e o resumo de cada etapa)
#   make conferir e=N    fiz certo?      (uma etapa, item por item)
# ==========================================================================
.DEFAULT_GOAL := ajuda
SHELL := /bin/bash
DC    := docker compose
DCL   := docker compose -f docker-compose.yml -f docker-compose.lake.yml

# --- pecas comuns da familia 2027.1 (imagens + momento) -------------------
# Alvos vindos de liga.mk: instalar, atualizar, restaurar-momento,
# conferir-momento, liga-momento-instalado. Este curso nao tem um banco
# unico: o momento (universo v1) chega na imagem liga-dados, e entregue num
# volume e lido pelo seeder, que popula os 5 bancos NoSQL. Por isso o "banco"
# do liga.mk aponta para o servico de dados e o momento e lido/conferido pelo
# seeder (tests/conferir_momento.py).
LIGA_SERVICO_BANCO := liga-dados
LIGA_VOLUME_BANCO  := momento
LIGA_CMD_MOMENTO   := $(DC) run --rm -T seeder python tests/conferir_momento.py --nome
LIGA_CMD_CONFERIR  := $(DC) run --rm -T seeder python tests/conferir_momento.py
include liga.mk

# todos os serviços deste curso têm profile, e o "docker compose pull" do liga.mk
# não baixa nenhum: o instalar baixa os dados do momento e monta a caixa de ferramentas
instalar: ferramentas

# a versao da caixa de ferramentas que o curso pede: a familia e a receita dela. O build a
# grava na imagem (etiqueta liga.caixa) e o scripts/plano_b.sh recusa uma caixa antiga
export LIGA_CAIXA := $(FAMILIA)-$(shell cat ferramentas/liga-nosql/Dockerfile ferramentas/liga-nosql/requirements.txt | cksum | cut -d' ' -f1)

# os containers que gravam em pasta montada rodam com o SEU usuario
export UID := $(shell id -u)
export GID := $(shell id -g)

# os 5 bancos (sem metabase/streamlit). O seeder e o liga-dados nao sobem
# aqui: o "make seed" roda o seeder com "docker compose run", que ja sobe o
# liga-dados antes (depends_on) para entregar o momento no volume.
PROFILES_BANCOS := --profile documento --profile chavevalor --profile grafo --profile widecolumn --profile colunar

# Cria o .env na primeira vez. O compose ja tem valores padrao para tudo,
# entao isto e conveniencia (para voce editar), nao obrigacao.
$(shell [ -f .env ] || cp .env.example .env 2>/dev/null)

# As anotacoes do curso (comum.py). Aberta a todos porque o docker compose run escrito nos
# roteiros usa o usuario 1000, que pode nao ser o seu.
$(shell mkdir -p .trilha 2>/dev/null && chmod 777 .trilha 2>/dev/null)

.PHONY: guarda-apagar ajuda subir tudo derruba limpar status conferir logs ferramentas cenario dica cenarios testar-cenarios \
        testar-docs testar-sem-solucao testar-com-solucao testar-voltar \
        documento chavevalor grafo widecolumn colunar viz bi bi-driver replica \
        verificar consertar diagnostico aula \
        seed-mongo seed-redis seed-neo4j seed-cassandra seed-clickhouse seed \
        q-mongo q-redis q-neo4j q-cassandra q-clickhouse \
        lake-conectar lake-desconectar lake-oltp lake-export validar

ajuda:  ## mostra esta ajuda
	@echo ""
	@echo "  Liga Sudoers - o lado NoSQL"
	@echo "  ---------------------------------------------------------------"
	@grep -hE '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[1m%-18s\033[0m %s\n", $$1, $$2}'
	@echo ""
	@echo "  Etapas do make conferir: 0 ambiente, 1 gerador, 2 mongodb, 3 redis, 4 neo4j,"
	@echo "  5 cassandra, 6 clickhouse, 7 integracao (opcional), 8 dataviz, 9 replica"
	@echo ""

# ----------------------------------------------------------- subir bancos
documento:   ## sobe o MongoDB (+ Mongo Express)
	$(DC) --profile documento up -d
chavevalor:  ## sobe o Redis
	$(DC) --profile chavevalor up -d
grafo:       ## sobe o Neo4j
	$(DC) --profile grafo up -d
widecolumn:  ## sobe o Cassandra
	$(DC) --profile widecolumn up -d
colunar:     ## sobe o ClickHouse
	$(DC) --profile colunar up -d
viz:         ## sobe o painel Streamlit (http://localhost:8501)
	$(DC) --profile viz up -d
replica:     ## sobe uma replica do Redis (etapa 9: replica e consistencia)
	$(DC) --profile chavevalor --profile replica up -d
bi: bi-driver ## sobe o Metabase (http://localhost:3010)
	$(DC) --profile bi up -d

# Versao do driver ClickHouse do Metabase. Compativel com metabase v0.50.x.
# ATENCAO: nada de comentario na MESMA linha do :=, porque o Make guarda os
# espacos antes do "#" dentro do valor e a URL sai quebrada.
DRIVER_CH := 1.50.7
bi-driver:   ## baixa o driver ClickHouse do Metabase (nao vem na imagem)
	@mkdir -p metabase/plugins
	@# O Metabase roda com outro usuario dentro do container e precisa
	@# ESCREVER no diretorio de plugins (ele extrai o jar ali). Sem esta
	@# permissao ele loga "does not have permissions to write to plugins
	@# directory", cai para /tmp e o ClickHouse simplesmente nao aparece
	@# na lista de bancos - sem erro visivel na interface.
	@chmod 777 metabase/plugins
	@if [ -f metabase/plugins/clickhouse.metabase-driver.jar ]; then \
	  echo "  driver ja existe (metabase/plugins/)"; \
	else \
	  echo "  baixando driver ClickHouse $(DRIVER_CH)..."; \
	  if curl -fsSL -o metabase/plugins/clickhouse.metabase-driver.jar \
	       "https://github.com/ClickHouse/metabase-clickhouse-driver/releases/download/$(DRIVER_CH)/clickhouse.metabase-driver.jar"; then \
	    echo "  ✅ baixado ($$(du -h metabase/plugins/clickhouse.metabase-driver.jar | cut -f1))"; \
	  else \
	    rm -f metabase/plugins/clickhouse.metabase-driver.jar; \
	    echo "  ⚠️  download falhou. O Metabase sobe mesmo assim, so sem ClickHouse."; \
	    echo "     (o MongoDB continua funcionando: o driver dele ja vem na imagem)"; \
	  fi; \
	fi

ferramentas: ## constroi a caixa de ferramentas (liga-nosql) e baixa os dados do momento
	@{ $(DC) pull liga-dados && $(DC) build seeder; } || bash scripts/plano_b.sh

aula:        ## prepara UMA aula: sobe, popula e mostra o roteiro (make aula a=grafo)
	@bash scripts/aula.sh $(a)

verificar:   ## confere Docker, portas e recursos ANTES de subir
	@bash scripts/verificar.sh

subir: verificar ferramentas ## liga os 5 bancos e popula com os dados da Liga
	$(DC) $(PROFILES_BANCOS) up -d
	@bash scripts/esperar.sh
	@$(MAKE) --no-print-directory seed SEED_ARGS=--se-preciso
	@echo ""
	@echo "  Pronto. Comece em gerador/README.md; make status mostra onde voce parou."
	@echo ""

tudo: verificar ferramentas bi-driver ## sobe TUDO (inclui dataviz e BI) e popula os 5 bancos
	$(DC) --profile tudo up -d
	@echo "aguardando os bancos ficarem saudaveis..."
	@bash scripts/esperar.sh
	@$(MAKE) --no-print-directory seed SEED_ARGS=--se-preciso
	@echo ""
	@echo "  Tudo no ar e populado."
	@echo "  Primeira vez? Continue em gerador/README.md"
	@echo "  Voltando?     make status mostra onde voce parou"
	@echo ""

derruba:     ## para os containers (mantem os dados)
	$(DC) --profile tudo --profile ferramentas --profile replica down
limpar:      ## para e APAGA os volumes (perde tudo)
	@SIM=$(SIM) bash scripts/limpar.sh
status:      ## onde eu parei? os servicos e o que ja foi feito em cada etapa
	@bash scripts/status.sh
conferir:    ## fiz certo? uma etapa (make conferir e=2) ou um chamado (make conferir c=j1)
	@if [ -n "$(c)" ]; then bash scripts/cenario.sh conferir "$(c)"; else bash scripts/conferir.sh $(e); fi
logs:        ## segue os logs (make logs s=neo4j)
	$(DC) logs -f $(s)

# ------------------------------------------------------------------ seeds
# make seed-<banco> APAGA e carrega de novo: e o aluno pedindo. O subir, o tudo e o aula
# passam --se-preciso: parar e voltar nao apaga o que ele gravou (veja comum.py).
seed-mongo:      ## popula o MongoDB
	$(DC) run --rm seeder python mongodb/seed_mongo.py $(SEED_ARGS)
seed-redis:      ## popula o Redis
	$(DC) run --rm seeder python redis/seed_redis.py $(SEED_ARGS)
seed-neo4j:      ## popula o Neo4j
	$(DC) run --rm seeder python neo4j/seed_neo4j.py $(SEED_ARGS)
seed-cassandra:  ## popula o Cassandra
	$(DC) run --rm seeder python cassandra/seed_cassandra.py $(SEED_ARGS)
seed-clickhouse: ## popula o ClickHouse
	$(DC) run --rm seeder python clickhouse/seed_clickhouse.py $(SEED_ARGS)
seed: seed-mongo seed-redis seed-neo4j seed-cassandra seed-clickhouse ## popula os 5

# -------------------------------------------------------------- consultas
q-mongo:      ## roda as consultas guiadas do MongoDB
	docker exec sudoers_mongo mongosh --quiet -u sudoers -p sudoers \
	  --authenticationDatabase admin liga_sudoers --file /scripts/consultas.js
q-redis:      ## roda as consultas guiadas do Redis
	docker exec sudoers_redis sh /scripts/consultas.sh
q-neo4j:      ## roda as consultas guiadas do Neo4j
	docker exec sudoers_neo4j cypher-shell -u neo4j -p sudoers123 \
	  --format plain -f /scripts/consultas.cypher
q-cassandra:  ## roda as consultas guiadas do Cassandra
	docker exec sudoers_cassandra bash /scripts/consultas.sh
q-clickhouse: ## roda as consultas guiadas do ClickHouse
	docker exec sudoers_clickhouse bash /scripts/consultas.sh

# ------------------------------------------------- integracao jornada_dados
lake-conectar:    ## liga os containers a rede do jornada_dados
	./integracao/conectar_lake.sh
lake-desconectar: ## desfaz a ligacao de rede
	./integracao/conectar_lake.sh desfazer
lake-oltp:        ## carrega o universo no Postgres OLTP do jornada_dados
	$(DCL) run --rm seeder python integracao/carga_oltp.py $(args)
lake-export:      ## exporta os 5 bancos para a zona raw do MinIO
	$(DCL) run --rm seeder python integracao/exportar_para_lake.py $(args)

# ------------------------------------------------------------------ testes
validar:     ## confere que os 5 bancos batem com o gerador
	$(DC) run --rm seeder python tests/validar.py

# --------------------------------------------------------------- socorro
consertar:   ## recria os containers quebrados (NAO apaga os dados)
	@echo "Recriando os containers. Os volumes (seus dados) sao preservados."
	$(DC) --profile tudo up -d --force-recreate
	@bash scripts/esperar.sh
	@echo
	@echo "Se ainda houver problema, rode:  make diagnostico"

diagnostico: ## junta tudo que o instrutor precisa para te ajudar
	@bash scripts/diagnostico.sh

# ---------------------------------------------------------- chamados do dia a dia
cenario:     ## abre um chamado do dia a dia (make cenario c=j1); c=0 desfaz os abertos
	@test -n "$(c)" || (echo "uso: make cenario c=j1   (c=0 desfaz os abertos; a lista: make cenarios)" && exit 1)
	@bash scripts/cenario.sh abrir "$(c)"

dica:        ## a proxima dica de um chamado (make dica c=j1)
	@test -n "$(c)" || (echo "uso: make dica c=j1" && exit 1)
	@bash scripts/cenario.sh dica "$(c)"

cenarios:    ## os chamados do dia a dia: abertos, resolvidos e as dicas vistas
	@bash scripts/cenario.sh listar

testar-cenarios: ## (manutencao) abre, reprova e desfaz cada chamado; s=PASTA testa tambem as solucoes
	@bash scripts/testar_cenarios.sh $(s)

# ---- atualizar: recusa com chamado aberto (.cenarios/<c>.aberto) ----
# A receita e a do liga.mk, que procura o estado em .cenarios.json; aqui o estado dos
# chamados fica em .cenarios/ (um arquivo <c>.aberto por chamado, escrito por
# scripts/cenario.sh), e este pre-requisito confere isso antes dela.
# O baixar-antes traz os dados da versao nova ANTES de o liga.mk trocar a versao: se o
# download falhar, o curso continua inteiro na versao que ja estava.
atualizar: guarda-chamados baixar-antes
.PHONY: guarda-chamados baixar-antes
baixar-antes: guarda-chamados
	@FAMILIA='$(FAMILIA_DECL)' MOMENTO='$(MOMENTO_DECL)' $(DC) pull liga-dados \
	  || docker image inspect "ghcr.io/sudoers-ai/liga-dados:$(MOMENTO_DECL)" >/dev/null 2>&1 \
	  || { echo "  Não consegui baixar a versão nova. Nada mudou: o curso segue na versão que você já tinha."; \
	       echo "  Confira a sua internet e rode de novo: make atualizar"; exit 1; }
guarda-chamados:
	@if ls .cenarios/*.aberto >/dev/null 2>&1; then \
	  echo "  Feche o chamado antes: make cenario c=0"; \
	  echo "  Os arquivos em chamados/ ficam; o que foi feito no banco para o chamado pode ser apagado."; exit 1; \
	fi

# ---- restaurar-momento (e o atualizar, que o chama): os bancos carregam de novo ----
# A receita e a do liga.mk, que troca o volume do momento. Como o subir nao recarrega
# sozinho, o pedido fica anotado para o proximo make subir, tudo ou aula, que mesmo assim
# nao apaga resposta do aluno (comum.py). A confirmacao (a mesma do liga.mk) vem antes da
# anotacao: quem desiste nao perde nada.
SIM_PEDIDO := $(SIM)
restaurar-momento: override SIM := 1
restaurar-momento: pedir-recarga
.PHONY: pedir-recarga
pedir-recarga:
	@if [ "$(SIM_PEDIDO)" != "1" ]; then \
	  echo "  Isto APAGA o banco e recarrega o momento $(MOMENTO)."; \
	  printf "  Para confirmar, digite SIM: "; read r; \
	  [ "$$r" = "SIM" ] || { echo "  Cancelado."; exit 1; }; \
	fi
	@for b in mongo redis neo4j cassandra clickhouse; do : > .trilha/recarregar-$$b; done
	@echo "  Os bancos recarregam no próximo make subir, make tudo ou make aula."

# -------------------------------------------------------- provas (publico/privado)
testar-docs: ## (prova) sentinela da familia de imagens (checar_familia.py) e o plano B do instalar
	@python3 checar_familia.py
	@python3 tests/conferir_plano_b.py
	@python3 tests/conferir_atualizar.py
	@python3 tests/conferir_voltar.py
	@$(MAKE) --no-print-directory conferir-videos

# Guarda: a prova publica apaga e refaz o seu trabalho (chamados/ e .cenarios/, e refaz a carga (seed) dos bancos) para testar do zero.
# So roda no CI (CI=true) ou com SIM=1; sem isso explica e sai sem apagar nada.
guarda-apagar:
	@if [ "$${CI:-}" = "true" ] || [ "$(SIM)" = "1" ]; then exit 0; fi; \
	  echo "Esta prova apaga e refaz chamados/ e .cenarios/, e refaz a carga (seed) dos bancos."; \
	  echo "Nada foi apagado. Rode só numa cópia de teste, com SIM=1 (make testar-sem-solucao SIM=1)."; \
	  exit 1

testar-sem-solucao: guarda-apagar ## (prova publica) sobe, popula, os chamados reprovam sem solucao + sentinela
	@$(MAKE) --no-print-directory testar-docs
	$(DC) $(PROFILES_BANCOS) up -d
	@bash scripts/esperar.sh
	@$(MAKE) --no-print-directory seed
	@bash scripts/testar_cenarios.sh

testar-voltar: guarda-apagar ## (prova publica) parar e subir de novo nao apaga nada; o make seed recarrega (6 min)
	@bash scripts/testar_voltar.sh

testar-com-solucao: ## (prova privada) aplica as solucoes: aprovam; as erradas reprovam (SOLUCOES=<pasta>)
	@test -n "$(SOLUCOES)" || (echo "uso: make testar-com-solucao SOLUCOES=<pasta das solucoes>" && exit 1)
	@test -d "$(SOLUCOES)" || { echo "A pasta de soluções não existe: $(SOLUCOES)"; exit 1; }
	@$(MAKE) --no-print-directory testar-docs
	$(DC) $(PROFILES_BANCOS) up -d
	@bash scripts/esperar.sh
	@$(MAKE) --no-print-directory seed
	@bash scripts/testar_cenarios.sh "$(SOLUCOES)"
