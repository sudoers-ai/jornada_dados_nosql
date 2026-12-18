# A consulta por dia derruba o Cassandra

**De:** Sandra, da Logística

> Toda manhã o painel da expedição lista as entregas do dia, na ordem do horário da venda.
> A consulta é esta, e o painel não vai mudar:
>
> `SELECT dt_venda, id_pedido, id_pessoa, uf, transportadora, status FROM liga_sudoers.entregas WHERE dia = '2026-08-20';`
>
> Ela só roda com `ALLOW FILTERING` no fim, e, em produção, cada vez que o painel abre o
> Cassandra engasga. Quem criou a tabela `entregas` já saiu da empresa. O status e a
> transportadora de cada entrega só existem nela: não dá para perder nenhuma.

**Está resolvido quando:** a consulta do painel roda sem `ALLOW FILTERING` e sem índice e traz as entregas do dia, da venda mais cedo para a mais tarde; todas as entregas continuam na tabela, com as mesmas colunas e os mesmos dados; e as tabelas da trilha não mudam.

## Como resolver

1. Rode a consulta do painel no cqlsh e leia o erro.
2. Veja como a tabela foi criada e decida a chave de que o painel precisa.
3. Faça a troca sem perder nenhuma entrega.
4. Confira: `make conferir c=s1`

## Onde digitar

| Banco | Como entrar |
|---|---|
| Cassandra | `docker exec -it sudoers_cassandra cqlsh` |
