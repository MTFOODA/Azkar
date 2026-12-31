"""Pack the offline iOS texts and verify that their uncompressed bytes match."""
import argparse
import gzip
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/data/quick_content_library"
DEST = ROOT / "assets/ios_hadith"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--bundle", type=Path)
    args = parser.parse_args()
    books = [SOURCE / "hadith.json", *sorted(SOURCE.glob("book_*.json"))]
    if not args.check and not args.bundle:
        DEST.mkdir(exist_ok=True)
        for book in books:
            target = DEST / (book.name + ".gz")
            target.write_bytes(gzip.compress(book.read_bytes(), compresslevel=9, mtime=0))
    directory = args.bundle / "assets/ios_hadith" if args.bundle else DEST
    if {p.name for p in directory.glob("*.gz")} != {b.name + ".gz" for b in books}:
        raise SystemExit("Unexpected iOS book inventory")
    for book in books:
        if args.bundle and (args.bundle / book.relative_to(ROOT)).exists():
            raise SystemExit(f"Duplicate uncompressed asset: {book.name}")
        if gzip.decompress((directory / (book.name + ".gz")).read_bytes()) != book.read_bytes():
            raise SystemExit(f"Outdated iOS book: {book.name}")
    print(f"Verified {len(books)} offline iOS texts byte for byte")


if __name__ == "__main__":
    main()
