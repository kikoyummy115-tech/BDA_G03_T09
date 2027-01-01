INSERT INTO dim_hotel(hotel_name)
SELECT DISTINCT hotel FROM fact_bookings ON CONFLICT(hotel_name) DO NOTHING;

INSERT INTO dim_date(date_id,calendar_year,month_number,month_name,day_of_month,quarter_number)
SELECT DISTINCT arrival_date, EXTRACT(YEAR FROM arrival_date)::int,
 EXTRACT(MONTH FROM arrival_date)::int, TO_CHAR(arrival_date,'FMMonth'),
 EXTRACT(DAY FROM arrival_date)::int, EXTRACT(QUARTER FROM arrival_date)::int
FROM fact_bookings ON CONFLICT(date_id) DO NOTHING;

INSERT INTO dim_market(market_segment,distribution_channel,customer_type,deposit_type)
SELECT DISTINCT market_segment,distribution_channel,customer_type,deposit_type
FROM fact_bookings
ON CONFLICT(market_segment,distribution_channel,customer_type,deposit_type) DO NOTHING;


CREATE OR REPLACE VIEW vw_fact_star AS
SELECT f.booking_id, h.hotel_id, d.date_id AS arrival_date_id, m.market_id,
       f.is_canceled, f.lead_time, f.total_nights, f.total_guests, f.adr,
       f.total_booking_value, f.total_of_special_requests, f.previous_cancellations
FROM fact_bookings f
JOIN dim_hotel h ON h.hotel_name=f.hotel
JOIN dim_date d ON d.date_id=f.arrival_date
JOIN dim_market m ON m.market_segment=f.market_segment
 AND m.distribution_channel=f.distribution_channel
 AND m.customer_type=f.customer_type
 AND m.deposit_type=f.deposit_type;

CREATE OR REPLACE VIEW vw_superset_bookings AS
SELECT f.*,
       CASE WHEN f.is_canceled=1 THEN 'Canceled' ELSE 'Not Canceled' END AS booking_status,
       CASE WHEN f.lead_time < 7 THEN '0-6 days'
            WHEN f.lead_time < 30 THEN '7-29 days'
            WHEN f.lead_time < 90 THEN '30-89 days'
            WHEN f.lead_time < 180 THEN '90-179 days'
            ELSE '180+ days' END AS lead_time_band,
       CASE WHEN f.total_nights=0 THEN 'Day use / 0 nights'
            WHEN f.total_nights<=3 THEN '1-3 nights'
            WHEN f.total_nights<=7 THEN '4-7 nights'
            ELSE '8+ nights' END AS stay_length_band,
       (f.adr * f.total_nights) AS booking_revenue_proxy,
       (f.adults + f.children + f.babies) AS guest_count
FROM fact_bookings f;

-- Core saved metrics (create as Superset metrics using these expressions).
-- booking_count: COUNT(*)
-- cancellation_rate: SUM(is_canceled)::numeric / NULLIF(COUNT(*),0)
-- average_lead_time: AVG(lead_time)
-- average_daily_rate: AVG(adr)
-- estimated_booking_value: SUM(booking_revenue_proxy)
-- special_request_rate: AVG(total_of_special_requests)

CREATE OR REPLACE VIEW vw_monthly_demand AS
SELECT hotel, DATE_TRUNC('month',arrival_date)::date AS arrival_month,
       COUNT(*) AS bookings,
       SUM(is_canceled) AS canceled_bookings,
       AVG(is_canceled::numeric) AS cancellation_rate,
       AVG(adr) AS average_daily_rate,
       SUM(CASE WHEN is_canceled=0 THEN adr*total_nights ELSE 0 END) AS retained_revenue_proxy
FROM fact_bookings
GROUP BY hotel, DATE_TRUNC('month',arrival_date);

CREATE OR REPLACE VIEW vw_cancellation_drivers AS
SELECT hotel, lead_time_band, deposit_type, market_segment, customer_type,
       COUNT(*) AS bookings,
       SUM(is_canceled) AS cancellations,
       AVG(is_canceled::numeric) AS cancellation_rate,
       AVG(lead_time) AS avg_lead_time,
       AVG(adr) AS avg_adr
FROM vw_superset_bookings
GROUP BY hotel,lead_time_band,deposit_type,market_segment,customer_type;

-- Explicitly labelled scenario simulation, not a live inventory forecast.
CREATE OR REPLACE VIEW mart_overbooking_simulation AS
WITH rates AS (
 SELECT hotel, lead_time_band, COUNT(*) AS historical_bookings,
        AVG(is_canceled::numeric) AS historical_cancel_rate
 FROM vw_superset_bookings
 GROUP BY hotel,lead_time_band
),
scenario AS (
 SELECT hotel, lead_time_band, 100::numeric AS planned_bookings,
        95::numeric AS target_occupied_rooms, historical_bookings,
        historical_cancel_rate
 FROM rates
)
SELECT hotel,lead_time_band,planned_bookings,target_occupied_rooms,
       historical_bookings,historical_cancel_rate,
       planned_bookings*historical_cancel_rate AS expected_cancellations,
       planned_bookings*(1-historical_cancel_rate) AS expected_arrivals,
       GREATEST(0, target_occupied_rooms - planned_bookings*(1-historical_cancel_rate)) AS expected_shortfall_to_target,
       CEIL(target_occupied_rooms / NULLIF(1-historical_cancel_rate,0)) AS bookings_needed_for_target
FROM scenario;
