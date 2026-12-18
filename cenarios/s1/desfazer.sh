# s1: apaga a tabela do chamado (as tabelas da trilha nao foram tocadas)
cql "DROP TABLE IF EXISTS liga_sudoers.entregas" >/dev/null
rm -f "$ESTADO/s1.linhas" "$ESTADO/s1.dias" "$ESTADO/s1.colunas" "$ESTADO/s1.trilha"
