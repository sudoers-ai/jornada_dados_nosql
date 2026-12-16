**Dica 1: onde olhar.** O aparelho é um nó do grafo. Comece por ele:
`MATCH (d:Dispositivo {device_id: 'd-xxxxxxxx'}) RETURN d;` No navegador (http://localhost:7474),
clique duas vezes no nó para ver o que está ligado a ele.
