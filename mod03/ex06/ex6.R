###############################################################################
# DDRS - Lab 3 - Exercicio 6
# Dimensionamento de circuitos alugados (sistema de perdas M/M/K/K, Erlang-B)
# Objetivo: escolher o numero de circuitos K que maximiza a receita liquida
# por minuto = receita das chamadas transportadas - custo de aluguer.
###############################################################################

lambda = 2          # Taxa de chegada de chamadas (chamadas/minuto)
h      = 5          # Duracao media das chamadas, 1/mu (minutos)
a      = lambda * h # Trafego oferecido (Erlang)
r      = 5          # Tarifa das chamadas (centimos/minuto)
D      = 10000      # Custo de aluguer (euros/ano/circuito)
d      = 100 * D / (365 * 24 * 60)  # Custo de aluguer (centimos/minuto/circuito)

# Probabilidade de bloqueio de Erlang-B, pela formula recursiva (numericamente estavel):
#   B(0,a) = 1;  B(k,a) = a*B(k-1,a) / (k + a*B(k-1,a))
ErlangB = function(K, a) {
  B = 1
  if (K > 0) for (k in 1:K) B = a * B / (k + a * B)
  B
}

Kmax = 30
K = 1:Kmax
B = sapply(K, ErlangB, a = a)        # Probabilidade de bloqueio
Carried = a * (1 - B)                # Trafego transportado (Erlang) = minutos de chamada por minuto
Revenue = r * Carried                # Receita (centimos/minuto)
Cost    = d * K                      # Custo de aluguer (centimos/minuto)
Net     = Revenue - Cost             # Receita liquida (centimos/minuto)

Kopt = K[which.max(Net)]

cat(sprintf("Trafego oferecido a = %g Erlang; custo de aluguer d = %.4f centimos/min/circuito\n", a, d))
cat(sprintf("Receita maxima possivel (sem bloqueio) = r*a = %g centimos/min\n\n", r * a))
print(data.frame(K, B = round(B, 4), Transportado = round(Carried, 3),
                 Receita = round(Revenue, 2), Custo = round(Cost, 2), Liquida = round(Net, 3))[5:20, ],
      row.names = FALSE)
cat(sprintf("\nK otimo = %d circuitos\n", Kopt))
cat(sprintf("Receita liquida maxima = %.3f centimos/min (%.0f euros/ano)\n",
            max(Net), max(Net) * 365 * 24 * 60 / 100))
cat(sprintf("Probabilidade de bloqueio com K otimo = %.4f (%.2f%%)\n", B[Kopt], 100 * B[Kopt]))
cat(sprintf("Utilizacao dos circuitos = %.3f\n", Carried[Kopt] / Kopt))

# Criterio marginal: compensa acrescentar o circuito K+1 se o ganho em trafego
# transportado, r*a*(B(K)-B(K+1)), for maior que o custo d
Marginal = r * a * (B[-Kmax] - B[-1])
cat(sprintf("Ganho marginal do circuito %d = %.3f c/min > d; do circuito %d = %.3f c/min < d\n",
            Kopt, Marginal[Kopt - 1], Kopt + 1, Marginal[Kopt]))

# Numero de circuitos para objetivos de grau de servico tipicos
for (Bt in c(0.05, 0.01, 0.001)) {
  Kt = K[which(B <= Bt)[1]]
  cat(sprintf("B <= %5.1f%%: K = %2d, B = %.4f, receita liquida = %.3f c/min (%.3f abaixo do otimo)\n",
              100 * Bt, Kt, B[Kt], Net[Kt], max(Net) - Net[Kt]))
}

# Graficos
png("ex6_receita.png", width = 1100, height = 450)
par(mfrow = c(1, 2))
plot(K, Net, type = "b", pch = 16, xlab = "Numero de circuitos K",
     ylab = "Receita liquida (centimos/min)", main = "Receita liquida vs K")
abline(v = Kopt, lty = 2, col = "firebrick")
plot(K, B, type = "b", pch = 16, log = "y", xlab = "Numero de circuitos K",
     ylab = "Probabilidade de bloqueio (log)", main = "Erlang-B, a = 10 Erlang")
abline(v = Kopt, lty = 2, col = "firebrick"); abline(h = c(0.01), lty = 3)
dev.off()
