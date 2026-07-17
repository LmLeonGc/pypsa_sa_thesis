# config.py — Configuración compartida de rutas del proyecto pypsa_sa
# Ancla las rutas al lugar real del proyecto usando __file__,
# para que funcionen desde cualquier notebook sin importar el directorio de trabajo.
from pathlib import Path

# BASE = raíz del módulo pypsa_sa (un nivel arriba de src/)
BASE = Path(__file__).resolve().parent.parent

# Rutas de datos
DATA_RAW = BASE / "data" / "raw"
DATA_PROCESSED = BASE / "data" / "processed"

# Rutas de salida
OUTPUT = BASE / "output"
OUTPUT_FIGURES = OUTPUT / "figures"
OUTPUT_TABLES = OUTPUT / "tables"

# Subcarpetas de crudos por fuente
RAW_ONI = DATA_RAW / "oni"
RAW_ENA = DATA_RAW / "ena"
RAW_ERA5 = DATA_RAW / "era5"
RAW_EMBER = DATA_RAW / "ember"      # Ember Yearly Electricity Data (vía OWID)

# Crear carpetas si no existen (idempotente, no falla si ya están)
for _p in (DATA_RAW, DATA_PROCESSED, RAW_ONI, RAW_ENA, RAW_ERA5, RAW_EMBER,
           OUTPUT, OUTPUT_FIGURES, OUTPUT_TABLES):
    _p.mkdir(parents=True, exist_ok=True)