"""Pack the dialogue once. The Mac app itself only needs the resulting JSON."""
from pathlib import Path
import json, sys, re
from tokenizers import Tokenizer
root = Path(__file__).parent
tokenizer = Tokenizer.from_file(sys.argv[1])
sessions = []
for session in (root/'sessions.txt').read_text().strip().split('=== ')[1:]:
    name, *turns = session.strip().split('\n> ')
    rows = []
    for turn in turns:
        prompt, *lines = turn.strip().splitlines()
        rows.append(dict(kind='>', text=prompt, ends=[len(prompt)]))
        for line in lines:
            if not line: continue
            kind, body = (line[0],line[2:]) if line[:2] in ['| ','$ ','+ ','~ ','- '] else (' ',line)
            assert body.isascii(), body
            ids = tokenizer.encode(body, add_special_tokens=False)
            ends = [end for start,end in ids.offsets]
            assert ends and ends[-1] == len(body) and ends==sorted(set(ends)),body
            rows.append(dict(kind=kind,text=body,ends=ends))
    sessions.append(dict(name=name, rows=rows))
    print(name,len(turns),len(rows),sum(len(row['ends']) for row in rows))
assert len(sessions)==12
(root/'streams.json').write_text(json.dumps(sessions,separators=(',',':')))
