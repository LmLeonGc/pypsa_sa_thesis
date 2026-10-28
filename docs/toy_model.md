# Modelo de juguete andino (CO–EC–PE)

**Archivos:** `notebooks/10_toy_andes.ipynb` (versión paso a paso) · resultados en `output/toy/`
**Estado:** primera corrida hecha el 2026-10-28 (sección 10). Predicciones registradas para la siguiente (sección 12).

> ⚠️ Todos los parámetros del modelo son valores redondos e ilustrativos, elegidos para que los mecanismos se vean. **No son datos y no se citan.** Lo que sí se usa del toy son los *mecanismos* y las *lecciones de diseño*.

---

## 0. Índice

1. Para qué sirve un modelo de juguete
2. El sistema representado
3. El tiempo: snapshots y ponderaciones
4. La economía: anualizar inversiones
5. Los componentes de PyPSA, uno por uno
6. La formulación matemática completa
7. Dualidad: precios nodales, valor del agua y por qué se construye (o no) una línea
8. La hidrología estilizada
9. Los casos y lo que la teoría garantiza
10. Corrida 1 (2026-10-28): resultados y diagnóstico
11. Qué nos enseñó la corrida 1 para la tesis
12. Predicciones registradas antes de la corrida 2
13. Próximos experimentos
14. Lo que el toy no representa
15. Guía práctica: cómo inspeccionar una red de PyPSA
16. Registro de cambios

---

## 1. Para qué sirve un modelo de juguete

La tesis pregunta **cuándo un modelo de expansión toma bien la decisión de interconexión** en un sistema hidro, y qué escala, qué dato y qué tratamiento de la incertidumbre necesita para tomarla bien.

Un modelo real tiene decenas de miles de variables: no se puede "ver" por qué decide lo que decide. El toy tiene tres nodos, un año en días y **una sola decisión de transmisión** (la línea Ecuador–Perú). Sirve para tres cosas:

1. **Aprender PyPSA sobre algo que se puede leer entero:** cada componente, cada variable y cada restricción se pueden rastrear a mano.
2. **Poner a prueba los mecanismos de la tesis antes de construir el modelo real.** Si un mecanismo no aparece ni siquiera en una caricatura diseñada para mostrarlo, hay que entender por qué antes de invertir meses en datos.
3. **Formular predicciones y contrastarlas.** Antes de cada corrida escribimos qué esperamos (sección 12). Cuando la predicción falla, el error enseña más que el acierto. La corrida 1 es un ejemplo (sección 10).

**Regla de trabajo:** no se ajustan parámetros hasta "obtener" el resultado que esperábamos. Un parámetro se cambia solo para representar un rasgo físico o económico que el toy omitía, se cambia uno a la vez y la predicción se escribe antes de correr.

---

## 2. El sistema representado

Tres países, cada uno es un nodo:

| | Demanda promedio | Turbinas hidro | Embalse | Caudal medio (como potencia) | Gas existente |
|---|---|---|---|---|---|
| Colombia (CO) | 8.000 MW | 11.000 MW | 16,5 TWh | 5.600 MW | 5.000 MW |
| Ecuador (EC) | 3.500 MW | 5.100 MW | 1,02 TWh | 2.800 MW | 1.500 MW |
| Perú (PE) | 7.500 MW | 6.500 MW | 1,95 TWh | 5.600 MW | 5.000 MW |

Cantidades derivadas que conviene tener a la vista (la última resultó decisiva en la corrida 1):

| | Embalse en horas de turbina | Caudal medio / demanda | Turbinas / demanda | Caudal máximo / turbinas |
|---|---|---|---|---|
| CO | 1.500 h (≈ 62 días) | 70 % | 1,38 | 0,71 |
| EC | 200 h (≈ 8 días) | 80 % | 1,46 | 0,88 |
| PE | 300 h (≈ 12 días) | 75 % | **0,87** | **1,38** |

**Intuición física**

- **Colombia** tiene un embalse enorme: puede guardar agua de un mes húmedo para uno seco. Es el país con "memoria".
- **Ecuador** tiene un embalse pequeño. Le llega en su pico más agua de la que consume, pero sus turbinas sí alcanzan a turbinarla.
- **Perú** tiene **menos turbina que demanda** (0,87) y **más caudal pico que turbina** (1,38). Siempre quema gas, incluso en temporada húmeda, y aun así le sobra agua que no puede turbinar. Esta combinación explica casi todo lo que pasó en la corrida 1.

---

## 3. El tiempo: snapshots y ponderaciones

```python
n.set_snapshots(pd.date_range("2025-01-01", periods=365, freq="D"))
n.snapshot_weightings.loc[:, :] = 24.0
```

**Intuición.** El fenómeno que interesa es estacional: una cuenca húmeda mientras otra está seca, a lo largo de meses. Para eso basta resolución diaria. Sin solar ni eólica, nada cambia dentro del día.

**Modelo.** Cada snapshot $t$ es un día con peso $w_t = 24$ h. En PyPSA el peso tiene tres columnas (`objective`, `generators`, `stores`) y aquí las tres valen 24.

- El **balance nodal** se escribe en MW y **nunca se pondera**: es una identidad instantánea.
- El **costo** se pondera: 1.000 MW de gas durante un snapshot son $1.000 \times 24 = 24.000$ MWh, que cuestan $24.000 \times 70$ USD.
- El **embalse** también: si en un día entran 1.000 MW más de lo que se turbina, el embalse sube 24.000 MWh.

**Decisión.** La resolución temporal es la primera elección de escala del modelo. Con días se captura la estacionalidad y se pierde la variabilidad intradía. Es la misma tensión que estudiamos en el espacio, pero en el tiempo, y la que Auer et al. (2026, OSMSES) mostraron que distorsiona la inversión hidro.

---

## 4. La economía: anualizar inversiones

El modelo optimiza **un año típico**, pero una línea dura 40 años. La inversión inicial (*overnight CAPEX*) se convierte en una cuota anual equivalente con el **factor de recuperación de capital**:

$$a(r, n) = \frac{r}{1 - (1+r)^{-n}}$$

Es la cuota constante que, descontada a la tasa $r$ durante $n$ años, tiene un valor presente igual a 1. Casos límite: si $r \to 0$, $a \to 1/n$ (se reparte la inversión en partes iguales); si $n \to \infty$, $a \to r$ (se paga solo el costo del capital).

$r$ es el **WACC**. Es el único lugar por donde entrará después el WACC diferenciado por país.

| Concepto | Supuesto | Anualidad | Costo anual |
|---|---|---|---|
| Línea EC–PE | USD 277,7 M / 1.500 MW ≈ USD 185.000 por MW, 40 años | 0,0839 | **≈ USD 15.500 por MW-año** |
| Gas nuevo (CCGT) | USD 900.000 por MW, 25 años | 0,0937 | **≈ USD 84.000 por MW-año** |
| Combustible de gas | — | — | USD 70 por MWh |
| Energía no servida | — | — | USD 3.000 por MWh |

El orden de magnitud de la línea viene de la licencia reportada; la capacidad de 1.500 MW es un supuesto del toy para obtener un costo por MW.

**Número clave (punto de equilibrio de la línea):** si cada MWh que la línea mueve ahorra $\Delta$ USD, cada MW de línea necesita

$$h^* = \frac{15.500}{\Delta} \text{ horas útiles al año}$$

Con $\Delta = 70$ USD (reemplazar gas por agua que se habría derramado), $h^* \approx 220$ h, unos nueve días. **Pero si el MWh que la línea mueve no ahorra nada ($\Delta = 0$), ninguna cantidad de horas la paga.** Esto es exactamente lo que pasó en la corrida 1.

**Asimetría que importa para el WACC:** la línea es intensiva en capital y casi gratis de operar; el gas, al revés. Subir el WACC encarece proporcionalmente más la línea que el gas.

---

## 5. Los componentes de PyPSA, uno por uno

PyPSA guarda cada tipo de componente en dos tablas: una **estática** (`n.buses`, `n.generators`, …, un renglón por componente) y una **temporal** (`n.buses_t`, `n.generators_t`, …, un diccionario de tablas con una fila por snapshot).

### 5.1 Carriers

```python
n.add("Carrier", ["AC", "DC", "hydro", "gas", "shed"])
```

Etiquetas de tecnología o vector energético. No cambian la física; sirven para agrupar resultados (`n.statistics()`) y para restricciones globales (por ejemplo, un tope de CO₂ por carrier).

### 5.2 Buses y cargas

```python
n.add("Bus", bus, carrier="AC")
n.add("Load", f"{bus} load", bus=bus, p_set=p["load"])
```

- **Bus:** punto donde se cumple el balance de energía. Su resultado principal es el **precio nodal** (`n.buses_t.marginal_price`), el dual del balance (sección 7).
- **Load:** demanda fija e inelástica. El modelo no puede decidir no atenderla, salvo con el generador de emergencia. En el toy es constante todo el año; en la tesis es lo que estudia el Paper 1.

### 5.3 La hidro con embalse: `StorageUnit`

```python
n.add("StorageUnit", f"{bus} hydro", bus=bus, carrier="hydro",
      p_nom=p["hydro_p"], max_hours=p["hydro_e"] / p["hydro_p"],
      inflow=pd.Series(flows[bus], index=n.snapshots),
      p_min_pu=0.0, cyclic_state_of_charge=True)
```

| Parámetro | Significado físico | Qué pasa si cambia |
|---|---|---|
| `p_nom` | Capacidad de turbinas (MW): lo máximo que genera en un instante | Si es menor que el caudal pico, el agua sobrante se guarda o se derrama, **sin importar cuánta transmisión haya** |
| `max_hours` | Tamaño del embalse en horas de turbina a plena carga; energía máxima = `p_nom × max_hours` | Más horas = más capacidad de mover agua entre meses |
| `inflow` | Caudal natural expresado como potencia (MW) | **Aquí entra la hidrología, y aquí entrará ENSO** |
| `p_min_pu = 0` | Sin bombeo: la central no puede consumir para subir agua | Con `p_min_pu < 0` sería almacenamiento bombeado |
| `cyclic_state_of_charge` | Terminar el año con la misma agua del inicio | Sin esto el modelo vacía el embalse y "se roba" agua del año siguiente |

Como tiene `inflow`, PyPSA crea una variable de **vertimiento** (`spill`, en `n.storage_units_t.spill`): agua que entra y no se turbina ni se guarda. Tiene costo cero, así que el modelo solo derrama cuando no tiene alternativa.

### 5.4 El gas: existente, nuevo y de emergencia

```python
n.add("Generator", f"{bus} gas existing", ..., p_nom=p["gas"], marginal_cost=70)
n.add("Generator", f"{bus} gas new",      ..., p_nom_extendable=True,
      capital_cost=84_000, marginal_cost=70)
n.add("Generator", f"{bus} shed",         ..., p_nom=1e5, marginal_cost=3_000)
```

- **Gas existente:** capacidad fija, solo paga combustible. Su inversión es un costo hundido y no entra al objetivo.
- **Gas nuevo:** `p_nom_extendable=True` convierte su capacidad en **variable de decisión**. Se construye solo si conviene más que las alternativas.
- **Emergencia (`shed`):** representa la demanda no atendida. Garantiza que el problema siempre tenga solución. Si aparece en los resultados, el sistema no alcanza.

### 5.5 Las interconexiones: `Link`

```python
n.add("Link", "CO-EC", ..., p_nom=500, p_min_pu=-1, efficiency=1.0)
n.add("Link", "EC-PE", ..., p_nom_extendable=True, capital_cost=15_500,
      p_min_pu=-1, efficiency=1.0)
```

- **Colombia–Ecuador:** existe, 500 MW fijos.
- **Ecuador–Perú: LA decisión.** Arranca en cero y el modelo decide cuántos MW construir.
- `p_min_pu = -1`: flujo en ambos sentidos hasta la capacidad.
- `efficiency = 1.0` **a propósito.** PyPSA define $p_1 = -\eta\, p_0$. Con $\eta < 1$ y flujo inverso ($p_0 < 0$), el enlace entrega en `bus0` más de lo que retira de `bus1`: *crea* energía. Para enlaces bidireccionales con pérdidas se modelan dos enlaces unidireccionales.

**¿Por qué `Link` y no `Line`?** Un `Line` es una línea AC cuyo flujo lo dictan las leyes de Kirchhoff (con su reactancia). Un `Link` es un flujo **controlable**, como un HVDC o un intercambio programado entre operadores. Con un solo enlace por frontera no hay ciclos, así que Kirchhoff no agrega nada, y entre países el intercambio se programa.

---

## 6. La formulación matemática completa

### Conjuntos

- $t \in T$: días del año (365), con peso $w_t = 24$.
- $n \in N$: nodos (CO, EC, PE).
- $k$: generadores (gas existente, gas nuevo, emergencia en cada nodo).
- $\ell$: enlaces (CO–EC, EC–PE).

### Variables

**De inversión** (una por componente extensible, válida todo el año):

- $F$: capacidad de la línea EC–PE (MW).
- $G_n$: capacidad de gas nuevo en cada nodo (MW).

**De operación** (una por día):

- $g_{k,t}$: generación de cada generador (MW).
- $h_{n,t}$: generación hidro (MW).
- $s_{n,t}$: vertimiento (MW).
- $e_{n,t}$: energía en el embalse (MWh).
- $f_{\ell,t}$: flujo por cada enlace (MW, positivo de `bus0` a `bus1`).

Son unas 7.000 variables. HiGHS lo resuelve en segundos.

### Objetivo

$$\min \;\; \underbrace{c_F\, F + \sum_n c_G\, G_n}_{\text{inversión anualizada}} \;+\; \underbrace{\sum_{t} w_t \sum_{k} c_k\, g_{k,t}}_{\text{operación del año}}$$

con $c_F \approx 15.500$, $c_G \approx 84.000$ USD/MW-año y $c_k \in \{70,\ 3.000\}$ USD/MWh.

### Restricciones

**(1) Balance nodal**, en cada nodo y cada día, sin ponderar. Su dual es el precio nodal $\lambda_{n,t}$:

$$\sum_{k \in n} g_{k,t} + h_{n,t} + \sum_{\ell \to n} f_{\ell,t} - \sum_{\ell \leftarrow n} f_{\ell,t} = D_n \qquad [\lambda_{n,t}]$$

**(2) Dinámica del embalse:**

$$e_{n,t} = e_{n,t-1} + w_t \left( Q_{n,t} - h_{n,t} - s_{n,t} \right), \qquad e_{n,0} \equiv e_{n,|T|} \ \text{(cíclica)}$$

**(3) Límites del embalse y de la hidro:**

$$0 \le e_{n,t} \le \text{max\_hours}_n \cdot P^{\text{hidro}}_n, \qquad 0 \le h_{n,t} \le P^{\text{hidro}}_n, \qquad s_{n,t} \ge 0$$

**(4) Límites de generación:** $0 \le g_{k,t} \le P_k$ para el gas existente y la emergencia; $0 \le g_{k,t} \le G_n$ para el gas nuevo.

**(5) Límites de transmisión:** $|f_{\text{CO-EC},t}| \le 500$ y

$$-F \le f_{\text{EC-PE},t} \le F$$

Aquí se tocan inversión y operación: la capacidad que se decide construir limita lo que se puede mover cada día.

**Lectura de la restricción (3) a la luz de la corrida 1:** la turbina $P^{\text{hidro}}_n$ limita cuánta agua se convierte en electricidad, y **ninguna variable de transmisión aparece en esa restricción**. Una línea mueve electricidad, no agua.

---

## 7. Dualidad: precios nodales, valor del agua y por qué se construye (o no) una línea

Cada restricción tiene un multiplicador (dual) que dice cuánto mejora el objetivo si se relaja una unidad.

### 7.1 Precio nodal

$\lambda_{n,t}$ es el costo de servir 1 MW más en el nodo $n$ el día $t$ (en USD/MWh, una vez dividido por el peso). En el toy:

- Si el nodo está quemando gas en el margen, $\lambda = 70$.
- Si el nodo está derramando agua y no tiene nada que desplazar, $\lambda = 0$: el agua que sobra no vale nada.
- Si el nodo tiene agua guardada, $\lambda$ es el **valor del agua**: el costo del gas que esa agua desplazará más adelante.

### 7.2 Por qué se construye una línea (condición KKT)

Sea $\mu_t^{+}, \mu_t^{-} \ge 0$ el dual de $f_t \le F$ y de $-F \le f_t$. La condición de optimalidad para la variable $F$ es:

$$c_F = \sum_t \left(\mu_t^{+} + \mu_t^{-}\right)$$

y, cuando la línea está saturada, el dual del límite es la diferencia de precios entre sus extremos: $\mu_t = w_t\,|\lambda_{PE,t} - \lambda_{EC,t}|$. Combinando:

$$\boxed{\; c_F = \sum_{t:\ |f_t| = F} w_t\, \left|\lambda_{PE,t} - \lambda_{EC,t}\right| \;}$$

**En palabras:** el modelo agrega MW de línea mientras la suma, sobre los días en que la línea va llena, de 24 × (diferencia de precios) supere el costo anualizado de un MW. El tamaño óptimo es donde ambos se igualan.

Equivalente práctico: la **renta de congestión** por MW, $\frac{1}{F}\sum_t w_t\,(\lambda_{PE,t} - \lambda_{EC,t})\, f_t$, es igual a $c_F$ en el óptimo. El notebook lo verifica en la celda A11.

**Consecuencia directa:** si los precios de los dos extremos son iguales casi todo el año, la renta es cero y **no se construye ni un MW**, aunque una cuenca esté derramando agua. Es exactamente lo que pasó en la corrida 1.

---

## 8. La hidrología estilizada

Cada caudal es un coseno alrededor de su media:

$$Q(t) = \bar Q\left[1 + A\cos\!\left(\frac{2\pi k\,(t - t_{\text{pico}})}{365}\right)\right]$$

| | $\bar Q$ | $A$ | $k$ | Pico | Rango |
|---|---|---|---|---|---|
| Ecuador | 2.800 MW | 0,6 | 1 | día 170 (mediados de junio) | 1.120 – 4.480 MW |
| Perú, caso `anti` | 5.600 MW | 0,6 | 1 | día 352 (medio año después) | 2.240 – 8.960 MW |
| Perú, caso `corr` | 5.600 MW | 0,6 | 1 | día 170 (en fase con Ecuador) | 2.240 – 8.960 MW |
| Colombia | 5.600 MW | 0,4 | **2** (bimodal) | días 120 y ≈ 302 | 3.360 – 7.840 MW |

Con cosenos puros la correlación EC–PE es exactamente −1 (`anti`) o +1 (`corr`), los dos extremos posibles: si un mecanismo no aparece con correlaciones extremas, no aparecerá con las reales.

**Propiedad de invariancia (explica una parte de la corrida 1):** con estado de carga cíclico, desplazar en el tiempo el caudal de un nodo **aislado** no cambia su costo anual; solo cambia *cuándo* ocurren las cosas. Por eso, si la línea EC–PE no se construye, Perú opera igual en `anti` que en `corr` y los resultados son idénticos. La correlación solo puede importar si existe un canal (la línea) por el que los dos nodos interactúen.

---

## 9. Los casos y lo que la teoría garantiza

| Caso | Hidrología EC–PE | Nodos | Pregunta |
|---|---|---|---|
| `anti` | contrafase (ρ = −1) | 3 | ¿Se construye la línea cuando las cuencas se complementan? |
| `corr` | en fase (ρ = +1) | 3 | ¿Desaparece cuando fallan juntas? |
| `agg_anti` (`agg` en el script) | contrafase | CO + {EC+PE} | ¿Qué "gana" un modelo agregado? |
| `agg_corr` | en fase | CO + {EC+PE} | ¿Depende esa ganancia de la correlación? |

**Agregar** Ecuador y Perú significa sumar sus demandas, turbinas, embalses y caudales en un solo nodo, y eliminar la frontera.

**Garantía matemática:** el costo del caso agregado es **menor o igual** que el del desagregado. El agregado es una **relajación**: cualquier forma de operar dos sistemas separados se puede reproducir en el fusionado, pero no al revés. Dentro del nodo fusionado:

1. la electricidad se mueve gratis y sin límite entre Ecuador y Perú;
2. **los embalses se juntan en uno solo;**
3. **las turbinas se juntan:** el agua de una cuenca puede pasar por las turbinas de la otra.

Los puntos 2 y 3 son físicamente imposibles. La diferencia de costo entre ambos casos es el **"regalo" de la agregación**.

---

## 10. Corrida 1 (2026-10-28): resultados y diagnóstico

### 10.1 Resultados (script con tres casos)

| | `anti` | `corr` | `agg` (= `agg_anti`) |
|---|---|---|---|
| corr(EC, PE) | −1,0 | +1,0 | fusionado |
| Línea EC–PE | **0 MW** | **0 MW** | no hay frontera |
| Gas nuevo | 0 MW | 0 MW | 0 MW |
| Gas quemado | 47,62 TWh | 47,62 TWh | 43,80 TWh |
| Agua derramada | 3,82 TWh | 3,82 TWh | **0,00 TWh** |
| Energía no servida | 0 | 0 | 0 |
| Costo del sistema | 3.333,1 MUSD/año | 3.333,1 MUSD/año | **3.066,0 MUSD/año** |

El mensaje `The shadow-prices of the constraints ... were not assigned to the network` es informativo: PyPSA no guarda por defecto los duales de todos los límites. No es un error.

### 10.2 Lo que habíamos predicho y lo que pasó

| Predicción | Resultado |
|---|---|
| `anti` construye la línea | ❌ 0 MW |
| `corr` construye menos línea que `anti`, pero no cero | ❌ 0 MW en ambos |
| `agg` es más barato que `anti` | ✅ 267 MUSD/año menos |
| No hay energía no servida | ✅ |

### 10.3 Diagnóstico

**Paso 1 · ¿Dónde está el agua derramada?** En Perú, toda. Verificación analítica con los caudales estilizados:

- El caudal de Perú supera su turbina (6.500 MW) unos 151 días al año. La energía por encima de la turbina suma **5,77 TWh/año**.
- El embalse de Perú puede guardar **1,95 TWh** de ese excedente para turbinarlo después.
- Mínimo vertimiento posible: $5{,}77 - 1{,}95 = \mathbf{3{,}82}$ **TWh**, exactamente lo que reporta el modelo.
- Ecuador no derrama: su excedente eléctrico más allá de su demanda y del enlace con Colombia es de 0,68 TWh, y su embalse (1,02 TWh) lo absorbe. Colombia tampoco: su caudal máximo (7.840 MW) está muy por debajo de sus turbinas (11.000 MW).

Cierre del balance: demanda total 166,4 TWh − hidro (122,6 TWh de caudal − 3,82 derramados) = **47,6 TWh de gas**. ✔

**Paso 2 · ¿Por qué la línea no ayuda?** Porque **el cuello de botella de Perú son sus turbinas, no la transmisión.** El agua que Perú derrama no se puede convertir en electricidad: sus turbinas ya van a plena carga. Una línea mueve electricidad, no agua (sección 6). Además, Perú quema gas todo el año (sus turbinas cubren solo el 87 % de su demanda), así que tampoco tiene electricidad sobrante para exportar.

**Paso 3 · ¿Por qué los precios son iguales a ambos lados?** Todos los nodos tienen gas en el margen prácticamente todo el año, al mismo costo (70 USD/MWh). El vertimiento de Perú **no baja su precio**, porque Perú sigue quemando gas. Diferencia de precios ≈ 0 → renta de congestión ≈ 0 → por la condición KKT de la sección 7, **la línea óptima es cero.** No es un error del modelo: es la respuesta correcta para este sistema.

**Paso 4 · ¿Por qué `anti` y `corr` dan idéntico?** Con la línea en cero, Ecuador y Perú no interactúan, y por la propiedad de invariancia (sección 8) desplazar el caudal de Perú no cambia su costo. La correlación no puede importar si no hay canal.

**Paso 5 · ¿De dónde salen los 267 MUSD del caso agregado?** Al fusionar Ecuador y Perú, el nodo combinado tiene 11.600 MW de turbinas y un caudal combinado en contrafase que nunca pasa de 10.080 MW. **El agua que Perú derramaba ahora "pasa" por las turbinas ociosas de Ecuador.** Se eliminan los 3,82 TWh de vertimiento y se ahorran $3{,}82 \times 70 \approx 267$ MUSD/año (8 % del costo del sistema).

**Ese ahorro es físicamente imposible:** el agua del Mantaro no puede turbinarse en Paute. Es la versión literal del "regalo de transmisión en el espacio del agua", y es aún más fuerte de lo previsto: el modelo agregado no solo regala transmisión eléctrica, **regala transporte de agua entre cuencas y comparte turbinas y embalses**. Y en el modelo agregado no existe ninguna línea que decidir.

---

## 11. Qué nos enseñó la corrida 1 para la tesis

### 11.1 La agregación agrupa capacidades, no solo caudales

El error de agregar no viene solo de promediar caudales anticorrelacionados. Viene de **agrupar capacidades físicas** (turbinas, embalses) que en la realidad están atadas a una cuenca. Un modelo agregado puede "resolver" un cuello de botella local de turbina con capacidad de otra cuenca.

**Implicación para Φ:** un indicador calculado solo desde la covarianza de los caudales no captura este canal. La predicción de la sección 12 lo pone a prueba: si el regalo en fase es casi tan grande como en contrafase, Φ debe redefinirse sobre el **excedente no absorbible** de cada cuenca (caudal neto de su turbina, su embalse y su demanda local), no sobre el caudal bruto. Mejor descubrirlo en un toy que frente al jurado.

### 11.2 Una línea solo vale si hay diferencia de precios

La correlación hidrológica **no tiene valor por sí misma**. Se convierte en valor de la línea solo a través de una diferencia de precios entre los extremos, y eso exige al menos uno de dos canales:

- **Canal de energía:** un lado tiene electricidad sobrante (no agua sobrante) mientras el otro quema combustible caro. Requiere turbinas suficientes del lado excedentario y diferencias de costo marginal.
- **Canal de capacidad:** un lado tiene capacidad firme ociosa justo cuando el otro está escaso. Evita invertir en gas nuevo.

En la corrida 1 ninguno de los dos estaba activo: costos de gas iguales en todas partes, gas existente suficiente en todos los países y un excedente peruano limitado por turbina.

### 11.3 La pregunta del Paper 2 queda más precisa

La pregunta no es "¿importa la correlación?" sino **"¿bajo qué rasgos físicos y económicos la correlación entre cuencas se traduce en valor de interconexión?"**. Rasgos candidatos que el toy ya identificó:

- Relación turbina / caudal pico en cada cuenca.
- Relación turbina / demanda (¿el país exporta electricidad o solo derrama agua?).
- Tamaño relativo del embalse.
- Diferencial de costo marginal térmico entre países.
- Margen de capacidad firme en temporada seca.

Ese es justamente el diseño experimental de "rasgos relevantes para la decisión" que propusimos para el Paper 2. El toy lo motivó con evidencia propia.

---

## 12. Predicciones registradas antes de la corrida 2

Escritas el 2026-10-28, **antes** de correr el caso `agg_corr` del notebook. Estimación analítica con los caudales estilizados, suponiendo que el nodo fusionado puede turbinar hasta $\min(11.600,\ 11.000 + 500) = 11.500$ MW (turbinas combinadas, limitadas por la demanda combinada más la exportación a Colombia).

| Caso | Caudal combinado máximo | Excedente sobre 11.500 MW | Vertimiento estimado | Regalo estimado |
|---|---|---|---|---|
| `agg_anti` | 10.080 MW | 0 | 0 TWh | ≈ 267 MUSD/año |
| `agg_corr` | 13.440 MW | 3,23 TWh | ≈ 0,26 TWh | **≈ 249 MUSD/año** |

**Predicción:** el regalo de agregar en fase será casi igual (≈ 93 %) al de agregar en contrafase. Si se confirma, **la correlación explica muy poco del error de agregación en este sistema**; lo explica el agrupamiento de turbinas y embalses (sección 11.1).

**Qué refutaría la predicción:** un regalo en fase muy inferior a ≈ 250 MUSD/año, por ejemplo por restricciones de tiempo del embalse combinado que la estimación analítica ignora.

### 12.1 Resultado (corrida 2, 2026-10-28): predicción confirmada

| | Costo desagregado | Costo agregado | Línea decidida | Regalo | Regalo / costo |
|---|---|---|---|---|---|
| Contrafase (ρ = −1) | 3.333,1 MUSD/año | 3.066,0 MUSD/año | 0 MW | **267,1 MUSD/año** | 8,0 % |
| En fase (ρ = +1) | 3.333,1 MUSD/año | 3.084,1 MUSD/año | 0 MW | **249,0 MUSD/año** | 7,5 % |

- Predicho ≈ 249, observado 249,0. El vertimiento implícito del caso agregado en fase es $(3.084{,}1 - 3.066{,}0)/70 \approx 0{,}26$ TWh, igual al estimado.
- **Pasar de ρ = −1 a ρ = +1 reduce el regalo solo un 7 %.** El 93 % restante viene de agrupar turbinas y embalses de cuencas distintas.

**Consecuencia para Φ.** Un indicador basado solo en la covarianza de los caudales brutos habría predicho un regalo grande en contrafase y casi nulo en fase: **falla**. El cálculo previo al modelo que considera caudal, turbinas, embalse y demanda de cada cuenca **acertó sin resolver el LP**. Esto respalda la idea de un indicador a priori (H0), con Φ redefinido sobre el **excedente no absorbible** de cada cuenca:

$$S_i(t) = \text{parte de } Q_i(t) \text{ que excede lo que la cuenca } i \text{ puede turbinar, guardar o consumir por sí sola}$$

y el regalo de agregar como la reducción de $\sum_t S(t)$ al fusionar cuencas.

**Límite de validez.** En el toy el regalo es exactamente vertimiento × 70 USD/MWh, porque hay un solo costo marginal. Con costos diferenciados y una línea con valor (E1, E2), la relación entre excedente y error de decisión será más compleja. Ese es el siguiente test del indicador.

---

## 13. Próximos experimentos

Uno a la vez, con la predicción escrita antes de correr. Cada uno agrega un rasgo físico o económico **real** que el toy omitía.

| # | Cambio | Rasgo real que representa | Predicción cualitativa |
|---|---|---|---|
| E1 | Costo del gas diferenciado: PE ≈ 40, CO ≈ 80, EC ≈ 130 USD/MWh | Gas de Camisea barato en Perú; térmica ecuatoriana cara (diésel, búnker) | Aparece el canal de energía: se construye línea en `anti` y en `corr`. La diferencia entre ambos depende de cuándo Perú tiene gas libre |
| E2 | Gas existente de Ecuador de 1.500 a 1.000 MW | Déficit de firmeza en estiaje (crisis de 2024) | Aparece el canal de capacidad: la línea evita gas nuevo en Ecuador, más en `anti` que en `corr` |
| E3 | Turbinas de Perú de 6.500 a 9.000 MW | Excedente peruano que sí se puede turbinar | El vertimiento de Perú desaparece aun sin línea; el regalo de agregar cae fuertemente |
| E4 | Desfase continuo de Perú (pico entre los días 170 y 352) | Correlaciones intermedias, como las reales | Con E1 o E2 activos, la línea crece de forma continua al bajar la correlación |
| E5 | Estocástico: escenarios Niño / Niña con la línea como decisión de primera etapa | La línea se decide sin saber qué año viene | Valor de la solución estocástica > 0 si los escenarios cambian la decisión |

**Orden recomendado:** E1 → E2 → E4 (que juntos activan los canales y miden el efecto de la correlación), luego E3 (que aísla el efecto de agrupar turbinas) y finalmente E5.

### 13.0 Arquitectura del código desde E1

El modelo base vive en `src/toy/andes.py` y cada experimento es un notebook que cambia **un solo parámetro** sobre esa base (`toy.params(fuel=...)`). Cada notebook verifica primero que la base reproduce la corrida 2 (costos 3.333,1 / 3.333,1 / 3.066,0 / 3.084,1 MUSD/año); si no coincide, el notebook se detiene. El notebook 10 se mantiene autocontenido como material de aprendizaje.

En los casos agregados, cada planta de gas conserva su país y su costo dentro del nodo fusionado. Con costos iguales (base) esto es equivalente a lo que hacía el notebook 10.

### 13.1 E1 · Costos de gas diferenciados — predicciones registradas (2026-10-28, antes de correr)

Notebook: `notebooks/11_toy_E1_fuel_costs.ipynb`. Cambio: gas PE = 40, CO = 80, EC = 130 USD/MWh.

| # | Predicción | Razonamiento |
|---|---|---|
| P1 | La línea se construye (> 0 MW) en `anti` y en `corr` | Diferencial de 90 USD/MWh en la estación seca de Ecuador; $h^* = c_F/90 \approx 172$ h |
| P2 | En `anti`, flujo PE→EC > EC→PE | El canal gas PE → térmica EC (90 USD/MWh) pesa más que agua EC → gas PE (40) |
| P3 | `corr` construye más gas nuevo que `anti` y cuesta más | En fase, Perú no tiene gas libre cuando Ecuador lo necesita; gas nuevo PE + línea gana a la térmica EC si corre > ≈ 1.100 h/año |
| P4 | La línea en `corr` es ≥ 70 % de la de `anti` | En `corr` la línea también transporta el gas nuevo de Perú |
| P5 | El regalo de agregar > vertimiento evitado × 40 USD/MWh | El nodo fusionado da además gas peruano gratis a Ecuador y no paga línea |

Hipótesis de fondo: **con un canal de valor activo, la correlación deja de ser irrelevante, pero se manifiesta en qué más hay que construir (gas nuevo) y en el costo, no necesariamente en la capacidad de la línea.**

---

## 14. Lo que el toy no representa

- **Previsión perfecta.** Conoce el caudal de todo el año desde el día 1. En la realidad la línea se decide sin saber si viene Niño o Niña → capa estocástica (E5). PyPSA 1.4 trae escenarios nativos (`n.set_scenarios`).
- **Un solo año**, sin variabilidad interanual (ENSO).
- **Correlaciones extremas** y caudales sin ruido.
- **Sin solar, eólica, pérdidas ni red interna**: cada país es un punto.
- **Un solo costo de gas** en los tres países (corrida 1).
- **Embalses y turbinas agregados por país**: en la realidad cada central está en una cuenca distinta. Esa es exactamente la agregación que la tesis estudia.

---

## 15. Guía práctica: cómo inspeccionar una red de PyPSA

| Qué quiero ver | Dónde |
|---|---|
| Resumen de la red | `print(n)` |
| Componentes y parámetros | `n.buses`, `n.loads`, `n.generators`, `n.storage_units`, `n.links` |
| Series de entrada | `n.loads_t.p_set`, `n.storage_units_t.inflow` |
| Capacidades óptimas | `n.generators.p_nom_opt`, `n.links.p_nom_opt` |
| Generación por día | `n.generators_t.p` |
| Despacho hidro, vertimiento, embalse | `n.storage_units_t.p`, `.spill`, `.state_of_charge` |
| Flujo por enlace | `n.links_t.p0` (positivo = de `bus0` a `bus1`) |
| Precios nodales | `n.buses_t.marginal_price` |
| Costo total | `n.objective` |
| Resumen por tecnología | `n.statistics()` |
| Guardar / abrir una red resuelta | `n.export_to_netcdf("x.nc")` / `pypsa.Network("x.nc")` |

**Diagnóstico rápido de vertimiento y precios** (sobre una red ya resuelta):

```python
import pypsa
n = pypsa.Network("output/toy/toy_anti.nc")
print((n.storage_units_t.spill.sum() * 24 / 1e6).round(2))   # TWh derramados por central
print(n.buses_t.marginal_price.describe().round(1))         # distribución de precios por nodo
```

---

## 16. Registro de cambios

| Fecha | Cambio |
|---|---|
| 2026-10-17 | Diseño del toy y notebook `10_toy_andes.ipynb` |
| 2026-10-28 | Corrida 1 (script, tres casos). Línea = 0 en `anti` y `corr`; regalo de agregar = 267 MUSD/año. Diagnóstico: cuello de botella de turbinas en Perú y ausencia de diferencial de precios. Predicciones registradas para `agg_corr`. Próximos experimentos E1–E5 |
| 2026-10-28 | Corrida 2 (notebook, cuatro casos). Predicción de `agg_corr` confirmada (249,0 MUSD/año). Φ se redefine sobre el excedente no absorbible por cuenca (sección 12.1) |
| 2026-10-28 | Módulo compartido `src/toy/andes.py`. Notebook E1 (`11_toy_E1_fuel_costs.ipynb`) con predicciones P1–P5 registradas antes de correr (sección 13.1) |
