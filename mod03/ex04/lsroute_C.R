###############################################################################
# DDRS - Lab 3 - Exercicio 4c
# Solucao C: minimizar o atraso medio dos pacotes com o MSLS da alinea b),
# garantindo que a carga maxima das ligacoes fica abaixo de 70%. So e permitido
# AUMENTAR capacidades, e deve aumentar-se o minimo possivel.
#
# Abordagem:
#  1. O MSLS passa a respeitar o limite de 70% (em vez de 1):
#     - GreedyRandomized() com protecao: uma ligacao onde o fluxo poria a carga
#       acima de 70% fica com custo infinito no Dijkstra;
#     - solucoes iniciais e vizinhas com carga maxima >= 70% sao ignoradas
#       (o mesmo "next" da alinea b, agora com o limite 0.7).
#  2. As capacidades passam a ser uma MATRIZ (uma por ligacao): basta passar Mu
#     como matriz (Mu[i,j] = C[i,j]/8000). Evaluate(), BuildNeighbour() e
#     GreedyRandomized() fazem contas elemento a elemento (Rates/Mu,
#     1/(Mu-Rates)), por isso funcionam sem alteracoes.
#  3. Dimensionamento iterativo: se o MSLS nao encontra nenhuma solucao com
#     carga < 70%, analisa-se a matriz Rates da solucao "menos inviavel" e
#     aumenta-se a capacidade da ligacao MAIS carregada para o minimo que a
#     coloca abaixo de 70% (multiplo de Step). Volta-se a correr o MSLS, porque
#     o reencaminhamento pode baixar a carga das outras ligacoes, e repete-se
#     ate haver solucao.
#  4. Ajuste: com o encaminhamento obtido, reduz-se cada ligacao aumentada
#     ao minimo necessario e confirma-se com o MSLS.
#  5. Como o processo e aleatorio, repete-se 1-4 varias vezes e escolhe-se a
#     solucao com menos capacidade extra; por fim corre-se um MSLS mais longo
#     com essas capacidades para minimizar o atraso.
###############################################################################

source("lsroute_aux.R")       # R, L, Tr
source("shortestpath.R")      # ShortestPath()
source("GreedyRandomized.R")  # GreedyRandomized() (com LoadLimit opcional)
source("BuildNeighbour.R")    # BuildNeighbour()
source("Evaluate.R")          # Evaluate() -> c(atraso medio, carga maxima)

set.seed(1)
LoadLimit     = 0.70          # Carga maxima admitida
numIterations = 30            # Ciclos do MSLS em cada ronda de dimensionamento
numRuns       = 10            # Repeticoes do dimensionamento (fica a de menor capacidade)
numIterationsFinal = 100      # Ciclos do MSLS final, com as capacidades escolhidas
OneAtATime    = TRUE          # Aumentar uma ligacao de cada vez (TRUE) ou todas as > 70% (FALSE)
Step          = 10            # Granularidade dos aumentos de capacidade (Mb/s)
C0            = 1000          # Capacidade inicial das ligacoes (Mb/s)

numNodes  = nrow(R)
numRoutes = numNodes^2 - numNodes

# --- Funcoes auxiliares -----------------------------------------------------

CapToMu = function(Cap) Cap * 1e6 / 8e3             # Mb/s -> pacotes/s

# Taxa de cada ligacao (Mb/s) para uma solucao (lista de caminhos)
LinkRatesMb = function(Routes) {
  Rates = matrix(0, numNodes, numNodes)
  for (p in Routes) {
    for (k in 1:(length(p) - 1))
      Rates[p[k], p[k + 1]] = Rates[p[k], p[k + 1]] + Tr[p[1], p[length(p)]]
  }
  Rates
}

# Capacidade extra (Mb/s) que uma solucao precisaria para ficar abaixo do limite
ExtraNeeded = function(Routes, Cap) {
  Need = (floor(LinkRatesMb(Routes) / LoadLimit / Step) + 1) * Step
  sum(pmax(0, Need - Cap)[R == 1])
}

# MSLS com limite de carga (pseudocodigo do Anexo I + "next" para solucoes
# que violam o limite). Guarda tambem a solucao inicial "menos inviavel"
# (a que precisaria de menos capacidade extra), usada no dimensionamento.
MSLS = function(Cap, numIterations, LoadLimit) {
  Mu = CapToMu(Cap)
  GlobalBest = Inf; GlobalBestSolution = NULL
  LeastInfeasible = NULL; LeastExtra = Inf
  for (iter in 1:numIterations) {
    CurrentSolution  = GreedyRandomized(R, Tr, L, Mu, LoadLimit)
    CurrentObjective = Evaluate(CurrentSolution, Tr, R, Mu)
    if (CurrentObjective[2] >= LoadLimit) {          # solucao inicial viola o limite
      extra = ExtraNeeded(CurrentSolution, Cap)
      if (extra < LeastExtra) { LeastExtra = extra; LeastInfeasible = CurrentSolution }
      next
    }
    CurrentAvgDelay = CurrentObjective[1]
    rep = TRUE
    while (rep) {                                    # pesquisa local (melhor vizinho)
      NeighbourBest = Inf
      for (i in 1:numRoutes) {
        NeighbourSolution  = BuildNeighbour(CurrentSolution, i, R, Tr, L, Mu)
        NeighbourObjective = Evaluate(NeighbourSolution, Tr, R, Mu)
        if (NeighbourObjective[2] >= LoadLimit) next # vizinho viola o limite: ignorado
        if (NeighbourObjective[1] < NeighbourBest) {
          NeighbourBest = NeighbourObjective[1]
          NeighbourBestSolution = NeighbourSolution
        }
      }
      if (NeighbourBest < CurrentAvgDelay) {
        CurrentAvgDelay = NeighbourBest
        CurrentSolution = NeighbourBestSolution
      } else rep = FALSE
    }
    if (CurrentAvgDelay < GlobalBest) {
      GlobalBest = CurrentAvgDelay; GlobalBestSolution = CurrentSolution
    }
  }
  list(Best = GlobalBestSolution, BestDelay = GlobalBest, LeastInfeasible = LeastInfeasible)
}

# --- Dimensionamento (fases 1 e 2) ------------------------------------------
Dimension = function() {
  # Fase 1: aumentar capacidades ate o MSLS encontrar solucao com carga < 70%
  Cap = matrix(C0, numNodes, numNodes)               # capacidades (Mb/s); so contam onde R == 1
  repeat {
    res = MSLS(Cap, numIterations, LoadLimit)
    if (!is.null(res$Best)) break
    # Analisa a matriz Rates da solucao menos inviavel e aumenta as ligacoes >= 70%
    RatesMb = LinkRatesMb(res$LeastInfeasible)
    Over = which(R == 1 & RatesMb / Cap >= LoadLimit)
    # Aumenta-se UMA ligacao de cada vez (a mais carregada) e volta-se a correr
    # o MSLS: o reencaminhamento pode baixar a carga das outras ligacoes, que
    # assim nao precisam de ser aumentadas. (Com OneAtATime = FALSE aumentam-se
    # todas as ligacoes >= 70% de uma vez, o que leva a mais capacidade extra.)
    if (OneAtATime) Over = Over[which.max(RatesMb[Over] / Cap[Over])]
    Cap[Over] = pmax(Cap[Over], (floor(RatesMb[Over] / LoadLimit / Step) + 1) * Step)
  }
  Solution = res$Best; Delay = res$BestDelay
  # Fase 2: retirar a capacidade que deixou de ser necessaria para o
  # encaminhamento obtido (ate 3 tentativas do MSLS por reducao)
  repeat {
    Need = (floor(LinkRatesMb(Solution) / LoadLimit / Step) + 1) * Step
    Trim = Cap
    up = which(R == 1 & Cap > C0)
    Trim[up] = pmax(C0, Need[up])
    if (sum(Trim[R == 1]) >= sum(Cap[R == 1])) break # nada a retirar
    ok = FALSE
    for (t in 1:3) {
      res2 = MSLS(Trim, numIterations, LoadLimit)
      if (!is.null(res2$Best)) { ok = TRUE; break }
    }
    if (!ok) break                                   # sem solucao valida: fica como estava
    Cap = Trim; Solution = res2$Best; Delay = res2$BestDelay
  }
  list(Cap = Cap, Solution = Solution, Delay = Delay, Extra = sum((Cap - C0)[R == 1]))
}

# Como o processo e aleatorio, repete-se numRuns vezes e fica-se com a
# solucao que precisa de MENOS capacidade extra (desempate: menor atraso)
Best = NULL
for (run in 1:numRuns) {
  d = Dimension()
  cat(sprintf("Execucao %2d: capacidade extra = %4d Mb/s, atraso = %.4f ms\n",
              run, d$Extra, d$Delay * 1e3))
  if (is.null(Best) || d$Extra < Best$Extra ||
      (d$Extra == Best$Extra && d$Delay < Best$Delay)) Best = d
}
Cap = Best$Cap; Solution = Best$Solution

# --- Fase 3: com as capacidades escolhidas, MSLS mais longo para minimizar o atraso
res3 = MSLS(Cap, numIterationsFinal, LoadLimit)
if (!is.null(res3$Best) && res3$BestDelay < Best$Delay) Solution = res3$Best
cat(sprintf("Fase 3 (%d ciclos): atraso %.4f -> %.4f ms\n", numIterationsFinal,
            Best$Delay * 1e3, min(Best$Delay, res3$BestDelay) * 1e3))

# --- Resultados --------------------------------------------------------------
Mu = CapToMu(Cap)
Final = Evaluate(Solution, Tr, R, Mu)
RatesMb = LinkRatesMb(Solution)
Extra = sum((Cap - C0)[R == 1])
cat(sprintf("\nMaximum link load in scenario C = %f\n", Final[2]))
cat(sprintf("Average packet delay in scenario C = %f ms\n", Final[1] * 1e3))
cat(sprintf("Capacidade extra total = %d Mb/s (+%.1f%% da capacidade da rede, %d Mb/s)\n",
            Extra, 100 * Extra / (sum(R) * C0), sum(R) * C0))
cat("\nLigacoes com capacidade aumentada:\n")
up = which(R == 1 & Cap > C0, arr.ind = TRUE)
up = up[order(up[, 1], up[, 2]), , drop = FALSE]
for (n in seq_len(nrow(up))) {
  o = up[n, 1]; d = up[n, 2]
  cat(sprintf("  %2d -> %2d : %4d Mb/s (+%3d)   taxa = %4.0f Mb/s   carga = %.3f\n",
              o, d, Cap[o, d], Cap[o, d] - C0, RatesMb[o, d], RatesMb[o, d] / Cap[o, d]))
}
cat("\nLigacoes mais carregadas:\n")
idx = which(R == 1, arr.ind = TRUE)
top = idx[order(RatesMb[idx] / Cap[idx], decreasing = TRUE), , drop = FALSE]
for (n in 1:8) cat(sprintf("  %2d -> %2d : carga = %.3f (%4.0f / %4d Mb/s)\n", top[n, 1], top[n, 2],
                           RatesMb[top[n, 1], top[n, 2]] / Cap[top[n, 1], top[n, 2]],
                           RatesMb[top[n, 1], top[n, 2]], Cap[top[n, 1], top[n, 2]]))
saveRDS(list(Cap = Cap, Solution = Solution), "lsroute_C_result.rds")
