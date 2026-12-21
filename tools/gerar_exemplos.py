"""Gera os arquivos de exemplo que acompanham o pacote desastresR.

IMPORTANTE: os REGISTROS são FICTÍCIOS (ilustrativos), com nomes reais de
municípios e códigos IBGE reais, apenas para demonstrar e testar o pacote. O
portal do S2iD bloqueia conexões de fora do Brasil e não tem URL estável de
arquivo, por isso os exemplos não foram copiados do portal. Os NOMES de
colunas, a codificação (Latin-1), o separador (";"), o cabeçalho fora da
primeira linha e o rodapé "Total de ..." seguem o formato dos exports do S2iD.

Uso: python3 tools/gerar_exemplos.py <pasta_saida>
"""
import csv, os, sys, random
from openpyxl import Workbook

random.seed(20240501)
IBGE = {}
with open(os.path.join(os.path.dirname(__file__), "municipios_ibge.tsv"), encoding="utf-8") as f:
    for r in csv.DictReader(f, delimiter="\t"):
        IBGE[(r["municipio"], r["uf"])] = r["cod_ibge"]

def cod(nome, uf="RS"):
    return IBGE[(nome, uf)]

SAIDA = sys.argv[1]
BANNER = "ARQUIVO ILUSTRATIVO DO PACOTE desastresR - REGISTROS FICTICIOS - NAO SAO DADOS OFICIAIS DO S2iD"
COLS_DANOS = [
    "UF", "Município", "Registro", "Protocolo", "COBRADE", "Status", "População",
    "DH_Mortos", "DH_Feridos", "DH_Enfermos", "DH_Desabrigados", "DH_Desalojados",
    "DH_Desaparecidos", "DH_Outros Afetados",
    "DM_Unidades Habitacionais Danificadas", "DM_Unidades Habitacionais Destruídas",
    "DM_Unidades Habitacionais Valor",
    "DM_Instalações públicas de saúde Danificadas", "DM_Instalações públicas de saúde Destruídas",
    "DM_Instalações públicas de saúde Valor",
    "DM_Instalações públicas de ensino Danificadas", "DM_Instalações públicas de ensino Destruídas",
    "DM_Instalações públicas de ensino Valor",
    "DM_Instalações públicas de uso comunitário Danificadas", "DM_Instalações públicas de uso comunitário Destruídas",
    "DM_Instalações públicas de uso comunitário Valor",
    "DM_Obras de infraestrutura pública Danificadas", "DM_Obras de infraestrutura pública Destruídas",
    "DM_Obras de infraestrutura pública Valor",
    "DA_Poluição ou contaminação da água", "DA_Poluição ou contaminação do solo",
    "PEPL_Assistência médica, saúde pública e atendimento de emergências médicas (R$)",
    "PEPL_Abastecimento de água potável (R$)", "PEPL_Transportes locais, regionais e de longo curso (R$)",
    "PEPR_Agricultura (R$)", "PEPR_Comércio (R$)", "PEPR_Indústria (R$)", "PEPR_Serviços (R$)",
]

def brl(v):
    if v is None:
        return "-"
    s = f"{v:,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")
    return s

def nome_s2id(nome):
    """Variações de grafia de nome de município (como aparecem no S2iD)."""
    trocas = {"Sant'Ana do Livramento": "Sant`Ana do Livramento", "São Sebastião do Caí": "Sao Sebastiao do Cai",
              "Venâncio Aires": "Venancio Aires", "Encantado": "Encantado "}
    return trocas.get(nome, nome)

def registro(mun, uf, cob, cob_nome, data, status, dh, dm, pepl, pepr, ano_reg=None, proto_dt=None):
    dt = proto_dt or data.replace("-", "")
    y, m, d = data.split("-")
    reg = ano_reg or f"{d}/{m}/{y}"
    c = cod(mun, uf)
    populacao = random.randint(3000, 250000)
    dh = dh + [0] * (7 - len(dh))
    mortos, feridos, enfermos, desabrigados, desalojados, desaparecidos, outros = dh
    dm = (dm + [0, 0, None])[:3]
    return {
        "UF": uf, "Município": nome_s2id(mun), "Registro": f"{reg} 00:00:00",
        "Protocolo": f"{uf}-F-{c}-{cob}-{dt}", "COBRADE": f"{cob} - {cob_nome}", "Status": status,
        "População": str(populacao),
        "DH_Mortos": mortos, "DH_Feridos": feridos, "DH_Enfermos": enfermos, "DH_Desabrigados": desabrigados,
        "DH_Desalojados": desalojados, "DH_Desaparecidos": desaparecidos, "DH_Outros Afetados": outros,
        "DM_Unidades Habitacionais Danificadas": dm[0], "DM_Unidades Habitacionais Destruídas": dm[1],
        "DM_Unidades Habitacionais Valor": brl(dm[2]),
        "DM_Instalações públicas de saúde Danificadas": random.choice([0, 0, 1]),
        "DM_Instalações públicas de saúde Destruídas": random.choice([0, 0, 0, 1]),
        "DM_Instalações públicas de saúde Valor": brl(random.choice([None, 380715.00, 50000.00])),
        "DM_Instalações públicas de ensino Danificadas": random.choice([0, 0, 1, 2]),
        "DM_Instalações públicas de ensino Destruídas": random.choice([0, 0, 1]),
        "DM_Instalações públicas de ensino Valor": brl(random.choice([None, 700000.00])),
        "DM_Instalações públicas de uso comunitário Danificadas": random.choice([0, 0, 1]),
        "DM_Instalações públicas de uso comunitário Destruídas": random.choice([0, 0, 0, 2]),
        "DM_Instalações públicas de uso comunitário Valor": brl(random.choice([None, 800000.00])),
        "DM_Obras de infraestrutura pública Danificadas": random.choice([0, 1, 3]),
        "DM_Obras de infraestrutura pública Destruídas": random.choice([0, 2, 4]),
        "DM_Obras de infraestrutura pública Valor": brl(random.choice([None, 5000000.00, 875000.00])),
        "DA_Poluição ou contaminação da água": random.choice(["", "Até 5%", "5% a 10%"]),
        "DA_Poluição ou contaminação do solo": random.choice(["", "Até 5%", "10% a 20%"]),
        "PEPL_Assistência médica, saúde pública e atendimento de emergências médicas (R$)": brl(pepl),
        "PEPL_Abastecimento de água potável (R$)": brl(random.choice([None, 30000.00, 1000000.00])),
        "PEPL_Transportes locais, regionais e de longo curso (R$)": brl(random.choice([None, 52305.00, 318442.33])),
        "PEPR_Agricultura (R$)": brl(pepr), "PEPR_Comércio (R$)": brl(random.choice([None, 15000.00, 400000.00])),
        "PEPR_Indústria (R$)": brl(random.choice([None, 250000.00])), "PEPR_Serviços (R$)": brl(random.choice([None, 90000.00])),
    }

INUND = ("12100", "Inundações"); ENXUR = ("12200", "Enxurradas"); ALAG = ("12300", "Alagamentos")
CHUVAS = ("13214", "Tempestade Local/Convectiva - Chuvas Intensas")
VENDAVAL = ("13215", "Tempestade Local/Convectiva - Vendaval"); DESL = ("11321", "Deslizamentos")
BARR = ("24200", "Rompimento/colapso de barragens"); ESTIAGEM = ("14110", "Estiagem")
SECA = ("14120", "Seca"); CICLONE = ("13120", "Frentes Frias/Zonas de Convergência")

# ---- enchente de maio/2024 no RS (registros fictícios, nomes reais) ----
municipios_rs_2024 = [
    "Encantado", "Muçum", "Roca Sales", "Lajeado", "Estrela", "Eldorado do Sul", "Canoas",
    "São Sebastião do Caí", "Montenegro", "Arroio do Meio", "Venâncio Aires", "Rio Pardo",
    "Cachoeira do Sul", "Cruzeiro do Sul", "Bom Retiro do Sul", "Taquari", "Igrejinha",
    "Parobé", "Taquara", "Guaíba", "São Leopoldo", "Porto Alegre", "Pelotas", "Camaquã",
]
linhas = []
for i, mun in enumerate(municipios_rs_2024):
    tipo = [INUND, ENXUR, ALAG][i % 3]
    dia = 1 + (i % 20)
    data = f"2024-05-{dia:02d}"
    status = ["Reconhecido", "Reconhecido", "Registro", "Não reconhecido"][i % 4]
    dh = [random.choice([0, 0, 1, 2, 7]), random.choice([0, 3, 6, 250]), random.choice([0, 1, 55]),
          random.choice([0, 140, 504]), random.choice([3, 55, 400]), random.choice([0, 0, 18]),
          random.randint(500, 35000)]
    dm = [random.randint(0, 400), random.randint(0, 350), random.choice([None, 2657600.00, 51756700.00])]
    linhas.append(registro(mun, "RS", tipo[0], tipo[1], data, status, dh, dm,
                           random.choice([None, 50000.00, 744407.89]), random.choice([None, 2000000.00]),
                           ano_reg=f"{dia + 2:02d}/05/2024"))
# setembro de 2024 (deslizamento, vendaval, estiagem, rompimento de barragem)
linhas.append(registro("Encantado", "RS", DESL[0], DESL[1], "2024-09-18", "Registro", [1, 0, 0, 0, 30], [0, 0, None], None, None))
linhas.append(registro("Lajeado", "RS", VENDAVAL[0], VENDAVAL[1], "2024-09-19", "Registro", [0, 0, 0, 0, 0, 0, 300], [0, 0, None], None, 50000.00))
linhas.append(registro("Bagé", "RS", ESTIAGEM[0], ESTIAGEM[1], "2024-02-10", "Não reconhecido", [0, 0, 0, 0, 0, 0, 12000], [0, 0, None], None, 3000000.00))
linhas.append(registro("Roca Sales", "RS", BARR[0], BARR[1], "2024-09-17", "Reconhecido", [2, 0, 0, 20, 60], [30, 10, 1500000.00], 900000.00, None))
# Sant'Ana do Livramento (grafia "Sant`Ana", como no S2iD)
linhas.append(registro("Sant'Ana do Livramento", "RS", ESTIAGEM[0], ESTIAGEM[1], "2024-01-20", "Reconhecido", [0, 0, 0, 0, 0, 0, 8000], [0, 0, None], None, 4500000.00))
# protocolo com data inválida (20241350) -> data_evento vem da coluna Registro
r = registro("Porto Alegre", "RS", CHUVAS[0], CHUVAS[1], "2024-11-05", "Registro", [0, 2, 0, 0, 12, 0, 400], [3, 0, None], 12000.00, None,
             ano_reg="05/11/2024", proto_dt="20241350")
linhas.append(r)
# outros estados, 2024
linhas.append(registro("São Paulo", "SP", CHUVAS[0], CHUVAS[1], "2024-02-11", "Reconhecido", [1, 0, 0, 0, 50, 0, 2000], [10, 2, 900000.00], 300000.00, None))
linhas.append(registro("Campinas", "SP", ENXUR[0], ENXUR[1], "2024-01-25", "Registro", [0, 0, 0, 0, 30, 0, 800], [5, 0, None], None, None))
linhas.append(registro("Belo Horizonte", "MG", CHUVAS[0], CHUVAS[1], "2024-01-24", "Reconhecido", [0, 0, 0, 0, 25, 0, 500], [2, 1, 400000.00], None, None))
linhas.append(registro("Juiz de Fora", "MG", DESL[0], DESL[1], "2024-03-02", "Registro", [0, 1, 0, 5, 40, 0, 300], [0, 3, 250000.00], None, None))
linhas.append(registro("Petrolina", "PE", SECA[0], SECA[1], "2024-04-01", "Reconhecido", [0, 0, 0, 0, 0, 0, 25000], [0, 0, None], None, 9000000.00))
# anos anteriores (filtro por período)
linhas.append(registro("Muçum", "RS", VENDAVAL[0], VENDAVAL[1], "2023-09-04", "Reconhecido", [4, 30, 0, 400, 2500, 0, 8000], [300, 120, 98000000.00], 1200000.00, 20000000.00))
linhas.append(registro("Roca Sales", "RS", INUND[0], INUND[1], "2023-09-05", "Reconhecido", [2, 10, 0, 250, 1600, 1, 6000], [200, 80, 60000000.00], 800000.00, 12000000.00))
linhas.append(registro("Cruzeiro do Sul", "RS", INUND[0], INUND[1], "2023-11-17", "Registro", [0, 0, 0, 0, 90, 0, 1500], [40, 0, None], None, None))
linhas.append(registro("Lajeado", "RS", ESTIAGEM[0], ESTIAGEM[1], "2022-12-20", "Reconhecido", [0, 0, 0, 0, 0, 0, 9000], [0, 0, None], None, 2800000.00))

os.makedirs(SAIDA, exist_ok=True)

# ---- 1) Danos informados (CSV, Latin-1, ";") ----
def escrever_csv_s2id(caminho, cols, linhas_, rotulo_total):
    with open(caminho, "w", encoding="latin-1", newline="") as f:
        w = csv.writer(f, delimiter=";", quoting=csv.QUOTE_MINIMAL, lineterminator="\r\n")
        w.writerow(["S2iD - Sistema Integrado de Informações sobre Desastres (arquivo ilustrativo)"])
        w.writerow([BANNER])
        w.writerow([f"Relatório Gerencial - {rotulo_total}; Período: 01/01/2022 até 31/12/2024"])
        w.writerow([])
        w.writerow(cols)
        for l in linhas_:
            w.writerow([l.get(c, "") for c in cols])
        w.writerow([])
        n_mun = len({(l.get('UF'), (l.get('Protocolo') or l.get('Município'))[:30]) for l in linhas_})
        w.writerow([f"Total de municípios;{n_mun}"])
        w.writerow([f"Total de registros;{len(linhas_)}"])

escrever_csv_s2id(os.path.join(SAIDA, "s2id_danos_informados_exemplo.csv"), COLS_DANOS, linhas, "Danos informados")

# formato "antigo": nomes de coluna diferentes (testa o mapeamento por apelido)
cols_antigo = [c.replace("_", " ").replace("  ", " ") for c in COLS_DANOS]
cols_antigo[5] = "Status do processo"
cols_antigo[1] = "MUNICÍPIO"
linhas_antigo = []
for l in linhas:
    if l["Protocolo"][-8:-4] == "2024":
        m = {k.replace("_", " ").replace("  ", " "): v for k, v in l.items()}
        m["Status do processo"] = m.pop("Status")
        m["MUNICÍPIO"] = m.pop("Município")
        linhas_antigo.append(m)
escrever_csv_s2id(os.path.join(SAIDA, "s2id_danos_informados_exemplo_formato_antigo.csv"), cols_antigo, linhas_antigo, "Danos informados")

# ---- 2) Reconhecimentos realizados (XLSX) ----
cols_rec = ["Nº", "UF", "Código IBGE", "Desastre", "SE/ECP", "Rito", "Nº do Decreto", "Data do Decreto",
            "Nº da Portaria", "Data da Portaria", "Nº do D.O.U.", "Data do D.O.U.", "Processo"]
wb = Workbook(); ws = wb.active; ws.title = "Reconhecimentos"
ws.append(["Relatório Gerencial - Reconhecimentos realizados"])
ws.append([BANNER])
ws.append([])
ws.append(cols_rec)
recs = [
    ["RS", "Encantado", CHUVAS[0] + " - " + CHUVAS[1], "SE", "Sumário", "57646/2024", "30/05/2024", "1.234", "05/06/2024", "1", "06/06/2024", "2024.0001234"],
    ["RS", "Roca Sales", BARR[0] + " - " + BARR[1], "ECP", "Sumário", "57500/2024", "02/06/2024", "1.240", "12/06/2024", "2", "13/06/2024", "2024.0001250"],
    ["RS", "Muçum", VENDAVAL[0] + " - " + VENDAVAL[1], "ECP", "Sumário", "55100/2023", "06/09/2023", "900", "12/09/2023", "3", "13/09/2023", "2023.0009999"],
    ["SP", "São Paulo", CHUVAS[0] + " - " + CHUVAS[1], "SE", "Sumário", "64000/2024", "15/02/2024", "300", "20/02/2024", "4", "21/02/2024", "2024.0003000"],
]
for i, r_ in enumerate(recs, start=1):
    ws.append([i, r_[0], cod(r_[1], r_[0])] + r_[2:])
ws.append([]); ws.append(["Total de reconhecimentos realizados", len(recs)])
wb.save(os.path.join(SAIDA, "s2id_reconhecimentos_realizados_exemplo.xlsx"))

# ---- 3) Reconhecimentos vigentes (CSV) ----
cols_vig = ["UF", "Município", "COBRADE", "Situação", "Data de Ocorrência", "Data da Vigência"]
vig = [
    {"UF": "RS", "Município": "Bagé", "COBRADE": f"{ESTIAGEM[0]} - {ESTIAGEM[1]}", "Situação": "SE", "Data de Ocorrência": "10/02/2024", "Data da Vigência": "20/02/2024"},
    {"UF": "RS", "Município": "Sant'Ana do Livramento", "COBRADE": f"{ESTIAGEM[0]} - {ESTIAGEM[1]}", "Situação": "SE", "Data de Ocorrência": "20/01/2024", "Data da Vigência": "30/01/2024"},
    {"UF": "PE", "Município": "Petrolina", "COBRADE": f"{SECA[0]} - {SECA[1]}", "Situação": "SE", "Data de Ocorrência": "01/04/2024", "Data da Vigência": "15/04/2024"},
]
escrever_csv_s2id(os.path.join(SAIDA, "s2id_reconhecimentos_vigentes_exemplo.csv"), cols_vig, vig, "Reconhecimentos vigentes")

# ---- 4) Atlas Digital (CSV, UTF-8, ",") ----
cols_atlas = ["protocolo", "uf", "municipio", "cobrade", "ano", "mes", "obitos", "feridos", "enfermos", "desabrigados",
              "desalojados", "desaparecidos", "outros", "saude_dest", "saude_danif", "saude_valor", "ensino_dest",
              "ensino_danif", "ensino_valor", "outros_dest", "outros_danif", "outros_valor", "comuni_dest",
              "comuni_danif", "comuni_valor", "hab_dest", "habt_danif", "hab_valor", "infra_dest", "infra_danif",
              "infra_valor", "agricultura", "pecuaria", "industria", "servicos", "saude", "agua", "esgoto",
              "limpeza", "pragas", "energia", "telecom", "transportes", "combustiveis", "seguranca", "ensino"]
atlas = []
for l in linhas:
    if l["Status"] == "Registro":
        continue
    proto = l["Protocolo"]; cob = proto.split("-")[3]
    dh = [int(l[c] or 0) for c in ["DH_Mortos", "DH_Feridos", "DH_Enfermos", "DH_Desabrigados", "DH_Desalojados", "DH_Desaparecidos", "DH_Outros Afetados"]]
    def num(txt):
        txt = str(txt).replace(".", "").replace(",", ".")
        try:
            return float(txt)
        except ValueError:
            return ""
    row = {"protocolo": proto, "uf": l["UF"], "municipio": l["Município"].strip(), "cobrade": cob,
           "ano": proto[-8:-4] if proto[-8:].isdigit() else "", "mes": int(proto[-4:-2]) if proto[-8:].isdigit() else "",
           "obitos": dh[0], "feridos": dh[1], "enfermos": dh[2], "desabrigados": dh[3], "desalojados": dh[4],
           "desaparecidos": dh[5], "outros": dh[6],
           "saude_dest": l["DM_Instalações públicas de saúde Destruídas"], "saude_danif": l["DM_Instalações públicas de saúde Danificadas"],
           "saude_valor": num(l["DM_Instalações públicas de saúde Valor"]),
           "ensino_dest": l["DM_Instalações públicas de ensino Destruídas"], "ensino_danif": l["DM_Instalações públicas de ensino Danificadas"],
           "ensino_valor": num(l["DM_Instalações públicas de ensino Valor"]),
           "outros_dest": 0, "outros_danif": 0, "outros_valor": "",
           "comuni_dest": l["DM_Instalações públicas de uso comunitário Destruídas"], "comuni_danif": l["DM_Instalações públicas de uso comunitário Danificadas"],
           "comuni_valor": num(l["DM_Instalações públicas de uso comunitário Valor"]),
           "hab_dest": l["DM_Unidades Habitacionais Destruídas"], "habt_danif": l["DM_Unidades Habitacionais Danificadas"],
           "hab_valor": num(l["DM_Unidades Habitacionais Valor"]),
           "infra_dest": l["DM_Obras de infraestrutura pública Destruídas"], "infra_danif": l["DM_Obras de infraestrutura pública Danificadas"],
           "infra_valor": num(l["DM_Obras de infraestrutura pública Valor"]),
           "agricultura": num(l["PEPR_Agricultura (R$)"]), "pecuaria": "", "industria": num(l["PEPR_Indústria (R$)"]),
           "servicos": num(l["PEPR_Serviços (R$)"]), "saude": num(l["PEPL_Assistência médica, saúde pública e atendimento de emergências médicas (R$)"]),
           "agua": num(l["PEPL_Abastecimento de água potável (R$)"]), "esgoto": "", "limpeza": "", "pragas": "",
           "energia": "", "telecom": "", "transportes": num(l["PEPL_Transportes locais, regionais e de longo curso (R$)"]),
           "combustiveis": "", "seguranca": "", "ensino": ""}
    atlas.append(row)
with open(os.path.join(SAIDA, "atlas_exemplo.csv"), "w", encoding="utf-8", newline="") as f:
    f.write(f"# {BANNER}\n")
    w = csv.DictWriter(f, fieldnames=cols_atlas)
    w.writeheader()
    w.writerows(atlas)

print("linhas danos:", len(linhas), "| linhas atlas:", len(atlas))
