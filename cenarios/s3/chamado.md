# O Redis caiu logo depois da venda

**De:** Júlia, do time de Produto

> Ontem o Redis caiu no meio de uma leva de vendas. O MongoDB gravou todos os pedidos, mas o
> painel, que lê o Redis, ficou diferente dele: umas vendas não entraram no ranking nem nas
> métricas do dia, e outras entraram duas vezes, porque o site reenviou quando o Redis voltou.
> Já aconteceu antes e vai acontecer de novo. Não quero conserto à mão: quero uma rotina que
> ache a diferença e corrija, para rodar depois de cada queda. O esqueleto está em
> `chamados/s3.py`.

**Está resolvido quando:** a sua rotina, em `chamados/s3.py`, deixa o ranking (`rank:produtos` e `rank:categoria:<categoria>`) e as métricas do dia (`metrica:pedidos:<dia>` e `metrica:faturamento:<dia>`) iguais ao MongoDB, também depois de uma queda nova, que a conferência provoca; rodar a rotina duas vezes seguidas dá o mesmo resultado; e o resto do Redis, inclusive os carrinhos de quem está comprando agora, continua lá.

## Como resolver

1. Leia `chamados/s3.py`: ele já conecta nos dois bancos e diz o que cada chave guarda.
2. Ache a diferença entre o MongoDB e o Redis e corrija só ela.
3. Rode a rotina: `docker compose run --rm seeder python chamados/s3.py`
4. Confira: `make conferir c=s3`. A conferência provoca outra queda e roda a sua rotina duas vezes.

## Onde digitar

| Banco | Como entrar |
|---|---|
| MongoDB | `docker exec -it sudoers_mongo mongosh -u sudoers -p sudoers --authenticationDatabase admin liga_sudoers` |
| Redis | `docker exec -it sudoers_redis redis-cli -a sudoers` |
