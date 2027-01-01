CREATE OR REPLACE VIEW mart_overbooking_simulation AS

WITH rates AS (
    SELECT
        vw_superset_bookings.hotel,
        vw_superset_bookings.lead_time_band,
        COUNT(*) AS historical_bookings,
        AVG(vw_superset_bookings.is_canceled::numeric) AS historical_cancel_rate
    FROM vw_superset_bookings
    GROUP BY
        vw_superset_bookings.hotel,
        vw_superset_bookings.lead_time_band
),

scenario AS (
    SELECT
        rates.hotel,
        rates.lead_time_band,
        100::numeric AS planned_bookings,
        95::numeric AS target_occupied_rooms,
        rates.historical_bookings,
        rates.historical_cancel_rate
    FROM rates
)

SELECT
    hotel,
    lead_time_band,
    planned_bookings,
    target_occupied_rooms,
    historical_bookings,
    historical_cancel_rate,
    planned_bookings * historical_cancel_rate AS expected_cancellations,
    planned_bookings * (1::numeric - historical_cancel_rate) AS expected_arrivals,
    GREATEST(
        0::numeric,
        target_occupied_rooms - planned_bookings * (1::numeric - historical_cancel_rate)
    ) AS expected_shortfall_to_target,
    CEIL(
        target_occupied_rooms / NULLIF(1::numeric - historical_cancel_rate, 0::numeric)
    ) AS bookings_needed_for_target,
    CASE lead_time_band
        WHEN '0-6 days' THEN 1
        WHEN '7-29 days' THEN 2
        WHEN '30-89 days' THEN 3
        WHEN '90-179 days' THEN 4
        WHEN '180+ days' THEN 5
        ELSE 6
    END AS lead_time_sort
FROM scenario;