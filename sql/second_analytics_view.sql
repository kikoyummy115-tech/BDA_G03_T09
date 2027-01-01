
-- Change country code By : Sorn vireaksothearith


CREATE OR REPLACE VIEW vw_guest_origin_map AS
SELECT
    CASE
        WHEN UPPER(TRIM(country)) = 'CN' THEN 'CHN'
        ELSE UPPER(TRIM(country))
    END AS country_code,
    COUNT(*) AS total_bookings,
    SUM(is_canceled) AS canceled_bookings,
    AVG(is_canceled::numeric) AS cancellation_rate
FROM fact_bookings
WHERE country IS NOT NULL
  AND TRIM(country) <> ''
GROUP BY
    CASE
        WHEN UPPER(TRIM(country)) = 'CN' THEN 'CHN'
        ELSE UPPER(TRIM(country))
    END;


CREATE OR REPLACE VIEW vw_guest_origin_map AS
SELECT
    country AS country_code,
    COUNT(*) AS total_bookings,
    SUM(is_canceled) AS canceled_bookings,
    AVG(is_canceled::numeric) AS cancellation_rate
FROM fact_bookings
WHERE country IS NOT NULL
  AND TRIM(country) <> ''
GROUP BY country;



-- Create headmap 


CREATE OR REPLACE VIEW vw_cancellation_heatmap AS
SELECT
    hotel,
    lead_time_band,
    CASE lead_time_band
        WHEN '0-6 days' THEN 1
        WHEN '7-29 days' THEN 2
        WHEN '30-89 days' THEN 3
        WHEN '90-179 days' THEN 4
        WHEN '180+ days' THEN 5
        ELSE 6
    END AS sort_order,
    market_segment,
    SUM(bookings) AS bookings,
    SUM(cancellations) AS cancellations,
    SUM(cancellations)::numeric
        / NULLIF(SUM(bookings), 0) AS cancellation_rate
FROM vw_cancellation_drivers
GROUP BY
    hotel,
    lead_time_band,
    market_segment;


-- Reviewed By pitou