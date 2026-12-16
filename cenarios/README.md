# 🚨 Os chamados do dia a dia: como são feitos

> ⬅️ [README principal](../README.md)

Para quem mantém o repositório. O aluno usa só os comandos do README.

## Um chamado é uma pasta

| Arquivo | O que é |
|---|---|
| `chamado.md` | o pedido: `# Título`, `**De:** quem pediu`, o que é "resolvido" e o passo a passo |
| `dica1.md` a `dica3.md` | onde olhar, o que está errado, como resolver |
| `abrir.sh` | cria o problema; chama `recusa "…"` quando falta um pré-requisito |
| `desfazer.sh` | desfaz o que o `abrir.sh` fez (o `make cenario c=0` usa) |
| `conferir.sh` | chama `passou "…"` e `falhou "…"` para cada coisa que precisa estar certa |

Os três `.sh` rodam dentro do motor, `scripts/cenario.sh` (bash puro, como o do `jornada_dados`),
com as funções `precisa_no_ar`, `redis_cmd`, `mongo_js`, `cypher` e `entregar` (escreve um arquivo
em `chamados/` guardando a versão anterior do aluno). O estado fica em `.cenarios/` e `chamados/`,
os dois fora do git.

## As regras

* **Nenhum atalho resolve.** Recarregar os bancos (`make seed-…`) não fecha chamado.
* **Sem mexer nas contagens.** O `make conferir e=2` a `e=4` compara os bancos com o gerador
  (500 pessoas, 5000 pedidos, 6 anéis). Um chamado não acrescenta pessoa, pedido nem nó: estraga o
  que já existe (uma chave, um prazo) ou faz uma pergunta. E nunca toca na pessoa 1, que a etapa 3 confere.
* **Só vale com o chamado aberto:** sem o `make cenario`, o `make conferir c=` reprova.
* **A última linha diz o que falta**, em português: é ela que a Jornada mostra.
* **O repositório não sabe de moedas.** O relógio, o preço das dicas e as moedas são da Jornada.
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

## Testar

```bash
make testar-cenarios            # abre, reprova, pede as 3 dicas e desfaz cada chamado
make testar-cenarios s=PASTA    # e roda PASTA/<c>.sh (a solução) e confere que passa
```

Se existir `PASTA/<c>.limpar.sh`, ele roda depois da solução. O teste guarda e devolve o estado do aluno.
