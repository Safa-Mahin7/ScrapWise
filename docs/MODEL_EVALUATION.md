# ScrapWise model results • 25 December 2026

Reviewed against integration commit b470dcf. Each number applies only to the task and data described below.

## Identifying an e-waste device

The [original test report](https://github.com/Safa-Mahin7/ScrapWise/blob/e26d678ea3a4be542241452de2fc9a269f5de1e5/ml/ewaste_classification/device_classifier/models/evaluation_results.json) records **90.83% test accuracy**. The confusion matrix contains 99 correct classifications out of 109 images across keyboard, laptop, microwave, mouse, smartphone and TV. The six-class Keras model and class list have identical Git blob hashes in both branches. The test images are absent, so this is a cross-checked historical result. The app can also use detection rules and manual selection. Its end-to-end performance has not been measured.

## Object detection

Saved validation metrics from each best.pt checkpoint under runs, read from train_metrics without running the serialized models. No independent labeled image set was available for a rerun.

| Task | Precision | Recall | mAP@0.50 | mAP@0.50:0.95 |
| --- | ---: | ---: | ---: | ---: |
| Mouse detection | 94.98% | 97.06% | 99.34% | 76.00% |
| Keyboard damage | 75.58% | 70.75% | 71.32% | 48.05% |
| Laptop damage | 69.62% | 17.16% | 19.54% | 11.20% |

Laptop recall is low. A missed detection cannot establish that there is no damage. Mouse identification does not measure mouse damage. No verified segmentation IoU or Dice score was found for smartphone damage. TV and microwave condition assessments use questionnaires.

## Scrap weight forecasting

Fresh run of ml/scrap_forecasting/train_forecasting_v2.py using scikit-learn 1.8.0. The supplied synthetic data has 14,976 rows, of which 14,400 have enough history. The first 80 usable weeks (11,520 rows) were used for model selection and fitting. Three time-ordered validation folds selected Extra Trees by mean absolute error. The final 20 weeks started on 15 June 2026. Each row represents one locality and material in one week.

| Method | Test predictions | MAE (kg) | RMSE (kg) | R² |
| --- | ---: | ---: | ---: | ---: |
| Previous week, one step ahead | 2,880 | 2.1094 | 4.6549 | 0.6769 |
| Random Forest in V2, one step ahead | 2,880 | 1.6280 | 3.6119 | 0.8055 |
| Extra Trees, one step ahead | 2,880 | 1.5525 | 3.5009 | 0.8172 |
| Extra Trees, nine steps ahead | 1,728 | 1.6560 | 3.5263 | 0.8251 |

One-step predictions use observed history up to the prior week. For the nine-step backtest, use the same fitted model, 12 rolling origins and 144 series. Recursively feed predicted weights and trailing four-week household means into the next step. Score the rounded ninth prediction for each series. The evaluation windows overlap and the two horizons cover different dates. R² is not a classification accuracy percentage.

The API serves a saved forecast for 28 December 2026 through 3 January 2027, nine weeks after the last observation. The fresh model reproduced all 144 saved values to two decimals. Matching that file verifies reproducibility, not what people will actually collect. No real-world forecasting accuracy has been established.

## Grouping pickups

Fresh DBSCAN run on 5,000 synthetic requests using 500 metres and at least two compatible requests per cluster. All 3,487 pending request IDs appeared exactly once. Of those, 3,361 were grouped into 909 clusters and 126 were left ungrouped. The 96.39% grouping rate measures coverage, not correctness.
