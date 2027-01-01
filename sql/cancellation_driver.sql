CREATE OR REPLACE VIEW vw_cancellation_drivers AS
SELECT
    hotel,
    lead_time_band,
    deposit_type,
    market_segment,
    customer_type,

    COUNT(*) AS bookings,
    SUM(is_canceled) AS cancellations,

    AVG(is_canceled::numeric) AS cancellation_rate,

    AVG(lead_time) AS avg_lead_time,
    AVG(adr) AS avg_adr,

    CASE lead_time_band
        WHEN '0-6 days' THEN 1
        WHEN '7-29 days' THEN 2
        WHEN '30-89 days' THEN 3
        WHEN '90-179 days' THEN 4
        WHEN '180+ days' THEN 5
        ELSE 6
    END AS lead_time_sort

FROM vw_superset_bookings

GROUP BY
    hotel,
    lead_time_band,
    deposit_type,
    market_segment,
    customer_type;