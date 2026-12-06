"""Extract a scanned two-page-spread textbook PDF into per-book-page text records.

Output: JSONL, one record per book page: {id, pdf_page, side, printed_page, text}.
Written under .private/ (never committed: source material is the user's licensed copy).
"""
import json, re, sys
import fitz  # PyMuPDF

src, out = sys.argv[1], sys.argv[2]
doc = fitz.open(src)
num = re.compile(r"^\s*(\d{1,4}|[ivxlc]{1,6})\s*$", re.I)

with open(out, "w") as f:
    for i, page in enumerate(doc, start=1):
        r = page.rect
        for side, clip in (("L", fitz.Rect(r.x0, r.y0, r.x1 / 2, r.y1)),
                           ("R", fitz.Rect(r.x1 / 2, r.y0, r.x1, r.y1))):
            text = page.get_text("text", clip=clip, sort=True)
            lines = [l.strip() for l in text.splitlines() if l.strip()]
            printed = None
            for cand in lines[:3] + lines[-3:]:
                m = re.match(r"^(\d{1,4})\b|\b(\d{1,4})$", cand)
                if m and len(cand) < 90:
                    printed = int(m.group(1) or m.group(2)); break
            f.write(json.dumps({"id": f"p{i:03d}{side}", "pdf_page": i, "side": side,
                                "printed_page": printed, "text": "\n".join(lines)}) + "\n")
print("pages:", len(doc))
