# s2: apaga o keyspace do caixa (o liga_sudoers, da trilha, nao foi tocado); o registro fica em chamados/
cql "DROP KEYSPACE IF EXISTS liga_caixa" >/dev/null
rm -f "$ESTADO/s2.verdade" "$ESTADO/s2.trilha"
