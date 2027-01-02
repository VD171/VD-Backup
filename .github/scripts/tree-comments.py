#!/usr/bin/env python3
# ======================================================================
#  VD BACKUP  ::  tree-comments.py  (FILE-STRUCTURE i18n)
# ======================================================================
#  Localizes the trailing "# comment" annotations inside the ASCII tree of FILE-STRUCTURE.md into the 21
#  languages, and checks they stay in sync. KEY INSIGHT: the comment is the LAST thing on each tree line,
#  so its width shifts no column -- the '#' aligns on the LEFT part (tree prefix + path), which is
#  language-invariant (file names do not translate). So localizing is just swapping the text after '# '
#  while keeping the left part byte-identical to EN. No width-aware re-alignment is needed, and the tree
#  structure cannot drift silently (apply/check assert the left parts match EN position-for-position).
#
#  The EN docs/FILE-STRUCTURE.md is the source of truth for the tree and the '#' columns. Per-language
#  translations of the comment strings live in docs/_tree-comments/<lang>.json ({ "<EN comment>": "<xx>" }).
#
#  Modes:
#    --extract <module-root>            dump the ordered EN tree-comments as a JSON skeleton (for translators)
#    --apply   <module-root>            rewrite each docs/<lang>/FILE-STRUCTURE.md fence with translated
#                                       comments from docs/_tree-comments/<lang>.json (left part preserved)
#    --check-dir <module-root>          read-only: report tree drift (commented and plain lines), EN-literal
#                                       (untranslated) comments and comments that differ from the map, per
#                                       language; says so when there is no translation to compare
#    --self-test
#
#  A module with no docs/FILE-STRUCTURE.md is a clean no-op/skip.
import sys, os, json, glob, re

FENCE = re.compile(r'^\s*```')

def split_comment(line):
    """Return (left, comment) where left is everything up to and incl '# ' (verbatim), comment is the
    trailing annotation; or (None, None) if the line carries no trailing tree-comment. The '#' must be
    preceded by whitespace (the alignment padding) so a '#' glued to a token is not mistaken for one."""
    i = line.find('#')
    if i <= 0:
        return None, None
    if not line[i-1].isspace():
        return None, None
    left = line[:i+1]
    rest = line[i+1:]
    comment = rest.lstrip()
    if comment == '':
        return None, None
    # normalize the single space after '#': left ends with '#', we re-emit '# ' + comment
    return left + ' ', comment

def tree_lines(path):
    """Yield (index, raw_line, left, comment) for fence lines that carry a tree-comment."""
    out = []
    infence = False
    with open(path, encoding='utf-8') as f:
        lines = f.readlines()
    for n, raw in enumerate(lines):
        if FENCE.match(raw):
            infence = not infence
            continue
        if not infence:
            continue
        left, comment = split_comment(raw.rstrip('\n'))
        if left is not None:
            out.append((n, raw, left, comment))
    return lines, out

def plain_lines(path):
    """The lines of the ASCII-tree fences that carry no comment (bare paths): the same in every language."""
    out, block, infence = [], [], False
    with open(path, encoding='utf-8') as f:
        for n, raw in enumerate(f):
            if FENCE.match(raw):
                # only a fence that draws a tree; a shell snippet may hold translated text
                if infence and any(c in line for _, line in block for c in '├└│'):
                    out += [(k, line) for k, line in block if line and split_comment(line)[0] is None]
                infence, block = not infence, []
            elif infence:
                block.append((n, raw.rstrip()))
    return out

def en_path(root):
    p = os.path.join(root, 'docs', 'FILE-STRUCTURE.md')
    return p if os.path.isfile(p) else None

def lang_files(root):
    for p in sorted(glob.glob(os.path.join(root, 'docs', '*', 'FILE-STRUCTURE.md'))):
        lang = os.path.basename(os.path.dirname(p))
        yield lang, p

def load_map(root, lang):
    p = os.path.join(root, 'docs', '_tree-comments', lang + '.json')
    if not os.path.isfile(p):
        return None
    with open(p, encoding='utf-8') as f:
        return json.load(f)

def extract(root):
    en = en_path(root)
    if not en:
        print('skip: no docs/FILE-STRUCTURE.md'); return 0
    _, rows = tree_lines(en)
    # ordered, de-duplicated skeleton (a comment may repeat)
    skel = {}
    for _, _, _, c in rows:
        skel.setdefault(c, c)
    print(json.dumps(skel, ensure_ascii=False, indent=2))
    return 0

def _rebuild(lines, en_rows, tgt_rows, mapping, lang, report):
    """Replace each target comment with the translation; preserve left part. Returns rc (0/1)."""
    rc = 0
    if len(en_rows) != len(tgt_rows):
        report.append(f'{lang}: tree drift -- {len(tgt_rows)} comment lines vs EN {len(en_rows)} (fix the tree first)')
        return 1, lines
    for (en_n, _, en_left, en_c), (tg_n, tg_raw, tg_left, tg_c) in zip(en_rows, tgt_rows):
        if en_left != tg_left:
            report.append(f'{lang}:{tg_n+1}: tree drift -- left part differs from EN (path/alignment changed)')
            rc = 1
            continue
        tr = mapping.get(en_c) if mapping else None
        if not tr:
            if tg_c == en_c:
                report.append(f'{lang}:{tg_n+1}: EN-literal comment not translated: {en_c!r}')
                rc = 1
            continue
        # en_left already ends with '# ' (hash + one space); just append the translated comment
        lines[tg_n] = en_left + tr + '\n'
    return rc, lines

def apply(root):
    en = en_path(root)
    if not en:
        print('skip: no docs/FILE-STRUCTURE.md'); return 0
    _, en_rows = tree_lines(en)
    rc = 0
    for lang, p in lang_files(root):
        mapping = load_map(root, lang)
        if mapping is None:
            print(f'skip {lang}: no docs/_tree-comments/{lang}.json')
            continue
        lines, tgt_rows = tree_lines(p)
        report = []
        r, lines = _rebuild(lines, en_rows, tgt_rows, mapping, lang, report)
        if r == 0:
            with open(p, 'w', encoding='utf-8') as f:
                f.writelines(lines)
            print(f'ok {lang}: {len(en_rows)} tree-comments localized')
        else:
            for m in report:
                print('  ' + m, file=sys.stderr)
            rc = 1
    return rc

def _check_text(en_rows, tgt_rows, mapping, lang, report):
    """The committed comment must be the one the map gives. Rows are aligned already (_rebuild passed)."""
    for (_, _, _, en_c), (tg_n, _, _, tg_c) in zip(en_rows, tgt_rows):
        tr = mapping.get(en_c)
        if tr and tg_c.rstrip() != tr.rstrip():
            report.append(f'{lang}:{tg_n+1}: comment differs from docs/_tree-comments/{lang}.json: {tg_c!r}, the map has {tr!r}')

def _check_plain(en_plain, tgt_plain, lang, report):
    en_l, tg_l = [x for _, x in en_plain], [x for _, x in tgt_plain]
    if en_l == tg_l:
        return
    extra = [(n, x) for n, x in tgt_plain if x not in en_l]
    missing = [x for x in en_l if x not in tg_l]
    for n, x in extra:
        report.append(f'{lang}:{n+1}: tree drift -- line not in the EN tree: {x!r}')
    for x in missing:
        report.append(f'{lang}: tree drift -- EN tree line missing: {x!r}')
    if not extra and not missing:
        report.append(f'{lang}: tree drift -- same uncommented lines as EN, repeated or in another order')

def check_dir(root):
    en = en_path(root)
    if not en:
        print('skip: no docs/FILE-STRUCTURE.md'); return 0
    _, en_rows = tree_lines(en)
    en_plain = plain_lines(en)
    rc = 0
    checked = 0
    langs = [lang for lang, _ in lang_files(root)]
    for m in sorted(glob.glob(os.path.join(root, 'docs', '_tree-comments', '*.json'))):
        lang = os.path.splitext(os.path.basename(m))[0]
        if lang not in langs:
            print(f'  {lang}: has a comment map but no docs/{lang}/FILE-STRUCTURE.md', file=sys.stderr)
            rc = 1
    if not langs and rc == 0:
        print('SKIP: no docs/<lang>/FILE-STRUCTURE.md, no language was compared')
        return 0
    for lang, p in lang_files(root):
        mapping = load_map(root, lang)
        lines, tgt_rows = tree_lines(p)
        report = []
        r, _ = _rebuild(list(lines), en_rows, tgt_rows, mapping, lang, report)
        if r == 0 and mapping:
            _check_text(en_rows, tgt_rows, mapping, lang, report)
        _check_plain(en_plain, plain_lines(p), lang, report)
        checked += 1
        if report:
            for m in report:
                print('  ' + m, file=sys.stderr)
            rc = 1
    nomap = [lang for lang in langs if load_map(root, lang) is None]
    if nomap:
        print(f'note: no comment map for {", ".join(nomap)}; only untranslated comments and the tree were checked there')
    if rc == 0:
        print(f'OK: tree-comments localized and tree-aligned across {checked} languages')
    return rc

def self_test():
    import tempfile, shutil, io, contextlib
    d = tempfile.mkdtemp()
    try:
        os.makedirs(os.path.join(d, 'docs', 'pt'))
        os.makedirs(os.path.join(d, 'docs', 'xx'))
        os.makedirs(os.path.join(d, 'docs', '_tree-comments'))
        en = ('# FILE-STRUCTURE\n\n```\n'
              '├── module/        # the flashable module\n'
              '│   └── a.sh       # does a thing\n'
              '```\n')
        open(os.path.join(d, 'docs', 'FILE-STRUCTURE.md'), 'w').write(en)
        # pt: EN-literal now; map translates both -> apply should localize, left preserved
        open(os.path.join(d, 'docs', 'pt', 'FILE-STRUCTURE.md'), 'w').write(en)
        json.dump({'the flashable module': 'o modulo flashavel', 'does a thing': 'faz uma coisa'},
                  open(os.path.join(d, 'docs', '_tree-comments', 'pt.json'), 'w'), ensure_ascii=False)
        # xx: map missing one entry -> check must flag EN-literal
        open(os.path.join(d, 'docs', 'xx', 'FILE-STRUCTURE.md'), 'w').write(en)
        json.dump({'the flashable module': 'el modulo'},
                  open(os.path.join(d, 'docs', '_tree-comments', 'xx.json'), 'w'), ensure_ascii=False)

        ok = True
        rc = apply(d)
        pt = open(os.path.join(d, 'docs', 'pt', 'FILE-STRUCTURE.md')).read()
        # left part (incl the '#' column) preserved, comment translated
        if '├── module/        # o modulo flashavel' not in pt: ok = False; print('FAIL: pt comment/align')
        if '│   └── a.sh       # faz uma coisa' not in pt: ok = False; print('FAIL: pt comment2/align')
        if rc != 1: ok = False; print('FAIL: apply rc should be 1 (xx has an untranslated comment)')
        # check-dir: pt clean, xx flagged -> overall rc 1
        rcc = check_dir(d)
        if rcc != 1: ok = False; print('FAIL: check-dir rc should be 1 (xx EN-literal remains)')
        # tree-drift detection: corrupt xx path
        bad = en.replace('a.sh', 'b.sh')
        open(os.path.join(d, 'docs', 'xx', 'FILE-STRUCTURE.md'), 'w').write(bad)
        rcd = check_dir(d)
        if rcd != 1: ok = False; print('FAIL: check-dir must catch tree drift')
        # one module per case, each from the clean localized pt tree
        good = open(os.path.join(d, 'docs', 'pt', 'FILE-STRUCTURE.md')).read()
        def with_plain(t):
            return t[:t.rindex('```')] + '└── LICENSE\n```\n'
        def case(name, want, text, enx=None, maps=True, lang=True):
            nonlocal ok
            c = os.path.join(d, 'case', name)
            os.makedirs(os.path.join(c, 'docs', '_tree-comments'))
            open(os.path.join(c, 'docs', 'FILE-STRUCTURE.md'), 'w').write(enx or en)
            if maps:
                shutil.copy(os.path.join(d, 'docs', '_tree-comments', 'pt.json'), os.path.join(c, 'docs', '_tree-comments'))
            if lang:
                os.makedirs(os.path.join(c, 'docs', 'pt'))
                open(os.path.join(c, 'docs', 'pt', 'FILE-STRUCTURE.md'), 'w').write(text)
            out = io.StringIO()
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
                got = check_dir(c)
            if got != want: ok = False; print(f'FAIL: {name} rc={got}, want {want}')
            return out.getvalue()
        case('clean', 0, good)
        case('clean-plain', 0, with_plain(good), with_plain(en))
        case('lost-plain-line', 1, good, with_plain(en))
        case('other-text', 1, good.replace('faz uma coisa', 'faz outra coisa'))
        case('extra-plain-line', 1, with_plain(good))
        case('map-without-file', 1, '', lang=False)
        if 'no language was compared' not in case('no-languages', 0, '', maps=False, lang=False):
            ok = False; print('FAIL: zero languages must be said, not reported as OK')
        with contextlib.redirect_stderr(io.StringIO()):
            if main(['x', '--check-dir', os.path.join(d, 'nope')]) != 2: ok = False; print('FAIL: a missing directory is rc 2')
        if ok:
            print('SELF-TEST OK: apply localizes with left part preserved; EN-literal, tree drift, an extra plain line and text that differs from the map are flagged; no languages is a SKIP, a missing directory an error')
            return 0
        return 1
    finally:
        shutil.rmtree(d, ignore_errors=True)

def main(argv):
    if len(argv) < 2:
        print('usage: tree-comments.py --extract|--apply|--check-dir <module-root> | --self-test', file=sys.stderr)
        return 2
    mode = argv[1]
    if mode == '--self-test':
        return self_test()
    if len(argv) < 3:
        print('usage: tree-comments.py %s <module-root>' % mode, file=sys.stderr)
        return 2
    root = argv[2]
    if not os.path.isdir(root):
        print('not a directory: ' + root, file=sys.stderr)
        return 2
    if mode == '--extract':   return extract(root)
    if mode == '--apply':     return apply(root)
    if mode == '--check-dir': return check_dir(root)
    print('unknown mode: ' + mode, file=sys.stderr)
    return 2

if __name__ == '__main__':
    sys.exit(main(sys.argv))
