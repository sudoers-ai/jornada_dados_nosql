**Dica 3: como resolver.**

```
MATCH (d:Dispositivo {device_id: 'd-xxxxxxxx'})<-[:USOU]-(:Pedido)<-[:FEZ]-(p:Pessoa)
RETURN DISTINCT p.id ORDER BY p.id;
```

Copie os ids para `chamados/j3.txt`, um por linha, e rode `make conferir c=j3`.
