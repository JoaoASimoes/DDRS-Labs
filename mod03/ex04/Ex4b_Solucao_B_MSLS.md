# DDRS – Lab 3 – Exercício 4b: Solução B (heurística Multi-Start Local Search)

## 1. Objetivo

O problema é o mesmo da alínea 4a: encaminhar os 272 fluxos da rede, cada um por um único LSP (encaminhamento **não bifurcado**), de forma a **minimizar o atraso médio dos pacotes** W, calculado com a aproximação de Kleinrock.

Este é um problema de **otimização combinatória** e não linear:

- cada par OD tem mais de 200 caminhos possíveis;
- o atraso de cada ligação, 1/(μ−λ), depende de todos os fluxos que a atravessam.

Resolver o problema de forma exata não é viável. Por isso usa‑se uma **heurística**, que procura soluções próximas do ótimo sem garantir que encontra o ótimo.

Ficheiros:

| Ficheiro | Origem | Função |
|---|---|---|
| `lsroute_B.R` | adaptado do script dado | ciclo principal do MSLS |
| `GreedyRandomized.R` | **desenvolvido por nós** | constrói uma solução inicial |
| `BuildNeighbour.R` | fornecido | constrói uma solução vizinha |
| `Evaluate.R` | fornecido | devolve `c(atraso médio, carga máxima)` |

---

## 2. Teoria: as duas estratégias algorítmicas

Os slides de heurísticas (*heurmeth*) dividem os métodos heurísticos em duas estratégias:

1. **Construir uma solução de raiz:** aleatória, *greedy* ou *greedy randomized*.
2. **Obter uma solução melhor a partir de uma solução conhecida:** pesquisa local, tabu, *simulated annealing*, etc.

O **Multi‑Start Local Search (MSLS)** alterna as duas estratégias. Em cada ciclo:

- gera uma solução inicial **aleatorizada**, com *greedy randomized*;
- aplica‑lhe pesquisa local até chegar a um **mínimo local**;
- guarda o melhor mínimo local encontrado até ao momento.

A pesquisa local fica presa no mínimo local mais próximo do ponto de partida. Começar de pontos diferentes permite **explorar mínimos locais diferentes**, na esperança de encontrar o mínimo global (slides 75–76).

### 2.1 Caminhos candidatos demasiado numerosos: usar o Dijkstra

Nesta rede há mais de 200 caminhos por par OD, e testá‑los todos seria muito caro. Por isso, sempre que é preciso escolher o caminho de um fluxo, os slides 77–78 propõem:

1. atribuir a cada ligação um **custo adequado ao objetivo**;
2. correr o **Dijkstra** para obter o caminho de custo mínimo.

Como o objetivo é o **atraso**, o custo de cada ligação é o seu **atraso médio de Kleinrock**, calculado com os fluxos já instalados:

  cᵢⱼ = 1/(μ − λᵢⱼ) + dᵢⱼ   (se λᵢⱼ ≥ μ, cᵢⱼ = ∞)

Esta é a diferença essencial em relação à Solução A. Na Solução A o custo era só o comprimento em km. Aqui **o custo depende da carga**, por isso o Dijkstra desvia os fluxos de ligações congestionadas.

### 2.2 Algoritmo greedy randomized (`GreedyRandomized()`)

Slide 79, com a 1.ª alternativa de aleatorização do slide 69 (ordem aleatória dos fluxos):

```
começa sem caminhos atribuídos (λij = 0 em todas as ligações)
escolhe uma ordem aleatória para os fluxos            ← sample(1:numRoutes)
para cada fluxo, por essa ordem:
    custo de cada ligação = 1/(μ−λij) + propagação  (com os fluxos já instalados)
    caminho = Dijkstra(custos, origem, destino)
    instala a taxa do fluxo nas ligações do caminho
```

Um *greedy* puro, com a ordem dos fluxos fixa, daria sempre a mesma solução (slide 69). Ao processar os fluxos por uma ordem aleatória, cada ciclo do MSLS parte de um ponto diferente.

Correspondência com o código (`GreedyRandomized.R`):

| Passo | Código |
|---|---|
| Lista dos pares OD (mesma ordem que em `lsroute_A.R`) | `ODPairs` |
| Ordem aleatória | `Order = sample(1:numRoutes)` |
| Custo = atraso M/M/1 + propagação | `DelSys = 1/(Mu-Rates); DelSys[DelSys<0]=Inf; LinkDelays = DelSys + PropDelays` |
| Sem ligação → custo infinito | `LinkDelays[R==0] = Inf` |
| Dijkstra | `ShortestPath(LinkDelays, o, d)` |
| Instala o fluxo | `Rates[...] = Rates[...] + Tr[o,d]*1e6/8e3` |

A solução devolvida é uma **lista de caminhos**, em que cada caminho é um vetor de nós da origem até ao destino. É o formato que `Evaluate()` e `BuildNeighbour()` esperam: ambas obtêm a origem e o destino a partir do 1.º e do último elemento de cada caminho.

### 2.3 Pesquisa local: vizinhança e variante "melhor vizinho"

Uma **solução vizinha** difere da atual **no caminho de um único fluxo** (slide 71). A função `BuildNeighbour(Solução, i)` constrói‑a assim (slides 81–83):

1. retira o caminho do fluxo i;
2. recalcula as taxas e os atrasos das ligações sem esse fluxo;
3. corre o Dijkstra com custos iguais aos atrasos e reencaminha o fluxo i.

O novo caminho pode ser igual ao anterior.

Usa‑se a variante **best neighbour move** (slide 73):

- geram‑se os 272 vizinhos (um por fluxo) e escolhe‑se o de menor atraso;
- se esse vizinho for melhor do que a solução atual, passa a ser a nova solução e repete‑se o processo;
- se não for, chegou‑se a um **mínimo local** e a pesquisa local termina.

### 2.4 Soluções inválidas (carga > 1)

Uma ligação com ρ ≥ 1 torna a fila M/M/1 **instável**: o atraso é infinito e 1/(μ−λ) dá um valor negativo sem significado. Nem o *greedy* nem o `BuildNeighbour` impedem completamente esta situação. O custo é calculado com as taxas **antes** de instalar o fluxo, por isso uma ligação a 95 % ainda tem custo finito e pode receber um fluxo que a leve acima de 100 %.

Como pede o enunciado, o script **ignora**:

- os ciclos cuja solução inicial tem carga máxima > 1 (`next` no ciclo principal);
- os vizinhos com carga máxima > 1 (`next` no ciclo dos vizinhos).

Nas execuções feitas isto **nunca aconteceu** (0 de 100 ciclos). Os custos baseados no atraso já tendem a afastar os fluxos das ligações muito carregadas, porque 1/(μ−λ) cresce muito quando λ se aproxima de μ.

---

## 3. Correspondência entre o pseudocódigo (Anexo I) e `lsroute_B.R`

| Pseudocódigo | `lsroute_B.R` |
|---|---|
| `GlobalBest = Inf` | `GlobalBest = Inf` |
| `for n in 1:numIterations` | `for (iter in 1:numIterations)`, com 100 ciclos |
| `CurrentSolution = GreedyRandomized()` | `GreedyRandomized(R, Tr, L, Mu)` |
| `CurrentObjective = Evaluate(...)` | `Evaluate(...)[1]` é o atraso; `[2]` é a carga máxima, usada para validar |
| ciclo `while (rep)` com o melhor vizinho | idêntico, mais `if (carga > 1) next` |
| `if (NeighbourBest < CurrentObjective)` → mover, senão parar | idêntico, e conta o número de movimentos |
| atualização do `GlobalBest` | idêntico, e regista a evolução em `History` |

Alterações em relação ao `lsroute_B.R` dado:

- `set.seed(1)` para os resultados serem reproduzíveis;
- registo de cada ciclo (solução inicial, mínimo local, melhor global e número de movimentos) em `lsroute_B_history.csv`, e gráfico `lsroute_B_evolucao.png`;
- proteção caso nenhuma solução seja válida (`GlobalBestSolution` ficaria por definir);
- correção do rótulo "scenario C" para "scenario B";
- lista das ligações mais carregadas.

---

## 4. Resultados (100 ciclos, `set.seed(1)`, cerca de 67 s)

```
Iteracao   1: novo melhor global = 1.207542 ms
Iteracao   6: novo melhor global = 1.207431 ms
Iteracao  11: novo melhor global = 1.207345 ms

Maximum link load in scenario B = 0.864000
Average packet delay in scenario B = 1.207345 ms
```

### 4.1 Comparação com a Solução A

| Métrica | Solução A (km) | Solução B (MSLS) | Variação |
|---|---|---|---|
| **Atraso médio dos pacotes** | 2,055 ms | **1,207 ms** | **−41 %** |
| ↳ espera + transmissão | 0,918 ms | 0,069 ms | −92 % |
| ↳ propagação | 1,137 ms | 1,138 ms | +0,1 % |
| **Carga máxima** | 99,9 % (8→13) | **86,4 %** (13→8) | −13,5 p.p. |
| Carga média | 47,8 % | 47,6 % | ≈ |
| Ligações com carga > 80 % | 8 | 2 | |
| Atraso do pior fluxo | 10,36 ms (1→17) | 2,70 ms (16→1) | −74 % |
| Número médio de saltos | 2,74 | 2,71 | ≈ |
| Fluxos com caminho diferente do de A | — | **9 de 272** | |

**Interpretação:**

- **Bastou mudar 9 fluxos.** A Solução B é quase igual à A: 263 dos 272 fluxos continuam no caminho quilométrico mais curto. Os 9 fluxos desviados são os que tiravam a ligação 8→13 da saturação.
- **A propagação praticamente não muda (+0,001 ms)**, mas a componente de fila cai de 0,92 ms para 0,07 ms. Na Solução A, quase todo o atraso de fila vinha de uma única ligação a 99,9 %. Com ρ perto de 1, a curva 1/(μ−λ) é muito inclinada, e baixar ρ de 0,999 para 0,81 reduz o atraso nessa ligação de 8 ms para cerca de 42 µs.
- **A carga máxima também desce**, de 99,9 % para 86,4 %, embora não fosse o objetivo. Minimizar o atraso médio penaliza indiretamente as ligações muito carregadas, por causa do termo 1/(μ−λ).
- **O pior fluxo melhora ainda mais (−74 %).** O fluxo 1→17 deixa de passar por uma ligação saturada.
- A Solução B continua a ter ligações a cerca de 80–86 %. O objetivo era o atraso médio, e não equilibrar a carga. Garantir uma carga máxima abaixo de 70 % é o tema da alínea 4c.

### 4.2 Evolução com o número de ciclos

![Evolução do MSLS](lsroute_B_evolucao.png)

| Estatística (100 ciclos) | Solução inicial (greedy randomized) | Mínimo local (após pesquisa local) |
|---|---|---|
| Mínimo | 1,2131 ms | **1,2073 ms** |
| Mediana | 1,2462 ms | 1,2100 ms |
| Máximo | 2,0546 ms | 1,2109 ms |
| Desvio padrão | 0,203 ms | 0,0012 ms |

Movimentos da pesquisa local por ciclo: entre 2 e 9 (média de 5,3).

| Ciclos | 1 | 5 | 10 | 20 | 50 | 100 |
|---|---|---|---|---|---|---|
| Melhor global (ms) | 1,207542 | 1,207542 | 1,207431 | 1,207345 | 1,207345 | 1,207345 |

**Discussão:**

1. **O *greedy randomized* já dá boas soluções.** A maioria das soluções iniciais fica entre 1,21 e 1,31 ms, bem melhor do que a Solução A, porque o Dijkstra já usa custos baseados no atraso. Algumas ordens aleatórias dão soluções más, com cerca de 2,02–2,05 ms. Acontece quando os fluxos que passam por 8–13 são encaminhados antes de essa ligação estar carregada, e quando ela enche já não há forma de os desviar. No ciclo 79, a solução inicial é exatamente a Solução A (2,054604 ms).

2. **A pesquisa local corrige quase tudo.** Partindo de soluções iniciais com valores entre 1,21 e 2,05 ms, todos os mínimos locais caem num intervalo estreito, entre 1,2073 e 1,2109 ms. Mesmo começando na Solução A, a pesquisa local chega ao melhor valor em 9 movimentos.

3. **Há muitos mínimos locais.** Em 100 ciclos houve 24 mínimos locais distintos, como se vê no gráfico ampliado. É por isto que vale a pena o *multi‑start*: uma única pesquisa local pode ficar presa num mínimo local pior.

4. **A melhor solução global converge depressa e depois estabiliza.** O melhor global melhora nos ciclos 1, 6 e 11 e fica constante a partir daí (1,207345 ms). Este valor foi atingido em 13 dos 100 ciclos, ou seja, com uma probabilidade de cerca de 13 % por ciclo. A probabilidade de **não** o encontrar em n ciclos é cerca de 0,87ⁿ:

   | n | 10 | 20 | 50 |
   |---|---|---|---|
   | 0,87ⁿ | 25 % | 6 % | 0,1 % |

   Com 50 a 100 ciclos é praticamente certo encontrá‑lo. Mais ciclos só aumentam o tempo de execução, que é cerca de 0,7 s por ciclo.

5. **As melhorias são pequenas depois do 1.º ciclo.** A diferença entre o 1.º mínimo local e o melhor global é de apenas 0,0002 ms (0,02 %). Quase todo o ganho em relação à Solução A vem de usar o atraso como custo e de fazer a primeira pesquisa local. O *multi‑start* acrescenta um refinamento fino.

6. **Não há garantia de ótimo global.** O MSLS é uma heurística: 1,207345 ms é o melhor valor encontrado, mas nada prova que seja o ótimo do problema não bifurcado.

---

## 5. Conclusão

A heurística MSLS reduz o atraso médio dos pacotes em **41 %** (de 2,05 para 1,21 ms) e a carga máxima de **99,9 % para 86,4 %**, reencaminhando apenas 9 dos 272 fluxos. A lição principal é que, num encaminhamento com custos estáticos em km, uma única ligação perto da saturação pode dominar o atraso de toda a rede. Uma métrica de custo que depende da carga, como o atraso de Kleinrock dentro do Dijkstra, evita esse problema com um custo de propagação praticamente nulo.
