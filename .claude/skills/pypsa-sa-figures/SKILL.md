---
name: pypsa-sa-figures
description: "Genera figuras cientificas para la tesis PyPSA-SA (sistema electrico sudamericano) con una estetica consistente y diferenciable, y con reglas estrictas de integridad de datos. Triggers: figura, grafico, mapa, plot, choropleth, correlograma, dipolo ENSO, cuencas, matplotlib, geopandas, figura de tesis, publication figure."
version: 1.0.0
---

# PyPSA-SA Thesis Figures

Estas figuras son para un documento doctoral sobre el sistema electrico sudamericano.
Su estandar es de publicacion cientifica (nivel Nature/journal), no de dashboard ni
de presentacion. Cada figura debe poder imprimirse en blanco/negro y seguir siendo
legible, y debe respetar la integridad de los datos por encima de la estetica.

## 🚨 Reglas de integridad de datos (INNEGOCIABLES)

Estas reglas tienen prioridad sobre cualquier consideracion estetica. Una figura
bonita con datos inventados es un fracaso, no un exito.

1. **Nunca inventar datos.** Si una cuenca, pais o punto no tiene valor en los datos
   de entrada, NO se le asigna un color de dato. Se dibuja en el gris "sin dato"
   definido abajo. Jamas se interpola, imputa ni "estima" un valor para rellenar un
   hueco visual.
2. **Declarar la cobertura.** Toda figura que cruce geometria con datos debe reportar
   (en consola y, si aplica, en una nota al pie): cuantas unidades tienen dato y
   cuantas no. El lector debe poder ver que esta incompleto.
3. **Marcar lo asumido.** Si para generar la figura hubo que asumir algo (una
   proyeccion, un emparejamiento de columnas, un umbral), se reporta explicitamente
   al final, en una lista "Supuestos" para que la autora los verifique.
4. **Chequeo previo obligatorio.** Antes de graficar, imprimir: rango (min/max) de la
   variable, numero de unidades con dato, y si hay valores fuera del dominio esperado
   (p. ej. correlaciones fuera de [-1, 1]). Si algo esta fuera de rango, parar y avisar.
5. **Nada de superlativos automaticos.** Los titulos describen lo que la figura muestra,
   sin adjetivos no respaldados por los datos.

## Identidad visual (tokens de diseno)

### Paleta

La identidad visual de PyPSA-SA usa dos rampas propias de la autora, ya presentes en
sus figuras del documento. Son una familia coherente: la SPECTRAL es la rampa completa
fria->calida; la WARM es su tramo calido, tipo magma.

```python
# ESPECTRAL (fria -> calida): azul petroleo -> indigo -> morado -> magenta -> coral ->
# naranja -> amarillo. Para SECUENCIAS ORDENADAS con muchos niveles, sectores, o como
# base divergente si se parte por el centro.
SPECTRAL = ["#003858", "#284878", "#605090", "#A05090", "#D05080",
            "#F85868", "#F84000", "#F87840", "#F8A000", "#F0E060"]

# CALIDA (oscuro -> claro), tipo magma: purpura -> vino -> rojo -> naranja -> amarillo.
# Para SECUENCIALES sin signo (magnitud, lag, intensidad).
WARM = ["#400840", "#580030", "#980030", "#E03830", "#F88000", "#F8F800"]

# DIVERGENTE: construida a partir de los extremos de la espectral, centrada en un
# neutro claro. Polo negativo = azul petroleo ; centro = crema ; polo positivo = coral/rojo.
# Uso: TwoSlopeNorm(vcenter=0). Azul = negativo, rojo = positivo (o al reves segun el
# significado; declararlo en la leyenda).
DIVERGING = ["#003858", "#284878", "#7FA0C0", "#F2ECDF", "#F8A070", "#F84000", "#980030"]

# CATEGORICO: subconjunto espaciado de la espectral, diferenciable en b/n por luminancia.
CATEGORICAL = ["#003858", "#605090", "#D05080", "#F84000", "#F8A000", "#F0E060"]

# Neutros estructurales
INK      = "#20242A"   # texto principal, titulos
MUTED    = "#5F6B72"   # texto secundario, etiquetas de eje
NODATA   = "#E6E3DC"   # unidades SIN dato (gris calido neutro)
NODATA_EDGE = "#CFCABF"
LAND_BG  = "#F7F5F0"   # tierra de contexto (paises vecinos)
LINE     = "#20242A"   # bordes de datos
ACCENT   = "#003858"   # resaltado de elementos clave (bordes de cuencas destacadas)
```

**Guia de uso por tipo de dato:**
- Correlacion / anomalia con signo (dipolo ENSO) -> DIVERGING, centrada en 0.
- Magnitud / lag / intensidad sin signo -> WARM (oscuro=bajo, claro=alto) o su inversa.
- Muchas categorias ordenadas (sectores, niveles) -> SPECTRAL.
- Pocas categorias nominales (bloques, paises) -> CATEGORICAL.

### Tipografia

```python
# Preferir una humanista sans; si no esta disponible, degradar con gracia.
FONT_STACK = ["Source Sans 3", "Source Sans Pro", "Inter", "DejaVu Sans"]
SIZES = dict(title=15, subtitle=11, axis=10.5, tick=9.5, annot=9, cbar=9, note=8.5)
# Titulos en weight 700, resto 400. Titulos alineados a la izquierda (loc="left"),
# nunca centrados: da un aire editorial, no de default de matplotlib.
```

### Reglas de composicion

- Spines: ocultar top y right siempre. En mapas, ocultar los cuatro y usar solo
  el marco geografico.
- Sin grid pesado. Si hace falta referencia, grid en el eje y con alpha <= 0.15.
- Titulo a la izquierda, en INK weight 700. Subtitulo opcional debajo en MUTED.
- Toda figura lleva, abajo a la izquierda, fuente de datos y (si aplica) unidades,
  en tamano `note`, color MUTED.
- Colorbar/leyenda: delgada, integrada, con etiqueta que incluya la unidad.
- Margenes generosos; usar `constrained_layout=True`, nunca `tight_layout` con
  colorbar (rompe).
- Exportar SIEMPRE en dos formatos: PNG a 300 dpi (para revisar) y PDF vectorial
  (para el documento). Carpeta `results/figures/` o `output/figures/`.

## Mapas (cartografia)

- Libreria: geopandas + matplotlib. No usar librerias web (D3, plotly) para figuras
  de documento.
- Proyeccion: para Sudamerica continental usar **South America Albers Equal Area**
  (ESRI:102033) para mapas de area/coropletas, porque preserva areas (importante si
  el lector compara tamanos de cuenca). Reproyectar los datos a esa CRS antes de
  graficar. Si se prefiere simplicidad, EPSG:4326 es aceptable pero debe declararse.
- Cuencas/unidades sin dato: color NODATA, borde NODATA_EDGE fino. Nunca omitirlas
  (dejar un hueco blanco haria creer que no existen).
- Cuencas destacadas: borde ACCENT de 1.4 pt y, si caben, etiqueta con nombre.
- Contexto: paises vecinos / tierra en LAND_BG sin borde o borde muy tenue, para
  situar sin competir con los datos.
- Colorbar horizontal debajo o vertical delgada a la derecha, con la unidad en la
  etiqueta ("Correlation with ONI", "Lag of peak signal (months)", etc.).
- Norte y escala solo si aportan; en figura de tesis suele bastar la grilla de
  lat/lon tenue.

## Recetas rapidas por tipo

- **Mapa divergente (dipolo, anomalia con signo):** DIVERGING + TwoSlopeNorm(vcenter=0).
  Azul petroleo = negativo, rojo/vino = positivo (declararlo en la leyenda). Resaltar cuencas clave con ACCENT.
- **Mapa secuencial (lag, magnitud):** WARM. Colorbar con unidad.
- **Correlograma (corr vs lag):** lineas sobre eje comun; linea horizontal en 0;
  una serie por region; anotar el pico. Colores de CATEGORICAL. Position encoding.
- **Barras de efecto por fase (El Nino vs La Nina):** barras horizontales divergiendo
  de 100%; El Nino en rojo (#F84000), La Nina en azul petroleo (#003858); valor etiquetado al final.
- **Series temporales (hidro, demanda):** lineas sobre eje comun; evitar doble eje
  salvo necesidad justificada; etiquetar las lineas al final en vez de leyenda flotante.

## Helper de estilo

Existe un helper `pypsa_sa_style.py` (generarlo si no existe) que expone
`apply_style()` para fijar rcParams y `get_cmap(kind)` con kind in
{"diverging","spectral","warm"}. Importarlo al inicio de cada script de figura y llamar
`apply_style()` antes de crear cualquier figura.

## Flujo obligatorio al generar una figura

1. Leer los datos reales. Imprimir el chequeo previo (regla 4).
2. Aplicar el estilo (`apply_style()`).
3. Construir la figura segun la receta correspondiente.
4. Exportar PNG 300 dpi + PDF vectorial.
5. Reportar: cobertura (cuantas unidades con/sin dato) y lista de Supuestos.
6. No afirmar que la figura "quedo bien" sin que la autora la haya visto; describir
   lo que se genero y pedir verificacion visual.