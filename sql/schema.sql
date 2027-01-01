CREATE TABLE IF NOT EXISTS dim_hotel (
  hotel_id SERIAL PRIMARY KEY,
  hotel_name TEXT UNIQUE NOT NULL
);
CREATE TABLE IF NOT EXISTS dim_date (
  date_id DATE PRIMARY KEY,
  calendar_year INT NOT NULL,
  month_number INT NOT NULL,
  month_name TEXT NOT NULL,
  day_of_month INT NOT NULL,
  quarter_number INT NOT NULL
);
CREATE TABLE IF NOT EXISTS dim_market (
  market_id SERIAL PRIMARY KEY,
  market_segment TEXT NOT NULL,
  distribution_channel TEXT NOT NULL,
  customer_type TEXT NOT NULL,
  deposit_type TEXT NOT NULL,
  UNIQUE(market_segment, distribution_channel, customer_type, deposit_type)
);
CREATE TABLE IF NOT EXISTS fact_bookings (
  booking_id BIGINT PRIMARY KEY,
  hotel TEXT NOT NULL,
  is_canceled INT NOT NULL CHECK (is_canceled IN (0,1)),
  lead_time INT,
  arrival_date DATE NOT NULL,
  arrival_date_year INT,
  arrival_date_month TEXT,
  arrival_date_month_num INT,
  arrival_date_day_of_month INT,
  stays_in_weekend_nights INT,
  stays_in_week_nights INT,
  total_nights INT,
  adults INT,
  children NUMERIC,
  babies INT,
  total_guests NUMERIC,
  meal TEXT,
  country TEXT,
  market_segment TEXT,
  distribution_channel TEXT,
  is_repeated_guest INT,
  previous_cancellations INT,
  previous_bookings_not_canceled INT,
  reserved_room_type TEXT,
  assigned_room_type TEXT,
  booking_changes INT,
  deposit_type TEXT,
  customer_type TEXT,
  adr NUMERIC,
  total_booking_value NUMERIC,
  required_car_parking_spaces INT,
  total_of_special_requests INT,
  days_in_waiting_list INT
);
