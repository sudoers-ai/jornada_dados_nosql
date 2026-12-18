# Um nó caiu, e sumiram pedidos

**De:** Rafaela, da Controladoria

> Ontem, perto do meio-dia, o Cassandra caiu de repente e voltou sozinho em poucos minutos.
> Hoje, na conciliação com o cartão, faltam pedidos em `liga_caixa.pedidos_confirmados`: o
> cartão aprovou, o caixa respondeu "confirmado" ao cliente, e o pedido não está lá. O caixa
> registra cada confirmação em `chamados/s2.log`. Quero os pedidos de volta e a garantia de
> que a próxima queda não leva mais nenhum.

**Está resolvido quando:** todos os pedidos confirmados estão na tabela, com os dados do registro do caixa, e nenhum a mais; se o nó cair pouco depois de uma gravação, nada se perde; e as tabelas da trilha não mudam.

## Como resolver

1. Compare o registro do caixa com a tabela e ache o que falta.
2. Descubra por que a queda levou esses pedidos, e só esses.
3. Corrija a causa e traga de volta os que sumiram.
4. Confira: `make conferir c=s2`. A conferência grava pedidos de teste, espera 15 segundos (o
   commitlog vai para o disco a cada 10), derruba o Cassandra de propósito e espera ele voltar: leva
   de 1 a 3 minutos.

## Onde digitar

| Banco | Como entrar |
|---|---|
| Cassandra | `docker exec -it sudoers_cassandra cqlsh` |
