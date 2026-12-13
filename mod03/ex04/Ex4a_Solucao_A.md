# DDRS – Lab 3 – Exercício 4a: Solução A (encaminhamento pelo caminho quilométrico mais curto)

## 1. O problema

A rede MPLS do ISP tem **17 nós** e **54 ligações unidirecionais** (27 bidirecionais). Todas as ligações têm **1 Gb/s** de capacidade. Cada par origem‑destino (OD) é um fluxo, num total de 17×16 = **272 fluxos**, e cada fluxo tem de seguir **um único LSP**, ou seja, o encaminhamento é **não bifurcado**.

| Dado | Valor | No script |
|---|---|---|
| Capacidade das ligações, C | 1 Gb/s | `1e9` |
| Tamanho médio dos pacotes, L̄p | 1000 bytes = 8000 bits | `PktSize = 8e3` |
| Taxa de serviço, μ = C / L̄p | 125 000 pacotes/s | `Mu` |
| Velocidade de propagação | 3×10⁸ m/s | `c` |
| Tráfego total oferecido | 9799 Mb/s, ou seja, γ = 1 224 875 pacotes/s | `TotalRate` |

O objetivo do exercício 4 é **minimizar o atraso médio dos pacotes**. A Solução A é a referência simples com que depois se compara a heurística MSLS da alínea 4b.

---

## 2. Teoria usada

### 2.1 Encaminhamento: caminho mais curto (Dijkstra)

A Solução A encaminha cada fluxo pelo caminho de **menor comprimento em km**. Assim minimiza o **atraso de propagação** de cada fluxo, **sem ter em conta a carga das ligações**. É a primeira solução apresentada nos slides de heurísticas ("Example – one possible solution").

O caminho é calculado com o **algoritmo de Dijkstra** (`ShortestPath()`):

- os custos das ligações são os comprimentos `L[i,j]`;
- onde não há ligação (`R[i,j]=0`) o custo é `Inf`;
- o algoritmo dá permanência, em cada iteração, ao nó temporário com menor etiqueta, atualiza as etiquetas dos vizinhos e guarda o pai de cada nó;
- no fim, o caminho é reconstruído a partir do vetor de pais.

Como os custos são estáticos, ou seja, não dependem do tráfego, cada fluxo é encaminhado de forma independente dos outros. Mais à frente, as heurísticas usam este mesmo Dijkstra, mas com custos iguais aos **atrasos das ligações**, que dependem do tráfego.

### 2.2 Modelo de desempenho: aproximação de Kleinrock

Hipóteses do enunciado e da teoria (slides *pknet*):

- chegadas de Poisson;
- tamanhos de pacote exponenciais;
- buffers infinitos;
- **independência** entre o tamanho dos pacotes e os tempos entre chegadas em cada ligação.

A última hipótese é a **aproximação de Kleinrock**. Na realidade, a partir da 2.ª ligação de um caminho os tempos entre chegadas ficam correlacionados com o tamanho dos pacotes, por isso essas ligações já não são M/M/1. A aproximação assume que **cada ligação é uma fila M/M/1 independente**.

Para cada ligação (i,j), com taxa total λᵢⱼ (pacotes/s):

- **Carga:** ρᵢⱼ = λᵢⱼ / μ
- **Atraso médio na ligação** (espera + transmissão + propagação):

  Wᵢⱼ = 1 / (μ − λᵢⱼ) + dᵢⱼ ,   com dᵢⱼ = Lᵢⱼ[m] / 3×10⁸

- **Número médio de pacotes na ligação** (Lei de Little): Nᵢⱼ = λᵢⱼ · Wᵢⱼ

**Atraso médio dos pacotes na rede** (Little aplicada à rede inteira):

  W = (1/γ) · Σ λᵢⱼ Wᵢⱼ ,   com γ = Σ taxas dos fluxos

**Atraso médio de cada fluxo** = soma dos Wᵢⱼ das ligações do seu caminho.

O γ é a soma das taxas dos **fluxos**, e não das ligações. Um pacote que atravessa 3 ligações conta 3 vezes em Σλᵢⱼ, mas só uma vez em γ.

---

## 3. Correspondência entre teoria e código

| Teoria | Código (`lsroute_A.R`) |
|---|---|
| Custos de Dijkstra = km; `Inf` sem ligação | `Costs = L; Costs[R==0] = Inf` |
| Caminho mais curto de cada fluxo (i,j) | `ShortestPath(Costs, i, j)`; o último elemento é o custo e é retirado |
| λᵢⱼ = soma das taxas dos fluxos que passam em (i,j) | ciclo `for (k ...)`: `Rates[o,d] += Tr[i,j]*1e6/8e3` |
| ρᵢⱼ = λᵢⱼ/μ | `LinkLoads = Rates/Mu` |
| Wᵢⱼ = 1/(μ−λᵢⱼ) + dᵢⱼ | `LinkDelays = R*(1/(Mu-Rates) + L*1e3/3e8)` (multiplicar por `R` anula as posições sem ligação) |
| Nᵢⱼ = λᵢⱼWᵢⱼ | `LinkPackets = Rates*LinkDelays` |
| W = (1/γ) Σ Nᵢⱼ | `AverageDelay = sum(LinkPackets)/TotalRate` |

### Alterações em relação ao script dado

1. **Precedência no ciclo das ligações.** No original está `for (k in 1:lenRoute-1)`. Em R, isto é calculado como `(1:lenRoute)-1 = 0:(lenRoute-1)`. A iteração com `k=0` não faz nada, porque `thisRoute[0]` é vazio, e por isso o resultado sai **certo por acaso**. Corrigi para `1:(lenRoute-1)`, que é o que se pretende.
2. Acrescentei o cálculo da **carga média**, do **atraso por fluxo** e do pior fluxo, e a lista das **ligações mais carregadas**. Esta lista é útil para a alínea 4c, onde o enunciado diz para analisar a matriz `Rates`.
3. Acrescentei um **aviso se ρ ≥ 1**. Nesse caso a fila M/M/1 é instável e 1/(μ−λ) dá um valor negativo ou infinito, o que não tem significado físico. O script original não deteta esta situação.

O script original e a versão comentada dão exatamente os mesmos valores.

---

## 4. Resultados

```
Numero de nos = 17, numero de ligacoes = 54
Trafego total oferecido = 9799.0 Mb/s (1224875 pacotes/s)
Maximum link load in scenario A = 0.999000
Average link load in scenario A = 0.478407
Average packet delay in scenario A = 2.054604 ms
Worst flow average delay = 10.358721 ms (fluxo 1 -> 17, caminho 1-5-7-8-13-15-17)

Ligacoes mais carregadas:
   8 -> 13 : carga = 0.999 (999.0 Mb/s)
  13 ->  8 : carga = 0.977 (977.0 Mb/s)
   2 ->  3 : carga = 0.862 (862.0 Mb/s)
  13 -> 14 : carga = 0.851 (851.0 Mb/s)
   3 ->  6 : carga = 0.828 (828.0 Mb/s)
   8 ->  7 : carga = 0.827 (827.0 Mb/s)
  14 -> 13 : carga = 0.820 (820.0 Mb/s)
   7 ->  8 : carga = 0.818 (818.0 Mb/s)
```

| Métrica | Solução A |
|---|---|
| **Carga máxima das ligações** | **99,9 %** (ligação 8→13) |
| **Atraso médio dos pacotes** | **2,05 ms** |
| Carga média das ligações | 47,8 % |
| Atraso médio do pior fluxo | 10,36 ms (1→17) |
| Número médio de saltos por fluxo | 2,74 |

Decomposição do atraso médio:

| Componente | Valor |
|---|---|
| Espera + transmissão (M/M/1) | 0,92 ms |
| Propagação | 1,14 ms |
| Contribuição só da ligação 8→13 | **0,85 ms (≈ 41 % do total)** |

---

## 5. Discussão (para apresentar)

1. **A solução minimiza a propagação, mas ignora o congestionamento.** Como o Dijkstra usa custos fixos em km, todos os fluxos que têm caminhos curtos a passar pela mesma ligação acabam por usá‑la, sem considerar a sua carga. A carga fica muito desequilibrada: a média é de 48 %, mas 8 ligações estão acima de 80 %.

2. **A ligação 8→13 está praticamente saturada (ρ = 0,999).** Recebe 999 Mb/s em 1000 Mb/s. Numa M/M/1, o atraso 1/(μ−λ) = 1/(125 000 − 124 875) = **8 ms** só nessa ligação, que é 1000 vezes o tempo de transmissão de um pacote (8 µs). Por isso uma única ligação é responsável por cerca de 41 % do atraso médio da rede, e o pior fluxo (1→17, que passa por 8→13) chega aos 10,4 ms.

3. **A solução é frágil.** Um aumento de apenas 0,1 % no tráfego dos fluxos que usam 8→13 levaria a ρ ≥ 1 e a fila deixaria de ser estável. A solução não tem margem para crescimento de tráfego.

4. **Há margem para melhorar.** A ligação 8→13 é o eixo entre a zona central e a zona leste da rede (13, 14, 15, 16, 17). Desviar alguns fluxos por caminhos alternativos um pouco mais longos (por exemplo, por 11→14 ou 9→10→15) aumenta ligeiramente a propagação, mas reduz muito a espera. É isto que a heurística MSLS da alínea 4b faz: usa como custos do Dijkstra os **atrasos das ligações** calculados com o tráfego já instalado, e não os km.

---

## 6. Nota sobre os dados

Em R, `matrix(c(...), nrow=17)` preenche os valores **por coluna**. Por isso `Tr[i,j]` corresponde à *linha j, coluna i* do texto do ficheiro `lsroute_aux.R`, ou seja, fica transposta em relação ao comentário do ficheiro. `R` e `L` são simétricas e não são afetadas. Verifiquei que usar `t(Tr)` dá **exatamente os mesmos resultados** (carga máxima 0,999 e atraso médio 2,0546 ms). Isto acontece porque, numa topologia simétrica, o caminho mais curto de j para i é o inverso do de i para j, e o problema fica apenas espelhado.
