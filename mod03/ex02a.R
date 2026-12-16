# DDRS - Lab 3 - Exercise 2a
# Network design: minimize the cost of the network WITH bifurcated routing
# Link-path formulation:
#   x variables = proportion of each flow routed on a path (real, in [0,1])
#   y variables = number of 2 Mb/s modules installed in each link (integer)

library(lpSolve)

# ---- Input data ----
alpha <- 2                         # capacity of one module (Mb/s)
xi    <- 1000                      # cost of one module (Euros)
b1 <- 4.5                          # flow 1: 1 -> 4
b2 <- 2.5                          # flow 2: 2 -> 4
b3 <- 4.5                          # flow 3: 2 -> 3 (single path 2-3, no variable needed)
b4 <- 1.5                          # flow 4: 1 -> 3

# ---- Decision variables (order) ----
# x124, x134, x1234 : paths of flow 1
# x24,  x234        : paths of flow 2
# x13,  x123        : paths of flow 4
# y12, y13, y23, y24, y34 : number of modules in each link
var_names <- c("x124", "x134", "x1234", "x24", "x234", "x13", "x123",
               "y12", "y13", "y23", "y24", "y34")

# ---- Objective function: minimize total cost = xi * (sum of modules) ----
C <- c(0, 0, 0, 0, 0, 0, 0, xi, xi, xi, xi, xi)

# ---- Constraints ----
A <- rbind(
  # routing constraints (sum of proportions of each flow = 1)
  c(1,  1,  1,  0,  0,  0,  0,     0,      0,      0,      0,      0),       # flow 1
  c(0,  0,  0,  1,  1,  0,  0,     0,      0,      0,      0,      0),       # flow 2
  c(0,  0,  0,  0,  0,  1,  1,     0,      0,      0,      0,      0),       # flow 4
  # capacity constraints (load of each link <= alpha * y)
  c(b1, 0,  b1, 0,  0,  0,  b4,   -alpha,  0,      0,      0,      0),       # link 1-2
  c(0,  b1, 0,  0,  0,  b4, 0,     0,     -alpha,  0,      0,      0),       # link 1-3
  c(0,  0,  b1, 0,  b2, 0,  b4,    0,      0,     -alpha,  0,      0),       # link 2-3 (flow 3 moved to right-hand side)
  c(b1, 0,  0,  b2, 0,  0,  0,     0,      0,      0,     -alpha,  0),       # link 2-4
  c(0,  b1, b1, 0,  b2, 0,  0,     0,      0,      0,      0,     -alpha),   # link 3-4
  # x <= 1 (proportions)
  cbind(diag(7), matrix(0, 7, 5))
)
B  <- c(1, 1, 1, 0, 0, -b3, 0, 0, rep(1, 7))
cd <- c("=", "=", "=", "<=", "<=", "<=", "<=", "<=", rep("<=", 7))

# ---- Integer variables: y (number of modules) ----
int <- 8:12

# ---- Solve (MILP) ----
opt <- lp(direction = "min", objective.in = C, const.mat = A,
          const.dir = cd, const.rhs = B, int.vec = int)

# ---- Results ----
sol <- opt$solution
names(sol) <- var_names
cat("Optimal solution:\n")
print(round(sol, 3))
cat("\nOptimal value (total cost, Euros):", opt$objval, "\n")

# Load, installed capacity and utilization of each link
x <- sol
loads <- c(
  b1 * (x["x124"] + x["x1234"]) + b4 * x["x123"],
  b1 * x["x134"] + b4 * x["x13"],
  b1 * x["x1234"] + b2 * x["x234"] + b3 + b4 * x["x123"],
  b1 * x["x124"] + b2 * x["x24"],
  b1 * (x["x134"] + x["x1234"]) + b2 * x["x234"]
)
cap <- alpha * sol[c("y12", "y13", "y23", "y24", "y34")]
names(loads) <- names(cap) <- c("1-2", "1-3", "2-3", "2-4", "3-4")
cat("\nLink loads (Mb/s):\n");          print(round(loads, 3))
cat("\nInstalled capacity (Mb/s):\n");  print(cap)
util <- ifelse(cap > 0, loads / cap, 0)   # links with no modules installed -> 0
cat("\nLink utilization:\n");           print(round(util, 3))