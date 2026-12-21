"""Gera a tabela IBGE de municípios (cod_ibge, municipio, uf, chave, chave_sem_artigos).

Fonte: API de localidades do IBGE (https://servicodados.ibge.gov.br/api/v1/localidades/municipios).
Saída: tools/municipios_ibge.tsv (UTF-8), lido por tools/gerar_sysdata.R.
"""
import json, re, sys, unicodedata, urllib.request

URL = "https://servicodados.ibge.gov.br/api/v1/localidades/municipios"
with urllib.request.urlopen(URL, timeout=60) as r:
    dados = json.load(r)

def chave(nome):
    s = unicodedata.normalize("NFD", nome)
    s = "".join(c for c in s if not unicodedata.combining(c))
    s = re.sub(r"['`´\u2019\u2018]", "", s)
    s = s.lower()
    s = re.sub(r"[^a-z0-9 ]", " ", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s.replace(" ", "")

ARTIGOS = {"de", "da", "do", "das", "dos", "e"}

def sem_artigos(nome):
    s = unicodedata.normalize("NFD", nome)
    s = "".join(c for c in s if not unicodedata.combining(c))
    s = re.sub(r"['`´\u2019\u2018]", "", s).lower()
    s = re.sub(r"[^a-z0-9 ]", " ", s)
    palavras = [p for p in s.split() if p not in ARTIGOS]
    return "".join(palavras)

linhas = []
for m in dados:
    uf = m["microrregiao"]["mesorregiao"]["UF"]["sigla"] if m.get("microrregiao") else \
         m["regiao-imediata"]["regiao-intermediaria"]["UF"]["sigla"]
    linhas.append((str(m["id"]), m["nome"], uf, chave(m["nome"]), sem_artigos(m["nome"])))
linhas.sort(key=lambda x: x[0])
assert len(linhas) >= 5570, len(linhas)
with open(sys.argv[1], "w", encoding="utf-8") as f:
    f.write("cod_ibge\tmunicipio\tuf\tchave\tchave_sem_artigos\n")
    for l in linhas:
        f.write("\t".join(l) + "\n")
print(len(linhas), "municípios")
