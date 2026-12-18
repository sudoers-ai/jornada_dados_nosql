# s1: "id hash" de cada entrega (o hash e da linha inteira, com o valor normalizado), na ordem do texto.
# Roda o COPY e o python dentro do container do Cassandra: nada disso precisa existir na maquina do aluno.
s1_linhas() {
  docker exec -i sudoers_cassandra sh -s <<'EOF' | sort
cqlsh -e "COPY liga_sudoers.entregas (id_pedido, dia, dt_venda, id_pessoa, uf, valor_total, transportadora, status) TO '/tmp/s1_ver.csv'" >/dev/null 2>&1 || exit 0
python3 -c '
import csv, hashlib
from decimal import Decimal
for c in csv.reader(open("/tmp/s1_ver.csv")):
    if len(c) == 8:
        c[5] = str(Decimal(c[5]).normalize()) if c[5] else ""
        print(c[0], hashlib.md5("|".join(c).encode()).hexdigest()[:12])
'
rm -f /tmp/s1_ver.csv
EOF
}
s1_colunas() { cql_json "SELECT JSON column_name, type FROM system_schema.columns WHERE keyspace_name = 'liga_sudoers' AND table_name = 'entregas'" | sort; }
