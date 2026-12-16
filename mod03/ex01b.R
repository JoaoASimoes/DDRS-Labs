# DDRS - Lab 3 - Exercise 1b
# Minimization of the maximum link load WITHOUT bifurcation (non-bifurcated routing)
# Link-path formulation, x variables are binary (1 if the flow uses the path, 0 otherwise)

library(lpSolve)

# ---- Input data ----
C_link <- 10                       # capacity of all links (Mb/s)
b1 <- 4.5                          # flow 1: 1 -> 4
b2 <- 2.5                          # flow 2: 2 -> 4
b3 <- 4.5                          # flow 3: 2 -> 3 (single path 2-3, no variable needed)
b4 <- 1.5                          # flow 4: 1 -> 3

# ---- Decision variables (order) ----
# x124, x134, x1234 : paths of flow 1
# x24,  x234        : paths of flow 2
# x13,  x123        : paths of flow 4
# r                 : maximum link load
var_names <- c("x124", "x134", "x1234", "x24", "x234", "x13", "x123", "r")

# ---- Objective function: minimize r ----
C <- c(0, 0, 0, 0, 0, 0, 0, 1)

# ---- Constraints ----
A <- rbind(
  # routing constraints (each flow uses exactly one path)
  c(1,  1,  1,  0,  0,  0,  0,  0),          # flow 1
  c(0,  0,  0,  1,  1,  0,  0,  0),          # flow 2
  c(0,  0,  0,  0,  0,  1,  1,  0),          # flow 4
  # capacity constraints (load of each link <= r * C)
  c(b1, 0,  b1, 0,  0,  0,  b4, -C_link),    # link 1-2
  c(0,  b1, 0,  0,  0,  b4, 0,  -C_link),    # link 1-3
  c(0,  0,  b1, 0,  b2, 0,  b4, -C_link),    # link 2-3 (flow 3 moved to right-hand side)
  c(b1, 0,  0,  b2, 0,  0,  0,  -C_link),    # link 2-4
  c(0,  b1, b1, 0,  b2, 0,  0,  -C_link),    # link 3-4
  # 0 <= r <= 1
  c(0,  0,  0,  0,  0,  0,  0,  1)
)
B  <- c(1, 1, 1, 0, 0, -b3, 0, 0, 1)
cd <- c("=", "=", "=", "<=", "<=", "<=", "<=", "<=", "<=")

# ---- Solve: x variables are binary (MILP) ----
# Integer + routing constraints (sum = 1) + non-negativity => x in {0,1}
bin <- 1:7

opt <- lp(direction = "min", objective.in = C, const.mat = A,
          const.dir = cd, const.rhs = B, binary.vec = bin)

# ---- Results ----
sol <- opt$solution
names(sol) <- var_names
cat("Optimal solution (binary path variables):\n")
print(sol)
cat("\nOptimal value (maximum link load):", opt$objval, "\n")

# Load of each link (Mb/s and utilization)
x <- sol
loads <- c(
  "1-2" = b1 * (x["x124"] + x["x1234"]) + b4 * x["x123"],
  "1-3" = b1 * x["x134"] + b4 * x["x13"],
  "2-3" = b1 * x["x1234"] + b2 * x["x234"] + b3 + b4 * x["x123"],
  "2-4" = b1 * x["x124"] + b2 * x["x24"],
  "3-4" = b1 * (x["x134"] + x["x1234"]) + b2 * x["x234"]
)
names(loads) <- c("1-2", "1-3", "2-3", "2-4", "3-4")
cat("\nLink loads (Mb/s):\n");   print(round(loads, 3))
cat("\nLink utilization:\n");    print(round(loads / C_link, 3))