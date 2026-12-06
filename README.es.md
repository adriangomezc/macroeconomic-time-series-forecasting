[![en](https://img.shields.io/badge/lang-en-red.svg)](README.md)
![R](https://img.shields.io/badge/R-forecast-276DC3?logo=r&logoColor=white)
[![Informe](https://img.shields.io/badge/informe%20completo-HTML-4c1)](https://adriangomezc.github.io/macroeconomic-time-series-forecasting/)
![Licencia: MIT](https://img.shields.io/badge/licencia-MIT-lightgrey.svg)

# Predicción de las importaciones españolas desde la UE

¿Con qué precisión se pueden predecir a un año vista las importaciones mensuales de España desde el resto de la UE (en toneladas), y qué método conviene usar? Este proyecto lo responde con datos oficiales de Eurostat de 2000 a 2026. Incluye comprobaciones de calidad de los datos, una comparación justa de cinco métodos de predicción y una prueba final sobre un año que ningún modelo vio durante el desarrollo.

![Predicciones hechas en septiembre de 2025 frente a las importaciones reales de los 12 meses siguientes](outputs/figures/fig10_test_year.png)

*Las figuras están en inglés; el informe completo también.*

## Resultados principales

| | Validación cruzada con origen móvil<br>(118 orígenes × 12 meses) | Año de test reservado<br>(oct 2025 – sep 2026) |
|---|---:|---:|
| **Regresión con días hábiles + errores SARIMA** | **MAPE 5,50%** · MASE 0,775 | **MAPE 4,2%** |
| Combinación (ETS + regresión) | MAPE 5,51% · MASE 0,780 | MAPE 4,3% |
| ETS | MAPE 6,03% · MASE 0,856 | MAPE 4,5% |
| SARIMA | MAPE 6,81% · MASE 0,965 | MAPE 5,5% |
| Ingenuo estacional (referencia) | MAPE 7,13% · MASE 1,012 | MAPE 5,6% |

- **Los días hábiles hacen la mayor parte del trabajo.** Añadir el número de días hábiles a un ARIMA estacional reduce su error absoluto medio un 15% (de 431 a 368 kt), una mejora significativa a 1, 6 y 12 meses vista (Diebold-Mariano, p < 0,01). Añadir además una variable para la COVID-19 lleva la reducción al 20% (346 kt), pero ese segundo paso no es estadísticamente significativo. Frente al ingenuo estacional (452 kt), el error del modelo final es un 23% menor.
- **ETS queda muy cerca.** Su diferencia con el modelo de regresión es sistemática pero no significativa, y promediar ambas predicciones funciona igual de bien.
- **Los intervalos de predicción son honestos.** El 84% de los valores reales cae dentro del intervalo del 80%, y el 96% dentro del del 95%.
- **Todos los modelos se quedan cortos en 2026.** Las importaciones crecieron más de lo que anticipaba la historia reciente.

## Dos problemas en los datos, detectados antes de modelizar

**1. El pico de 2008 es un error de registro, no un boom importador.** De enero a julio de 2008 el peso declarado es de media un 39% mayor que un año antes, mientras que el valor en euros solo sube un 1%. En el detalle por productos, los instrumentos ópticos y de medida pasan de 6 kt a 457 kt al mes con el mismo valor. Esos meses se tratan como datos faltantes y se rellenan por interpolación estacional.

![Masa neta frente a valor, 2006-2009](outputs/figures/fig03_anomaly_2008.png)

**2. El Brexit cambia la definición de "UE".** El agregado intra-UE habitual deja de incluir a Reino Unido en febrero de 2020, unas 613 kt al mes (−9,6%). Ocurre solo seis semanas antes del primer confinamiento por la COVID-19, a mediados de marzo, así que en datos mensuales las dos rupturas caen en meses consecutivos y serían difíciles de separar. El análisis usa el agregado de composición fija UE27 (2020) para no mezclar ambos efectos ([figura](outputs/figures/fig02_partner_composition.png)).

## Enfoque

1. **Datos:** Eurostat Comext `DS-045409`. España, importaciones de todos los productos desde la UE27 (2020), masa neta, mensual, 2000-01 a 2026-09. Detalles en [`data/README.md`](data/README.md).
2. **Exploración:** estacionalidad marcada (agosto −10%, picos en marzo y octubre) y un efecto claro de los días hábiles, unas +150 kt por cada día hábil adicional ([estacionalidad](outputs/figures/fig04_seasonality.png), [días hábiles](outputs/figures/fig05_working_days.png), [STL](outputs/figures/fig06_stl.png)).
3. **Modelos:** ingenuo estacional, ETS, SARIMA, una regresión con días hábiles y una variable COVID-19 con errores SARIMA, y una combinación a partes iguales. Los días hábiles se conocen de antemano, así que la regresión no usa información futura. La variable COVID vale siempre 0 en el periodo de predicción.
4. **Validación cruzada con origen móvil:** cada mes entre dic 2014 y sep 2024 se reestima cada modelo, incluida la selección automática de órdenes, y se predice de 1 a 12 meses vista. Métricas: MAE, RMSE, MAPE, MASE, sesgo y cobertura de los intervalos.
5. **Test reservado:** con los modelos congelados en septiembre de 2025 se predicen los 12 meses siguientes, que nunca se usaron para tomar ninguna decisión.
6. **Diagnóstico y predicción:** revisión de residuos y un análisis de sensibilidad (¿hace falta diferenciar?), y después una predicción a 12 meses desde octubre de 2026.

![Error según el horizonte de predicción](outputs/figures/fig07_cv_error_by_horizon.png)

<details>
<summary><b>Más resultados</b></summary>

- [Error a lo largo del tiempo](outputs/figures/fig08_cv_error_over_time.png): todos los modelos fallan cuando el confinamiento de 2020 cae dentro de la ventana de predicción. El modelo de regresión es el que antes se recupera.
- [Cobertura de los intervalos](outputs/figures/fig09_interval_coverage.png) y [diagnóstico de residuos](outputs/figures/fig11_residual_diagnostics.png). El test de Ljung-Box todavía detecta algo de autocorrelación (p ≈ 0,03), pero ninguna autocorrelación individual supera 0,13.
- Comprobación de la diferenciación: el modelo elegido tiene un coeficiente MA(1) regular de −0,98. Un valor tan cercano a −1 suele indicar que diferenciar no hace falta. Sin embargo, el mismo modelo forzado a `d = 0` es peor (MASE 0,86 frente a 0,78) e infrapredice 237 kt de media. La serie tiene un nivel que se mueve lentamente, así que se mantiene la diferenciación.
- Comprobación de los regresores: el mismo modelo solo con días hábiles alcanza un MASE de 0,82, entre el SARIMA sin regresores (0,97) y el modelo completo (0,78) ([tabla](outputs/tables/cv_sensitivity_regressors.csv)).
- Todas las tablas están en [`outputs/tables/`](outputs/tables/).

</details>

## Predicción para octubre de 2026 – septiembre de 2027

![Predicción a 12 meses](outputs/figures/fig12_final_forecast.png)

Valores mensuales e intervalos: [`outputs/tables/final_forecast.csv`](outputs/tables/final_forecast.csv).

## Limitaciones

- El modelo solo usa la propia serie y el calendario. Un indicador adelantado, como la producción industrial, podría anticipar cambios de tendencia, pero también habría que predecirlo a 12 meses.
- Solo se cuentan los festivos nacionales, incluido el Viernes Santo. No se modelizan el Jueves Santo, los festivos autonómicos ni otros efectos de la Semana Santa más allá del propio festivo.
- En peso dominan los productos a granel. Una serie en valor deflactada por precios contaría otra historia económica.
- Eurostat revisa los últimos meses, así que una nueva descarga no coincidirá exactamente con esta.

## Estructura del repositorio

```text
├── run_all.R                     # ejecuta todo, en orden
├── R/                            # funciones reutilizables
│   ├── setup.R                   #   paquetes, fechas clave, estilo de gráficos
│   ├── data.R                    #   carga y limpieza
│   ├── calendar.R                #   días hábiles en España
│   ├── models.R                  #   los cinco métodos de predicción
│   └── evaluation.R              #   métricas de error y cobertura
├── analysis/
│   ├── 00_download_data.R        #   opcional: actualizar datos desde la API de Eurostat
│   ├── 01_explore.R              #   comprobaciones de datos y figuras exploratorias
│   ├── 02_cross_validation.R     #   validación cruzada con origen móvil (con caché)
│   └── 03_test_and_forecast.R    #   test reservado, diagnóstico y predicción
├── data/raw/                     # copia de los datos de Eurostat + evidencia de 2008
├── outputs/figures/ · outputs/tables/
├── report/report.qmd             # código Quarto del informe completo
└── docs/index.html               # informe renderizado (GitHub Pages)
```

## Cómo reproducirlo

Necesita R (≥ 4.1) y los paquetes `forecast`, `ggplot2`, `dplyr`, `tidyr`, `readr`, `patchwork`, `scales`, `jsonlite`, `knitr` y `rmarkdown`. [Quarto](https://quarto.org) es opcional y solo hace falta para el informe HTML.

```bash
git clone https://github.com/adriangomezc/macroeconomic-time-series-forecasting.git
cd macroeconomic-time-series-forecasting
Rscript run_all.R
```

Los resultados de la validación cruzada se guardan en `outputs/cache/`. Para recalcularlos, borra esa carpeta (o define `FORCE_CV=true`); tarda unos 10 minutos. Las versiones de los paquetes están en [`outputs/session_info.txt`](outputs/session_info.txt).

## Autor

**Adrián Gómez Conde**: modelización estadística, predicción y análisis de datos aplicado con R.
