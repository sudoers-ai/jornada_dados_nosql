#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Chamado s3: a rotina que acha e corrige a diferenca entre o MongoDB e o Redis.

Roda na caixa de ferramentas, do jeito que a conferencia roda:

    docker compose run --rm seeder python chamados/s3.py

O MongoDB e a verdade: a colecao pedidos. No Redis, cada venda mexe em:

    rank:produtos                      ZSET    produto:<id> -> unidades vendidas
    rank:categoria:<categoria>         ZSET    o mesmo, so com os produtos da categoria
    metrica:pedidos:<AAAA-MM-DD>       STRING  quantos pedidos houve no dia
    metrica:faturamento:<AAAA-MM-DD>   STRING  a soma de valor_total dos pedidos do dia

O que se espera da rotina:
  - achar as chaves diferentes do MongoDB e corrigir so elas;
  - dar o mesmo resultado se rodar duas vezes seguidas;
  - nao apagar o resto do Redis (os carrinhos e as sessoes vivas nao estao no MongoDB).
"""
import os
import sys

sys.path.insert(0, "/app")

import redis
from pymongo import MongoClient

from comum import conectar


def main() -> int:
    def _mongo():
        c = MongoClient(os.getenv("MONGO_URI"), serverSelectionTimeoutMS=5000)
        c.admin.command("ping")
        return c

    def _redis():
        c = redis.Redis(host=os.getenv("REDIS_HOST", "redis"), password=os.getenv("REDIS_PASS", "sudoers"),
                        decode_responses=True, socket_timeout=10)
        c.ping()
        return c

    db = conectar("MongoDB", _mongo)["liga_sudoers"]
    r = conectar("Redis", _redis)

    # Um pedido do MongoDB, para ver o formato:
    #   {"_id": 4123, "dt_venda": datetime(2026, 8, 31, 14, 2, 11), "valor_total": 1234.5,
    #    "itens": [{"id_produto": 17, "categoria": "Livros", "qtde": 2, ...}, ...], ...}
    print("pedidos no MongoDB:", db.pedidos.count_documents({}))
    print("produtos no ranking do Redis:", r.zcard("rank:produtos"))

    # TODO: ache a diferenca e corrija so ela

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
