#!/usr/bin/env python3
"""Builds the silhouettes that light up interactive objects in the room art on hover.

    pip install opencv-python-headless numpy
    python3 tools/room_highlight_masks.py

Straight-edged furniture (doorways, desk, counter) is traced by hand in pixels of the 1008x630
renders; rounded props (PC, keyboard, lamp, urn) are cut out with GrabCut inside a box.
Each mask is a soft-edged greyscale PNG in assets/terminal/room/highlight/."""
import os
import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "assets", "terminal", "room")
OUT = os.path.join(ART, "highlight")


def poly(shape, points):
    mask = np.zeros(shape, np.uint8)
    cv2.fillPoly(mask, [np.array(points, np.int32)], 255, cv2.LINE_AA)
    return mask


def cut(img, box, iterations=6):
    """GrabCut of the object inside box (x0, y0, x1, y1)."""
    x0, y0, x1, y1 = box
    labels = np.zeros(img.shape[:2], np.uint8)
    bg, fg = np.zeros((1, 65)), np.zeros((1, 65))
    cv2.grabCut(img, labels, (x0, y0, x1 - x0, y1 - y0), bg, fg, iterations, cv2.GC_INIT_WITH_RECT)
    mask = np.where((labels == cv2.GC_FGD) | (labels == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
    # Keep the biggest piece only and close pinholes (screen glare, keyboard gaps).
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    count, parts, stats, _ = cv2.connectedComponentsWithStats(mask)
    if count > 1:
        biggest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        mask = np.where(parts == biggest, 255, 0).astype(np.uint8)
    return mask


def fill_holes(mask):
    contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    filled = np.zeros_like(mask)
    cv2.drawContours(filled, contours, -1, 255, cv2.FILLED, cv2.LINE_AA)
    return filled


def soften(mask):
    return cv2.GaussianBlur(mask, (3, 3), 0)


def save(name, mask):
    cv2.imwrite(os.path.join(OUT, name + ".png"), soften(mask))


def room():
    img = cv2.imread(os.path.join(ART, "dispatch_room.jpg"))
    shape = img.shape[:2]
    chair = poly(shape, [(258, 395), (270, 386), (300, 384), (318, 393), (326, 412), (326, 470),
        (320, 505), (300, 512), (275, 505), (262, 470)])
    pc = np.maximum(fill_holes(cut(img, (365, 284, 466, 376))), fill_holes(cut(img, (326, 368, 490, 401))))
    lamp = np.maximum(poly(shape, [(502, 296), (511, 273), (527, 264), (548, 263), (552, 296)]),
        poly(shape, [(546, 261), (556, 261), (563, 271), (563, 352), (556, 352), (555, 277)]))
    tray = cut(img, (538, 340, 608, 398))
    plant = cut(img, (286, 318, 318, 362))
    papers = cut(img, (213, 340, 275, 380))
    desk = poly(shape, [(210, 349), (600, 349), (612, 396), (612, 416), (598, 416), (598, 572),
        (488, 572), (488, 416), (135, 416), (135, 398)])
    desk = np.maximum.reduce([desk, lamp, tray, plant, papers])
    desk = cv2.subtract(cv2.subtract(desk, chair), cv2.dilate(pc, np.ones((3, 3), np.uint8)))
    save("room_pc", pc)
    save("room_desk", desk)
    doorway = poly(shape, [(7, 101), (187, 101), (191, 128), (203, 357), (135, 398), (135, 416),
        (160, 416), (160, 470), (46, 489), (31, 430)])
    save("room_generator", cv2.subtract(doorway, desk))
    door = poly(shape, [(786, 99), (1001, 99), (997, 300), (991, 479), (826, 484), (826, 380),
        (837, 377), (837, 367), (816, 349), (783, 347), (784, 240), (809, 239), (809, 228), (785, 228)])
    save("room_office_door", door)
    counter = poly(shape, [(602, 348), (815, 348), (837, 368), (837, 378), (826, 380), (826, 523),
        (612, 523), (612, 380), (602, 378)])
    counter = cv2.subtract(counter, tray)
    props = np.maximum.reduce([cut(img, (612, 330, 633, 357)), cut(img, (656, 340, 688, 365))])
    save("room_break_room_bare", np.maximum(counter, props))
    urn = poly(shape, [(648, 274), (652, 265), (664, 262), (677, 265), (682, 274), (683, 352), (647, 352)])
    save("room_break_room", np.maximum.reduce([counter, props, urn]))


def overhead():
    img = cv2.imread(os.path.join(ART, "dispatch_desk_overhead.jpg"))
    monitor = fill_holes(cut(img, (424, 138, 736, 446)))
    keyboard = fill_holes(cut(img, (382, 452, 788, 592)))
    save("overhead_pc", np.maximum(monitor, keyboard))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    room()
    overhead()
    print("masks written to", OUT)
