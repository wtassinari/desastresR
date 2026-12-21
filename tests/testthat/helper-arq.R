# Caminhos para os arquivos de exemplo instalados em inst/extdata
# (funciona tanto no source tree quanto no pacote instalado/check).
arq_ext <- function(nome) system.file("extdata", nome, package = "desastresR", mustWork = TRUE)
