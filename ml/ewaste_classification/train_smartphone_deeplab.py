import csv
from pathlib import Path

import numpy as np
import tensorflow as tf
from PIL import Image

BASE = Path("ml/ewaste_classification")
MANIFEST = BASE / "evaluation/smartphone_dataset_split.csv"
MODEL_DIR = BASE / "models"
EVAL_DIR = BASE / "evaluation"

MODEL_DIR.mkdir(parents=True, exist_ok=True)
EVAL_DIR.mkdir(parents=True, exist_ok=True)

IMAGE_SIZE = 256
BATCH_SIZE = 4
EPOCHS = 40
SEED = 42

tf.keras.utils.set_random_seed(SEED)

with MANIFEST.open("r", encoding="utf-8") as f:
    records = list(csv.DictReader(f))

train_records = [r for r in records if r["split"] == "train"]
val_records = [r for r in records if r["split"] == "validation"]
test_records = [r for r in records if r["split"] == "test"]

# Calculate positive-pixel weight using TRAINING masks only.
positive_pixels = 0
total_pixels = 0

for record in train_records:
    with Image.open(record["mask_path"]) as img:
        mask = np.asarray(img.convert("L")) > 127
    positive_pixels += np.count_nonzero(mask)
    total_pixels += mask.size

if positive_pixels == 0 or positive_pixels == total_pixels:
    raise ValueError("Invalid training mask balance.")

positive_weight = (total_pixels - positive_pixels) / positive_pixels

print(f"\nCalculated positive-pixel weight: {positive_weight:.2f}")


def load_pair(record):
    with Image.open(record["image_path"]) as img:
        image = img.convert("RGB").resize(
            (IMAGE_SIZE, IMAGE_SIZE), Image.Resampling.BILINEAR
        )
        image = np.asarray(image, dtype=np.float32) / 127.5 - 1.0

    with Image.open(record["mask_path"]) as img:
        mask = img.convert("L").resize(
            (IMAGE_SIZE, IMAGE_SIZE), Image.Resampling.NEAREST
        )
        mask = np.asarray(mask, dtype=np.uint8)
        mask = (mask > 127).astype(np.float32)
        mask = np.expand_dims(mask, axis=-1)

    return image, mask


def make_dataset(samples, training=False):
    images = []
    masks = []

    for record in samples:
        image, mask = load_pair(record)
        images.append(image)
        masks.append(mask)

    ds = tf.data.Dataset.from_tensor_slices((
        np.asarray(images, dtype=np.float32),
        np.asarray(masks, dtype=np.float32)
    ))

    if training:
        ds = ds.shuffle(len(images), seed=SEED)

        def augment(image, mask):
            flip = tf.random.uniform(()) > 0.5
            image = tf.cond(
                flip,
                lambda: tf.image.flip_left_right(image),
                lambda: image
            )
            mask = tf.cond(
                flip,
                lambda: tf.image.flip_left_right(mask),
                lambda: mask
            )
            return image, mask

        ds = ds.map(augment, num_parallel_calls=tf.data.AUTOTUNE)

    return ds.batch(BATCH_SIZE).prefetch(tf.data.AUTOTUNE)


def dice_loss(y_true, y_pred):
    smooth = 1.0
    intersection = tf.reduce_sum(y_true * y_pred, axis=[1, 2, 3])
    total = tf.reduce_sum(y_true + y_pred, axis=[1, 2, 3])
    dice = (2.0 * intersection + smooth) / (total + smooth)
    return 1.0 - tf.reduce_mean(dice)


def combined_loss(y_true, y_pred):
    bce = tf.keras.losses.binary_crossentropy(y_true, y_pred)
    return tf.reduce_mean(bce) + dice_loss(y_true, y_pred)


def dice_metric(y_true, y_pred):
    smooth = 1.0
    intersection = tf.reduce_sum(y_true * y_pred, axis=[1, 2, 3])
    total = tf.reduce_sum(y_true + y_pred, axis=[1, 2, 3])
    return tf.reduce_mean((2.0 * intersection + smooth) / (total + smooth))


def iou_metric(y_true, y_pred):
    smooth = 1.0
    intersection = tf.reduce_sum(y_true * y_pred, axis=[1, 2, 3])
    union = tf.reduce_sum(
        y_true + y_pred - y_true * y_pred, axis=[1, 2, 3]
    )
    return tf.reduce_mean((intersection + smooth) / (union + smooth))


def conv_block(x, filters):
    x = tf.keras.layers.Conv2D(
        filters, 3, padding="same", use_bias=False
    )(x)
    x = tf.keras.layers.BatchNormalization()(x)
    x = tf.keras.layers.ReLU()(x)
    return x


def build_deeplab():
    inputs = tf.keras.Input(
        shape=(IMAGE_SIZE, IMAGE_SIZE, 3)
    )

    backbone = tf.keras.applications.MobileNetV2(
        input_tensor=inputs,
        include_top=False,
        weights="imagenet"
    )
    backbone.trainable = False

    low_level = backbone.get_layer("block_3_expand_relu").output
    high_level = backbone.get_layer("out_relu").output

    branches = []

    for dilation in [1, 2, 4, 6]:
        branch = tf.keras.layers.Conv2D(
            128, 3, padding="same",
            dilation_rate=dilation, use_bias=False
        )(high_level)
        branch = tf.keras.layers.BatchNormalization()(branch)
        branch = tf.keras.layers.ReLU()(branch)
        branches.append(branch)

    x = tf.keras.layers.Concatenate()(branches)
    x = conv_block(x, 128)

    x = tf.keras.layers.UpSampling2D(
        size=(8, 8), interpolation="bilinear"
    )(x)

    low_level = tf.keras.layers.Conv2D(
        48, 1, padding="same", use_bias=False
    )(low_level)
    low_level = tf.keras.layers.BatchNormalization()(low_level)
    low_level = tf.keras.layers.ReLU()(low_level)

    x = tf.keras.layers.Concatenate()([x, low_level])
    x = conv_block(x, 128)
    x = conv_block(x, 128)

    x = tf.keras.layers.Resizing(
        IMAGE_SIZE, IMAGE_SIZE, interpolation="bilinear"
    )(x)

    outputs = tf.keras.layers.Conv2D(
        1, 1, activation="sigmoid"
    )(x)

    return tf.keras.Model(inputs, outputs)
print("\nSMARTPHONE DAMAGE SEGMENTATION - MOBILENETV2 DEEPLAB EXPERIMENT")
print("Training:", len(train_records))
print("Validation:", len(val_records))
print("Testing:", len(test_records))

train_ds = make_dataset(train_records, training=True)
val_ds = make_dataset(val_records)
test_ds = make_dataset(test_records)

model = build_deeplab()
model.compile(
    optimizer=tf.keras.optimizers.Adam(learning_rate=0.001),
    loss=combined_loss,
    metrics=[dice_metric, iou_metric]
)

model.summary()

model_path = MODEL_DIR / "smartphone_damage_deeplab.keras"

callbacks = [
    tf.keras.callbacks.EarlyStopping(
        monitor="val_loss",
        patience=7,
        restore_best_weights=True
    ),
    tf.keras.callbacks.ModelCheckpoint(
        str(model_path),
        monitor="val_loss",
        save_best_only=True
    )
]

history = model.fit(
    train_ds,
    validation_data=val_ds,
    epochs=EPOCHS,
    callbacks=callbacks
)

model.save(model_path)

history_path = EVAL_DIR / "deeplab_training_history.csv"

with history_path.open("w", newline="", encoding="utf-8") as f:
    writer = csv.writer(f)
    writer.writerow(["epoch"] + list(history.history.keys()))

    for i in range(len(history.history["loss"])):
        writer.writerow(
            [i + 1] + [history.history[key][i] for key in history.history]
        )

print("\nBEST VALIDATION LOSS:", min(history.history["val_loss"]))
print("MODEL SAVED:", model_path)
print("HISTORY SAVED:", history_path)

predictions = model.predict(test_ds, verbose=1)
all_true = np.concatenate([y.numpy() for _, y in test_ds], axis=0)
predicted_masks = (predictions >= 0.5).astype(np.float32)

intersection = np.sum(all_true * predicted_masks)
union = np.sum(
    all_true + predicted_masks - all_true * predicted_masks
)
total = np.sum(all_true) + np.sum(predicted_masks)

test_dice = (2 * intersection + 1e-7) / (total + 1e-7)
test_iou = (intersection + 1e-7) / (union + 1e-7)

print("\nHELD-OUT TEST RESULTS")
print("=====================")
print("Test images:", len(test_records))
print(f"Dice score: {test_dice:.4f}")
print(f"IoU score:  {test_iou:.4f}")
print("\nWeighted experiment complete.")
