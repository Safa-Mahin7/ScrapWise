# ScrapWise

ScrapWise connects households, collectors, traders and administrators in a scrap collection and e-waste management prototype. A household can request a pickup or submit a device photo for assessment. Collectors and traders can coordinate pickups, while administrators review activity and collection forecasts.

**[Explore the integrated application](https://github.com/Safa-Mahin7/ScrapWise/tree/integration/scrapwise-demo-final)** · [Model evaluation](https://github.com/Safa-Mahin7/ScrapWise/blob/b37f24c589507e156ef497a9f1bd760177db350a/docs/MODEL_EVALUATION.md) · [Automated checks](https://github.com/Safa-Mahin7/ScrapWise/actions/runs/51735709589)

## How the system works

The Flutter web and Android clients send requests to a FastAPI backend. FastAPI checks the user's role and reads or writes records in MongoDB Atlas. The web build and API share a Docker container.

| Workflow | What to review | Source |
| --- | --- | --- |
| Pickup and collection | Request a pickup, assign a collector, confirm the transaction and record rewards. | [Flutter screens](https://github.com/Safa-Mahin7/ScrapWise/tree/b470dcf71777b683cc13df69912caf59c278ad65/lib/features) · [API routes](https://github.com/Safa-Mahin7/ScrapWise/tree/b470dcf71777b683cc13df69912caf59c278ad65/backend/app/routers) |
| Pickup grouping | DBSCAN groups nearby pending requests that share a locality, date and time slot. | [Clustering logic](https://github.com/Safa-Mahin7/ScrapWise/blob/b470dcf71777b683cc13df69912caf59c278ad65/backend/app/services/clustering.py) |
| E-waste assessment | Identify a device, allow the user to correct its category and combine image evidence with condition questions. | [Device inference](https://github.com/Safa-Mahin7/ScrapWise/tree/b470dcf71777b683cc13df69912caf59c278ad65/ml/ewaste_classification/device_classifier) · [Assessment rules](https://github.com/Safa-Mahin7/ScrapWise/blob/b470dcf71777b683cc13df69912caf59c278ad65/backend/app/services/ewaste_rules.py) |
| Forecasting | Compare weekly collection estimates across 12 demo localities and 12 material types. The API serves a saved forecast. | [Training and evaluation](https://github.com/Safa-Mahin7/ScrapWise/tree/b470dcf71777b683cc13df69912caf59c278ad65/ml/scrap_forecasting) |

## Team contributions

These examples link to original commits across branches. The account recorded on an integration commit can differ from the author of a feature. The links cover work visible in Git and do not measure each person's share of the project.

| GitHub account | Selected contributions |
| --- | --- |
| [Safa-Mahin7](https://github.com/Safa-Mahin7) | [Backend and ML implementation](https://github.com/Safa-Mahin7/ScrapWise/commit/617f4ee3420d9793ff297fd65c334c2760dcb4ed), [integration and booking fees](https://github.com/Safa-Mahin7/ScrapWise/commit/bde20e7c592b64bd5ff238e967535f2eed09b39a), [deployment preparation](https://github.com/Safa-Mahin7/ScrapWise/commit/b470dcf71777b683cc13df69912caf59c278ad65) |
| [Mehnaazparveen](https://github.com/Mehnaazparveen) | [Flutter foundation](https://github.com/Safa-Mahin7/ScrapWise/commit/7ac6502d420ba7cfe78319b8362779581b830efa), [authentication and pickup transactions](https://github.com/Safa-Mahin7/ScrapWise/commit/dd070bbe27972439e308a5fd0937957b917f0b3f), [revenue and rewards](https://github.com/Safa-Mahin7/ScrapWise/commit/5b174176eaa38f186274fad4bde0da89f7327299) |
| [Sindhu-reddy12](https://github.com/Sindhu-reddy12) | [E-waste inference and trained models](https://github.com/Safa-Mahin7/ScrapWise/commit/eeb621f0d5d07a1bd542a56ff8a65c62e8cb0ec6), [assessment and tests](https://github.com/Safa-Mahin7/ScrapWise/commit/d5efe9fbbd18a93d0fca210722924180a93508c9), [module documentation](https://github.com/Safa-Mahin7/ScrapWise/commit/e26d678ea3a4be542241452de2fc9a269f5de1e5) |

ChatGPT assisted with the hosted sign-in fixes, deployment checks and evaluation review in [PR #1](https://github.com/Safa-Mahin7/ScrapWise/pull/1), and with preparing this overview.

## Evaluation and limitations

- **Device identification** — The [saved confusion matrix](https://github.com/Safa-Mahin7/ScrapWise/blob/e26d678ea3a4be542241452de2fc9a269f5de1e5/ml/ewaste_classification/device_classifier/models/evaluation_results.json) shows 99 correct classifications across 109 images (90.83%). This score covers six device categories only. Damage detection is evaluated separately, and laptop damage recall was low.
- **Forecasting** — Extra Trees had a mean absolute error of 1.55 kg per locality and material across 2,880 one-week test predictions. The data was synthetic. Real-world performance is still unknown.
- **Pickup grouping** — Of 3,487 pending synthetic requests, DBSCAN grouped 3,361 into 909 clusters and left 126 ungrouped. These counts measure coverage.

## Build and review

Use the [integration branch](https://github.com/Safa-Mahin7/ScrapWise/tree/integration/scrapwise-demo-final) for the combined source and [PR #1](https://github.com/Safa-Mahin7/ScrapWise/pull/1) for the hosted authentication changes. The [Flutter tests](https://github.com/Safa-Mahin7/ScrapWise/tree/b470dcf71777b683cc13df69912caf59c278ad65/test) and [backend tests](https://github.com/Safa-Mahin7/ScrapWise/tree/b470dcf71777b683cc13df69912caf59c278ad65/backend/tests) cover application behavior. The [staging guide](https://github.com/Safa-Mahin7/ScrapWise/blob/b37f24c589507e156ef497a9f1bd760177db350a/deployment/README.md) describes Cloud Run setup.

The web build passed automated checks. Live SMS delivery, account activation, payment verification and public deployment remain unverified.
