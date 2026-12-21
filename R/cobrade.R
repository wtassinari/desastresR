# COBRADE classification --------------------------------------------------
#
# COBRADE classification (Brazilian Classification and Codification of Disasters), under
# Normative Instruction No. 1/2012 (Sedec/MI). S2iD uses 5-digit codes,
# formed from the digits of the official 6-position code (group, subgroup,
# type, subtype): 1.2.2.0.0 (Flash floods) appears as "12200".

cobrade_env <- new.env(parent = emptyenv())

# Internal table containing the 65 typologies listed in S2iD filters.
tabela_cobrade <- function() {
  if (!is.null(cobrade_env$tab)) return(cobrade_env$tab)
  x <- c(
    # cod, category, group, subgroup, type, subtype, official, S2iD label, keywords
    "11110|Natural|Geol\u00f3gico|Terremoto|Tremor de terra|-|1.1.1.1.0|Tremor de terra|terremoto;sismo;abalo sismico",
    "11120|Natural|Geol\u00f3gico|Terremoto|Tsunami|-|1.1.1.2.0|Tsunami|tsunami;onda do mar",
    "11200|Natural|Geol\u00f3gico|Emana\u00e7\u00e3o vulc\u00e2nica|-|-|1.1.2.0.0|Emana\u00e7\u00e3o vulc\u00e2nica|vulcao;vulcanico",
    "11311|Natural|Geol\u00f3gico|Movimento de massa|Quedas, Tombamentos e rolamentos|Blocos|1.1.3.1.1|Quedas, Tombamentos e rolamentos - Blocos|queda de rocha;desabamento de rocha",
    "11312|Natural|Geol\u00f3gico|Movimento de massa|Quedas, Tombamentos e rolamentos|Lascas|1.1.3.1.2|Quedas, Tombamentos e rolamentos - Lascas|queda de rocha;desabamento de rocha",
    "11313|Natural|Geol\u00f3gico|Movimento de massa|Quedas, Tombamentos e rolamentos|Matac\u00f5es|1.1.3.1.3|Quedas, Tombamentos e rolamentos - Matac\u00f5es|queda de rocha;desabamento de rocha",
    "11314|Natural|Geol\u00f3gico|Movimento de massa|Quedas, Tombamentos e rolamentos|Lajes|1.1.3.1.4|Quedas, Tombamentos e rolamentos - Lajes|queda de rocha;desabamento de rocha",
    "11321|Natural|Geol\u00f3gico|Movimento de massa|Deslizamentos|Deslizamentos de solo e/ou rocha|1.1.3.2.1|Deslizamentos|deslizamento;escorregamento;desmoronamento",
    "11331|Natural|Geol\u00f3gico|Movimento de massa|Corridas de massa|Solo/Lama|1.1.3.3.1|Corridas de Massa - Solo/Lama|corrida de massa;lama;lama;avalanche de lama",
    "11332|Natural|Geol\u00f3gico|Movimento de massa|Corridas de massa|Rocha/Detrito|1.1.3.3.2|Corridas de Massa - Rocha/detrito|corrida de massa;deslizamento de detritos",
    "11340|Natural|Geol\u00f3gico|Movimento de massa|Subsid\u00eancias e colapsos|-|1.1.3.4.0|Subsid\u00eancias e colapsos|subsidencia;afundamento;vo\u00e7oroca;caverna",
    "11410|Natural|Geol\u00f3gico|Eros\u00e3o|Eros\u00e3o Costeira/Marinha|-|1.1.4.1.0|Eros\u00e3o Costeira/Marinha|erosao costeira;erosao marinha",
    "11420|Natural|Geol\u00f3gico|Eros\u00e3o|Eros\u00e3o de Margem Fluvial|-|1.1.4.2.0|Eros\u00e3o de Margem Fluvial|erosao de margem;solapamento",
    "11431|Natural|Geol\u00f3gico|Eros\u00e3o|Eros\u00e3o Continental|Laminar|1.1.4.3.1|Eros\u00e3o Continental - Laminar|erosao laminar",
    "11432|Natural|Geol\u00f3gico|Eros\u00e3o|Eros\u00e3o Continental|Ravinas|1.1.4.3.2|Eros\u00e3o Continental - Ravinas|erosao;ravina",
    "11433|Natural|Geol\u00f3gico|Eros\u00e3o|Eros\u00e3o Continental|Bo\u00e7orocas|1.1.4.3.3|Eros\u00e3o Continental - Bo\u00e7orocas|vocoroca;bocoroca;erosao",
    "12100|Natural|Hidrol\u00f3gico|Inunda\u00e7\u00e3o|Inunda\u00e7\u00e3o|-|1.2.1.0.0|Inunda\u00e7\u00f5es|inundacao;enchente;alagamento;cheia;cheia do rio;agua",
    "12200|Natural|Hidrol\u00f3gico|Inunda\u00e7\u00e3o|Enxurrada|-|1.2.2.0.0|Enxurradas|enxurrada;enchente;agua",
    "12300|Natural|Hidrol\u00f3gico|Inunda\u00e7\u00e3o|Alagamento|-|1.2.3.0.0|Alagamentos|alagamento;enchente;agua",
    "13111|Natural|Meteorol\u00f3gico|Sistemas de grande escala|Ciclones|Ventos Costeiros (Mobilidade de Dunas)|1.3.1.1.1|Ciclones - Ventos Costeiros (Mobilidade de Dunas)|ciclone;vento;dunas",
    "13112|Natural|Meteorol\u00f3gico|Sistemas de grande escala|Ciclones|Mar\u00e9s de Tempestade (Ressacas)|1.3.1.1.2|Ciclones - Mar\u00e9s de Tempestade (Ressacas)|ciclone;ressaca;mare",
    "13120|Natural|Meteorol\u00f3gico|Sistemas de grande escala|Frentes Frias/Zonas de Converg\u00eancia|-|1.3.1.2.0|Frentes Frias/Zonas de Converg\u00eancia|frente fria;frente estacionaria;zcas",
    "13211|Natural|Meteorol\u00f3gico|Tempestade|Tempestade local/convectiva|Tornados|1.3.2.1.1|Tempestade Local/Convectiva - Tornados|tornado;redemoinho;vendaval",
    "13212|Natural|Meteorol\u00f3gico|Tempestade|Tempestade local/convectiva|Tempestade de Raios|1.3.2.1.2|Tempestade Local/Convectiva - Tempestade de Raios|raios;raio;descarga atmosferica;trovoada",
    "13213|Natural|Meteorol\u00f3gico|Tempestade|Tempestade local/convectiva|Granizo|1.3.2.1.3|Tempestade Local/Convectiva - Granizo|granizo;chuva de pedra;pedra",
    "13214|Natural|Meteorol\u00f3gico|Tempestade|Tempestade local/convectiva|Chuvas Intensas|1.3.2.1.4|Tempestade Local/Convectiva - Chuvas Intensas|chuva;chuva intensa;temporal;temporal",
    "13215|Natural|Meteorol\u00f3gico|Tempestade|Tempestade local/convectiva|Vendaval|1.3.2.1.5|Tempestade Local/Convectiva - Vendaval|vendaval;vento forte;temporal",
    "13310|Natural|Meteorol\u00f3gico|Temperaturas extremas|Onda de Calor|-|1.3.3.1.0|Onda de Calor|calor;onda de calor;temperatura",
    "13321|Natural|Meteorol\u00f3gico|Temperaturas extremas|Onda de Frio|Friagem|1.3.3.2.1|Onda de Frio - Friagem|frio;friagem;temperatura",
    "13322|Natural|Meteorol\u00f3gico|Temperaturas extremas|Onda de Frio|Geadas|1.3.3.2.2|Onda de Frio - Geadas|geada;frio;temperatura",
    "14110|Natural|Climatol\u00f3gico|Seca|Estiagem|-|1.4.1.1.0|Estiagem|estiagem;seca;falta de chuva;chuvas abaixo",
    "14120|Natural|Climatol\u00f3gico|Seca|Seca|-|1.4.1.2.0|Seca|seca;estiagem;falta de chuva",
    "14131|Natural|Climatol\u00f3gico|Seca|Inc\u00eandio Florestal|Inc\u00eandios em Parques, APA e APP|1.4.1.3.1|Inc\u00eandio Florestal - Inc\u00eandios em Parques, \u00c1reas de Prote\u00e7\u00e3o Ambiental e \u00c1reas de Preserva\u00e7\u00e3o Permanente Nacionais, Estaduais ou Municipais|incendio florestal;fogo;queimada",
    "14132|Natural|Climatol\u00f3gico|Seca|Inc\u00eandio Florestal|Inc\u00eandios em \u00e1reas n\u00e3o protegidas|1.4.1.3.2|Inc\u00eandio Florestal - Inc\u00eandios em \u00e1reas n\u00e3o protegidas, com reflexos na qualidade do ar|incendio florestal;fogo;queimada",
    "14140|Natural|Climatol\u00f3gico|Seca|Baixa Umidade do Ar|-|1.4.1.4.0|Baixa Umidade do Ar|baixa umidade;umidade;tempo seco",
    "15110|Natural|Biol\u00f3gico|Epidemias|Doen\u00e7as infecciosas virais|-|1.5.1.1.0|Doen\u00e7as infecciosas virais|doenca;epidemia;virose;dengue",
    "15120|Natural|Biol\u00f3gico|Epidemias|Doen\u00e7as infecciosas bacterianas|-|1.5.1.2.0|Doen\u00e7as infecciosas bacterianas|doenca;epidemia;bacteriana",
    "15130|Natural|Biol\u00f3gico|Epidemias|Doen\u00e7as infecciosas paras\u00edticas|-|1.5.1.3.0|Doen\u00e7as infecciosas paras\u00edticas|doenca;epidemia;parasita",
    "15140|Natural|Biol\u00f3gico|Epidemias|Doen\u00e7as infecciosas f\u00fangicas|-|1.5.1.4.0|Doen\u00e7as infecciosas f\u00fangicas|doenca;epidemia;fungo",
    "15210|Natural|Biol\u00f3gico|Infesta\u00e7\u00f5es de pragas|Infesta\u00e7\u00f5es de animais|-|1.5.2.1.0|Infesta\u00e7\u00f5es de animais|infestacao;pragas;animais;gafanhotos",
    "15221|Natural|Biol\u00f3gico|Infesta\u00e7\u00f5es de pragas|Infesta\u00e7\u00f5es de algas|Mar\u00e9s vermelhas|1.5.2.2.1|Infesta\u00e7\u00f5es de algas - Mar\u00e9s vermelhas|algas;mare vermelha",
    "15222|Natural|Biol\u00f3gico|Infesta\u00e7\u00f5es de pragas|Infesta\u00e7\u00f5es de algas|Ciano bact\u00e9rias em reservat\u00f3rios|1.5.2.2.2|Infesta\u00e7\u00f5es de algas - Ciano bact\u00e9rias em reservat\u00f3rios|algas;cianobacteria",
    "15230|Natural|Biol\u00f3gico|Infesta\u00e7\u00f5es de pragas|Outras infesta\u00e7\u00f5es|-|1.5.2.3.0|Outras Infesta\u00e7\u00f5es|infestacao;pragas",
    "21110|Tecnol\u00f3gico|Subst\u00e2ncias radioativas|Desastres siderais com riscos radioativos|Queda de sat\u00e9lite|-|2.1.1.1.0|Queda de sat\u00e9lite (radionucl\u00eddeos)|satelite;radioativo",
    "21210|Tecnol\u00f3gico|Subst\u00e2ncias radioativas|Subst\u00e2ncias e equipamentos radioativos de uso em pesquisas, ind\u00fastrias e usinas|Fontes radioativas em processos de produ\u00e7\u00e3o|-|2.1.2.1.0|Fontes radioativas em processos de produ\u00e7\u00e3o|radioativo;fonte",
    "21310|Tecnol\u00f3gico|Subst\u00e2ncias radioativas|Intensa polui\u00e7\u00e3o ambiental por res\u00edduos radioativos|Outras fontes de libera\u00e7\u00e3o de radionucl\u00eddeos|-|2.1.3.1.0|Outras fontes de libera\u00e7\u00e3o de radionucl\u00eddeos para o meio ambiente|radioativo;radionuclideo",
    "22110|Tecnol\u00f3gico|Produtos perigosos|Plantas e distritos industriais, parques e armazenamentos|Libera\u00e7\u00e3o de produtos qu\u00edmicos para a atmosfera por explos\u00e3o ou inc\u00eandio|-|2.2.1.1.0|Libera\u00e7\u00e3o de produtos qu\u00edmicos para a atmosfera causada por explos\u00e3o ou inc\u00eandio|produto quimico;explosao;vazamento",
    "22210|Tecnol\u00f3gico|Produtos perigosos|Contamina\u00e7\u00e3o da \u00e1gua|Libera\u00e7\u00e3o de produtos qu\u00edmicos nos sistemas de \u00e1gua pot\u00e1vel|-|2.2.2.1.0|Libera\u00e7\u00e3o de produtos qu\u00edmicos nos sistemas de \u00e1gua pot\u00e1vel|produto quimico;vazamento;agua",
    "22220|Tecnol\u00f3gico|Produtos perigosos|Contamina\u00e7\u00e3o da \u00e1gua|Derramamento de produtos qu\u00edmicos em ambiente lacustre, fluvial e marinho|-|2.2.2.2.0|Derramamento de produtos qu\u00edmicos em ambiente lacustre, fl\u00favio e marinho|derramamento;oleo;petroleo;produto quimico",
    "22310|Tecnol\u00f3gico|Produtos perigosos|Conflitos b\u00e9licos|Libera\u00e7\u00e3o de produtos qu\u00edmicos e contamina\u00e7\u00e3o como consequ\u00eancia de a\u00e7\u00f5es militares|-|2.2.3.1.0|Libera\u00e7\u00e3o produtos qu\u00edmicos e contamina\u00e7\u00e3o como conseq\u00fc\u00eancia de a\u00e7\u00f5es militares.|produto quimico;militar;guerra",
    "22410|Tecnol\u00f3gico|Produtos perigosos|Transporte de produtos perigosos|Transporte rodovi\u00e1rio|-|2.2.4.1.0|Transporte de produtos perigosos rodovi\u00e1rio|transporte;produto perigoso;rodovia",
    "22420|Tecnol\u00f3gico|Produtos perigosos|Transporte de produtos perigosos|Transporte ferrovi\u00e1rio|-|2.2.4.2.0|Transporte de produtos perogosos ferrovi\u00e1rio|transporte;produto perigoso;trem",
    "22430|Tecnol\u00f3gico|Produtos perigosos|Transporte de produtos perigosos|Transporte a\u00e9reo|-|2.2.4.3.0|Transporte de produtos perigosos a\u00e9reo|transporte;produto perigoso;aviao",
    "22440|Tecnol\u00f3gico|Produtos perigosos|Transporte de produtos perigosos|Transporte dutovi\u00e1rio|-|2.2.4.4.0|Transporte de produtos perigosos dutovi\u00e1rio|transporte;produto perigoso;duto",
    "22450|Tecnol\u00f3gico|Produtos perigosos|Transporte de produtos perigosos|Transporte mar\u00edtimo|-|2.2.4.5.0|Transporte de produtos perigosos mar\u00edtimo|transporte;produto perigoso;navio",
    "22460|Tecnol\u00f3gico|Produtos perigosos|Transporte de produtos perigosos|Transporte aquavi\u00e1rio|-|2.2.4.6.0|Transporte de produtos perigosos aquavi\u00e1rio|transporte;produto perigoso;barco",
    "23110|Tecnol\u00f3gico|Inc\u00eandios urbanos|Inc\u00eandios urbanos|Inc\u00eandios em plantas e distritos industriais, parques e dep\u00f3sitos|-|2.3.1.1.0|Inc\u00eandios em plantas e distritos industriais, parques e dep\u00f3sitos|incendio;fogo;industrial",
    "23120|Tecnol\u00f3gico|Inc\u00eandios urbanos|Inc\u00eandios urbanos|Inc\u00eandios em aglomerados residenciais|-|2.3.1.2.0|Inc\u00eandios em aglomerados residenciais|incendio;fogo;casa;residencial",
    "24100|Tecnol\u00f3gico|Obras civis|Colapso de edifica\u00e7\u00f5es|-|-|2.4.1.0.0|Colapso de edifica\u00e7\u00f5es|desabamento;colapso;predio",
    "24200|Tecnol\u00f3gico|Obras civis|Rompimento/colapso de barragens|-|-|2.4.2.0.0|Rompimento/colapso de barragens|barragem;rompimento;colapso",
    "25100|Tecnol\u00f3gico|Transporte de passageiros e cargas n\u00e3o perigosas|Transporte rodovi\u00e1rio|-|-|2.5.1.0.0|Transporte passageiros e cargas n\u00e3o perigosas rodovi\u00e1rio|acidente;rodovia;onibus",
    "25200|Tecnol\u00f3gico|Transporte de passageiros e cargas n\u00e3o perigosas|Transporte ferrovi\u00e1rio|-|-|2.5.2.0.0|Transporte passageiros e cargas n\u00e3o perigosas ferrovi\u00e1rio|acidente;trem",
    "25300|Tecnol\u00f3gico|Transporte de passageiros e cargas n\u00e3o perigosas|Transporte a\u00e9reo|-|-|2.5.3.0.0|Transporte passageiros e cargas n\u00e3o perigosas a\u00e9reo|acidente;aviao",
    "25400|Tecnol\u00f3gico|Transporte de passageiros e cargas n\u00e3o perigosas|Transporte mar\u00edtimo|-|-|2.5.4.0.0|Transporte de passageiros e cargas n\u00e3o perigosas mar\u00edtimo|acidente;navio",
    "25500|Tecnol\u00f3gico|Transporte de passageiros e cargas n\u00e3o perigosas|Transporte aquavi\u00e1rio|-|-|2.5.5.0.0|Transporte passageiros e cargas n\u00e3o perigosas aquavi\u00e1rio|acidente;barco"
  )
  partes <- strsplit(x, "|", fixed = TRUE)
  tab <- data.frame(
    cod_cobrade = vapply(partes, `[`, "", 1),
    categoria = vapply(partes, `[`, "", 2),
    grupo = vapply(partes, `[`, "", 3),
    subgrupo = vapply(partes, `[`, "", 4),
    tipo = vapply(partes, `[`, "", 5),
    subtipo = vapply(partes, `[`, "", 6),
    cod_cobrade_oficial = vapply(partes, `[`, "", 7),
    tipo_desastre = vapply(partes, `[`, "", 8),
    palavras_chave = vapply(partes, `[`, "", 9),
    stringsAsFactors = FALSE
  )
  tab$tipo[tab$tipo == "-"] <- NA_character_
  tab$subtipo[tab$subtipo == "-"] <- NA_character_
  tab$palavras_chave <- strsplit(tab$palavras_chave, ";", fixed = TRUE)
  # hierarchical level used in the filter: "1", "12", "122", "12200"
  cobrade_env$tab <- tab
  tab
}

#' List disaster types (COBRADE classification)
#'
#' Returns the COBRADE classification (Brazilian Classification and Codification
#' of Disasters, IN No. 1/2012 by Sedec) with the full hierarchy, for use in
#' the `tipo` filter of [baixar_desastres()]. The list contains the 65 typologies
#' shown in S2iD reports.
#'
#' @param categoria `NULL` for all categories, or "Natural" / "Tecnológico".
#' @param grupo `NULL` for all groups, or the group name (e.g., "Hidrológico").
#'   The comparison ignores accents and case.
#' @return A `tibble` with the columns `cod_cobrade` (5 digits, as in
#'   S2iD), `tipo_desastre` (name used in the filter), `categoria`, `grupo`,
#'   `subgrupo`, `tipo`, `subtipo`, `cod_cobrade_oficial` (6 positions), and
#'   `palavras_chave` (list of terms accepted in the filter, e.g., "enchente").
#' @export
#' @examples
#' listar_tipos_desastre()
#' listar_tipos_desastre(grupo = "Hidrológico")
#' listar_tipos_desastre(categoria = "Tecnológico")$tipo_desastre
listar_tipos_desastre <- function(categoria = NULL, grupo = NULL) {
  tab <- tabela_cobrade()
  if (!is.null(categoria)) {
    k <- chave_texto(categoria)
    ok <- chave_texto(tab$categoria) %in% k
    if (!any(ok)) {
      erro("desastresR_arg", sprintf("Categoria \"%s\" n\u00e3o existe. Use \"Natural\" ou \"Tecnol\u00f3gico\".",
                                     paste(categoria, collapse = ", ")))
    }
    tab <- tab[ok, , drop = FALSE]
  }
  if (!is.null(grupo)) {
    k <- chave_texto(grupo)
    ok <- chave_texto(tab$grupo) %in% k | chave_texto(tab$categoria) %in% k
    if (!any(ok)) {
      erro("desastresR_arg", sprintf("Grupo \"%s\" n\u00e3o existe. Grupos: %s.",
                                     paste(grupo, collapse = ", "),
                                     paste(unique(tab$grupo), collapse = ", ")))
    }
    tab <- tab[ok, , drop = FALSE]
  }
  rownames(tab) <- NULL
  tibble::as_tibble(tab)
}

# Converts a free-format COBRADE code to a 5-digit prefix.
# Accepts "1.2.2.0.0", "12200", "12", "1.2", 12200 (number).
cobrade_prefixo <- function(x) {
  x <- trimws(as.character(x))
  # "1.2.2.0.0" -> "12200"; "1.2" -> "12"; "12200" -> "12200"
  out <- gsub("[.]", "", x)
  out
}

# Resolves the `tipo` filter (name, code, group, subgroup, keyword)
# to a vector of COBRADE code prefixes.
resolver_tipos <- function(tipo) {
  if (is.null(tipo)) return(NULL)
  tipo <- unique(as.character(tipo))
  tab <- tabela_cobrade()
  prefixos <- character(0)
  for (v in tipo) {
    v_t <- trimws(v)
    # numeric code or code with periods
    if (grepl("^[0-9.]+$", v_t)) {
      pre <- cobrade_prefixo(v_t)
      if (!grepl("^[0-9]+$", pre) || nchar(pre) > 5) {
        erro("desastresR_tipo_invalido", sprintf("C\u00f3digo COBRADE inv\u00e1lido: \"%s\".", v))
      }
      ok <- startsWith(tab$cod_cobrade, pre)
      if (!any(ok)) {
        erro("desastresR_tipo_invalido", sprintf(
          "Nenhum tipo COBRADE come\u00e7a com \"%s\". Use listar_tipos_desastre() para ver os c\u00f3digos.",
          v_t))
      }
      prefixos <- c(prefixos, unique(tab$cod_cobrade[ok]))
      next
    }
    k <- chave_texto(v_t)
    # 1) exact type name (tipo_desastre), then hierarchy and group.
    # %in% avoids NA when the field is NA (e.g., subtype)
    exato <- tab[chave_texto(tab$tipo_desastre) %in% k, , drop = FALSE]
    if (nrow(exato) == 0) {
      campos <- c("tipo", "subgrupo", "grupo", "categoria")
      exato <- tab[Reduce(`|`, lapply(campos, function(cc) chave_texto(tab[[cc]]) %in% k)), , drop = FALSE]
    }
    if (nrow(exato) > 0) {
      prefixos <- c(prefixos, unique(exato$cod_cobrade))
      next
    }
    # 2) keyword
    kw <- tab[vapply(tab$palavras_chave, function(w) k %in% chave_texto(w), logical(1)), , drop = FALSE]
    if (nrow(kw) > 0) {
      prefixos <- c(prefixos, unique(kw$cod_cobrade))
      next
    }
    # 3) name fragment ("enxurrada", "granizo", "barragem")
    parcial <- grepl(k, chave_texto(paste(tab$tipo_desastre, tab$tipo, tab$subtipo)), fixed = TRUE)
    if (any(parcial)) {
      prefixos <- c(prefixos, unique(tab$cod_cobrade[parcial]))
      next
    }
    erro("desastresR_tipo_invalido", sprintf(
      "Tipo de desastre n\u00e3o reconhecido: \"%s\". Use um nome (\"Enxurradas\"), um c\u00f3digo COBRADE (\"12200\", \"1.2.2.0.0\", \"12\") ou uma palavra-chave (\"enchente\"). Veja listar_tipos_desastre().",
      v_t))
  }
  unique(prefixos)
}

# Associates COBRADE text from a file ("24200 - Rompimento /colapso
# de barragens", "1.2.1.0.0 - Inundações") with the table's code and name.
padronizar_cobrade <- function(x) {
  tab <- tabela_cobrade()
  x <- as.character(x)
  cod <- rep(NA_character_, length(x))
  # 1) first numeric block in the text
  cod_txt <- rep(NA_character_, length(x))
  pos <- regexpr("[0-9][0-9.]*", x)
  ok <- !is.na(pos) & pos > 0
  if (any(ok)) {
    # remove trailing stray period ("12100. - Inundações")
    cod_txt[ok] <- sub("[.]+$", "", regmatches(x[ok], regexpr("[0-9][0-9.]*", x[ok])))
  }
  for (i in seq_along(x)) {
    if (is.na(cod_txt[i])) next
    pre <- cobrade_prefixo(cod_txt[i])
    j <- which(tab$cod_cobrade == pre)
    if (length(j) == 0 && grepl("\\.", cod_txt[i])) {
      j <- which(tab$cod_cobrade_oficial == cod_txt[i])
    }
    if (length(j)) cod[i] <- tab$cod_cobrade[j[1]]
  }
  # 2) no code: try the name after the dash
  sem <- is.na(cod) & !is.na(x)
  if (any(sem)) {
    nome <- sub("^\\s*[0-9.]+\\s*-\\s*", "", x[sem])
    k <- chave_texto(nome)
    kt <- chave_texto(tab$tipo_desastre)
    for (i in seq_along(k)) {
      j <- which(kt == k[i])
      if (!length(j)) j <- which(grepl(k[i], kt, fixed = TRUE))
      if (length(j) == 1) cod[which(sem)[i]] <- tab$cod_cobrade[j]
    }
  }
  i <- match(cod, tab$cod_cobrade)
  data.frame(
    cod_cobrade = cod,
    tipo_desastre = tab$tipo_desastre[i],
    categoria = tab$categoria[i],
    grupo = tab$grupo[i],
    subgrupo = tab$subgrupo[i],
    stringsAsFactors = FALSE
  )
}

# Resolves the taxonomy filters (category, group, subgroup) to the set
# of COBRADE codes in the table. Accepts an exact name ("Hidrológico") or fragment
# ("hidro", "movimento de massa"). Returns NULL if `valores` is NULL/empty.
resolver_taxonomia <- function(valores, coluna, rotulo = coluna) {
  if (is.null(valores)) return(NULL)
  vals <- unique(trimws(as.character(valores)))
  vals <- vals[!is.na(vals) & nzchar(vals)]
  if (!length(vals)) return(NULL)
  tab <- tabela_cobrade()
  k <- chave_texto(vals)
  col <- chave_texto(tab[[coluna]])
  ok <- col %in% k
  # fragment: each value not found is searched for as part of the name
  for (ki in k[!(k %in% col)]) {
    ok <- ok | grepl(ki, col, fixed = TRUE)
  }
  if (!any(ok)) {
    erro("desastresR_filtro", sprintf(
      "Nenhum %s da classifica\u00e7\u00e3o COBRADE corresponde a \"%s\". Valores aceitos: %s. Veja listar_tipos_desastre().",
      rotulo, paste(vals, collapse = ", "), paste(unique(tab[[coluna]]), collapse = ", ")))
  }
  unique(tab$cod_cobrade[ok])
}

# Intersection of COBRADE prefix sets: two prefixes are compatible
# if one starts with the other ("12" and "12100" -> "12100"). Returns NULL if
# there is no set; an error if the combination leaves nothing.
reduzir_prefixos <- function(conjuntos) {
  conjuntos <- Filter(Negate(is.null), conjuntos)
  if (!length(conjuntos)) return(NULL)
  Reduce(function(a, b) {
    out <- unique(unlist(lapply(a, function(x) b[startsWith(b, x) | startsWith(x, b)])))
    if (!length(out)) {
      erro("desastresR_filtro", paste(
        "A combina\u00e7\u00e3o dos filtros de tipo/grupo/subgrupo/c\u00f3digo COBRADE n\u00e3o deixa nenhum tipo.",
        "Pe\u00e7a filtros compat\u00edveis (ex.: grupo = \"Hidrol\u00f3gico\" e tipo = \"Inunda\u00e7\u00f5es\")."))
    }
    out
  }, conjuntos)
}

#' List disaster types (alternative name)
#'
#' Plural version of [listar_tipos_desastre()]. Without arguments, returns
#' the complete COBRADE classification (65 typologies). With `df` (a `data.frame`
#' of records, such as returned by [baixar_desastres()] or a raw S2iD
#' database), returns the types that actually appear in it, with the COBRADE
#' code extracted from the type column.
#'
#' @param df Optional `data.frame` with records (the type is read from the first
#'   type/COBRADE column found). `NULL` (default) returns the COBRADE
#'   table.
#' @param grupo,categoria COBRADE table filters when `df` is `NULL`
#'   (e.g., "Hidrológico", "Natural"). Ignored when `df` is supplied.
#' @return A `tibble`. With `df`: the columns `coluna`, `cod_cobrade`,
#'   `cod_cobrade_pontuado`, `tipo_desastre`, and `n` (number of records).
#'   Without `df`: the columns from [listar_tipos_desastre()].
#' @export
#' @examples
#' listar_tipos_desastres(grupo = "Hidrológico")
#' arq <- system.file("extdata", "s2id_danos_informados_exemplo.csv", package = "desastresR")
#' d <- ler_s2id(arq)
#' listar_tipos_desastres(d)
listar_tipos_desastres <- function(df = NULL, grupo = NULL, categoria = NULL) {
  if (is.null(df)) {
    return(listar_tipos_desastre(categoria = categoria, grupo = grupo))
  }
  if (!is.data.frame(df)) {
    erro("desastresR_arg", "`df` precisa ser um data.frame (ou NULL para a tabela COBRADE).")
  }
  tab <- tabela_cobrade()
  cols_tipo <- grep("cobrade|tipo.*desastre|^tipo$|desastre",
                    names(df), ignore.case = TRUE, value = TRUE)
  if (!length(cols_tipo)) {
    erro("desastresR_filtro", paste(
      "N\u00e3o encontrei coluna de tipo/COBRADE em `df`. Colunas:", paste(names(df), collapse = ", ")))
  }
  vals <- unique(stats::na.omit(trimws(as.character(df[[cols_tipo[1]]]))))
  vals <- vals[nzchar(vals)]
  cod <- padronizar_cobrade(vals)
  out <- tibble::tibble(
    coluna = cols_tipo[1],
    cod_cobrade = cod$cod_cobrade,
    cod_cobrade_pontuado = {
      i <- match(cod$cod_cobrade, tab$cod_cobrade)
      tab$cod_cobrade_oficial[i]
    },
    tipo_desastre = cod$tipo_desastre,
    n = vapply(vals, function(v) sum(df[[cols_tipo[1]]] %in% v, na.rm = TRUE), 0L)
  )
  out[order(out$tipo_desastre), , drop = FALSE]
}
