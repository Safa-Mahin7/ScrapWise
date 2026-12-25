from pathlib import Path
from datetime import timedelta

import joblib
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent

DATA_PATH = ROOT / "data/synthetic/weekly_forecasting_14976.csv"

MODEL_PATH = (
    ROOT / "experiments"
    / "forecast_v2_20261223_174606_836153"
    / "best_forecasting_v2.joblib"
)

OUTPUT_PATH = ROOT / "evaluation/next_week_forecasts_v2.csv"


def build_features(locality, material, quantities,
                   households, forecast_date):

    recent = quantities[-4:]

    positive = [
        i for i, value in enumerate(quantities)
        if value > 0
    ]

    days_since = (
        (len(quantities) - positive[-1]) * 7
        if positive else np.nan
    )

    week = forecast_date.isocalendar().week

    return {
        "locality_id": locality,
        "material_type": material,
        "qty_lag_1_week_kg": quantities[-1],
        "qty_lag_2_week_kg": quantities[-2],
        "qty_lag_3_week_kg": quantities[-3],
        "qty_lag_4_week_kg": quantities[-4],
        "avg_qty_last_4_weeks_kg": np.mean(recent),
        "participating_households_last_4_weeks":
            np.mean(households[-4:]),
        "days_since_last_collection": days_since,
        "week_sin": np.sin(2 * np.pi * week / 52),
        "week_cos": np.cos(2 * np.pi * week / 52),
        "month": forecast_date.month,
        "qty_std_last_4_weeks": np.std(recent, ddof=1),
        "qty_avg_last_8_weeks": np.mean(quantities[-8:]),
        "qty_recent_change": quantities[-1] - quantities[-2],
        "qty_min_last_4_weeks": min(recent),
        "qty_max_last_4_weeks": max(recent)
    }


def forecast_group(model, group, target_start):

    group = group.sort_values("week_start_date")

    locality = group["locality_id"].iloc[0]
    material = group["material_type"].iloc[0]

    quantities = group["actual_collected_kg"].tolist()

    households = group[
        "participating_households_count"
    ].tolist()

    last_date = group["week_start_date"].iloc[-1]

    forecast_date = last_date + pd.Timedelta(days=7)

    horizon = 0

    if len(quantities) < 8:
        raise ValueError("Insufficient historical data.")

    if forecast_date > target_start:
        raise ValueError("Invalid forecast date.")

    while forecast_date <= target_start:

        features = build_features(
            locality,
            material,
            quantities,
            households,
            forecast_date
        )

        inputs = pd.DataFrame(
            [features],
            columns=list(model.feature_names_in_)
        )

        prediction = max(
            0.0, float(model.predict(inputs)[0])
        )

        quantities.append(prediction)

        households.append(
            float(np.mean(households[-4:]))
        )

        horizon += 1

        forecast_date += pd.Timedelta(days=7)

    return {
        "locality_id": locality,
        "material_type": material,
        "forecast_week_start":
            target_start.date().isoformat(),
        "forecast_week_end":
            (target_start + pd.Timedelta(days=6))
            .date().isoformat(),
        "predicted_collection_kg_next_7_days":
            round(prediction, 2),
        "forecast_horizon_weeks": horizon,
        "last_observed_week":
            last_date.date().isoformat(),
        "model": "ExtraTreesRegressor",
        "data_source": "synthetic_prototype"
    }


def main():

    print("\nSCRAPWISE FORECASTING V2")

    model = joblib.load(MODEL_PATH)

    df = pd.read_csv(DATA_PATH)

    df["week_start_date"] = pd.to_datetime(
        df["week_start_date"]
    )

    today = pd.Timestamp.now(
        tz="Asia/Kolkata"
    ).date()

    target_start = pd.Timestamp(
        today + timedelta(days=7 - today.weekday())
    )

    df = df[
        df["week_start_date"] + pd.Timedelta(days=7)
        <= pd.Timestamp(today)
    ].copy()

    results = []

    for _, group in df.groupby(
        ["locality_id", "material_type"]
    ):

        results.append(
            forecast_group(model, group, target_start)
        )

    output = pd.DataFrame(results)

    assert len(output) == 144

    assert np.isfinite(
        output["predicted_collection_kg_next_7_days"]
    ).all()

    assert (
        output["predicted_collection_kg_next_7_days"] >= 0
    ).all()

    if OUTPUT_PATH.exists():
        raise FileExistsError(
            "V2 forecast already exists. "
            "Existing results preserved."
        )

    output.to_csv(OUTPUT_PATH, index=False)

    print("Model: Extra Trees")
    print("Forecast starts:", target_start.date())
    print("Localities:", output["locality_id"].nunique())
    print("Materials:", output["material_type"].nunique())
    print("Forecast records:", len(output))

    print(
        "Forecast horizon:",
        output["forecast_horizon_weeks"].max(),
        "weeks"
    )

    print("\nLOCALITY-WISE FORECASTS")

    print(
        output.groupby("locality_id")[
            "predicted_collection_kg_next_7_days"
        ].sum().round(2).to_string()
    )

    print("\nSaved:", OUTPUT_PATH)
    print("Data source: SYNTHETIC PROTOTYPE")
    print("Original forecast preserved.")
    print("FORECASTING V2 PREDICTION COMPLETED")


if __name__ == "__main__":
    main()