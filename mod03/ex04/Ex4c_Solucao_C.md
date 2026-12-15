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

Na Solução B há **16 ligações acima de 70 %**. A mais carregada, 13→8, está a 86,4 %, e a maior parte das outras está entre 73 % e 79 %. Minimizar o atraso médio tende a **igualar as cargas** em torno de 75–80 %, por isso não sobra nenhuma ligação "folgada".

Restrições de capacidade dos nós (corte à volta de cada nó). A 70 %, um nó com grau g pode enviar no máximo 0,7·g Gb/s:

| Nó | Grau | Tráfego que sai | Tráfego que entra | Limite a 70 % |
|---|---|---|---|---|
| **14** | **2** | **1365 Mb/s** | **1345 Mb/s** | **1400 Mb/s** |
| 2 | 3 | 1310 | 1408 | 2100 |
| 6 | 5 | 1369 | 1424 | 3500 |

O **nó 14** só tem duas ligações (para 11 e para 13) e ocupa **97,5 % do seu limite de 70 %** só com o tráfego que gera e recebe. É o gargalo estrutural da rede. Enumerei os 65 535 cortes possíveis e o pior é precisamente o corte à volta do nó 14, onde a carga mínima possível é de 68,25 %.

Como 68,25 % é inferior a 70 %, os cortes **não provam** que seja preciso acrescentar capacidade. Mas com fluxos indivisíveis (encaminhamento não bifurcado) e o objetivo de minimizar o atraso, a folga à volta do nó 14 é tão pequena que, na prática, o MSLS não encontra solução a 1 Gb/s.

---

## 3. Teoria aplicada

### 3.1 Restrição de carga dentro do MSLS

Na 4b, o enunciado pedia para ignorar soluções com carga > 1. Aqui usa‑se o mesmo mecanismo com o **limite de 0,7**:

| Elemento do MSLS | 4b | 4c |
|---|---|---|
| Solução inicial | ignorada se carga > 1 | ignorada se carga ≥ 0,7 |
| Vizinho | ignorado se carga > 1 | ignorado se carga ≥ 0,7 |
| `GreedyRandomized` | custo = atraso de Kleinrock | igual, **com proteção**: se λᵢⱼ + λ_fluxo > 0,7·μᵢⱼ, a ligação fica com custo ∞ no Dijkstra |

A proteção resolve o problema referido na nota da 4b: o *greedy* não tinha proteção contra sobrecarga, porque o custo é calculado com as taxas **antes** de instalar o fluxo. Se não existir nenhum caminho que respeite o limite, o fluxo é encaminhado sem proteção e a solução é depois rejeitada pela verificação da carga.

Isto equivale a **minimizar o atraso sujeito a ρᵢⱼ < 0,7**. A pesquisa local só se move entre soluções admissíveis.

### 3.2 Capacidades diferentes por ligação

Com capacidades diferentes, μ passa a ser uma **matriz**: μᵢⱼ = Cᵢⱼ / L̄p. As fórmulas de Kleinrock ficam iguais, só que ligação a ligação:

  ρᵢⱼ = λᵢⱼ/μᵢⱼ,   Wᵢⱼ = 1/(μᵢⱼ − λᵢⱼ) + dᵢⱼ

Em R, `Rates/Mu` e `1/(Mu-Rates)` com `Mu` matricial são calculados elemento a elemento, por isso **`Evaluate()` e `BuildNeighbour()` funcionam sem alterações**.

### 3.3 Dimensionamento iterativo: uma ligação de cada vez

```
Cap = 1 Gb/s em todas as ligações
repetir:                                                     (Fase 1)
    correr o MSLS com limite 70 %
    se encontrou solução admissível → parar
    senão: pegar na solução "menos inviável" (a que precisaria de menos capacidade extra),
           analisar a sua matriz Rates,
           aumentar SÓ A LIGAÇÃO MAIS CARREGADA para o menor múltiplo de 10 Mb/s com ρ < 0,7
           e voltar a correr o MSLS
reduzir capacidades:                                         (Fase 2)
    para o encaminhamento obtido, cada ligação aumentada só precisa de λᵢⱼ/0,7;
    reduzir e confirmar com o MSLS (até 3 tentativas)
repetir as fases 1 e 2 dez vezes (o processo é aleatório) e escolher a de menor capacidade extra
Fase 3: com essas capacidades, MSLS de 100 ciclos para minimizar o atraso
```

**Porquê uma ligação de cada vez.** Aumentar a capacidade de uma ligação muda o encaminhamento: o MSLS volta a correr e pode desviar fluxos, **baixando a carga de outras ligações** que estavam acima de 70 %. Se se aumentarem todas as ligações acima de 70 % de uma só vez, algumas desses aumentos acabam por ser desnecessários. Aumentando só a mais carregada e reavaliando a rede, só se acrescenta capacidade onde ela é mesmo precisa.

| Estratégia na Fase 1 | Melhor das 10 execuções | Gama nas 10 execuções | Ligações aumentadas | Atraso |
|---|---|---|---|---|
| Todas as ligações ≥ 70 % de uma vez | +200 Mb/s | 200–510 Mb/s | 4 (11↔14, 13↔14) | 1,311 ms |
| **Só a mais carregada de cada vez** | **+170 Mb/s** | **170–390 Mb/s** | **2 (11↔14)** | **1,295 ms** |

Com a reavaliação depois de cada aumento, as ligações 13↔14 deixam de precisar de capacidade extra: ao aumentar a 11↔14, o tráfego reorganiza‑se e a 13↔14 fica abaixo de 70 % (13→14 a 69,0 %).

---

## 4. Uma abordagem que **não** funciona: aumentar sem restringir o MSLS

A primeira ideia, mais simples, foi usar o MSLS **sem restrição** (só carga ≤ 1), ver que ligações ficam acima de 70 % e aumentá‑las.

Resultado: **+2660 Mb/s** em cerca de 15 ligações, com um atraso de 1,187 ms.

A razão é o **efeito de atração**. Quando se aumenta a capacidade de uma ligação, o seu atraso 1/(μ−λ) desce. Como o MSLS minimiza o atraso, passa a encaminhar **mais fluxos** por essa ligação, e ela volta a ficar acima de 70 %. Por exemplo, a ligação 8→13 passou de 810 Mb/s na Solução B para 971 Mb/s depois de ser aumentada para 1390 Mb/s.

Com a **restrição dentro do MSLS** (secção 3.1), o algoritmo procura o menor atraso **entre as soluções que respeitam os 70 %**, e a capacidade extra deixa de ser comida por tráfego novo.

---

## 5. Resultados (`set.seed(1)`, cerca de 78 s)

```
Execucao  1: capacidade extra =  280 Mb/s, atraso = 1.3090 ms
Execucao  2: capacidade extra =  170 Mb/s, atraso = 1.2953 ms   <- escolhida
Execucao  3: capacidade extra =  390 Mb/s, atraso = 1.3152 ms
Execucao  4: capacidade extra =  390 Mb/s, atraso = 1.3118 ms
Execucao  5: capacidade extra =  230 Mb/s, atraso = 1.2985 ms
Execucao  6: capacidade extra =  220 Mb/s, atraso = 1.3214 ms
Execucao  7: capacidade extra =  330 Mb/s, atraso = 1.2659 ms
Execucao  8: capacidade extra =  180 Mb/s, atraso = 1.3231 ms
Execucao  9: capacidade extra =  350 Mb/s, atraso = 1.3347 ms
Execucao 10: capacidade extra =  230 Mb/s, atraso = 1.2878 ms
Fase 3 (100 ciclos): atraso 1.2953 -> 1.2953 ms
```

### 5.1 Solução proposta

**Capacidade a acrescentar: +170 Mb/s no total** (0,3 % dos 54 Gb/s da rede), **só na ligação 11↔14**:

| Ligação | Capacidade | Aumento | Taxa | Carga |
|---|---|---|---|---|
| 11 → 14 | 1070 Mb/s | +70 | 748 Mb/s | 69,9 % |
| 14 → 11 | 1100 Mb/s | +100 | 769 Mb/s | 69,9 % |

Ligações mais carregadas na solução final: 14→11 e 11→14 (69,9 %), 9↔8 (69,9 %), 7→8 (69,6 %), 6→3 (69,1 %), 2→3 (69,0 %), 13→14 (69,0 %). Todas ficam abaixo de 70 %, e muitas ficam mesmo no limite, o que mostra que a restrição está ativa em várias zonas da rede.

### 5.2 Comparação das três soluções

| Métrica | A (km) | B (MSLS) | **C (MSLS, ρ < 70 %)** |
|---|---|---|---|
| Atraso médio | 2,055 ms | 1,207 ms | **1,295 ms** |
| ↳ espera + transmissão | 0,918 ms | 0,069 ms | 0,057 ms |
| ↳ propagação | 1,137 ms | 1,138 ms | 1,239 ms |
| **Carga máxima** | 99,9 % | 86,4 % | **69,9 %** |
| Carga média | 47,8 % | 47,6 % | 50,0 % |
| Pior fluxo | 10,36 ms | 2,70 ms | 4,67 ms |
| Capacidade extra | 0 | 0 | **+170 Mb/s** |

---

## 6. Discussão (para apresentar)

1. **A capacidade extra fica onde a análise de cortes previa.** O único aumento é numa ligação do nó 14, que é o gargalo estrutural da rede: grau 2 e cerca de 1,36 Gb/s de tráfego próprio em cada sentido, contra 1,4 Gb/s disponíveis a 70 %. Em todas as restantes ligações, incluindo 13↔14, os 70 % conseguem‑se **apenas com reencaminhamento**.

2. **Porque é preciso mais do que o limite teórico.** Pelo nó 14 passam fluxos em trânsito (cerca de 90 Mb/s, por exemplo 11→13 por 11‑14‑13). Passam por ali porque 11‑14‑13 (205 km) é mais curto do que 11‑8‑13 (215 km), e o objetivo continua a ser o atraso. Além disso, os fluxos são **indivisíveis**, por isso não é possível repartir exatamente o tráfego do nó 14 entre as duas ligações.

3. **Aumentar uma ligação de cada vez e reavaliar.** Depois de cada aumento, o reencaminhamento pode aliviar outras ligações sobrecarregadas. Aumentar todas as ligações acima de 70 % de uma só vez levou a +200 Mb/s em 4 ligações; um a um levou a +170 Mb/s em 2 ligações. Para minimizar a capacidade, os aumentos devem ser **incrementais**.

4. **Custo da restrição: o atraso sobe de 1,207 ms (B) para 1,295 ms (C), +7,3 %.** A componente de fila até **desce** (0,069 → 0,057 ms), porque as cargas ficam mais baixas. Mas há fluxos desviados para caminhos **mais longos**, e a propagação sobe cerca de 0,10 ms.

5. **Compromisso atraso versus robustez** (como no exemplo dos slides 62–63). A Solução C tem pelo menos 30 % de folga em todas as ligações e é muito mais **robusta ao crescimento imprevisto do tráfego** do que a B (86 %) ou a A (99,9 %). Em troca, aceita um atraso médio um pouco maior.

6. **Restringir dentro do algoritmo, e não só no fim.** Aumentar capacidades a partir de uma solução não restringida obrigou a +2660 Mb/s, por causa do efeito de atração. Com a restrição dentro do MSLS bastaram +170 Mb/s, **cerca de 16 vezes menos**.

7. **Limitações.**
   - O método é heurístico e o resultado varia entre execuções (+170 a +390 Mb/s), por isso fazem‑se 10 execuções e guarda‑se a melhor.
   - Os aumentos foram feitos **por sentido**, com granularidade de 10 Mb/s. Se os circuitos tiverem de ser simétricos, a 11–14 fica com 1100 Mb/s nos dois sentidos (+200 Mb/s). Com módulos de capacidade fixos, arredonda‑se para o módulo seguinte.
   - Os cortes não excluem que exista um encaminhamento a 1 Gb/s com carga < 70 %, mas esse encaminhamento teria de sacrificar o atraso e não é o que o MSLS procura.
