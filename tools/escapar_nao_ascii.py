"""Converte caracteres não-ASCII em literais de texto dos arquivos R para
escapes \\uXXXX, mantendo os comentários legíveis.

O R CMD check avisa ("Portable packages must use only ASCII characters in
their R code, except perhaps in comments") quando há caracteres não-ASCII em
strings. Este script troca só o conteúdo de strings; comentários (incluindo
roxygen) ficam como estão.

Uso: python3 tools/escapar_nao_ascii.py R/*.R
"""
import sys

def escapar_arquivo(caminho):
    src = open(caminho, encoding="utf-8").read()
    out = []
    i, n = 0, len(src)
    em_string = None  # aspas que abriram a string atual
    alterou = False
    while i < n:
        c = src[i]
        if em_string is None:
            if c == "#":
                j = src.find("\n", i)
                j = n if j == -1 else j
                out.append(src[i:j]); i = j; continue
            if c in "\"'`":
                em_string = c; out.append(c); i += 1; continue
            out.append(c); i += 1; continue
        # dentro de string
        if c == "\\":
            out.append(src[i:i + 2]); i += 2; continue
        if c == em_string:
            em_string = None; out.append(c); i += 1; continue
        if ord(c) > 127:
            out.append("\\u%04x" % ord(c)); alterou = True
        else:
            out.append(c)
        i += 1
    if alterou:
        open(caminho, "w", encoding="utf-8").write("".join(out))
    return alterou

for p in sys.argv[1:]:
    print(p, "alterado" if escapar_arquivo(p) else "sem mudança")
