# DDRS – Lab 3 – Exercício 4c: atraso mínimo com carga máxima < 70 %

## 1. O que se pede

Usar o MSLS da alínea 4b para obter uma solução que:

- **minimize o atraso médio dos pacotes**;
- tenha **carga máxima das ligações abaixo de 70 %**;
- só **aumente capacidades de ligações**, e **o menos possível**.

O enunciado sugere analisar a matriz `Rates` para identificar as ligações mais carregadas.

Ficheiros:

| Ficheiro | Papel |
|---|---|
| `lsroute_C.R` | script da alínea 4c |
| `GreedyRandomized.R` | ganhou um argumento opcional `LoadLimit` (por omissão `Inf`, o que mantém o comportamento da 4b: confirmei que a 4b continua a dar 1,207345 ms) |
| `BuildNeighbour.R`, `Evaluate.R` | fornecidos, **sem alterações** |

---

## 2. Ponto de partida: a Solução B não serve

Na Solução B há **16 ligações acima de 70 %**. A mais carregada, 13→8, está a 86,4 %, e a maior parte das outras está entre 73 % e 79 %. Minimizar o atraso médio tende a **igualar as cargas** em torno de 75–80 %. A razão é que, no ótimo, o atraso marginal de todos os caminhos usados é parecido, por isso não sobra nenhuma ligação "folgada".

Restrições de capacidade dos nós (corte à volta de cada nó). A 70 %, um nó com grau g pode enviar no máximo 0,7·g Gb/s:

| Nó | Grau | Tráfego que sai | Tráfego que entra | Limite a 70 % |
|---|---|---|---|---|
| **14** | **2** | **1365 Mb/s** | **1345 Mb/s** | **1400 Mb/s** |
| 2 | 3 | 1310 | 1408 | 2100 |
| 6 | 5 | 1369 | 1424 | 3500 |

O **nó 14** só tem duas ligações (para 11 e para 13) e é origem e destino de muito tráfego. Ocupa **97,5 % do seu limite de 70 %** só com o tráfego que gera e recebe. É o gargalo estrutural da rede. Enumerei os 65 535 cortes possíveis da rede e o pior é precisamente o corte à volta do nó 14, onde a carga mínima possível é de 68,25 %. O corte seguinte separa a zona leste {10, 12–17} do resto, com 64,4 %.

Como a carga mínima teórica (68,25 %) é inferior a 70 %, os cortes **não provam** que seja preciso acrescentar capacidade. Mas com encaminhamento não bifurcado, fluxos indivisíveis e o objetivo de minimizar o atraso, a folga à volta do nó 14 é tão pequena que, na prática, o MSLS não encontra solução a 1 Gb/s.

---

## 3. Teoria aplicada

### 3.1 Restrição de carga dentro do MSLS

Na alínea 4b, o enunciado pedia para ignorar as soluções com carga máxima > 1 (instáveis). Aqui o mesmo mecanismo passa a usar o **limite de 0,7**:

| Elemento do MSLS | 4b | 4c |
|---|---|---|
| Solução inicial | ignorada se carga > 1 | ignorada se carga ≥ 0,7 |
| Vizinho | ignorado se carga > 1 | ignorado se carga ≥ 0,7 |
| `GreedyRandomized` | custo = atraso de Kleinrock | igual, **com proteção**: se λᵢⱼ + λ_fluxo > 0,7·μᵢⱼ, a ligação fica com custo ∞ no Dijkstra |

A proteção no *greedy* resolve o problema referido na nota da 4b: o *greedy* não tinha proteção contra sobrecarga, porque o custo é calculado com as taxas **antes** de instalar o fluxo. Com a proteção, o Dijkstra só escolhe caminhos onde o fluxo cabe abaixo de 70 %. Se não existir nenhum caminho assim, o fluxo é encaminhado sem proteção e a solução é depois rejeitada pela verificação da carga.

Isto equivale a resolver o problema de **minimização do atraso sujeito a ρᵢⱼ < 0,7**. A pesquisa local só se move entre soluções admissíveis.

### 3.2 Capacidades diferentes por ligação

Com capacidades diferentes, μ passa a ser uma **matriz**: μᵢⱼ = Cᵢⱼ / L̄p. As fórmulas de Kleinrock ficam iguais, só que ligação a ligação:

  ρᵢⱼ = λᵢⱼ/μᵢⱼ,   Wᵢⱼ = 1/(μᵢⱼ − λᵢⱼ) + dᵢⱼ

Em R, `Rates/Mu` e `1/(Mu-Rates)` com `Mu` matricial são calculados elemento a elemento. Por isso **`Evaluate()` e `BuildNeighbour()` funcionam sem qualquer alteração**: basta passar‑lhes a matriz.

### 3.3 Dimensionamento iterativo (mínimo de capacidade)

```
Cap = 1 Gb/s em todas as ligações
repetir:                                                     (Fase 1)
    correr o MSLS com limite 70 %
    se encontrou solução admissível → parar
    senão: pegar na solução inicial "menos inviável"
           (a que precisaria de menos capacidade extra),
           analisar a sua matriz Rates e, em cada ligação com ρ ≥ 0,7,
           pôr Cᵢⱼ = menor múltiplo de 10 Mb/s com λᵢⱼ/Cᵢⱼ < 0,7
reduzir capacidades:                                         (Fase 2)
    para o encaminhamento obtido, cada ligação aumentada só precisa de λᵢⱼ/0,7;
    reduzir e confirmar com o MSLS (até 3 tentativas)
repetir as fases 1 e 2 dez vezes (o processo é aleatório) e escolher a de menor capacidade extra
Fase 3: com essas capacidades, MSLS de 100 ciclos para minimizar o atraso
```

Isto corresponde à indicação do enunciado de *analisar a matriz `Rates` para identificar as ligações mais carregadas*. Só se aumentam as ligações que estão acima de 70 %, e só o necessário.

---

## 4. Uma primeira abordagem que **não** funciona bem (e porquê)

A primeira ideia, mais simples, foi usar o MSLS **sem restrição** (só carga ≤ 1), ver que ligações ficam acima de 70 % e aumentá‑las.

Resultado: foram precisas 4 rondas, com **+2660 Mb/s** no final (cerca de 15 ligações aumentadas) e um atraso de 1,187 ms.

A razão é o **efeito de atração**. Quando se aumenta a capacidade de uma ligação, o seu atraso 1/(μ−λ) desce. Como o MSLS minimiza o atraso, passa a encaminhar **mais fluxos** por essa ligação, e ela volta a ficar acima de 70 %. Por exemplo, a ligação 8→13 passou de 810 Mb/s na Solução B para 971 Mb/s depois de ser aumentada para 1390 Mb/s. Cada aumento de capacidade é parcialmente "comido" por tráfego novo.

Com a **restrição dentro do MSLS** (secção 3.1), o algoritmo procura o menor atraso **entre as soluções que respeitam os 70 %**. A capacidade extra deixa de ser comida por tráfego novo e passa a ser só a mínima necessária.

---

## 5. Resultados (`set.seed(1)`, cerca de 66 s)

Variabilidade entre as 10 execuções do dimensionamento:

```
Execucao  1: capacidade extra =  390 Mb/s, atraso = 1.2858 ms
Execucao  2: capacidade extra =  240 Mb/s, atraso = 1.2665 ms
Execucao  3: capacidade extra =  330 Mb/s, atraso = 1.3022 ms
Execucao  4: capacidade extra =  410 Mb/s, atraso = 1.2910 ms
Execucao  5: capacidade extra =  370 Mb/s, atraso = 1.3063 ms
Execucao  6: capacidade extra =  200 Mb/s, atraso = 1.3266 ms   <- escolhida
Execucao  7: capacidade extra =  310 Mb/s, atraso = 1.2913 ms
Execucao  8: capacidade extra =  510 Mb/s, atraso = 1.2605 ms
Execucao  9: capacidade extra =  270 Mb/s, atraso = 1.2808 ms
Execucao 10: capacidade extra =  480 Mb/s, atraso = 1.3011 ms
Fase 3 (100 ciclos): atraso 1.3266 -> 1.3109 ms
```

### 5.1 Solução proposta

**Capacidade a acrescentar: +200 Mb/s no total** (0,4 % dos 54 Gb/s da rede), **só nas 4 ligações do nó 14**:

| Ligação | Capacidade | Aumento | Taxa | Carga |
|---|---|---|---|---|
| 11 → 14 | 1060 Mb/s | +60 | 734 Mb/s | 69,2 % |
| 14 → 11 | 1090 Mb/s | +90 | 754 Mb/s | 69,2 % |
| 13 → 14 | 1020 Mb/s | +20 | 702 Mb/s | 68,8 % |
| 14 → 13 | 1030 Mb/s | +30 | 702 Mb/s | 68,2 % |

Ligações mais carregadas na solução final: todas ficam abaixo de 70 % (máximo de 69,8 % em 7→8).

### 5.2 Comparação das três soluções

| Métrica | A (km) | B (MSLS) | **C (MSLS, ρ < 70 %)** |
|---|---|---|---|
| Atraso médio | 2,055 ms | 1,207 ms | **1,311 ms** |
| ↳ espera + transmissão | 0,918 ms | 0,069 ms | 0,060 ms |
| ↳ propagação | 1,137 ms | 1,138 ms | 1,251 ms |
| **Carga máxima** | 99,9 % | 86,4 % | **69,8 %** |
| Carga média | 47,8 % | 47,6 % | 51,1 % |
| Pior fluxo | 10,36 ms | 2,70 ms | 4,38 ms |
| Capacidade extra | 0 | 0 | **+200 Mb/s** |

---

## 6. Discussão (para apresentar)

1. **A capacidade extra concentra‑se onde a análise de cortes previa.** Os únicos aumentos são nas ligações do nó 14, que é o gargalo estrutural da rede: grau 2 e cerca de 1,36 Gb/s de tráfego próprio em cada sentido, contra 1,4 Gb/s disponíveis a 70 %. Nas restantes ligações, os 70 % conseguem‑se **apenas com reencaminhamento**, sem capacidade adicional.

2. **Porque é preciso mais do que o limite teórico.** Pelo nó 14 passam fluxos em trânsito (cerca de 90 Mb/s, por exemplo 11→13 por 11‑14‑13). Passam por ali porque 11‑14‑13 (205 km) é mais curto do que 11‑8‑13 (215 km), e o objetivo continua a ser o atraso. Além disso, os fluxos são **indivisíveis** (encaminhamento não bifurcado), por isso não é possível repartir os 1365 Mb/s exatamente a meias entre as duas ligações.

3. **Custo da restrição: o atraso sobe de 1,207 ms (B) para 1,311 ms (C), +8,6 %.** A componente de fila até **desce** um pouco (0,069 → 0,060 ms), porque as cargas ficam mais baixas e mais equilibradas. Mas para manter todas as ligações abaixo de 70 % há fluxos desviados para caminhos **mais longos**, e a propagação sobe 0,11 ms. A carga média também sobe (47,6 → 51,1 %), sinal de que há mais tráfego em caminhos com mais saltos.

4. **Compromisso atraso versus robustez** (como no exemplo dos slides 62–63). A Solução C tem pelo menos 30 % de folga em todas as ligações, por isso é muito mais **robusta ao crescimento imprevisto do tráfego** do que a B (86 %) e sobretudo do que a A (99,9 %). Em troca, aceita um atraso médio um pouco maior e um pior fluxo mais lento.

5. **Restringir dentro do algoritmo, e não só no fim.** Aumentar capacidades a partir de uma solução não restringida obrigou a +2660 Mb/s, por causa do efeito de atração. Impor a restrição dentro do MSLS levou a +200 Mb/s, **13 vezes menos**.

6. **Limitações.** O método é heurístico e o resultado varia entre execuções (+200 a +510 Mb/s), por isso fazem‑se 10 execuções e guarda‑se a melhor. Os aumentos foram feitos **por sentido**, com granularidade de 10 Mb/s. Se os circuitos tiverem de ser simétricos, ou se houver módulos de capacidade fixos (por exemplo 1 → 2,5 → 10 Gb/s), aumenta‑se o maior dos dois sentidos, ou arredonda‑se para o módulo seguinte, nas ligações 11–14 e 13–14. Os cortes não excluem que exista um encaminhamento a 1 Gb/s com carga < 70 %, mas esse encaminhamento teria de sacrificar o atraso e não é o que o MSLS procura.
