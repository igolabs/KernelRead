"""Builds the bundled welcome book.

Writes assets/books/welcome.epub (opened on iOS and Android) and an unpacked
copy with a web manifest in web/sample/ (the browser reader cannot open .epub
files directly, so it is used for development and testing only).

Run from the project root:  python3 tool/make_sample_book.py
"""

import json
import shutil
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TITLE = "The Lamplighter's Margin"
AUTHOR = "Kernleaf"

CHAPTERS = [
    (
        "Welcome to Kernleaf",
        [
            "This short book is here so you have something to experiment on. Tap the middle of the page to show the controls, then tap <b>Aa</b> to open the look panel. Every change appears on this page straight away.",
            "Start with a preset. Then change the typeface, pull the lines further apart, or loosen the space between letters. Nothing you do here can damage the book itself, and you can always undo.",
            "Publishers choose their own styling, and sometimes it is worth keeping. The switch marked <i>Original</i> gives you the book as it was designed. <i>My style</i> gives you control of everything.",
            "When you find your place has slipped, look for the button that says <b>Back to where you were</b>. It appears after a jump or a burst of page turns, so an accidental swipe never loses your page.",
            "The rest of this book is a story. It is only here to be read, so take your time choosing how it looks.",
        ],
    ),
    (
        "The Last Lamp on Quill Street",
        [
            "Every evening at the hour when the bakers went to bed, Odile Marrow climbed the hill with a ladder on her shoulder and a tin of matches in her coat. There were forty-one lamps on her round. She knew the temper of each one.",
            "The lamp outside the chandlery sulked in wet weather. The pair by the bridge had to be lit together or not at all. And the last, at the top of Quill Street, burned a colour that nobody in town had ever agreed upon.",
            "&#8220;Amber,&#8221; said the postmistress, who was certain of most things.",
            "&#8220;Green, surely,&#8221; said the boy who swept the theatre. &#8220;A sort of pond green.&#8221;",
            "Odile never joined in. She had lit that lamp for nineteen years, and she had noticed what the others had not. It changed for whoever was looking.",
            "She discovered this by accident, one night in her second winter, when a stranger stopped beneath it to read a letter. He was an old man, and he held the paper at the length of his arm. As he squinted, the light grew steadier and warmer. The shadows drew back to the edges of the page. He read to the end, folded the letter, and thanked the lamp as though it were a waiter.",
            "After that she watched more carefully. For a student with tired eyes, the glow went soft and brown, like tea. For a girl who skipped along every line too quickly, it fell in a narrow band, so that only one sentence could be seen at a time. For a widow who wanted no company, it went very nearly out, and left her just enough.",
            "Odile wrote none of it down. It seemed to her a private matter, between the lamp and the reader.",
        ],
    ),
    (
        "A Letter from the Council",
        [
            "The letter came in spring. It was printed in a hard, narrow type with no room between the lines, and Odile had to carry it to the window to make sense of it.",
            "The council regretted. The council was obliged. Forty-one lamps were to be replaced by forty-one better ones, every one of them identical, and each would burn at a brightness that had been decided by a committee.",
            "&#8220;It will be fairer,&#8221; said the clerk, when she went to ask. He was not an unkind man. &#8220;Everybody will have precisely the same light.&#8221;",
            "&#8220;And if it doesn&#8217;t suit them?&#8221;",
            "The clerk looked at his papers, where the question did not seem to have been foreseen. &#8220;It has been shown to suit the average person,&#8221; he said at last.",
            "Odile thought about this all the way up the hill. She thought of the old man with his long arm, and of the student, and the girl, and the widow. She had met a great many people beneath that lamp. She could not recall that the average person had ever come.",
            "So that night she did something she had never done. She set her ladder against the post, climbed past the glass, and sat on the iron arm of the lamp with her boots swinging over Quill Street. And she read the council&#8217;s letter aloud to it, all the way through, including the signatures.",
            "The lamp considered. Then it burned a colour she had not seen before, and by its light the letter was perfectly, beautifully easy to read. It was still a bad letter. But she could see now, in the generous space between its lines, exactly where an answer would fit.",
        ],
    ),
    (
        "What Was Written in the Space",
        [
            "She did not write the answer herself. She pinned the letter to the lamp post, with a pencil on a string, and went home.",
            "By morning the margins were full. The postmistress had written in capitals. The theatre boy had drawn a pond. Somebody had pressed a violet flat against the council&#8217;s crest, and somebody else, in an old-fashioned hand that leaned like a man against the wind, had written: <i>I could not have read her last words without it.</i>",
            "The clerk came up the hill to take the letter down. He brought a small knife for the pins. He stood for some time with the knife in his hand, reading, and it was a dull day, and after a while the lamp came on by itself.",
            "Nobody saw what colour it burned for him. He never said. But he put away the knife, and he asked Odile, rather stiffly, if she might have another pencil.",
            "The new lamps did come, in the end. They were handsome things, and there were forty-one of them, and on the side of each was a little brass wheel. You turned it one way for warm and the other way for bright. There was a lever for the width of the beam. It took the committee eleven further meetings.",
            "And at the top of Quill Street they left the old one where it was, sulking or shining as it pleased, for anybody who preferred to be read in return.",
            "Odile still climbs the hill. There is not much for her to light these days. But people stop beneath the new lamps, and frown, and turn the wheel a little, and a little more. Then their shoulders come down, and they begin to read. She likes to be there for that.",
        ],
    ),
]

CSS = """body { font-family: Georgia, serif; line-height: 1.4; }
h1 { font-size: 1.6em; margin: 1.5em 0 1em; text-align: left; line-height: 1.2; }
p { margin: 0; text-indent: 1.2em; }
h1 + p { text-indent: 0; }
"""


def chapter_xhtml(title, paragraphs):
    body = "\n".join(f"<p>{p}</p>" for p in paragraphs)
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="en" lang="en">
<head><meta charset="UTF-8"/><title>{title}</title><link rel="stylesheet" type="text/css" href="style.css"/></head>
<body>
<h1>{title}</h1>
{body}
</body>
</html>
"""


def main():
    names = [f"chapter{i + 1}.xhtml" for i in range(len(CHAPTERS))]
    files = {n: chapter_xhtml(*c) for n, c in zip(names, CHAPTERS)}
    files["style.css"] = CSS
    nav = "\n".join(f'<li><a href="{n}">{c[0]}</a></li>' for n, c in zip(names, CHAPTERS))
    files["nav.xhtml"] = f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="en" lang="en">
<head><meta charset="UTF-8"/><title>Contents</title></head>
<body><nav epub:type="toc"><h1>Contents</h1><ol>{nav}</ol></nav></body>
</html>
"""
    items = "\n".join(
        f'<item id="c{i}" href="{n}" media-type="application/xhtml+xml"/>' for i, n in enumerate(names)
    )
    spine = "\n".join(f'<itemref idref="c{i}"/>' for i in range(len(names)))
    opf = f"""<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id" xml:lang="en">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
<dc:identifier id="id">urn:kernleaf:welcome</dc:identifier>
<dc:title>{TITLE}</dc:title><dc:creator>{AUTHOR}</dc:creator><dc:language>en</dc:language>
<meta property="dcterms:modified">2026-12-17T00:00:00Z</meta>
</metadata>
<manifest><item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
<item id="css" href="style.css" media-type="text/css"/>
{items}</manifest>
<spine>{spine}</spine>
</package>
"""
    container = """<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
<rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>
"""
    epub = ROOT / "assets/books/welcome.epub"
    epub.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(epub, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("mimetype", "application/epub+zip", zipfile.ZIP_STORED)
        z.writestr("META-INF/container.xml", container)
        z.writestr("OEBPS/content.opf", opf)
        for name, text in files.items():
            z.writestr(f"OEBPS/{name}", text)

    web = ROOT / "web/sample"
    shutil.rmtree(web, ignore_errors=True)
    web.mkdir(parents=True)
    for name, text in files.items():
        (web / name).write_text(text, encoding="utf-8")
    links = [{"href": n, "type": "application/xhtml+xml", "title": c[0]} for n, c in zip(names, CHAPTERS)]
    positions, total = [], 0
    chunks = [max(1, round(len(files[n]) / 1024)) for n in names]
    for link, count in zip(links, chunks):
        for k in range(count):
            positions.append({
                "href": link["href"], "type": link["type"], "title": link["title"],
                "locations": {"progression": k / count, "position": total + 1, "totalProgression": total / sum(chunks)},
            })
            total += 1
    (web / "positions.json").write_text(json.dumps({"total": total, "positions": positions}))
    (web / "manifest.json").write_text(json.dumps({
        "@context": "https://readium.org/webpub-manifest/context.jsonld",
        "metadata": {
            "@type": "http://schema.org/Book", "conformsTo": "https://readium.org/webpub-manifest/profiles/epub",
            "identifier": "urn:kernleaf:welcome", "title": TITLE, "author": AUTHOR, "language": "en",
            "readingProgression": "ltr",
        },
        "links": [
            {"rel": "self", "href": "manifest.json", "type": "application/webpub+json"},
            {"href": "positions.json", "type": "application/vnd.readium.position-list+json"},
        ],
        "readingOrder": links,
        "resources": [{"href": "style.css", "type": "text/css"}],
        "toc": [{"href": l["href"], "title": l["title"]} for l in links],
    }, indent=1))
    print(f"wrote {epub.relative_to(ROOT)} and web/sample ({total} positions)")


if __name__ == "__main__":
    main()
