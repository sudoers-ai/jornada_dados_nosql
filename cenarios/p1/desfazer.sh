# p1: devolve os indices que a faxina tirou e desliga o profiler (o indice que voce criou fica)
if [ -f "$ESTADO/p1.faxina" ]; then
  IFS= read -r -d '' js <<'JS'
const f = EJSON.parse(Buffer.from('__B64__', 'base64').toString());
for (const i of f) {
  const o = Object.assign({}, i); delete o.key; delete o.v; delete o.ns;
  try { db.produtos.createIndex(i.key, o); } catch (e) { if (![85, 86].includes(e.code)) throw e; }
}
print('ok');
JS
  [ "$(mongo_js "${js//__B64__/$(cat "$ESTADO/p1.faxina")}")" = ok ] && rm -f "$ESTADO/p1.faxina"
fi
mongo_js 'db.setProfilingLevel(0); db.system.profile.drop()' >/dev/null
rm -f "$ESTADO/p1.variantes" "$ESTADO/p1.contagem"
