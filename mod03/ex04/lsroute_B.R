###############################################################################
# DDRS - Lab 3 - Exercicio 4b
# Solucao B: heuristica Multi-Start Local Search (MSLS) para minimizar o
# atraso medio dos pacotes com encaminhamento nao bifurcado (1 LSP por fluxo).
#  - Solucao inicial: GreedyRandomized() (ordem aleatoria + Dijkstra com custos
#    = atrasos das ligacoes)
#  - Pesquisa local: melhor vizinho; vizinho = solucao que difere num so fluxo
#    (BuildNeighbour remove o fluxo i e volta a encaminha-lo pelo caminho de
#    menor atraso)
#  - Solucoes com carga maxima > 1 sao ignoradas (instaveis)
###############################################################################
setwd("/home/simoes/Tecas/UCs/DDRS/Labs/DDRS-Labs/mod03/ex04")
source("lsroute_aux.R")       # R, L, Tr
source("shortestpath.R")      # ShortestPath()
source("GreedyRandomized.R")  # GreedyRandomized()  (desenvolvida por nos)
source("BuildNeighbour.R")    # BuildNeighbour()    (fornecida)
source("Evaluate.R")          # Evaluate() -> c(atraso medio, carga maxima)

numIterations = 100           # Numero de ciclos do MSLS (solucoes iniciais)

numNodes   = nrow(R)                  # Numero de nos
numODPairs = numNodes^2 - numNodes    # Numero de pares OD
numRoutes  = numODPairs               # Numero de caminhos (1 por fluxo)

Mu = 1e9 / 8e3                        # Taxa de servico das ligacoes (pacotes/s)

GlobalBest = Inf                      # Melhor atraso medio encontrado ate agora
GlobalBestSolution = NULL
History = data.frame(iter = 1:numIterations, Initial = NA, LocalOpt = NA,
                     GlobalBest = NA, Moves = NA)  # Registo da evolucao

t0 = Sys.time()
for (iter in 1:numIterations) {
  # 1) Constroi uma solucao inicial (greedy randomized)
  CurrentSolution  = GreedyRandomized(R, Tr, L, Mu)
  CurrentObjective = Evaluate(CurrentSolution, Tr, R, Mu)
  CurrentAvgDelay  = CurrentObjective[1]
  History$Initial[iter] = CurrentAvgDelay

  if (CurrentObjective[2] > 1) {      # solucao inicial instavel: ignora este ciclo
    cat(sprintf("Iteracao %d: carga maxima > 1 na solucao inicial (ignorada)\n", iter))
    History$GlobalBest[iter] = GlobalBest
    next
  }

  # 2) Pesquisa local (melhor vizinho)
  moves = 0
  rep = TRUE
  while (rep == TRUE) {
    NeighbourBest = Inf
    for (i in 1:numRoutes) {          # percorre todas as solucoes vizinhas
      NeighbourSolution  = BuildNeighbour(CurrentSolution, i, R, Tr, L, Mu)
      NeighbourObjective = Evaluate(NeighbourSolution, Tr, R, Mu)
      NeighbourAvgDelay  = NeighbourObjective[1]
      if (NeighbourObjective[2] > 1) next    # vizinho instavel: ignorado
      if (NeighbourAvgDelay < NeighbourBest) {
        NeighbourBest = NeighbourAvgDelay
        NeighbourBestSolution = NeighbourSolution
      }
    }
    if (NeighbourBest < CurrentAvgDelay) {   # melhor vizinho e melhor: move-se
      CurrentAvgDelay = NeighbourBest
      CurrentSolution = NeighbourBestSolution
      moves = moves + 1
    } else {                                 # minimo local atingido
      rep = FALSE
    }
  }

  # 3) Atualiza a melhor solucao global
  if (CurrentAvgDelay < GlobalBest) {
    GlobalBestSolution = CurrentSolution
    GlobalBest = CurrentAvgDelay
    cat(sprintf("Iteracao %3d: novo melhor global = %.6f ms\n", iter, GlobalBest * 1e3))
  }
  History$LocalOpt[iter]   = CurrentAvgDelay
  History$GlobalBest[iter] = GlobalBest
  History$Moves[iter]      = moves
}
tempo = as.numeric(difftime(Sys.time(), t0, units = "secs"))

if (is.null(GlobalBestSolution)) stop("Nenhuma solucao valida (carga <= 1) encontrada")

# --- Resultados -------------------------------------------------------------
GlobalBestAll = Evaluate(GlobalBestSolution, Tr, R, Mu)
cat(sprintf("\nMaximum link load in scenario B = %f\n", GlobalBestAll[2]))
cat(sprintf("Average packet delay in scenario B = %f ms\n", GlobalBestAll[1] * 1e3))
cat(sprintf("Tempo de execucao = %.1f s (%d ciclos)\n", tempo, numIterations))

# Matriz de taxas da melhor solucao e ligacoes mais carregadas
Rates = matrix(0, numNodes, numNodes)
for (p in GlobalBestSolution) {
  rate = Tr[p[1], p[length(p)]] * 1e6 / 8e3
  for (k in 1:(length(p) - 1)) Rates[p[k], p[k + 1]] = Rates[p[k], p[k + 1]] + rate
}
idx = which(R == 1, arr.ind = TRUE)
top = idx[order(Rates[idx], decreasing = TRUE), , drop = FALSE]
cat("\nLigacoes mais carregadas (solucao B):\n")
for (n in 1:8) cat(sprintf("  %2d -> %2d : carga = %.3f\n", top[n, 1], top[n, 2],
                           Rates[top[n, 1], top[n, 2]] / Mu))

# Evolucao com o numero de ciclos
write.csv(History, "lsroute_B_history.csv", row.names = FALSE)
png("lsroute_B_evolucao.png", width = 1200, height = 500)
par(mfrow = c(1, 2))
# (a) visao geral: solucoes iniciais vs minimos locais
plot(History$iter, History$Initial * 1e3, pch = 4, col = "grey50",
     ylim = c(1.15, 2.1), xlab = "Ciclo do MSLS", ylab = "Atraso medio (ms)",
     main = "Solucoes iniciais e minimos locais")
points(History$iter, History$LocalOpt * 1e3, pch = 16, col = "steelblue")
abline(h = 2.054604, lty = 2)
legend("right", c("Inicial (greedy randomized)", "Minimo local", "Solucao A"),
       pch = c(4, 16, NA), lty = c(NA, NA, 2), col = c("grey50", "steelblue", "black"),
       bg = "white")
# (b) zoom: minimos locais e melhor global
plot(History$iter, History$LocalOpt * 1e3, pch = 16, col = "steelblue",
     xlab = "Ciclo do MSLS", ylab = "Atraso medio (ms)",
     main = "Zoom: minimos locais e melhor solucao global")
lines(History$iter, History$GlobalBest * 1e3, type = "s", lwd = 2, col = "firebrick")
legend("topright", c("Minimo local", "Melhor global"), pch = c(16, NA),
       lty = c(NA, 1), lwd = c(NA, 2), col = c("steelblue", "firebrick"), bg = "white")
dev.off()
