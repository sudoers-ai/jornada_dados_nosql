# 1️⃣ Gerador — o universo compartilhado

> ⬅️ Voltar ao [README principal](../README.md)

Esta é a peça mais importante do repositório, e a que ninguém repara.

## O problema que ele resolve

Imagine que cada banco fosse populado por um script próprio, com `random`
próprio. O `id 1` do MongoDB seria a Maria; o `id 1` do Neo4j seria o João.
Aí você tenta fazer o exercício "siga a pessoa 1 atravessando a arquitetura"
e descobre que não há pessoa 1 — há cinco pessoas diferentes com o mesmo
número.

O `liga_sudoers_gen.py` resolve isso sendo **determinístico**: mesma semente,
exatamente os mesmos dados, sempre. Todos os *seeds* chamam ele.

```
mesma semente  ──►  mesmo universo  ──►  ids que batem entre os 5 bancos
                                          + o Postgres do jornada_dados
```

## O que ele gera

| Entidade | Padrão | Vai para |
|---|---|---|
| `categorias` | 12 | todos |
| `produtos` | 200, com atributos que **variam por categoria** | todos |
| `pessoas` | 500 | todos |
| `pedidos` | 5.000, com itens e auditoria embutidos | todos |
| `eventos` | clickstream por pessoa | Cassandra, ClickHouse |
| `reviews` | ~30% dos pedidos, texto em português | MongoDB |
| `aneis_fraude` | 6 anéis de 5 pessoas | Neo4j (é o alvo da caça) |

## As três fraudes plantadas

O gerador injeta fraude de propósito, nas mesmas regras do `jornada_dados`:

| Motivo | Como é plantado | Quem detecta bem |
|---|---|---|
| `geolocalizacao` | pedido com geohash fora de SP/MG/RJ | qualquer banco (é regra de linha) |
| `troca_dispositivo` | pedido com aparelho diferente do habitual | Redis (estado quente) |
| `dispositivo_compartilhado` | 5 contas com o **mesmo `device_id`** | **só o grafo** |

### `dispositivo` x `device_id` — a distinção que faz a diferença

* `dispositivo` é o **modelo**: "iPhone 15". Duas pessoas podem ter o mesmo
  modelo sem nenhuma relação entre si.
* `device_id` é o **fingerprint do aparelho físico**: `d-855b6c5b`. O mesmo
  `device_id` em duas contas significa o **mesmo aparelho**.

É por isso que os anéis não são óbvios olhando o modelo do celular. É o
`device_id` que denuncia — e é ele que vira um **nó** no Neo4j.

## Usando

Rodando dentro do container (não precisa de Python na sua máquina):

<!-- rodar: shell -->
```bash
# só o resumo do universo
docker compose run --rm seeder python gerador/liga_sudoers_gen.py --resumo

# gerar os arquivos JSON
docker compose run --rm seeder python gerador/liga_sudoers_gen.py \
  --formato json --saida /app/saida

# gerar INSERTs para o Postgres do jornada_dados
docker compose run --rm seeder python gerador/liga_sudoers_gen.py \
  --formato sql --saida /app/saida
```

Saída esperada do `--resumo`:

```json
{
  "semente": 42,
  "categorias": 12,
  "produtos": 200,
  "pessoas": 500,
  "dispositivos": 506,
  "pedidos": 5000,
  "itens_pedidos": 14976,
  "eventos_clickstream": 3210,
  "reviews": 1497,
  "pedidos_fraudulentos": 235,
  "taxa_fraude_pct": 4.7,
  "fraude_por_motivo": {
    "dispositivo_compartilhado": 112,
    "geolocalizacao": 46,
    "troca_dispositivo": 77
  },
  "aneis_fraude": 6
}
```

Os outros dois comandos gravam os arquivos na pasta `saida/` do repositório
(nove `.json` e um `carga_oltp.sql`).

## Provando o determinismo

Este é um bom primeiro exercício. Gere duas vezes e compare:

<!-- rodar: shell -->
```bash
docker compose run --rm seeder bash -c "
  python gerador/liga_sudoers_gen.py --saida /tmp/a >/dev/null &&
  python gerador/liga_sudoers_gen.py --saida /tmp/b >/dev/null &&
  diff -r /tmp/a /tmp/b && echo '✅ idêntico' || echo '❌ divergiu'"
```

## Mudando o tamanho do universo (OPCIONAL — pule se estiver começando)

> 🛑 **Você NÃO precisa fazer nada aqui.** Os valores abaixo já são os padrões
> e já vêm funcionando. Esta seção existe só para quem, mais adiante, quiser
> um universo maior ou menor. **Se você está seguindo a trilha pela primeira
> vez, pule direto para a próxima seção.**

Se um dia quiser mexer, edite o arquivo `.env` na raiz (o `make` cria ele
sozinho na primeira execução, a partir do `.env.example`):

```bash
SEMENTE=42        # troque para gerar um universo COMPLETAMENTE diferente
N_PESSOAS=500
N_PRODUTOS=200
N_PEDIDOS=5000
```

> ⚠️ **Se mudar qualquer um desses valores, repopule TODOS os bancos** com
> `make seed`. Mudar a semente e repopular só um banco faz os ids pararem de
> bater entre eles, e o `make validar` vai acusar falha.

## Um detalhe fino: o geohash

O gerador implementa o algoritmo de geohash à mão (~25 linhas, sem
dependência externa). E faz uma coisa que parece exagero, mas não é: ele
**sorteia a coordenada de novo** até o prefixo de 3 caracteres bater com o da
capital da UF.

Por quê? Sem isso, ~3% dos pedidos legítimos de São Paulo caíam no prefixo
`6gz` em vez de `6gy`, e seriam classificados como fraude geográfica no outro
repositório. Falso positivo puro, causado pelo gerador e não pelo pipeline —
e o aluno passaria horas caçando um bug que não existe no código dele.

---

## ✔️ Confira a etapa 1

Toda etapa desta trilha termina com o mesmo comando: `make conferir e=N`, em
que `N` é o número da etapa. Ele olha o ambiente e diz o que já está certo.

No terminal, na pasta do repositório:

<!-- rodar: shell -->
```bash
make conferir e=1
```

```
Conferindo a etapa 1 - Gerador, o universo compartilhado (gerador/README.md)

  ✅ o gerador roda e devolve o universo da semente 42: 500 pessoas, 200 produtos, 5000 pedidos, 235 fraudes, 6 anéis
  ✅ arquivos JSON gerados em saida/: 9 arquivos
  ✅ carga para o Postgres gerada: saida/carga_oltp.sql

  O resto desta etapa é leitura e um experimento (gerar duas vezes e comparar): não deixam
  rastro no ambiente. Se você sabe dizer por que a semente tem de ser a mesma nos cinco
  bancos, pode seguir.

✅ Etapa 1 conferida. Roteiro seguinte: mongodb/README.md
```

O que cada linha quer dizer:

* **o gerador roda** — é o mesmo resumo do `--resumo`, com a semente e os
  tamanhos do seu `.env` (os padrões, se você não mexeu);
* **arquivos JSON** e **carga para o Postgres** — os dois comandos da seção
  *Usando* gravaram em `saida/`. Se você ainda não rodou algum deles, a linha
  vem como ⚠️: é um lembrete, não um erro.

O resto desta etapa é leitura. Não há comando que prove que você entendeu a
semente: isso é com você.

---

# ➡️ Continue no [mongodb/README.md](../mongodb/README.md)
