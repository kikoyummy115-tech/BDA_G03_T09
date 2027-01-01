# BDA Group 03 — Topic 09: Hotel Booking Demand Analytics

# Course : Big Data Analytic

- supervisor : Chen Sovann

# Member

- Neang Saksopheaktra
- Uy Rathbanditpitou
- Sorn Vireaksothearith

## Research question

How do booking lead time, deposit policy, customer segment, distribution channel, hotel type, and seasonal demand relate to cancellation risk, and how can hotels use the results to set safer overbooking limits and pricing priorities?

## Dataset

- 119,390 booking records, 32 columns in the commonly distributed combined CSV
- Two properties in Portugal: a city hotel and a resort hotel
- Arrival dates: 1 July 2015–31 August 2017
- Includes completed and cancelled bookings
- Original dataset article: https://www.sciencedirect.com/science/article/pii/S2352340918315191
- Kaggle download (free account may be required): https://www.kaggle.com/datasets/jessemostipak/hotel-booking-demand
- Public CSV mirror: https://github.com/aaqibqadeer/Hotel-booking-demand/blob/master/hotel_bookings.csv

Download `hotel_bookings.csv` and place it in `data/raw/`. Do not upload the full dataset to the submission ZIP. The ETL writes `data/sample/hotel_bookings_sample_1000.csv`.

## Quick start (Windows PowerShell)

```powershell
py -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
# Put hotel_bookings.csv in data/raw/
python etl/run_etl.py
```

## PostgreSQL + Superset

```powershell
docker compose up -d
```

PostgreSQL: `localhost:5432`, database `hotel_analytics`, user `hotel_user`, password `hotel_pass`.
Superset: http://localhost:8088 (first startup may take several minutes).
Create the Superset admin user if prompted, then add PostgreSQL database:
`postgresql+psycopg2://hotel_user:hotel_pass@postgres:5432/hotel_analytics`

Load tables and views:

```powershell
psql "postgresql://hotel_user:hotel_pass@localhost:5432/hotel_analytics" -f sql/schema.sql
psql "postgresql://hotel_user:hotel_pass@localhost:5432/hotel_analytics" -f sql/analytics_views.sql
```

The ETL appends the cleaned fact rows to the table created by `schema.sql`. Run the ETL first, then run `analytics_views.sql, cancellation_driver.sql, schema.sql, second_analytics_view.sql, simulation_booking.sql` so the dimensions are populated and the views reflect the loaded data. The ETL can load directly to PostgreSQL when `DATABASE_URL` is set:

or use neon for postgres

```powershell
$env:DATABASE_URL="postgresql+psycopg2://hotel_user:hotel_pass@localhost:5432/hotel_analytics"
python etl/run_etl.py
```

## Prediction / simulation

`mart_overbooking_simulation` is a transparent scenario model, not a trained forecast. It applies historical cancellation rates by hotel type and lead-time band to planned demand. The default scenario assumes 100 upcoming reservations and a target of 95 occupied rooms. It estimates expected cancellations, expected arrivals, and a conservative buffer. These are scenario assumptions and must be labelled as such in the dashboard.

## Data quality and interpretation cautions

- `reservation_status` and `reservation_status_date` directly encode the eventual outcome. They are excluded from model predictors to avoid target leakage.
- Missing `children` values are treated as zero only after checking that the count is missing; this assumption is documented.
- `agent` and `company` are not included in the star schema because they are highly sparse identifiers and are not needed for the core business question.
- Negative ADR and bookings with zero guests are flagged and excluded from the clean analytical fact table; the ETL report records counts.
- The dataset is historical and limited to two Portuguese hotels. It is not a representative sample of all hotels or current travel markets.
- Correlation is not causation. Do not claim that a booking attribute causes cancellation.
- Overbooking simulation is not operational authorization. Hotels need live inventory, room type, walk/relocation cost, legal obligations, and forecast uncertainty before acting.

## Expected submission folder

`BDA_G03_T09/` with `dashboard/`, `sql/`, `etl/`, `data/sample/`, `data/dictionary/`, `video/`. Paper intentionally omitted per user request.
