# j1: devolve o aparelho certo ao Redis e tira o antigo do historico
if [ -f "$ESTADO/j1.cliente" ]; then
  read -r id certo antigo < "$ESTADO/j1.cliente"
  redis_cmd SET "device:atual:$id" "$certo" >/dev/null
  redis_cmd SREM "device:hist:$id" "$antigo" >/dev/null
fi
rm -f "$ESTADO/j1.cliente" "$ESTADO/j1.hist" "$ESTADO/j1.outros"
