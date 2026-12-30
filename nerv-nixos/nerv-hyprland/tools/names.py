# Are the words on the three MAGI blocks to be seen in a picture? Also runs alone:
#   python tools/names.py picture.png        exit 1 = at least one block has no words
def magi_words(path):
    """Share of pixels, per block, that are much brighter than the ground. Looks only where the large word stands."""
    from PIL import Image
    pic = Image.open(path).convert("L")
    k, out = pic.width / 1920, []
    for x, y in ((1340, 394), (1092, 741), (1588, 741)):       # the middle of each word, on 1920x1080
        part = pic.crop([round(v * k) for v in (x - 40, y - 18, x + 40, y + 18)]).tobytes()
        ground = sorted(part)[len(part) // 4]
        out.append(round(sum(p > ground + 40 for p in part) / len(part), 3))
    return out


if __name__ == "__main__" and "machine" not in globals():
    import sys
    shares = magi_words(sys.argv[1])
    print(shares)
    sys.exit(min(shares) <= 0.05)

def brightness(path):
    """How bright the MAGI blocks are in a picture, 0 to 255."""
    from PIL import Image
    picture = Image.open(path).convert("L").resize((1920, 1080)).crop((960, 600, 1260, 820))
    return sum(i * n for i, n in enumerate(picture.histogram())) / (300 * 220)
