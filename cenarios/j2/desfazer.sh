# j2: apaga os carrinhos que o chamado criou
if [ -f "$ESTADO/j2.carrinhos" ]; then
  for id in $(cat "$ESTADO/j2.carrinhos"); do redis_cmd DEL "carrinho:$id" >/dev/null; done
fi
rm -f "$ESTADO/j2.carrinhos"
