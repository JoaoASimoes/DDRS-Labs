# DDRS - Lab 3 - Exercise 5
# Determines the optimal server locations for replica placement, considering
# that the link delays are proportional to their kilometric length. Input is the
# number of server locations (numServers) and the matrix of kilometric distances
# (matrix L). Based on repplacement_inc.R.
#
# Decision variables (slides, replica placement):
#   z[i]   = 1 if node i is a server location
#   g[s,i] = 1 if node s is served by node i

path = "C:/Users/asus/OneDrive/Ambiente de Trabalho/Mestrado/Desempenho e Dimensionamento de Redes e Sistemas/Modulo 3/Exs_lab/packets"

source(file.path(path, "lsroute_aux.R"))
source(file.path(path, "shortestpath.R"))
require(lpSolve)

# ---- Delay matrix: Delays[s,i] = length of the shortest path from s to i ----
ComputeDelays <- function(L) {
  numNodes <- nrow(L)
  Costs <- L; Costs[L == 0] <- Inf      # cost is infinity if there is no link
  Delays <- matrix(0, nrow = numNodes, ncol = numNodes)
  for (i in 1:numNodes) {
    for (j in 1:numNodes) {
      if (i != j) {
        rrr <- ShortestPath(Costs, i, j)        # shortest path between i and j
        Delays[i, j] <- rrr[length(rrr)]        # extracts the shortest path cost
      }
    }
  }
  Delays
}

# ---- Optimal replica placement for any number of servers ----
# relax = TRUE solves the LP relaxation (variables between 0 and 1)  # NEW
ReplicaPlacement <- function(Delays, numServers, relax = FALSE) {
  numNodes <- nrow(Delays)
  numVars_Z <- numNodes                 # number of variables of z type
  numVars_G <- numNodes^2               # number of variables of g type
  numVars <- numVars_Z + numVars_G      # total number of variables
  numConstraints <- 1 + numNodes + numNodes^2
  
  # Column of variable g[s,i] (z variables come first)
  colG <- function(s, i) numVars_Z + (s - 1) * numNodes + i
  
  # Objective: sum over s and i of Delays[s,i] * g[s,i]
  C <- c(rep(0, numVars_Z), as.vector(t(Delays)))
  
  A  <- matrix(0, nrow = numConstraints, ncol = numVars)
  B  <- rep(0, numConstraints)
  cd <- rep("<=", numConstraints)
  
  # Constraint 1: numServers server locations are selected (sum z = numServers)
  A[1, 1:numVars_Z] <- 1
  B[1] <- numServers
  cd[1] <- "="
  
  # Constraints 2..(numNodes+1): one server is assigned to each node
  # sum over i of g[s,i] = 1, for every node s
  for (s in 1:numNodes) {
    row <- 1 + s
    for (i in 1:numNodes) A[row, colG(s, i)] <- 1
    B[row] <- 1
    cd[row] <- "="
  }
  
  # Remaining constraints: node s can only be served by node i if i is a server
  # g[s,i] - z[i] <= 0, for every s and i
  row <- 1 + numNodes
  for (s in 1:numNodes) {
    for (i in 1:numNodes) {
      row <- row + 1
      A[row, colG(s, i)] <- 1
      A[row, i] <- -1
    }
  }
  
  # LP relaxation (NEW): binary limits replaced by z[i] <= 1
  # (g[s,i] <= 1 already follows from the assignment constraints)
  if (relax) {
    A  <- rbind(A, cbind(diag(numNodes), matrix(0, numNodes, numVars_G)))
    B  <- c(B, rep(1, numNodes))
    cd <- c(cd, rep("<=", numNodes))
    optimum <- lp(direction = "min", objective.in = C, const.mat = A,
                  const.dir = cd, const.rhs = B)
    return(list(value = optimum$objval,
                z = round(optimum$solution[1:numVars_Z], 3)))
  }
  
  # Find the optimal solution (all variables are binary)
  optimum <- lp(direction = "min",
                objective.in = C,
                const.mat = A,
                const.dir = cd,
                const.rhs = B,
                all.bin = TRUE)
  
  z <- round(optimum$solution[1:numVars_Z])
  g <- matrix(round(optimum$solution[(numVars_Z + 1):numVars]),
              nrow = numNodes, byrow = TRUE)
  list(servers = which(z == 1),                 # server locations
       assignment = apply(g, 1, which.max),     # server of each node
       value = optimum$objval)                  # sum of the delays (km)
}

# ---- Test with a simple example (slides: line 1-2-3-4, delays 1, 1 and 3) ----
Ltest <- matrix(0, 4, 4)
Ltest[1, 2] <- 1; Ltest[2, 3] <- 1; Ltest[3, 4] <- 3
Ltest <- Ltest + t(Ltest)
DelaysTest <- ComputeDelays(Ltest)
cat("Test network (line 1-2-3-4):\n")
for (numServers in 1:2) {
  res <- ReplicaPlacement(DelaysTest, numServers)
  cat("  servers:", res$servers, "| assignment:", res$assignment,
      "| sum of delays:", res$value, "\n")
}

# ---- Network of Figure 2: 1 to 5 server locations ----
Delays <- ComputeDelays(L)
numNodes <- nrow(L)
cat("\nNetwork of Figure 2:\n")
for (numServers in 1:5) {
  res <- ReplicaPlacement(Delays, numServers)
  cat("numServers =", numServers, "\n")
  cat("  server locations:", res$servers, "\n")
  cat("  assignment (server of nodes 1..17):", res$assignment, "\n")
  cat("  optimal value (sum of delays, km):", res$value, "\n")
  cat("  average distance per node (km):", round(res$value / numNodes, 1), "\n")
}

# ==== Verification 1: brute force (NEW) ====
# Tests every combination of numServers nodes. Each node goes to its closest
# server, so the value of a combination is the sum of the row minimums of
# Delays restricted to the server columns.
BruteForce <- function(Delays, numServers) {
  combs <- combn(nrow(Delays), numServers)
  values <- apply(combs, 2, function(srv)
    sum(apply(Delays[, srv, drop = FALSE], 1, min)))
  best <- min(values)
  list(numCombinations = ncol(combs),
       value = best,
       optimalSets = combs[, values == best, drop = FALSE])
}

cat("\nVerification by brute force:\n")
for (numServers in 1:5) {
  bf <- BruteForce(Delays, numServers)
  cat("numServers =", numServers, "| combinations tested:", bf$numCombinations,
      "| minimum (km):", bf$value, "\n")
  for (k in 1:ncol(bf$optimalSets))
    cat("  optimal set:", bf$optimalSets[, k], "\n")
}

# ==== Verification 2: LP relaxation (NEW) ====
# Lower bound used by Branch-and-Bound. Fractional z means that lpSolve
# had to branch to reach the integer solution.
cat("\nLP relaxation:\n")
for (numServers in 1:5) {
  rel <- ReplicaPlacement(Delays, numServers, relax = TRUE)
  frac <- which(rel$z > 0 & rel$z < 1)
  cat("numServers =", numServers, "| relaxed value (km):", rel$value,
      "| fractional z:", if (length(frac) > 0) frac else "none", "\n")
}