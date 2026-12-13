GreedyRandomized = function(R, Tr, L, Mu, LoadLimit = Inf) {
  # Constroi uma solucao inicial com o algoritmo greedy randomized:
  #  1. comeca sem caminhos atribuidos (todas as ligacoes com taxa 0);
  #  2. escolhe uma ordem ALEATORIA para processar os fluxos (pares OD);
  #  3. para cada fluxo, por essa ordem:
  #     - atribui a cada ligacao um custo igual ao seu atraso medio (Kleinrock),
  #       calculado com os fluxos ja instalados: 1/(Mu - lambda) + propagacao;
  #     - corre o Dijkstra (ShortestPath) para obter o caminho de menor atraso;
  #     - instala a taxa do fluxo nas ligacoes desse caminho.
  # LoadLimit (opcional, usado na alinea c): se for finito, as ligacoes onde a
  # instalacao do fluxo levaria a carga acima de LoadLimit ficam com custo
  # infinito (protecao contra sobrecarga). Por omissao (Inf) nao ha protecao,
  # que e o comportamento da alinea b).
  # Devolve uma lista com os caminhos de todos os fluxos (vetores de nos,
  # do no de origem ao no de destino), no formato usado por Evaluate() e
  # BuildNeighbour().

  numNodes = nrow(R)                                   # Numero de nos

  # Lista dos pares OD, pela mesma ordem usada em lsroute_A.R (i, depois j)
  ODPairs = which(diag(numNodes) == 0, arr.ind = TRUE) # todos os (i,j) com i != j
  ODPairs = ODPairs[order(ODPairs[, 1], ODPairs[, 2]), ]
  numRoutes = nrow(ODPairs)                            # 272 fluxos

  Routes = vector("list", numRoutes)                   # Caminhos atribuidos (vazio no inicio)
  Rates  = matrix(0, nrow = numNodes, ncol = numNodes) # Taxa (pacotes/s) instalada em cada ligacao
  PropDelays = L * 1e3 / 3e8                           # Atraso de propagacao de cada ligacao (s)

  Order = sample(1:numRoutes)                          # Ordem aleatoria de processamento dos fluxos

  for (n in Order) {
    o = ODPairs[n, 1]                                  # Origem do fluxo
    d = ODPairs[n, 2]                                  # Destino do fluxo

    # Custos das ligacoes = atraso medio com os fluxos ja instalados
    DelSys = 1 / (Mu - Rates); DelSys[DelSys < 0] = Inf # ligacao saturada -> custo infinito
    LinkDelays = DelSys + PropDelays
    LinkDelays[R == 0] = Inf                           # sem ligacao -> custo infinito
    ODRate = Tr[o, d] * 1e6 / 8e3                      # taxa do fluxo (pacotes/s)
    if (is.finite(LoadLimit)) {
      Protected = LinkDelays
      Protected[(Rates + ODRate) / Mu > LoadLimit] = Inf  # ligacoes que ficariam acima do limite
      test = ShortestPath(Protected, o, d)
      if (is.finite(test[length(test)])) LinkDelays = Protected  # so usa a protecao se houver caminho
    }

    # Caminho de menor atraso (Dijkstra); o ultimo elemento devolvido e o custo
    thisRouteCost = ShortestPath(LinkDelays, o, d)
    thisRoute = thisRouteCost[-length(thisRouteCost)]
    Routes[[n]] = thisRoute

    # Instala a taxa do fluxo nas ligacoes do caminho escolhido
    for (k in 1:(length(thisRoute) - 1)) {
      Rates[thisRoute[k], thisRoute[k + 1]] = Rates[thisRoute[k], thisRoute[k + 1]] + ODRate
    }
  }
  return(Routes)
}
