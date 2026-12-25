# Build the real Flutter app, then serve it alongside FastAPI.
FROM debian:bookworm-slim AS flutter-build
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils libglu1-mesa && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}" CI=true
RUN git config --global --add safe.directory /opt/flutter && flutter precache --web
WORKDIR /src
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY lib ./lib
COPY assets ./assets
COPY web ./web
COPY l10n.yaml ./
RUN flutter build web --release --no-pub --dart-define=API_BASE_URL=same-origin

FROM python:3.13-slim-bookworm AS runtime
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 CUDA_VISIBLE_DEVICES=-1 OMP_NUM_THREADS=2 TF_NUM_INTRAOP_THREADS=2 TF_NUM_INTEROP_THREADS=2 YOLO_CONFIG_DIR=/tmp/ultralytics SCRAPWISE_WEB_DIR=/app/public SCRAPWISE_ENV=production PYTHON_DOTENV_DISABLED=1
WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 libgomp1 ca-certificates && rm -rf /var/lib/apt/lists/*
COPY requirements-deploy.txt ./
RUN pip install --no-cache-dir torch torchvision --index-url https://download.pytorch.org/whl/cpu && pip install --no-cache-dir -r requirements-deploy.txt && pip check
COPY backend ./backend
COPY ml/ewaste_classification/device_classifier ./ml/ewaste_classification/device_classifier
COPY ml/ewaste_classification/models ./ml/ewaste_classification/models
COPY ml/scrap_forecasting/evaluation ./ml/scrap_forecasting/evaluation
COPY ml/scrap_forecasting/data/raw ./ml/scrap_forecasting/data/raw
COPY ml/scrap_forecasting/data/synthetic ./ml/scrap_forecasting/data/synthetic
COPY runs ./runs
COPY yolov8n.pt ./
COPY --from=flutter-build /src/build/web ./public
RUN useradd --create-home --uid 10001 scrapwise && chown -R scrapwise:scrapwise /app
USER scrapwise
EXPOSE 8080
CMD ["sh","-c","exec python -m uvicorn backend.app.main:app --host 0.0.0.0 --port ${PORT:-8080} --workers 1"]
