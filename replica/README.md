# 9️⃣ Réplica e consistência — o que acontece quando um nó cai

> ⬅️ Anterior: [viz/](../viz/README.md) · [README principal](../README.md)

## O que esta etapa mostra

Até aqui cada banco rodou num nó só. Em produção, quase nunca é assim: o dado
é **replicado** em mais de um nó, para sobreviver à queda de um deles. E aí
nasce a pergunta central dos bancos distribuídos:

> Quando um nó cai **no meio de uma gravação**, o que acontece com as escritas
> e as leituras? O que se perde? O que volta quando o nó retorna?

A resposta tem um nome: **nível de consistência**. É a escolha entre "confirmo
a escrita assim que o primário gravou" (rápido, mas a réplica pode estar
atrasada) e "só confirmo quando a réplica também gravou" (seguro, mas para se
a réplica cair).

Vamos ver isso de perto com o **Redis** que você já conhece da etapa 3 — agora
com uma **réplica** ao lado.

## O modelo: primário + réplica

```
  (aplicação) --escreve--> [ Redis PRIMÁRIO ] --replica--> [ Redis RÉPLICA ]
                              (sudoers_redis)                (sudoers_redis_replica)
                                   ^                              |
                                   +----------- lê --------------+  (read-only)
```

A réplica **não aceita escrita** (`replica-read-only`): toda gravação vai ao
primário e desce para ela. Por padrão, a replicação do Redis é **assíncrona** —
o primário confirma a escrita para a aplicação **antes** de a réplica gravar.
Isso é rápido, e é o nível de consistência mais fraco: consistência eventual.

## Memória

Esta etapa sobe **um** container a mais (a réplica, ~15 MB) ao lado do Redis da
etapa 3. Os dois juntos ficam **bem abaixo** do limite de 6 GB do laboratório —
é a etapa mais leve de todas. Os outros bancos não precisam estar no ar.

## 1. Subindo a réplica

A réplica tem um profile só dela (`replica`) no `docker-compose.yml`, porque só
interessa a esta etapa: ela não sobe no `make tudo` nem nas etapas 0 a 8, só
com `make replica`.

<!-- rodar: shell -->
```bash
make replica
```

Isso sobe o Redis da etapa 3 (se ainda não estiver no ar) e a réplica
`sudoers_redis_replica` na porta 6381 do host. Confira que a réplica achou o
primário:

```bash
docker exec sudoers_redis_replica redis-cli -a sudoers --no-auth-warning INFO replication
```

Saída esperada (as linhas que importam):

```
role:slave
master_host:redis
master_link_status:up
```

E no primário, `connected_slaves:1`. Se a réplica subir antes do primário,
espere alguns segundos: ela tenta de novo sozinha.

## 2. Replicação em ação

Escreva uma chave **no primário** e leia **na réplica** — ela chega quase na
hora (consistência eventual, mas "eventual" aqui é milissegundos):

<!-- teste: docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning SET etapa9:prova replicada -->
```bash
# grava no primário
docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning SET etapa9:prova replicada
# lê na réplica (read-only)
docker exec sudoers_redis_replica redis-cli -a sudoers --no-auth-warning GET etapa9:prova
```

Agora o comando que mede a consistência: `WAIT`. Ele pergunta ao primário
**quantas réplicas já confirmaram** as gravações até aqui, esperando até o
tempo-limite em milissegundos:

```bash
docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning WAIT 1 300
```

Com a réplica no ar, a saída é `(integer) 1` — uma réplica confirmou. É o nível
de consistência mais forte que o Redis oferece: "só sigo quando a réplica também
tem o dado".

## 3. A réplica cai no meio da gravação

Agora o experimento. Num terminal, deixe um laço gravando no primário:

```bash
# terminal 1 — grava sem parar no primário
while true; do
  docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning INCR etapa9:contador >/dev/null
  sleep 0.5
done
```

Em outro terminal, **derrube a réplica** no meio disso:

```bash
# terminal 2 — a réplica cai
docker stop sudoers_redis_replica
```

Veja o que acontece:

* **As gravações no primário continuam.** O `INCR` do terminal 1 não falha. A
  queda de uma réplica **não derruba** a escrita no primário — ela não se perde.
* **A consistência forte degrada.** Rode o `WAIT` de novo, agora sem a réplica:

```bash
docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning WAIT 1 300
```

A saída é `(integer) 0`: nenhuma réplica confirmou. A escrita **aconteceu** no
primário, mas ninguém a copiou. Se o primário caísse agora, esse pedaço estaria
só nele — é exatamente o que a consistência eventual não garante.

* **A leitura na réplica some.** Com o container parado, não há de onde ler na
  réplica. Em produção, um balanceador tiraria essa réplica da rotação.

Agora **religue** a réplica (pare antes o laço do terminal 1 com `Ctrl+C`):

```bash
docker start sudoers_redis_replica
```

Ela **ressincroniza** sozinha (PSYNC: pega só o que perdeu, se couber no
backlog; senão, uma cópia completa). Em segundos, `master_link_status` volta a
`up`, o `WAIT 1 300` volta a devolver `1`, e tudo que foi gravado durante a
queda **aparece na réplica** — inclusive o `etapa9:contador`. É o que volta
quando o nó retorna.

<!-- teste: for i in $(seq 1 15); do A=$(docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning WAIT 1 500); [ "$A" = "1" ] && break; sleep 1; done; docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning SET etapa9:prova replicada >/dev/null; docker stop sudoers_redis_replica >/dev/null; docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning SET etapa9:queda:1 vivo >/dev/null; B=$(docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning WAIT 1 300); docker start sudoers_redis_replica >/dev/null; for i in $(seq 1 15); do C=$(docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning WAIT 1 500); [ "$C" = "1" ] && break; sleep 1; done; docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning HSET resposta:etapa9 acks_no_ar "$A" acks_na_queda "$B" chave_voltou sim >/dev/null -->

## Sua vez: grave a conclusão

Esta etapa só passa quando **você** faz o experimento e grava o que observou. O
`make conferir e=9` confere que a réplica está no ar e sincronizada, que a
chave do primário chegou nela, e compara a sua conclusão.

**Grave, num hash seu no primário, o retorno do `WAIT 1` nos dois momentos** —
troque `<COM_REPLICA>` e `<SEM_REPLICA>` pelos números que você viu:

```bash
docker exec sudoers_redis redis-cli -a sudoers --no-auth-warning \
  HSET resposta:etapa9 acks_no_ar <COM_REPLICA> acks_na_queda <SEM_REPLICA> chave_voltou sim
```

Se a conclusão estiver errada, o `make conferir e=9` **não mostra os números
certos** (seria entregar o gabarito): ele só diz em qual campo não conferiu,
para você refazer o experimento e observar de novo.

## ✔️ Confira a etapa 9

<!-- rodar: shell -->
```bash
make conferir e=9
```

```
Conferindo a etapa 9 - Réplica e consistência (Redis) (replica/README.md)

  ✅ a réplica está no ar e sincronizada com o primário (master_link_status: up)
  ✅ WAIT 1 confirma a gravação na réplica agora: 1 (é o que volta quando o nó retorna)
  ✅ a chave etapa9:prova escrita no primário chegou à réplica (replicação / consistência eventual)
  A sua vez (seção «Sua vez: grave a conclusão» do roteiro):
  ✅ conclusão conferida: WAIT 1 devolveu 1 com a réplica no ar e 0 com ela derrubada

✅ Etapa 9 conferida. Roteiro seguinte: desafios/desafios.md
```

As linhas, de cima para baixo: a réplica subiu e acompanha o primário; o
`WAIT 1` confirma que a réplica voltou a gravar; a chave escrita no primário
está igual nos dois nós; e a sua conclusão sobre o `WAIT` bate.

Saiu algum ❌? Ele diz, entre parênteses, qual trecho deste roteiro resolve.
Corrija e rode o comando de novo: ele só **lê** o ambiente.

## Ao terminar

A réplica não faz parte do `make tudo`. Para derrubá-la quando quiser:

```bash
docker compose --profile replica down
```

## Exercícios rápidos

1. Com a réplica no ar, rode `WAIT 2 300` (peça **duas** confirmações). Por que
   ele espera os 300 ms inteiros e devolve `1`? Você só tem uma réplica.
2. O Redis Sentinel promove uma réplica a primário quando o primário cai. Por
   que isso é um problema **diferente** (disponibilidade), e não o desta etapa
   (consistência)?
3. Compare com o Cassandra: lá o nível de consistência é por consulta
   (`ONE`, `QUORUM`, `ALL`) e a replicação (`replication_factor`) é do keyspace.
   Qual seria o equivalente do `WAIT 1` numa escrita do Cassandra?

---

# ➡️ Continue nos [desafios/](../desafios/desafios.md)
