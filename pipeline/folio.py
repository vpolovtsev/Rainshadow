# [FICTIONAL] The game poses and values shown here are illustrative.
"""Typeset Rainshadow.pdf. Usage: python pipeline/folio.py [capture-folder]"""
from io import BytesIO
from pathlib import Path
import re
import sys

from PIL import Image
import pymupdf as pdf


ROOT = Path(__file__).resolve().parents[1]
UI = ROOT / 'ui'
W, H, M = 936, 702, 44
R, WIDTH = W - M, W - 2 * M
PAPER, INK, BODY, SUB = 'F4F3ED', '10292F', '20373A', '4F6565'
TEAL, JADE, AMBER = '07675F', '8CDBCA', 'FFC373'
DARK, HAIR = '0B2026', 'BDCEC9'
WHITE, SOFT, RIM = 'F6F6EE', 'A9C5C3', '375055'
SANS, MONO = 'Barlow', 'PlexMono'
FONTS = {SANS: pdf.Font(fontfile=str(UI / 'sans.ttf')),
         MONO: pdf.Font(fontfile=str(UI / 'mono.ttf'))}
# Print folios and internal destinations use the same one-based numbers.
CONTENTS, LEDGER, LABELS, PLATES = 2, 4, 5, 6


def manuscript():
    source = (ROOT / 'design/Rainshadow.md').read_text(encoding='utf-8-sig')
    lead, *sections = re.split(r'^### ', source, flags=re.M)
    title, subtitle, *intro = [s.lstrip('# ') for s in lead.splitlines() if s]
    text, tables = {}, []
    for section in sections:
        heading, *lines = section.splitlines()
        text[heading] = [s.removeprefix('- ') for s in lines if s and not s.startswith('|')]
        for block in re.findall(r'(?:^\|.*\|\n?)+', section, re.M):
            header, _, *rows = [[cell.strip() for cell in line[1:-1].split('|')]
                                for line in block.splitlines()]
            tables.append((header, rows))
    return title, subtitle, intro, text, tables


def color(value):
    return tuple(c / 255 for c in bytes.fromhex(value))


def width(value, size, face=SANS):
    return FONTS[face].text_length(value, fontsize=size)


class Folio:
    def __init__(self, folder):
        self.folder = folder
        self.doc = pdf.open()
        self.outline = []
        self.links = []
        self.photos = {}
        self.marks = {}

    def page(self, name, dark=False, level=1):
        self.p = self.doc.new_page(width=W, height=H)
        self.n = self.p.number + 1
        self.dark = dark
        self.ink, self.accent, self.line, self.sub = ((WHITE, JADE, RIM, SOFT) if dark
                                                      else (INK, TEAL, HAIR, SUB))
        self.outline.append([level, name, self.n])
        self.box(0, 0, W, H, DARK if dark else PAPER)
        for key, font in FONTS.items():
            self.p.insert_font(fontname=key, fontbuffer=font.buffer)

    def box(self, x, y, w, h, fill):
        self.p.draw_rect((x, y, x + w, y + h), color=None, fill=color(fill))

    def rule(self, x, y, w, ink=None, thickness=.7):
        self.p.draw_line((x, y), (x + w, y), color=color(ink or self.line), width=thickness)

    def link(self, x, y, w, h, dest):
        self.links.append((self.p.number, pdf.Rect(x, y, x + w, y + h), dest - 1))

    def label(self, x, baseline, value, size=11, ink=None, face=MONO, align='left', limit=W, dest=None):
        length = width(value, size, face)
        x -= length * {'left': 0, 'center': .5, 'right': 1}[align]
        font = FONTS[face]
        top = baseline - font.ascender * size
        bottom = baseline - font.descender * size
        if length > limit + .05 or x < 0 or x + length > W or top < 0 or bottom > H:
            raise ValueError(f'Page {self.n}: {value!r} needs {length:.2f} pt (limit {limit})')
        self.p.insert_text((x, baseline), value, fontsize=size, fontname=face, color=color(ink or self.ink))
        if dest:
            self.link(x - 3, top - 3, length + 6, bottom - top + 6, dest)

    def body(self, x, y, w, copy, size=14, leading=19, bottom=644, ink=None):
        # Preserve manuscript emphasis and wrap by the actual embedded type metrics.
        ink = ink or (WHITE if self.dark else BODY)
        words = []
        emphasis = False
        for token in copy.split():
            tint = self.accent if emphasis or token.startswith(('**', '`')) else ink
            if token.count('**') % 2:
                emphasis = not emphasis
            word = token.replace('**', '').replace('`', '')
            words.append((word, tint, width(word, size)))
        space = width(' ', size)
        start = 0
        while start < len(words):
            end, used = start, 0
            while end < len(words) and used + words[end][2] <= w:
                used += words[end][2] + space
                end += 1
            if end == start or y + size * 1.2 > bottom:
                raise ValueError(f'Page {self.n}: overflow at {y:.1f} / {bottom} in {copy[:45]!r}')
            if end == len(words) - 1 and end - start > 3 and words[-1][2] < w * .14:
                end -= 1
            pen = x
            while start < end:
                tint = words[start][1]
                stop = start + 1
                while stop < end and words[stop][1] == tint:
                    stop += 1
                run = ' '.join(s[0] for s in words[start:stop])
                self.label(pen, y + size, run, size, tint, SANS, limit=x + w - pen)
                pen += width(run, size) + space
                start = stop
            y += leading
        return y

    def vector(self, key, x, y, w, h, ink):
        if (key, ink) not in self.marks:
            data = (UI / key).read_text(encoding='utf-8').replace('"white"', f'"#{ink}"').replace('"#fff"', f'"#{ink}"')
            with pdf.open(stream=data.encode(), filetype='svg') as svg:
                self.marks[key, ink] = pdf.open(stream=svg.convert_to_pdf(), filetype='pdf')
        self.p.show_pdf_page(pdf.Rect(x, y, x + w, y + h), self.marks[key, ink], 0)

    def photo(self, key, x, y, w, h=None):
        # All comparison plates show the complete frame. Only the editorial
        # panorama favours the road. Reprints refer to the same PDF image.
        h = h or w * 9 / 16
        rect = pdf.Rect(x, y, x + w, y + h)
        if key in self.photos:
            self.p.insert_image(rect, xref=self.photos[key])
            return
        with Image.open(self.folder / f'{key}.png') as frame:
            if frame.width * 9 != frame.height * 16:
                raise ValueError(f'{key}: expected a 16:9 capture, got {frame.size}')
            if h < w * 9 / 16:
                rows = round(frame.width * h / w)
                top = round((frame.height - rows) * .57)
                frame = frame.crop((0, top, frame.width, top + rows))
            if frame.mode != 'RGB':
                frame = frame.convert('RGB')
            stream = BytesIO()
            frame.save(stream, 'JPEG', quality=92, subsampling=0)
            self.photos[key] = self.p.insert_image(rect, stream=stream.getvalue())

    def header(self, section, title, note=''):
        self.vector('desk/crest.svg', M, 20, 24, 18, self.accent)
        self.label(M + 34, 33, 'RAINSHADOW', 11, self.ink, dest=CONTENTS)
        self.label(M + 136, 33, section.upper(), 10.5, self.sub)
        self.label(R, 33, 'CONTENTS  /  02', 10.5, self.accent, align='right', dest=CONTENTS)
        self.rule(M, 48, WIDTH)
        self.label(M - 1, 98, title, 40, self.ink, SANS, limit=WIDTH - width(note, 11) - 20)
        if note:
            self.label(R, 96, note, 11, self.accent, align='right')

    def footer(self, caption, target=None):
        self.rule(M, 656, WIDTH)
        self.label(M, 679, caption, 10, self.accent if target else self.sub, dest=target)
        self.label(R - 48, 679, 'DESIGN BOOK', 10, self.sub, align='right')
        self.label(R, 679, f'{self.n:02}', 13, self.ink, align='right')

    def table(self, table, columns, y, height, numbers, dest=None, size=12):
        heads, rows = table
        if sum(columns) != WIDTH or any(len(row) != len(columns) for row in [heads] + rows):
            raise ValueError('Table grid no longer matches the manuscript')
        for i, row in enumerate([heads] + rows):
            self.box(M, y, WIDTH, height, INK if not i else ('E6ECE6' if i % 2 else PAPER))
            x = M
            for j, (item, col) in enumerate(zip(row, columns)):
                is_num = j in numbers
                face = MONO if i and (is_num or not j) else SANS
                pts = 11.8 if face == MONO else size
                tint = WHITE if not i else (TEAL if not j or dest and numbers and j == 1 else INK)
                if i and not j:
                    item = item.zfill(2)
                self.label(x + (col - 7 if is_num else 8), y + height / 2 + .32 * pts, item,
                           pts, tint, face, 'right' if is_num else 'left', col - 14)
                x += col
            if dest and i:
                self.link(M, y, WIDTH, height, dest + int(row[0]))
            y += height
        self.rule(M, y, WIDTH)
        return y

    def publish(self, title, subtitle):
        for page, bounds, dest in self.links:
            self.doc[page].insert_link({'kind': pdf.LINK_GOTO, 'from': bounds, 'page': dest, 'to': pdf.Point(0, 0)})
        self.doc.set_toc(self.outline)
        self.doc.set_metadata({'title': title + '  /  ' + subtitle, 'subject': 'Illustrated design book and in-game unit viewer',
                               'creator': 'Rainshadow'})
        work = ROOT / '.work' / 'Trial'
        work.mkdir(parents=True, exist_ok=True)
        stage = work / 'folio.pdf'
        self.doc.save(stage, garbage=3, deflate=True, no_new_id=True, use_objstms=1)
        self.doc.close()
        for svg in self.marks.values():
            svg.close()
        stage.replace(ROOT / 'Rainshadow.pdf')
        print(f'Rainshadow.pdf  /  {self.n} pages  /  {len(self.photos)} screens  /  {len(self.links)} internal links')


def opening(b, title, subtitle, intro, steps):
    b.page(title, dark=True)
    band = H - W * 9 / 16
    b.vector('menu/relief.svg', W - band * 368 / 82, 0, band * 368 / 82, band, '193A40')
    b.vector('menu/rainshadow.svg', M, 42, 537, 60, WHITE)
    b.label(M, 143, subtitle, 21, JADE, SANS)
    b.vector('desk/crest.svg', R - 69, 46, 69, 52, JADE)
    b.label(R, 142, 'CONTENTS  →', 12, AMBER, align='right', dest=CONTENTS)
    b.photo('05-foot', 0, band, W)
    b.link(0, band, W, H - band, CONTENTS)

    b.page('Contents')
    b.box(592, 0, W - 592, H, DARK)
    b.vector('desk/crest.svg', M, 28, 27, 20, TEAL)
    b.label(M + 39, 43, 'RAINSHADOW   /   DESIGN BOOK', 11, SUB)
    b.label(M, 98, subtitle.split('·')[-1].strip(), 35, INK, SANS, limit=505)
    b.photo('01-deployment', M, 112, 504)
    b.label(M, 417, 'DEPLOYMENT    /    THE PLAYABLE FIELD', 10, TEAL)
    end = b.body(M, 430, 504, intro[0], 14.3, 18.8, 664)
    b.body(M, end + 11, 504, intro[1], 13, 17, 680, SUB)
    b.label(627, 45, '02   /   INDEX', 11, JADE)
    b.label(627, 98, 'Contents', 35, WHITE, SANS)
    entries = [('A match', 3), ('Unit ledger', LEDGER), ('Force labels', LABELS), ('Runtime plates', PLATES),
               ('Structures and territory', 16), ('The field and the lens', 17), ('Reference and motion', 18),
               ('Controls and displays', 19), ('Command interface', 20), ('Production and review', 21)]
    for i, (name, folio) in enumerate(entries):
        top = 132 + i * 47
        b.rule(627, top, 265, RIM)
        b.label(627, top + 30, name, 16, WHITE, SANS)
        b.label(R, top + 30, f'{folio:02}', 13, AMBER if folio == PLATES else JADE, align='right')
        b.link(627, top, 265, 47, folio)
    b.rule(627, 602, 265, RIM)
    b.label(627, 645, 'Select a title to turn to its page.', 13, SOFT, SANS)
    b.label(627, 665, 'Use Contents to return here.', 13, SOFT, SANS)

    b.page('A match')
    b.header('Skirmish', 'A match', '01  —  05    /    PLAY SEQUENCE')
    for i, item in enumerate(steps):
        number, name, copy = re.fullmatch(r'(\d+)\. \*\*(.*?)\*\* (.+)', item).groups()
        y = 126 + i * 105
        b.rule(M, y, WIDTH)
        b.label(M, y + 33, number.zfill(2), 15, TEAL)
        b.label(M + 52, y + 34, name, 23, INK, SANS)
        b.body(250, y + 15, R - 250, copy, 14.3, 18.1, y + 103)
    b.footer('NEXT    /    UNIT LEDGER   →', LEDGER)


def ledger(b, paragraphs, stats, forces):
    b.page('Unit ledger')
    b.header('Game balance', 'Unit ledger', '10 ORDERS    /    04 FORCES')
    b.body(M, 119, WIDTH, paragraphs[0], 13.8, 18.6, 230)
    b.table(stats, [37, 127, 45, 36, 48, 53, 47, 57, 72, 87, 239], 236, 33, range(2, 9), PLATES, 12.2)
    b.label(M, 631, 'Select any row to compare its four appearances.', 14, TEAL, SANS)
    b.footer('FORCE LABELS   /   05   →', LABELS)

    b.page('Force labels')
    b.header('Unit ledger', 'Force labels', 'INHERITED UI NAMES    /    NOT IDENTIFICATIONS')
    b.table(forces, [54, 201, 201, 196, 196], 121, 29, (), PLATES, 13)
    b.body(M, 455, WIDTH, paragraphs[1], 13.5, 17.4, 540)
    b.box(M, 548, WIDTH, 94, INK)
    b.label(M + 16, 572, 'ART STATUS    /    40 FACTION SLOTS', 11, AMBER)
    run = b.folder / 'run.txt'
    source = 'F4    /    UNIT VIEWER'
    if run.is_file():
        seed = re.search(r'\bseed (\d+)', run.read_text(encoding='utf-8'))
        if seed:
            source += '    /    SEED ' + seed[1]
    b.label(R - 16, 572, source, 11, JADE, align='right', dest=19)
    note = ('These are 40 playable appearances, not 40 scanned replicas. The crews share a rig and have five fictional faces. '
            'The support vehicles (03) share two underlying studies with different bodies and loads. The three civilian-inspired drone '
            'families (04–06), transports (09) and some aircraft are interpretations. The models combine original work with credited '
            'adaptations. See reference/ and player/credits/ for individual sources.')
    b.body(M + 16, 581, WIDTH - 32, note, 12.4, 16.5, 640, WHITE)
    b.footer('SELECT A NAME ABOVE   /   OR OPEN THE FIRST RUNTIME PLATE   →', PLATES)


def plates(b, stats, forces):
    heads, orders = stats
    force_names, names = forces
    labels = {row[0]: row[1:] for row in names}
    left, gap, cell = M, 16, (WIDTH - 16) / 2
    for order in orders:
        idx, title = order[:2]
        b.page(f'{idx.zfill(2)}  /  {title}', dark=True, level=2)
        b.vector('desk/crest.svg', M, 15, 21, 16, JADE)
        b.label(M + 31, 28, 'RAINSHADOW   /   UNIT VIEWER   F4', 10.5, SOFT, dest=19)
        b.label(R - 314, 28, 'CONTENTS  02', 10.5, JADE, align='right', dest=CONTENTS)
        b.label(R - 167, 28, 'GAME VALUES  04', 10.5, JADE, align='right', dest=LEDGER)
        b.label(R, 28, 'FORCE LABELS  05', 10.5, JADE, align='right', dest=LABELS)
        b.rule(M, 40, WIDTH)
        b.label(M, 77, idx.zfill(2), 27, AMBER)
        b.label(M + 55, 77, title, 31, WHITE, SANS)
        b.label(R, 74, f'{order[9]}    /    {order[10]}', 15, SOFT, SANS, 'right', 450)
        for j, (key, value) in enumerate(zip(heads[2:9], order[2:9])):
            x = M + (0, 120, 217, 329, 469, 595, 754)[j]
            b.label(x, 105, key, 11, SOFT)
            b.label(x + width(key, 11, MONO) + 10, 105, value, 13, WHITE)
        b.link(M, 83, WIDTH, 28, LEDGER)
        for k, (force, label) in enumerate(zip(force_names[1:], labels[idx])):
            x, y = left + k % 2 * (cell + gap), 121 + k // 2 * 268
            b.photo(f'model-{k}-{idx}', x, y, cell)
            b.label(x, y + 255, str(k + 1), 11, AMBER)
            b.label(x + 20, y + 255, force.upper(), 11, JADE)
            b.label(x + cell, y + 255, label, 15, WHITE, SANS, 'right', 300)
            b.link(x, y + 235, cell, 26, LABELS)
        b.footer('RUNTIME PLATE    /    INHERITED GAME LABELS, NOT REAL-WORLD IDENTIFICATIONS')


def territory(b, copy, sites):
    b.page('Structures and territory')
    b.header('Game balance', 'Structures and territory', '09 STRUCTURES')
    end = b.table(sites, [47, 150, 53, 43, 57, 199, 299], 132, 35, (2, 3, 4), size=13.3)
    b.label(M, end + 39, 'SECTOR INCOME    /    CONTROL OF THE GROUND', 11, TEAL)
    b.body(M, end + 53, WIDTH, copy, 14.5, 19.5)
    b.footer('NEXT    /    THE FIELD AND THE LENS   →', 17)


def field(b, copy):
    b.page('The field and the lens')
    b.header('Landscape', 'The field and the lens', '01  /  02')
    b.label(M, 148, 'FIELD SCALE', 11, TEAL)
    end = b.body(M, 161, 324, copy[0], 14.5, 19.8)
    b.rule(M, end + 22, 324)
    b.label(M, end + 52, 'PERSPECTIVE', 11, TEAL)
    b.body(M, end + 65, 324, copy[1], 14.5, 19.8)
    b.photo('11-valley', 400, 135, 492)
    b.label(400, 441, 'VALLEY VIEW    /    LIGHT AND GROUND', 11, TEAL)
    b.body(400, 454, 492, copy[2], 14.3, 19)
    b.footer('NEXT    /    REFERENCE AND MOTION   →', 18)

    b.page('Reference and motion', level=2)
    b.header('The field and the lens', 'Reference and motion', '02  /  02')
    b.photo('08-column', M, 116, WIDTH, 270)
    b.label(M, 409, 'VISUAL SOURCES', 11, TEAL)
    b.label(438, 409, 'MOVEMENT AND WEIGHT', 11, TEAL)
    b.body(M, 422, 360, copy[3], 13.7, 18.7)
    b.body(438, 422, 454, copy[4], 13.7, 18.7)
    b.footer('NEXT    /    CONTROLS AND DISPLAYS   →', 19)


def controls(b, copy):
    b.page('Controls and displays')
    b.header('Interface', 'Controls and displays', '01  /  02')
    b.photo('field-guide', 355, 132, 537)
    b.label(M, 147, 'F4    /    FIELD STUDIES', 11, TEAL)
    end = b.body(M, 162, 282, copy[0], 13.7, 18.7)
    b.rule(M, end + 18, 282)
    b.label(M, end + 47, 'MOTION SETTINGS', 11, TEAL)
    b.body(M, end + 59, 282, copy[1], 13.7, 18.7)
    b.box(355, 434, 537, 195, INK)
    b.label(375, 467, 'UNIT VIEWER    /    JUMP TO A STUDY', 11, JADE)
    for i, (text, page) in enumerate([('Compare game values', LEDGER), ('Look up a force label', LABELS),
                                       ('Browse the runtime plates', PLATES)]):
        y = 486 + i * 44
        b.rule(375, y, 496, RIM)
        b.label(375, y + 28, text, 16, WHITE, SANS)
        b.label(870, y + 28, f'{page:02}  →', 12, AMBER, align='right')
        b.link(375, y, 496, 44, page)
    b.footer('NEXT    /    COMMAND INTERFACE   →', 20)

    b.page('Command interface', level=2)
    b.header('Controls and displays', 'Command interface', '02  /  02')
    paragraphs = re.split(r' (?=Scroll to zoom|R rotates|Escape backs|Speeds )', copy[2])
    y = 145
    for label, para in zip(['SELECTION AND ORDERS', 'CAMERA', 'CONSTRUCTION AND ORBIT', 'SYSTEM', 'GAME RATE'], paragraphs, strict=True):
        b.label(M, y, label, 11, TEAL)
        y = b.body(M, y + 10, 320, para, 13.7, 18) + 32
    b.photo('02-command', 395, 132, 497)
    b.label(395, 441, 'COMMAND VIEW    /    INSTRUMENTS AND SOUND', 11, TEAL)
    b.body(395, 454, 497, copy[3], 14, 18.7)
    b.footer('NEXT    /    PRODUCTION AND REVIEW   →', 21)


def closing(b, copy):
    b.page('Production and review', dark=True)
    b.header('Design criteria', 'Production and review')
    for x, label, para, w in [(M, 'NATIVE PRESENTATION', copy[0], 359), (434, 'REVIEW IN MOTION', copy[1], 458)]:
        b.label(x, 144, label, 11, JADE)
        b.body(x, 158, w, para, 13.7, 18.7, 368)
    for x, photo, caption in [(M, '05-foot', '01    /    EYE LEVEL'), (476, '02-command', '02    /    COMMAND HEIGHT')]:
        b.photo(photo, x, 374, 416)
        b.label(x, 633, caption, 11, SOFT)
    b.footer('RETURN TO CONTENTS   →', CONTENTS)


def main(folder):
    title, subtitle, intro, text, (stats, forces, sites) = manuscript()
    book = Folio(ROOT / 'captures' / folder)
    opening(book, title, subtitle, intro, text['A match'])
    ledger(book, text['Unit ledger'], stats, forces)
    plates(book, stats, forces)
    territory(book, text['Structures and territory'][0], sites)
    field(book, text['The field and the lens'])
    controls(book, text['Controls and displays'])
    closing(book, text['Production and review'])
    book.publish(title, subtitle)


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else 'roster')
