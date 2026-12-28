# Are the words on the three MAGI blocks to be seen in a picture? Also runs alone:
#   python tools/names.py picture.png        exit 1 = at least one block has no words
def magi_words(path):
    """Share of pixels, per block, that are clearly darker than the block. Looks only where the large word stands."""
    from PIL import Image
    pic = Image.open(path).convert("L")
    k, out = pic.width / 1920, []
    for x, y in ((960, 283), (699, 668), (1221, 668)):       # middle and lower line of the word, on 1920x1080
        part = sorted(pic.crop([round(v * k) for v in (x - 53, y - 48, x + 53, y + 4)]).tobytes())
        block = part[-len(part) // 10]
        out.append(round(sum(p < block * 0.6 for p in part) / len(part), 3))
    return out


if __name__ == "__main__" and "machine" not in globals():
    import sys
    shares = magi_words(sys.argv[1])
    print(shares)
    sys.exit(min(shares) <= 0.05)
