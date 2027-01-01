from pathlib import Path
import os, json
import numpy as np
import pandas as pd
from sqlalchemy import create_engine, text
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import OneHotEncoder, StandardScaler
from sklearn.impute import SimpleImputer
from sklearn.pipeline import Pipeline
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score, brier_score_loss
from sklearn.model_selection import train_test_split
import joblib


ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data/raw/hotel_bookings.csv"
OUT = ROOT / "data/processed"
SAMPLE = ROOT / "data/sample"
OUT.mkdir(parents=True, exist_ok=True); SAMPLE.mkdir(parents=True, exist_ok=True)


MONTHS = {m:i for i,m in enumerate(
    ["January","February","March","April","May","June","July","August","September","October","November","December"],1)}


def main():
    
    
    if not RAW.exists():
        raise FileNotFoundError(f"Download hotel_bookings.csv and place it at {RAW}")
    df = pd.read_csv(RAW)
    
    initial = len(df)
    required = {"hotel","is_canceled","lead_time","arrival_date_year","arrival_date_month",
                "arrival_date_day_of_month","adr","adults","children","babies"}
    
    missing_cols = required - set(df.columns)
    if missing_cols: raise ValueError(f"Missing required columns: {sorted(missing_cols)}")

    report = {"source_rows": initial, "source_columns": len(df.columns)}
    
    df["children"] = pd.to_numeric(df["children"], errors="coerce").fillna(0)
    df["country"] = df.get("country", pd.Series(index=df.index, dtype="object")).fillna("Unknown")
    df["market_segment"] = df.get("market_segment", pd.Series(index=df.index, dtype="object")).fillna("Unknown")
    df["distribution_channel"] = df.get("distribution_channel", pd.Series(index=df.index, dtype="object")).fillna("Unknown")
    df["deposit_type"] = df.get("deposit_type", pd.Series(index=df.index, dtype="object")).fillna("Unknown")
    
    df["customer_type"] = df.get("customer_type", pd.Series(index=df.index, dtype="object")).fillna("Unknown")
    df["reserved_room_type"] = df.get("reserved_room_type", pd.Series(index=df.index, dtype="object")).fillna("Unknown")
    df["assigned_room_type"] = df.get("assigned_room_type", pd.Series(index=df.index, dtype="object")).fillna("Unknown") 
    df["meal"] = df.get("meal", pd.Series(index=df.index, dtype="object")).fillna("Unknown")
    df["arrival_date_month_num"] = df["arrival_date_month"].map(MONTHS)
    df["arrival_date"] = pd.to_datetime(dict(
        year=df["arrival_date_year"], month=df["arrival_date_month_num"],
        day=df["arrival_date_day_of_month"]), errors="coerce")
        
    df["total_guests"] = df["adults"] + df["children"] + df["babies"]
    df["total_nights"] = df["stays_in_weekend_nights"] + df["stays_in_week_nights"]
    df["total_booking_value"] = df["adr"] * df["total_nights"]
    df["is_canceled"] = pd.to_numeric(df["is_canceled"], errors="coerce").fillna(0).astype(int)

    report["invalid_arrival_dates"] = int(df["arrival_date"].isna().sum())
    report["missing_children_filled_zero"] = int(pd.read_csv(RAW, usecols=["children"])["children"].isna().sum())
    report["negative_adr_rows"] = int((df["adr"] < 0).sum())
    report["zero_guest_rows"] = int((df["total_guests"] == 0).sum())

    clean = df.dropna(subset=["arrival_date"]).copy()
    clean = clean[(clean["adr"] >= 0) & (clean["total_guests"] > 0)].copy()
    report["clean_rows"] = len(clean)
    report["excluded_rows"] = initial - len(clean)

    # Fact table: one row per booking. No personally identifying guest fields are present.
    keep = [
        "hotel","is_canceled","lead_time","arrival_date","arrival_date_year",
        "arrival_date_month","arrival_date_month_num","arrival_date_day_of_month",
        "stays_in_weekend_nights","stays_in_week_nights","total_nights",
        "adults","children","babies","total_guests","meal","country",
        "market_segment","distribution_channel","is_repeated_guest",
        "previous_cancellations","previous_bookings_not_canceled","reserved_room_type",
        "assigned_room_type","booking_changes","deposit_type","customer_type",
        "adr","total_booking_value","required_car_parking_spaces",
        "total_of_special_requests","days_in_waiting_list"
    ]

    for c in keep:
        if c not in clean: clean[c] = 0 if c in ["previous_cancellations","previous_bookings_not_canceled","booking_changes","required_car_parking_spaces","total_of_special_requests","days_in_waiting_list"] else "Unknown"
    clean = clean[keep].copy()
    clean.insert(0, "booking_id", np.arange(1, len(clean)+1))
    clean.to_csv(OUT / "fact_bookings_clean.csv", index=False)
    clean.sample(n=min(1000,len(clean)), random_state=42).to_csv(SAMPLE / "hotel_bookings_sample_1000.csv", index=False)

    # Small, transparent logistic baseline. Never use reservation_status or its date.
    predictors = [
        "hotel","lead_time","arrival_date_year","arrival_date_month_num",
        "total_nights","adults","children","babies","market_segment",
        "distribution_channel","deposit_type","customer_type",
        "is_repeated_guest","previous_cancellations","booking_changes",
        "adr","total_of_special_requests"]
    
    X = clean[predictors].copy(); y = clean["is_canceled"]
    cat = [
        "hotel",
        "market_segment",
        "distribution_channel",
        "deposit_type",
        "customer_type"
    ]

    num = [
        c for c in predictors if c not in cat
    ]

    # Ensure categorical columns contain strings
    for c in cat:
        X[c] = X[c].fillna("Unknown").astype(str)

    # Ensure numerical columns contain numbers
    for c in num:
        X[c] = pd.to_numeric(X[c], errors="coerce")

    prep = ColumnTransformer([
        ("num", Pipeline([("impute",SimpleImputer(strategy="median")),("scale",StandardScaler())]), num),
        ("cat", Pipeline([("impute",SimpleImputer(strategy="most_frequent")),("onehot",OneHotEncoder(handle_unknown="ignore"))]), cat)
    ])
    
    Xtr, Xte, ytr, yte = train_test_split(X,y,test_size=.2,random_state=42,stratify=y)
    model = Pipeline([("prep",prep),("clf",LogisticRegression(max_iter=1000,class_weight="balanced"))])
    model.fit(Xtr,ytr)
    prob = model.predict_proba(Xte)[:,1]
    
    report["baseline_model"] = {"model":"class-weighted logistic regression",
        "test_rows":len(yte),"roc_auc":round(float(roc_auc_score(yte,prob)),4),
        "brier_score":round(float(brier_score_loss(yte,prob)),4),
        "predictors":predictors,"target_leakage_excluded":["reservation_status","reservation_status_date"]}
    joblib.dump(model, OUT / "cancellation_model.joblib")
    
    # Store scored rows for scenario exploration; this is historical holdout probability, not future demand.
    scored = clean.loc[Xte.index, ["booking_id","hotel","lead_time","arrival_date","is_canceled"]].copy()
    scored["predicted_cancellation_probability"] = prob
    scored.to_csv(OUT / "model_holdout_scores.csv", index=False)

    with open(OUT / "etl_report.json","w") as f: json.dump(report,f,indent=2)
    db = os.getenv("DATABASE_URL")

    if db:
        engine = create_engine(db)

        # Load cleaned bookings in smaller batches
        clean.to_sql(
            "fact_bookings",
            engine,
            if_exists="append",
            index=False,
            method="multi",
            chunksize=1000
        )

        # Load model predictions
        scored.to_sql(
            "model_holdout_scores",
            engine,
            if_exists="replace",
            index=False,
            method="multi",
            chunksize=1000
        )
        print(f"Successfully loaded {len(clean):,} bookings into Neon PostgreSQL.")
        engine.dispose()
        print(json.dumps(report,indent=2))

if __name__ == "__main__": 
    main()
