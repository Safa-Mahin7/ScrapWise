from pathlib import Path
from datetime import datetime
import json
import joblib
import numpy as np
import pandas as pd

from sklearn.base import clone
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import (
    RandomForestRegressor,
    ExtraTreesRegressor,
    GradientBoostingRegressor,
    HistGradientBoostingRegressor
)
from sklearn.linear_model import Ridge, ElasticNet
from sklearn.impute import SimpleImputer
from sklearn.preprocessing import OneHotEncoder, StandardScaler
from sklearn.pipeline import Pipeline
from sklearn.model_selection import TimeSeriesSplit
from sklearn.metrics import (
    mean_absolute_error,
    mean_squared_error,
    r2_score
)

ROOT = Path(__file__).resolve().parent

DATA_PATH = (
    ROOT / "data/synthetic/weekly_forecasting_14976.csv"
)

TARGET = "next_7_days_confirmed_collection_kg"

CATEGORICAL = [
    "locality_id",
    "material_type"
]

ORIGINAL_NUMERIC = [
    "qty_lag_1_week_kg",
    "qty_lag_2_week_kg",
    "qty_lag_4_week_kg",
    "avg_qty_last_4_weeks_kg",
    "participating_households_last_4_weeks",
    "days_since_last_collection",
    "week_sin",
    "week_cos",
    "month"
]

EXTRA_NUMERIC = [
    "qty_lag_3_week_kg",
    "qty_std_last_4_weeks",
    "qty_avg_last_8_weeks",
    "qty_recent_change",
    "qty_min_last_4_weeks",
    "qty_max_last_4_weeks"
]

NUMERIC = ORIGINAL_NUMERIC + EXTRA_NUMERIC


def load_data():

    df = pd.read_csv(DATA_PATH)

    df["week_start_date"] = pd.to_datetime(
        df["week_start_date"]
    )

    keys = [
        "locality_id",
        "material_type",
        "week_start_date"
    ]

    df = df.sort_values(keys).reset_index(drop=True)

    if df.duplicated(keys).any():
        raise ValueError("Duplicate weekly records found.")

    if set(df["data_source"]) != {"synthetic"}:
        raise ValueError("Expected synthetic dataset only.")

    grouped = df.groupby(CATEGORICAL)

    gaps = grouped["week_start_date"].diff().dropna()

    if not gaps.eq(pd.Timedelta(days=7)).all():
        raise ValueError("Missing or irregular weekly dates.")

    quantity = grouped["actual_collected_kg"]

    for lag in [1, 2, 4]:
        expected = quantity.shift(lag)
        column = f"qty_lag_{lag}_week_kg"

        if not np.allclose(
            df[column],
            expected,
            equal_nan=True
        ):
            raise ValueError(f"Incorrect lag: {column}")

    expected_avg = quantity.transform(
        lambda s: s.shift(1).rolling(4).mean()
    )

    if not np.allclose(
        df["avg_qty_last_4_weeks_kg"],
        expected_avg,
        equal_nan=True
    ):
        raise ValueError("Incorrect rolling average.")

    expected_households = grouped[
        "participating_households_count"
    ].transform(
        lambda s: s.shift(1).rolling(4).mean()
    )

    if not np.allclose(
        df["participating_households_last_4_weeks"],
        expected_households,
        equal_nan=True
    ):
        raise ValueError("Incorrect household history.")

    if not np.allclose(
        df[TARGET],
        df["actual_collected_kg"]
    ):
        raise ValueError("Unexpected target definition.")

    df["qty_lag_3_week_kg"] = quantity.shift(3)

    df["qty_std_last_4_weeks"] = quantity.transform(
        lambda s: s.shift(1).rolling(4).std()
    )

    df["qty_avg_last_8_weeks"] = quantity.transform(
        lambda s: s.shift(1).rolling(8).mean()
    )

    df["qty_min_last_4_weeks"] = quantity.transform(
        lambda s: s.shift(1).rolling(4).min()
    )

    df["qty_max_last_4_weeks"] = quantity.transform(
        lambda s: s.shift(1).rolling(4).max()
    )

    df["qty_recent_change"] = (
        df["qty_lag_1_week_kg"]
        - df["qty_lag_2_week_kg"]
    )

    week = df["week_start_date"].dt.isocalendar().week

    df["week_sin"] = np.sin(2 * np.pi * week / 52)
    df["week_cos"] = np.cos(2 * np.pi * week / 52)

    df["month"] = df["week_start_date"].dt.month

    df = df.dropna(
        subset=[
            TARGET,
            "qty_lag_1_week_kg",
            "qty_lag_2_week_kg",
            "qty_lag_4_week_kg",
            "avg_qty_last_4_weeks_kg"
        ]
    ).copy()

    return df


def build_pipeline(model, numeric_features):

    categorical_pipeline = Pipeline([
        ("imputer", SimpleImputer(
            strategy="most_frequent"
        )),
        ("encoder", OneHotEncoder(
            handle_unknown="ignore",
            sparse_output=False
        ))
    ])

    numeric_pipeline = Pipeline([
        ("imputer", SimpleImputer(
            strategy="median",
            add_indicator=True
        )),
        ("scaler", StandardScaler())
    ])

    preprocessing = ColumnTransformer([
        ("categorical", categorical_pipeline, CATEGORICAL),
        ("numeric", numeric_pipeline, numeric_features)
    ])

    return Pipeline([
        ("preprocessing", preprocessing),
        ("model", clone(model))
    ])


def metrics(actual, predicted):

    predicted = np.maximum(predicted, 0)

    return {
        "MAE": float(mean_absolute_error(
            actual, predicted
        )),
        "RMSE": float(np.sqrt(mean_squared_error(
            actual, predicted
        ))),
        "R2": float(r2_score(actual, predicted))
    }


def main():

    print("\nSCRAPWISE FORECASTING V2")
    print("Synthetic data experiment only\n")

    df = load_data()

    dates = sorted(df["week_start_date"].unique())

    split = int(len(dates) * 0.8)

    development_dates = dates[:split]
    test_dates = dates[split:]

    development = df[
        df["week_start_date"].isin(development_dates)
    ].copy()

    test = df[
        df["week_start_date"].isin(test_dates)
    ].copy()

    print("Total usable records:", len(df))
    print("Development records:", len(development))
    print("Final test records:", len(test))
    print("Final test starts:", test_dates[0])

    original_rf = RandomForestRegressor(
        n_estimators=300,
        max_features=0.8,
        min_samples_leaf=2,
        random_state=42,
        n_jobs=-1
    )

    models = {
        "Original Random Forest": (
            original_rf, ORIGINAL_NUMERIC
        ),

        "Random Forest V2": (
            RandomForestRegressor(
                n_estimators=300,
                max_features=0.8,
                min_samples_leaf=2,
                random_state=42,
                n_jobs=-1
            ), NUMERIC
        ),

        "Extra Trees": (
            ExtraTreesRegressor(
                n_estimators=250,
                min_samples_leaf=2,
                random_state=42,
                n_jobs=-1
            ), NUMERIC
        ),

        "Gradient Boosting": (
            GradientBoostingRegressor(
                n_estimators=200,
                learning_rate=0.05,
                max_depth=3,
                random_state=42
            ), NUMERIC
        ),

        "HistGradientBoosting": (
            HistGradientBoostingRegressor(
                max_iter=200,
                learning_rate=0.05,
                random_state=42
            ), NUMERIC
        ),

        "Ridge Regression": (
            Ridge(alpha=1.0), NUMERIC
        ),

        "Elastic Net": (
            ElasticNet(
                alpha=0.01,
                l1_ratio=0.5,
                max_iter=5000
            ), NUMERIC
        )
    }

    splitter = TimeSeriesSplit(n_splits=3)

    folds = list(splitter.split(development_dates))

    comparison = []

    for name, (model, numeric) in models.items():

        print("\nEvaluating:", name, flush=True)

        fold_metrics = []

        features = CATEGORICAL + numeric

        for fold, (train_idx, val_idx) in enumerate(
            folds, start=1
        ):

            train_dates = [
                development_dates[i] for i in train_idx
            ]

            val_dates = [
                development_dates[i] for i in val_idx
            ]

            train = development[
                development["week_start_date"].isin(
                    train_dates
                )
            ]

            val = development[
                development["week_start_date"].isin(
                    val_dates
                )
            ]

            pipeline = build_pipeline(model, numeric)

            pipeline.fit(
                train[features],
                train[TARGET]
            )

            prediction = pipeline.predict(val[features])

            result = metrics(val[TARGET], prediction)

            fold_metrics.append(result)

            print(
                f"Fold {fold}: "
                f"MAE={result['MAE']:.4f}, "
                f"R2={result['R2']:.4f}",
                flush=True
            )

        comparison.append({
            "model": name,
            "CV_MAE": np.mean([
                x["MAE"] for x in fold_metrics
            ]),
            "CV_RMSE": np.mean([
                x["RMSE"] for x in fold_metrics
            ]),
            "CV_R2": np.mean([
                x["R2"] for x in fold_metrics
            ])
        })

    for name, column in [
        ("Previous Week Baseline", "qty_lag_1_week_kg"),
        ("Four Week Average Baseline",
         "avg_qty_last_4_weeks_kg")
    ]:

        fold_metrics = []

        for _, val_idx in folds:

            val_dates = [
                development_dates[i] for i in val_idx
            ]

            val = development[
                development["week_start_date"].isin(
                    val_dates
                )
            ]

            fold_metrics.append(
                metrics(val[TARGET], val[column])
            )

        comparison.append({
            "model": name,
            "CV_MAE": np.mean([
                x["MAE"] for x in fold_metrics
            ]),
            "CV_RMSE": np.mean([
                x["RMSE"] for x in fold_metrics
            ]),
            "CV_R2": np.mean([
                x["R2"] for x in fold_metrics
            ])
        })

    ranking = pd.DataFrame(comparison)

    ranking = ranking.sort_values(
        "CV_MAE"
    ).reset_index(drop=True)

    print("\nVALIDATION MODEL COMPARISON")
    print(ranking.round(4).to_string(index=False))

    best_name = ranking.iloc[0]["model"]

    print("\nBest validation method:", best_name)

    best_pipeline = None

    if best_name in models:

        best_model, best_numeric = models[best_name]

        best_features = CATEGORICAL + best_numeric

        best_pipeline = build_pipeline(
            best_model, best_numeric
        )

        best_pipeline.fit(
            development[best_features],
            development[TARGET]
        )

        predictions = np.maximum(
            best_pipeline.predict(test[best_features]),
            0
        )

    else:

        baseline_column = (
            "qty_lag_1_week_kg"
            if best_name == "Previous Week Baseline"
            else "avg_qty_last_4_weeks_kg"
        )

        best_features = [baseline_column]

        predictions = test[baseline_column].to_numpy()

    final_metrics = metrics(
        test[TARGET], predictions
    )

    original_features = CATEGORICAL + ORIGINAL_NUMERIC

    original_pipeline = build_pipeline(
        original_rf, ORIGINAL_NUMERIC
    )

    original_pipeline.fit(
        development[original_features],
        development[TARGET]
    )

    original_predictions = np.maximum(
        original_pipeline.predict(
            test[original_features]
        ), 0
    )

    original_metrics = metrics(
        test[TARGET], original_predictions
    )

    baseline_metrics = metrics(
        test[TARGET],
        test["qty_lag_1_week_kg"]
    )

    improvement = (
        100 * (
            original_metrics["MAE"]
            - final_metrics["MAE"]
        ) / original_metrics["MAE"]
        if original_metrics["MAE"] > 0
        else None
    )

    print("\nFINAL TEST RESULTS")

    print("Original Random Forest:", original_metrics)
    print("Previous Week Baseline:", baseline_metrics)
    print("Selected method:", best_name)
    print("Selected method metrics:", final_metrics)
    print("MAE improvement percentage:", improvement)

    run_id = datetime.now().strftime(
        "%Y%m%d_%H%M%S_%f"
    )

    output = ROOT / "experiments" / f"forecast_v2_{run_id}"

    output.mkdir(parents=True, exist_ok=False)

    ranking.to_csv(
        output / "model_comparison.csv",
        index=False
    )

    if best_pipeline is not None:

        joblib.dump(
            best_pipeline,
            output / "best_forecasting_v2.joblib"
        )

    results = test[
        CATEGORICAL + ["week_start_date", TARGET]
    ].copy()

    results["original_prediction_kg"] = (
        original_predictions
    )

    results["selected_prediction_kg"] = predictions

    results.to_csv(
        output / "test_predictions.csv",
        index=False
    )

    report = {
        "data_source": "synthetic",
        "evaluation": "rolling one-week-ahead",
        "real_world_accuracy_verified": False,
        "multi_week_accuracy_verified": False,
        "best_method": best_name,
        "original_metrics": original_metrics,
        "baseline_metrics": baseline_metrics,
        "selected_metrics": final_metrics,
        "mae_improvement_percentage": improvement,
        "features": best_features,
        "development_records": len(development),
        "test_records": len(test)
    }

    with open(
        output / "forecast_metrics_v2.json",
        "w",
        encoding="utf-8"
    ) as file:

        json.dump(report, file, indent=4)

    print("\nResults saved to:", output)
    print("Original files preserved.")
    print("FORECASTING V2 COMPLETED")


if __name__ == "__main__":
    main()