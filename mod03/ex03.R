# DDRS - Lab 3 - Exercise 3
# Shortest path from node 1 to node 4
# Node-link formulation, x variables are binary (1 if the link is used, 0 otherwise)

library(lpSolve)

# ---- Input data (link costs) ----
c12 <- 1; c23 <- 1; c34 <- 1
c13 <- 5; c24 <- 5

# ---- Decision variables (order) ----
# x12, x13, x23, x24, x34 : 1 if the link belongs to the path
var_names <- c("x12", "x13", "x23", "x24", "x34")

# ---- Objective function: minimize total path cost ----
C <- c(c12, c13, c23, c24, c34)

# ---- Constraints (flow conservation) ----
A <- rbind(
  c(1,  1,  0,  0,  0),    # node 1 (source):      x12 + x13 = 1
  c(1,  0, -1, -1,  0),    # node 2 (transit):     x12 - x23 - x24 = 0
  c(0,  1,  1,  0, -1),    # node 3 (transit):     x13 + x23 - x34 = 0
  c(0,  0,  0,  1,  1)     # node 4 (destination): x24 + x34 = 1
)
B  <- c(1, 0, 0, 1)
cd <- c("=", "=", "=", "=")

# ---- Solve: x variables are binary ----
bin <- 1:5

opt <- lp(direction = "min", objective.in = C, const.mat = A,
          const.dir = cd, const.rhs = B, binary.vec = bin)

# ---- Results ----
sol <- opt$solution
names(sol) <- var_names
cat("Optimal solution (links used):\n")
print(sol)
cat("\nOptimal value (cost of the shortest path):", opt$objval, "\n")