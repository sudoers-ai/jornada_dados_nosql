# 8️⃣ Dataviz — o painel comparativo

> ⬅️ Anterior: [integracao/](../integracao/README.md) · [README principal](../README.md)

Este repositório tem **três** camadas de visualização, e cada uma serve a um
propósito diferente.

## 1. Painel Streamlit — a comparação lado a lado

<!-- rodar: shell -->
```bash
docker compose --profile viz up -d
# http://localhost:8501
```

A ideia do painel não é ser bonito. É ser **honesto**: cada aba faz uma
pergunta de negócio no banco correspondente, **mostra a consulta usada** e
**cronometra**. Você vê, com número na tela, onde cada paradigma brilha.

| Aba | O que ela prova |
|---|---|
| 📊 Visão geral | KPIs, série temporal e **mapa** dos pedidos (ClickHouse) |
| 📄 Documento | o mesmo campo com chaves diferentes por categoria |
| 🔑 Chave-valor | o estado quente da decisão antifraude, por pessoa |
| 🕸️ Grafo | os anéis de fraude e o score de risco |
| 🏛️ Wide-column | timeline por partition key — e o que ela **não** responde |
| 📈 Colunar | agregação, janela móvel e compressão real em disco |
| ⚖️ Comparativo | **a mesma pergunta nos 5 bancos**, cronometrada |

A última aba é a mais importante. Ela pergunta *"quantos pedidos a pessoa 1
fez?"* nos cinco bancos e mostra resposta, tempo e como cada um chegou lá.

> Repare que o **Redis responde 10**, não o total. Não é erro: ele guarda só
> os últimos 10 pedidos, porque foi modelado para estado quente e não para
> histórico. Cada banco responde o que foi projetado para responder — e
> entender isso é o objetivo da aula inteira.

O painel degrada com elegância: se um banco estiver fora do ar, aquela aba
mostra um aviso e as outras continuam funcionando.

## 2. Neo4j Browser — a visualização nativa do grafo

```bash
# http://localhost:7474   (neo4j / sudoers123)
```

Nenhuma biblioteca de gráfico desenha um anel de fraude melhor que o próprio
banco de grafos. Cole isto e veja a estrela de contas em volta de um único
aparelho:

```cypher
MATCH (d:Dispositivo)<-[:USOU]-(:Pedido)<-[:FEZ]-(p:Pessoa)
WITH d, count(DISTINCT p) AS qtd WHERE qtd > 1
WITH d LIMIT 1
MATCH caminho = (d)<-[:USOU]-(:Pedido)<-[:FEZ]-(:Pessoa)
RETURN caminho
```

## 3. Metabase — BI de verdade, para o aluno montar sozinho

<!-- rodar: shell -->
```bash
make bi          # baixa o driver do ClickHouse e sobe o Metabase
# http://localhost:3010
```

No primeiro acesso você cria a conta de admin. Depois adicione as fontes:

| Campo | ClickHouse | MongoDB |
|---|---|---|
| Tipo | ClickHouse | MongoDB |
| Host | `clickhouse` | `mongodb` |
| Porta | `8123` | `27017` |
| Banco | `liga_sudoers` | `liga_sudoers` |
| Usuário / senha | `sudoers` / `sudoers` | `sudoers` / `sudoers` |
| Extra | — | *Authentication database:* `admin` |

### Duas armadilhas que o `make bi` já resolve para você

**1. O driver do ClickHouse não vem na imagem do Metabase.**
O de MongoDB vem; o de ClickHouse não. O alvo `make bi-driver` baixa o jar
para `metabase/plugins/`. Sem ele, o tipo "ClickHouse" simplesmente não
aparece na lista de bancos.

**2. O Metabase precisa de permissão de ESCRITA no diretório de plugins.**
Ele extrai o jar ali. Sem permissão, o log diz:

```
WARN metabase.plugins :: Metabase cannot use the plugins directory /plugins
     ... Falling back to a temporary directory for now.
```

…e o driver não carrega — **sem nenhum erro visível na interface**. O
`make bi-driver` faz o `chmod` necessário.

Confirmando que o driver carregou:

```bash
docker logs sudoers_metabase 2>&1 | grep -i clickhouse
# Registered driver :clickhouse (parents: [:sql-jdbc]) 🚚
```

Primeiro dashboard sugerido: faturamento por dia, taxa de fraude por UF e top
categorias. Tudo sai de `agg_vendas_dia` e `fato_pedidos`.

## Testando o painel sem abrir o navegador

O repositório tem um teste headless que executa o painel inteiro e captura
exceções:

<!-- teste: (docker compose run --rm seeder python tests/teste_viz.py || true) | grep "exceptions: 0" -->
```bash
docker compose run --rm seeder python tests/teste_viz.py
```

Esperado: `exceptions: 0`. Os dois "erros na página" que aparecem são
`st.error()` intencionais — as mensagens didáticas sobre fraude.

---

## ✔️ Confira a etapa 8

No terminal, na pasta do repositório:

<!-- rodar: shell -->
```bash
make conferir e=8
```

```
Conferindo a etapa 8 - Dataviz, o painel comparativo (viz/README.md)

  ✅ painel Streamlit no ar e respondendo (http://localhost:8501)
  ✅ o painel inteiro executa sem exceção: 7 abas (o mesmo teste headless do roteiro)
  ✅ bancos no ar e populados para as abas do painel: MongoDB, Redis, Neo4j, Cassandra, ClickHouse
  ✅ Metabase no ar (http://localhost:3010)
  ✅ driver do ClickHouse baixado em metabase/plugins/

  Abrir as 7 abas, ver o mapa e montar o dashboard no Metabase é com você: confira pela
  lista do docs/checklist.md (item Dataviz).

✅ Etapa 8 conferida. Roteiro seguinte: desafios/desafios.md
```

O que cada linha quer dizer:

* **painel no ar e respondendo** — o container do Streamlit está de pé e a
  página abre;
* **o painel inteiro executa sem exceção** — é o teste headless da seção
  acima, rodado para você: as 7 abas montam sem erro;
* **bancos no ar e populados** — cada aba consulta o seu banco. Se algum
  estiver fora do ar, a linha vem como ⚠️ e diz qual aba vai mostrar aviso;
* **Metabase** e **driver do ClickHouse** — a seção 3. Se você ainda não rodou
  o `make bi`, a linha vem como ⚠️. Se o Metabase acabou de subir, o comando
  espera por ele (de 1 a 2 minutos).

Abrir as abas, ver o mapa e montar o primeiro dashboard é com você.

Saiu algum ❌? Ele diz, entre parênteses, qual trecho deste roteiro resolve.
Corrija e rode o comando de novo: ele só **lê** o ambiente, então pode ser
repetido quantas vezes você quiser.

---

# ➡️ Continue nos [desafios/](../desafios/desafios.md)
