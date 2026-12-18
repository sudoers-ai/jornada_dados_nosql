**Dica 2: onde está.** Uma gravação vai para a memória (a memtable) e para o commitlog, um arquivo
em disco que o nó relê quando volta. A memtable só desce para o disco de tempos em tempos (o flush).
Se a queda levou só o que estava na memória, o commitlog não estava sendo escrito. Veja como o
keyspace foi criado: `DESCRIBE KEYSPACE liga_caixa;`
