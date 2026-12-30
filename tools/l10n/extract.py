import re, glob, json, sys
STR = r'"((?:[^"\\]|\\.)*)"'
LT = re.compile(r'L\.t\(\s*' + STR + r'\s*\)')
ANY = re.compile(STR)
TR = set('çğıöşüÇĞİÖŞÜ')
CONST_BLOCKS = {
    'scripts/law_actions.gd': ['KINDS', 'TOPICS'],
    'scripts/law_balance.gd': ['SIZES'],
    'scripts/cabinet_actions.gd': ['KIND_TEXT', 'AREAS'],
    'scripts/cabinet_balance.gd': ['SIZES'],
    'ui/game/action_parts.gd': ['PARAM_TITLES'],
    'scripts/card_presets.gd': ['AGENDAS', 'CRISES'],
    'scripts/economy.gd': ['TAX_TITLES'],
    'scripts/effect_words.gd': ['GOOD', 'BAD', 'AMOUNT'],
    'scripts/election_results.gd': ['FLAVOR', 'PRES_FLAVOR'],
    'scripts/government_presets.gd': ['POSTS'],
    'scripts/party_setup.gd': ['STEP_TITLES', 'STEP_HINTS', 'GENDER_STYLE'],
    'scripts/politician_presets.gd': ['BACKGROUNDS'],
    'scripts/settings_overlay.gd': ['CATEGORIES'],
    'scripts/endgame_sequence.gd': ['TITLES'],
    'scripts/government_formation.gd': ['SHORT_TITLES'],
    'ui/game/action_bar.gd': ['MOVE_INFO'],
    'ui/game/role_profile.gd': ['NAV'],
    'ui/game/map_layers.gd': ['INFO'],
    'ui/game/views/country_view.gd': ['INDICATOR_INFO'],
    'ui/game/views/parliament_view.gd': ['ARTICLES'],
    'ui/game/views/province_view.gd': ['MITING_TIER_NAMES', 'INVEST_TIER_NAMES'],
    'scripts/voter_groups.gd': ['GROUPS'],
}

def unescape(s):
    out = []
    i = 0
    while i < len(s):
        c = s[i]
        if c == '\\' and i + 1 < len(s):
            n = s[i + 1]
            out.append({'n': '\n', 't': '\t', '"': '"', '\\': '\\', "'": "'"}.get(n, '\\' + n))
            i += 2
        else:
            out.append(c)
            i += 1
    return ''.join(out)

def wanted(s):
    if len(s) < 2 or re.fullmatch(r'[a-z0-9_:./\-]+', s):
        return False
    return True

ids = {}
def add(s, where):
    s = unescape(s)
    if wanted(s):
        ids.setdefault(s, where)

# settings_overlay: metinler yardımcılara düz verilir, çeviriyi onlar yapar.
HELPERS = re.compile(r'\b(?:_row|_label|_button|_section)\((?:[^"\n]*?,\s*)?' + STR)
for m in HELPERS.finditer(open('scripts/settings_overlay.gd', encoding='utf-8').read()):
    add(m.group(1), 'scripts/settings_overlay.gd')

for f in sorted(glob.glob('scripts/*.gd') + glob.glob('ui/**/*.gd', recursive=True)):
    f = f.replace('\\', '/')
    text = open(f, encoding='utf-8').read()
    for m in LT.finditer(text):
        add(m.group(1), f)
    for block in CONST_BLOCKS.get(f, []):
        start = re.search(r'^(const|static var|var)\s+' + block + r'\b', text, re.M)
        if not start:
            print('YOK', f, block); continue
        depth = 0
        i = start.start()
        started = False
        while i < len(text):
            ch = text[i]
            if ch == '"':
                m = ANY.match(text, i)
                s = m.group(1)
                if any(c in TR for c in s) or (' ' in s and re.search('[A-Za-z]{2}', s)) or (s[:1].isupper() and len(s) > 2):
                    add(s, f + ':' + block)
                i = m.end(); continue
            if ch == '#':
                i = text.index('\n', i); continue
            if ch in '[{(':
                depth += 1; started = True
            elif ch in ']})':
                depth -= 1
            elif ch == '\n' and started and depth == 0:
                break
            i += 1
for f in glob.glob('scenes/*.tscn'):
    for m in re.finditer(r'^(text|tooltip_text|placeholder_text) = ' + STR, open(f, encoding='utf-8').read(), re.M):
        add(m.group(2), f)
json.dump(ids, open(sys.argv[1], 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
print(len(ids), 'metin')
