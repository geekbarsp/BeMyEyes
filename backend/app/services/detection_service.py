import io
from functools import lru_cache
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

HAZARDS = {"car", "truck", "bus", "motorbike", "bicycle"}
FRIENDLY_LABELS = {
    "diningtable": "table",
    "pottedplant": "plant",
    "tvmonitor": "television",
    "cell phone": "phone",
}
MODEL_DIR = Path(__file__).resolve().parents[2] / "models"
INPUT_SIZE = 416


@lru_cache(maxsize=1)
def _model():
    weights = MODEL_DIR / "yolox_tiny.onnx"
    names = MODEL_DIR / "coco.names"
    if not all(path.exists() for path in (weights, names)):
        raise RuntimeError("YOLOX model assets are missing from backend/models.")
    network = cv2.dnn.readNetFromONNX(str(weights))
    labels = [line.strip() for line in names.read_text(encoding="utf-8").splitlines() if line.strip()]
    grids: list[list[int]] = []
    expanded_strides: list[int] = []
    for stride in (8, 16, 32):
        cells = INPUT_SIZE // stride
        for grid_y in range(cells):
            for grid_x in range(cells):
                grids.append([grid_x, grid_y])
                expanded_strides.append(stride)
    return network, labels, np.asarray(grids), np.asarray(expanded_strides)


def detect(image_bytes: bytes) -> list[dict]:
    network, labels, grids, strides = _model()
    pil_image = Image.open(io.BytesIO(image_bytes)).convert("RGB")
    image = cv2.cvtColor(np.asarray(pil_image), cv2.COLOR_RGB2BGR)
    height, width = image.shape[:2]
    # Use the full input grid for tall phone frames. This retains horizontal
    # detail for small tabletop objects instead of letterboxing them into a
    # narrow strip.
    # YOLOX's exported ONNX model expects RGB values in the 0..255 range.
    blob = cv2.dnn.blobFromImage(image, 1.0, (INPUT_SIZE, INPUT_SIZE), swapRB=True, crop=False)
    network.setInput(blob)
    output = network.forward()[0]
    output[:, :2] = (output[:, :2] + grids) * strides[:, None]
    output[:, 2:4] = np.exp(output[:, 2:4]) * strides[:, None]

    boxes: list[list[int]] = []
    confidences: list[float] = []
    class_ids: list[int] = []
    for raw in output:
        scores = raw[4] * raw[5:]
        class_id = int(np.argmax(scores))
        confidence = float(scores[class_id])
        # Suppress weak guesses; they are more harmful than a briefly unnamed
        # box in an accessibility app.
        if confidence < 0.42:
            continue
        center_x, center_y = raw[0] * width / INPUT_SIZE, raw[1] * height / INPUT_SIZE
        box_width = raw[2] * width / INPUT_SIZE
        box_height = raw[3] * height / INPUT_SIZE
        boxes.append([
            int(center_x - box_width / 2),
            int(center_y - box_height / 2),
            int(box_width),
            int(box_height),
        ])
        confidences.append(confidence)
        class_ids.append(class_id)

    kept = cv2.dnn.NMSBoxes(boxes, confidences, 0.42, 0.45)
    detections: list[dict] = []
    for index in np.array(kept).flatten() if len(kept) else []:
        x, y, box_width, box_height = boxes[int(index)]
        x = max(0, x)
        y = max(0, y)
        box_width = min(box_width, width - x)
        box_height = min(box_height, height - y)
        center = x + box_width / 2
        direction = "left" if center < width / 3 else "right" if center > width * 2 / 3 else "center"
        label = FRIENDLY_LABELS.get(labels[class_ids[int(index)]], labels[class_ids[int(index)]])
        detections.append({
            "label": label,
            "confidence": round(confidences[int(index)], 3),
            "direction": direction,
            "box": [
                round(x / width, 4),
                round(y / height, 4),
                round(box_width / width, 4),
                round(box_height / height, 4),
            ],
            "possible_hazard": label in HAZARDS and direction == "center",
        })
    return detections
