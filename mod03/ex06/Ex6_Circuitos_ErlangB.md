# DDRS – Lab 3 – Exercício 6: dimensionamento de circuitos alugados (Erlang‑B)

## 1. O problema

Um operador aluga **K circuitos** a uma empresa de telecomunicações e quer escolher K de forma a **maximizar a receita líquida por minuto**:

  receita das chamadas transportadas − custo de aluguer dos circuitos

| Dado | Valor |
|---|---|
| Chegadas de chamadas | Poisson, λ = 2 chamadas/min |
| Duração das chamadas | exponencial, 1/μ = 5 min |
| Tarifa | r = 5 cêntimos/min |
| Aluguer | D = 10 000 €/ano/circuito, ou seja, d = 100·D/(365·24·60) = **1,9026 cêntimos/min/circuito** |

---

## 2. Teoria: sistema de perdas M/M/K/K

Uma chamada que chega quando os K circuitos estão ocupados é **bloqueada e perdida**. Não há fila de espera. O sistema é uma **M/M/K/K**:

- chegadas de Poisson;
- serviço exponencial;
- K servidores (os circuitos);
- capacidade total K, ou seja, sem lugares de espera.

**Tráfego oferecido** (em Erlang): a = λ/μ = 2 × 5 = **10 Erlang**. É o número médio de circuitos que estariam ocupados se houvesse circuitos ilimitados.

**Probabilidade de bloqueio**, dada pela fórmula de **Erlang‑B**. Pelas propriedades PASTA, uma chegada de Poisson vê o sistema no seu estado estacionário, por isso o bloqueio é a probabilidade de o sistema estar cheio, P(K ocupados):

  B(K, a) = (aᴷ/K!) / Σ_{k=0..K} (aᵏ/k!)

Na prática calcula‑se pela **recursão**, que é numericamente estável, ao contrário de aᴷ/K!, que dá *overflow* para K grande:

  B(0, a) = 1,   B(k, a) = a·B(k−1, a) / (k + a·B(k−1, a))

A fórmula de Erlang‑B é **insensível à distribuição da duração**: só depende da duração média. O resultado vale para quaisquer durações, desde que as chegadas sejam de Poisson.

**Tráfego transportado:** a_c = a·(1 − B). É o número médio de circuitos ocupados e também o número médio de minutos de chamada faturados por minuto.

**Receita líquida por minuto:**

  **N(K) = r·a·(1 − B(K, a)) − d·K**

- O primeiro termo cresce com K, mas cada vez menos, porque B decresce e se aproxima de 0.
- O segundo termo cresce linearmente com K.

Por isso N(K) tem um máximo.

**Critério marginal:** compensa acrescentar o circuito K+1 enquanto o ganho em receita for maior do que o custo do circuito:

  r·a·[B(K) − B(K+1)] > d

---

## 3. Correspondência entre teoria e código (`ex6.R`)

| Teoria | Código |
|---|---|
| a = λ/μ | `a = lambda * h` |
| d = 100·D/(365·24·60) | `d = 100 * D / (365 * 24 * 60)` |
| Recursão de Erlang‑B | `ErlangB(K, a)` |
| a_c = a(1−B) | `Carried = a * (1 - B)` |
| N(K) = r·a_c − d·K | `Net = Revenue - Cost` |
| K ótimo = argmax N(K) | `Kopt = K[which.max(Net)]` |

---

## 4. Resultados

| K | B | Transportado (Erl) | Receita (c/min) | Custo (c/min) | **Líquida (c/min)** |
|---|---|---|---|---|---|
| 10 | 21,46 % | 7,854 | 39,27 | 19,03 | 20,245 |
| 11 | 16,32 % | 8,368 | 41,84 | 20,93 | 20,910 |
| **12** | **11,97 %** | **8,803** | **44,01** | **22,83** | **21,182** |
| 13 | 8,43 % | 9,157 | 45,78 | 24,73 | 21,049 |
| 14 | 5,68 % | 9,432 | 47,16 | 26,64 | 20,523 |
| 15 | 3,65 % | 9,635 | 48,18 | 28,54 | 19,636 |
| 18 | 0,71 % | 9,929 | 49,64 | 34,25 | 15,396 |

- **K ótimo = 12 circuitos**
- **Receita líquida máxima = 21,18 cêntimos/min**, cerca de 111 300 €/ano
- **Probabilidade de bloqueio = 11,97 %**
- Utilização dos circuitos = 8,80 / 12 = 73 %

Verificação pelo critério marginal:

| Circuito acrescentado | Ganho marginal | Comparação com d | Decisão |
|---|---|---|---|
| 12.º | 2,175 c/min | > d = 1,903 | compensa |
| 13.º | 1,770 c/min | < d | já não compensa |

![Receita líquida e bloqueio](ex6_receita.png)

---

## 5. O bloqueio é aceitável?

**Não.** Com 12 % de chamadas bloqueadas, **cerca de 1 em cada 8 chamadas falha**. Os objetivos de grau de serviço usuais em telefonia são **1 %**, ou no máximo 2–5 %. A solução que maximiza a receita imediata é má para os clientes, e a longo prazo isso traduz‑se em reclamações e perda de clientes, algo que o modelo não contabiliza.

Quanto custa cumprir um objetivo de grau de serviço:

| Objetivo | K necessário | B | Receita líquida | Perda face ao ótimo |
|---|---|---|---|---|
| B ≤ 5 % | 15 | 3,65 % | 19,64 c/min | −1,55 c/min (−7 %) |
| **B ≤ 1 %** | **18** | **0,71 %** | **15,40 c/min** | **−5,79 c/min (−27 %)** |
| B ≤ 0,1 % | 21 | 0,09 % | 10,00 c/min | −11,18 c/min (−53 %) |

## 6. Medidas possíveis

1. **Impor o grau de serviço como restrição** e maximizar a receita sujeita a B ≤ B_alvo. Para B ≤ 1 % são 18 circuitos: o operador continua com lucro (15,4 c/min), mas 27 % menor.

2. **Renegociar o custo de aluguer** ou mudar de fornecedor. Um d mais baixo desloca o ótimo para mais circuitos: com d/2 o ótimo passa a K = 15 (B = 3,65 %), e com d/4 a K = 16 (B = 2,2 %).

3. **Aumentar a tarifa.** Com 7,5 c/min o ótimo é K = 14 (B = 5,7 %), e com 10 c/min é K = 15 (B = 3,65 %). Mesmo com tarifas muito altas, o ótimo puramente económico fica em cerca de 2 % de bloqueio. **Só o preço não garante 1 %**, e por isso a medida 1 é necessária.

4. **Agregar tráfego (economia de escala do Erlang‑B).** Para o mesmo bloqueio, a utilização dos circuitos cresce com o tráfego oferecido. Para B ≤ 1 %:

   | a (Erlang) | K | Utilização |
   |---|---|---|
   | 10 | 18 | 55 % |
   | 20 | 30 | 66 % |
   | 50 | 64 | 78 % |
   | 100 | 117 | 85 % |

   Partilhar os circuitos com outro tráfego, ou juntar grupos de circuitos pequenos num grupo maior, reduz o custo por chamada transportada.

5. **Encaminhamento alternativo (*overflow*).** As chamadas bloqueadas nos K circuitos alugados podem ser encaminhadas para outra rota ou outro fornecedor, pago por utilização. Dimensiona‑se o grupo principal com bloqueio alto, que é o economicamente ótimo, e o tráfego de *overflow*, que é pequeno, vai pela rota alternativa.

---

## 7. Conclusão

A maximização da receita líquida leva a **K = 12 circuitos**, com 21,18 c/min de lucro, mas com **12 % de bloqueio**, o que é inaceitável para um serviço telefónico. O ótimo económico de curto prazo e a qualidade de serviço estão em conflito. Este conflito resolve‑se impondo um grau de serviço (por exemplo, K = 18 para B < 1 %), reduzindo custos ou tarifando de outra forma, e aproveitando a economia de escala da agregação de tráfego.
