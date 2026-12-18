# 🚨 Os chamados do dia a dia: como são feitos

> ⬅️ [README principal](../README.md)

Para quem mantém o repositório. O aluno usa só os comandos do README.

## Um chamado é uma pasta

| Arquivo | O que é |
|---|---|
| `chamado.md` | o pedido: `# Título`, `**De:** quem pediu`, o que é "resolvido" e o passo a passo |
| `dica1.md` a `dica3.md` | onde olhar, o que está errado, como resolver (no Pleno: por onde começar, onde está, quase lá) |
| `abrir.sh` | cria o problema; chama `recusa "…"` quando falta um pré-requisito |
| `desfazer.sh` | desfaz o que o `abrir.sh` fez (o `make cenario c=0` usa) |
| `conferir.sh` | chama `passou "…"` e `falhou "…"` para cada coisa que precisa estar certa |

Os três `.sh` rodam dentro do motor, `scripts/cenario.sh` (bash puro, como o do `jornada_dados`),
com as funções `precisa_no_ar`, `redis_cmd`, `mongo_js`, `cypher`, `cql` (e `cql_json`, `cql_csv`,
`cql_trilha`, para o Cassandra) e `entregar` (escreve um arquivo em `chamados/` guardando a versão
anterior do aluno). O estado fica em `.cenarios/` e `chamados/`,
os dois fora do git.

## As regras

* **Nenhum atalho resolve.** Recarregar os bancos (`make seed-…`) não fecha chamado.
* **Sem mexer nas contagens.** O `make conferir e=2` a `e=4` compara os bancos com o gerador
  (500 pessoas, 5000 pedidos, 6 anéis). Um chamado não acrescenta pessoa, pedido nem nó: estraga o
  que já existe (uma chave, um prazo, um índice, um documento) ou faz uma pergunta. E nunca toca na
  pessoa 1, que a etapa 3 confere.
* **O Pleno pede um resultado que só o aluno produz.** O `make tudo` e os seeds deixam as etapas
  certas, mas não criam o índice da busca (`p1`), não guardam as avaliações que o chamado criou (`p2`)
  e não consertam a consulta do colega (`p3`).
* **Só vale com o chamado aberto:** sem o `make cenario`, o `make conferir c=` reprova.
* **A última linha diz o que falta**, em português: é ela que a Jornada mostra.
* **O repositório não sabe de tokens de conhecimento.** O relógio, o preço das dicas e os tokens de conhecimento são da Jornada.
* **Sem solução aqui:** o repositório é público. As soluções ficam num lugar privado.

## Os três do Júnior

| | O defeito | O que o `abrir.sh` faz |
|---|---|---|
| `j1` | o Redis não acompanhou o último pedido | sorteia uma cliente, põe um aparelho antigo em `device:atual:<id>` e escreve o id em `chamados/j1.txt` |
| `j2` | carrinhos sem `EXPIRE` | cria 25 carrinhos sem prazo (os ids que ainda não têm carrinho) |
| `j3` | (uma pergunta) quem usou o aparelho | sorteia um aparelho compartilhado e o escreve no topo de `chamados/j3.txt` |

A conferência reprova também quem resolve estragando: apagar o histórico (`j1`), mexer na chave de
outra pessoa (`j1`), apagar os carrinhos ou dar prazo maior que 1 hora (`j2`), pôr conta a mais na
lista (`j3`).

## Os três do Pleno

| | O defeito | O que o `abrir.sh` faz |
|---|---|---|
| `p1` | a busca do site ficou sem índice | a "faxina": tira de `produtos` os índices fora da trilha que passam por `categoria` (o `desfazer.sh` devolve) e liga o profiler durante três buscas do site, que ficam em `db.system.profile` |
| `p2` | array sem limite no documento | põe no campeão de vendas dezenas de milhares de avaliações antigas, até faltarem 64 bytes para os 16 MB, e escreve o produto em `chamados/p2.txt` |
| `p3` | a recomendação de um colega erra | sorteia um produto em que a consulta do colega recomenda o próprio produto e em que três consertos pela metade (com fraude, num `MATCH` só, com `count(*)`) erram, e entrega a consulta em `chamados/p3.cypher` |

A conferência do `p1` roda a busca do site em quatro categorias e faixas de preço (três delas
estão no profiler) e pede o plano sem `COLLSCAN`, sem `SORT` e com `totalDocsExamined` igual a
`nReturned`; só um índice composto na ordem certa (igualdade, ordenação, faixa) passa. A do
`p3` roda a consulta do aluno, só para leitura, no produto do chamado e em outros dois.

Também reprovam: apagar um índice da trilha (`p1`); perder, repetir ou mudar avaliação, deixar a
lista "ver mais" sem índice, recalcular a nota com só 20 avaliações ou mexer em outro produto
(`p2`); consulta que só acerta o produto do chamado ou que muda o grafo (`p3`).

## Os três do Sênior

O chamado conta o sintoma; a causa e a correção são decisão do aluno. As dicas orientam, apontam o
lugar e quase entregam, sem a resposta pronta. Pedem também a etapa 5 (Cassandra no ar e populado), e o
`s3`, a caixa de ferramentas (`make ferramentas`).

| | O defeito | O que o `abrir.sh` faz |
|---|---|---|
| `s1` | a tabela tem a chave de partição errada para a consulta do dia | cria `liga_sudoers.entregas` com partição por `id_pedido`: uma entrega por pedido da trilha, com transportadora e status sorteados (só existem nela) |
| `s2` | o keyspace grava sem commitlog (`durable_writes = false`) | cria `liga_caixa.pedidos_confirmados` com os 400 pedidos mais recentes e uma autorização sorteada, descarrega em disco todos menos os 15 últimos, escreve o registro do caixa em `chamados/s2.log` e derruba o Cassandra (`docker kill`, como queda de energia) |
| `s3` | o Redis ficou diferente do MongoDB depois de uma queda | guarda o ranking e as métricas do dia, desfaz no Redis metade de 10 vendas recentes e conta a outra metade duas vezes, apaga uma chave de faturamento e um produto do ranking, e entrega o esqueleto da rotina em `chamados/s3.py` |

Nenhum atalho resolve: o `make seed-cassandra` não toca em `entregas` nem em `liga_caixa`, o `make
limpar` apaga o que o chamado criou (a conferência manda abrir de novo), e o `make seed-redis` não
escreve a rotina do `s3`. A conferência do `s1` roda a consulta do painel, sem `ALLOW FILTERING`, em
quatro dias, e confere a ordem, as colunas, a falta de índice e cada entrega (por um hash da linha). A
do `s2` compara a tabela com o registro, exige `durable_writes` e, se o resto passou, grava 5 pedidos de
teste, espera 15 segundos (o `commitlog_sync` periódico grava no disco a cada 10), derruba o Cassandra
e confere que eles e os confirmados continuam lá (de 1 a 3 minutos). A do `s3` provoca uma queda nova,
sorteada, planta carrinhos vivos, roda a rotina duas vezes (`docker compose run --rm seeder python
chamados/s3.py`) e compara o Redis com o MongoDB, chave por chave. Os três conferem também que as tabelas da trilha (ou o resto do Redis) não mudaram.

Também reprovam: índice em `dia`, chave que perde a ordem do horário ou que junta entregas, recriar
a tabela sem guardar as linhas (`s1`); regravar os pedidos sem corrigir a causa, ou antes dela,
corrigir sem trazer os pedidos de volta (`s2`); rotina que soma de novo na segunda vez, que só repõe o
que falta, que esquece uma das chaves ou que recarrega o Redis do zero (`s3`).

## Testar

```bash
make testar-cenarios            # abre, reprova, pede as 3 dicas e desfaz cada chamado
make testar-cenarios s=PASTA    # e roda PASTA/<c>.sh (a solução) e confere que passa
```

Se existir `PASTA/<c>.limpar.sh`, ele roda depois da solução. Cada `PASTA/<c>.errada*.sh` é uma solução
errada ou pela metade: o teste abre o chamado de novo, roda a errada e confere que ela é recusada.
O teste guarda e devolve o estado do aluno (`.cenarios/` e `chamados/`).
