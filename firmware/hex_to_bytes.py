#!/usr/bin/env python3
"""Print one little-endian boot byte per line from the lab's word-hex image."""
import argparse
from pathlib import Path
import re


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    args = parser.parse_args()
    words = args.image.read_text(encoding="ascii").split()
    if not 1 <= len(words) <= 64:
        parser.error("the image must have between 1 and 64 words")
    if any(re.fullmatch(r"[0-9a-fA-F]{8}", word) is None for word in words):
        parser.error("each word must have exactly eight hexadecimal digits")
    for word in words:
        for byte in int(word, 16).to_bytes(4, "little"):
            print(f"{byte:02x}")


if __name__ == "__main__":
    main()
