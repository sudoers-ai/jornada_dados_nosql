#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
interromper.py - roda um seed e o mata no meio (make testar-voltar).

    docker compose run --rm seeder python tests/interromper.py <seed.py> <texto>

O seed morre, sem limpar nada, logo depois de escrever uma linha com <texto>,
como num Ctrl+C ou num computador que desligou. Sai com 9 se morreu ali; com 0
se o texto nunca apareceu (e a carga terminou).
"""
import builtins
import os
import runpy
import sys

seed, texto = sys.argv[1:3]
escrever = builtins.print


def imprimir(*args, **kwargs):
    escrever(*args, **kwargs)
    if any(texto in str(a) for a in args):
        sys.stdout.flush()
        os._exit(9)


builtins.print = imprimir
sys.argv = [seed]
runpy.run_path(seed, run_name="__main__")
