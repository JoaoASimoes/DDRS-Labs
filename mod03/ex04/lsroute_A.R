###############################################################################
# DDRS - Lab 3 - Exercicio 4a
# Solucao A: cada fluxo e encaminhado pelo caminho de menor comprimento
# quilometrico (shortest path com custo = comprimento da ligacao em km).
# Calcula a carga maxima das ligacoes e o atraso medio dos pacotes
# (aproximacao de Kleinrock: cada ligacao e uma fila M/M/1 independente).
###############################################################################

setwd("/home/simoes/Tecas/UCs/DDRS/Labs/DDRS-Labs/mod03/ex04")

source("lsroute_aux.R")   # define R (topologia), L (comprimentos em km), Tr (trafego em Mb/s)
source("shortestpath.R")  # define ShortestPath(Costs, origem, destino)

numNodes = nrow(R)        # Numero total de nos
numLinks = sum(R)         # Numero total de ligacoes (unidirecionais)

PktSize = 8e3             # Tamanho medio dos pacotes em bits (1000 bytes)
Mu = 1e9 / PktSize        # Taxa de servico de cada ligacao em pacotes/s (1 Gb/s)
c  = 3e8                  # Velocidade de propagacao (m/s)

TotalRate = sum(Tr) * 1e6 / PktSize   # Taxa total de pacotes oferecida a rede (gamma), em pacotes/s

# Matriz de custos para o ShortestPath: custo = comprimento (km); Inf onde nao ha ligacao
Costs = L
Costs[R == 0] = Inf

Routes = list()                               # Caminho escolhido para cada fluxo (par origem-destino)
Flows  = matrix(0, nrow = 0, ncol = 2)        # Origem e destino de cada fluxo (mesma ordem de Routes)
Rates  = matrix(0, nrow = numNodes, ncol = numNodes)  # Taxa total (pacotes/s) em cada ligacao

# Encaminha cada fluxo pelo caminho mais curto e acumula a sua taxa nas ligacoes do caminho
numRoute = 1
for (i in 1:numNodes) {
  for (j in 1:numNodes) {
    if (i != j) {
      thisRouteCost = ShortestPath(Costs, i, j)              # caminho + custo (ultimo elemento)
      thisRoute = thisRouteCost[-length(thisRouteCost)]      # so o caminho (lista de nos)
      Routes[[numRoute]] = thisRoute
      Flows = rbind(Flows, c(i, j))
      lenRoute = length(thisRoute)
      for (k in 1:(lenRoute - 1)) {                          # percorre as ligacoes do caminho
        o = thisRoute[k]                                     # no de origem da ligacao
        d = thisRoute[k + 1]                                 # no de destino da ligacao
        Rates[o, d] = Rates[o, d] + Tr[i, j] * 1e6 / PktSize
      }
      numRoute = numRoute + 1
    }
  }
}

# --- Desempenho (aproximacao de Kleinrock) -----------------------------------
LinkLoads   = Rates / Mu                                     # rho_ij = lambda_ij / mu_ij
MaxLoad     = max(LinkLoads)                                 # carga maxima
AverageLoad = sum(LinkLoads) / numLinks                      # carga media das ligacoes
if (MaxLoad >= 1) warning("Ha ligacoes com carga >= 1: o sistema e instavel nessas ligacoes!")

# Atraso medio em cada ligacao = espera+transmissao M/M/1 + propagacao
LinkDelays  = R * (1 / (Mu - Rates) + L * 1e3 / c)
LinkPackets = Rates * LinkDelays                             # N_ij = lambda_ij * W_ij (Little)
AverageDelay = sum(LinkPackets) / TotalRate                  # W = (1/gamma) * sum N_ij

# Atraso medio de cada fluxo = soma dos atrasos das ligacoes do seu caminho
FlowDelays = sapply(Routes, function(p) {
  sum(LinkDelays[cbind(p[-length(p)], p[-1])])
})
worst = which.max(FlowDelays)

# --- Resultados --------------------------------------------------------------
cat(sprintf("Numero de nos = %d, numero de ligacoes = %d\n", numNodes, numLinks))
cat(sprintf("Trafego total oferecido = %.1f Mb/s (%.0f pacotes/s)\n", sum(Tr), TotalRate))
cat(sprintf("Maximum link load in scenario A = %f\n", MaxLoad))
cat(sprintf("Average link load in scenario A = %f\n", AverageLoad))
cat(sprintf("Average packet delay in scenario A = %f ms\n", AverageDelay * 1e3))
cat(sprintf("Worst flow average delay = %f ms (fluxo %d -> %d, caminho %s)\n",
            FlowDelays[worst] * 1e3, Flows[worst, 1], Flows[worst, 2],
            paste(Routes[[worst]], collapse = "-")))

# Ligacoes mais carregadas (util para a alinea c)
idx = which(R == 1, arr.ind = TRUE)
top = idx[order(LinkLoads[idx], decreasing = TRUE), , drop = FALSE]
cat("\nLigacoes mais carregadas:\n")
for (n in 1:min(8, nrow(top))) {
  cat(sprintf("  %2d -> %2d : carga = %.3f (%.1f Mb/s)\n", top[n, 1], top[n, 2],
              LinkLoads[top[n, 1], top[n, 2]], Rates[top[n, 1], top[n, 2]] * PktSize / 1e6))
}
