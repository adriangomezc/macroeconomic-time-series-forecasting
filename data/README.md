# Data

## `raw/eurostat_ds045409_spain_intra_eu_imports.csv`

Monthly snapshot from **Eurostat Comext, dataset `DS-045409`** ("EU trade since 1988 by HS2-4-6 and CN8").

| Field | Value |
|---|---|
| Reporter | `ES` Spain (incl. Canary Islands) |
| Flow | `1` Imports |
| Product | `TOTAL` all products |
| Frequency | `M` monthly |
| Period | 2000-01 to 2026-09 (321 months) |
| Downloaded | 2026-12-06, from the Eurostat dissemination API (dataset last updated by Eurostat on 2026-11-13) |

| Column | Partner | Indicator | Unit |
|---|---|---|---|
| `qty_100kg_intra_eu27_2020` | `INT_EU27_2020`, fixed EU27 composition (2020) | `QUANTITY_IN_100KG` | 100 kg (divide by 10,000 for kilotonnes) |
| `qty_100kg_intra_eu_current` | `INT_EU`, the EU as it was at each date | `QUANTITY_IN_100KG` | 100 kg |
| `value_eur_intra_eu27_2020` | `INT_EU27_2020` | `VALUE_IN_EUROS` | euros |

API query used (one call per partner and indicator):

```
https://ec.europa.eu/eurostat/api/comext/dissemination/statistics/1.0/data/DS-045409?reporter=ES&product=TOTAL&flow=1&freq=M&partner=INT_EU27_2020&indicators=QUANTITY_IN_100KG
```

`analysis/00_download_data.R` rebuilds this file. Eurostat revises recent months, so a
new download will not match this snapshot exactly.

## `raw/anomaly_2008_hs2_check.csv`

Value (million EUR) and net mass (kt) of imports from `INT_EU27_2020` for three HS chapters
and the total, in selected months of 2007-2009, taken from the same dataset. It documents the
2008 net-mass anomaly: in HS 90 (optical and measuring instruments) the reported weight goes
from about 6 kt to several hundred kt a month while the value stays around EUR 330 million.

## Data decisions

1. **Fixed partner composition.** The model uses `INT_EU27_2020`. The `INT_EU` aggregate changes
   members over time; when the United Kingdom leaves it in February 2020 the series drops by
   roughly 600 kt a month, six weeks before the first COVID-19 lockdown.
2. **January-July 2008 is treated as missing** and filled with `forecast::na.interp()`. In those
   months the net mass is on average 39% above the same month of 2007 (between +14% and +55%), while the value in euros is on average only 1% higher (between -10% and +15%). Some
   chapters still show unusual weights later in 2008 and in 2009. At the aggregate level that
   effect cannot be separated from the real fall in trade, so it is not corrected.
