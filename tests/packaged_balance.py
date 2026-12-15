"""Verify [FICTIONAL] game settings in a scratch release, leaving the live player untouched."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
scratch = root / '.work'


def verify(folder):
    # The suite owns this unique directory. It reuses the same binary for
    # headless replays, so the overrides must never escape this test.
    env = dict(os.environ, TEMP=str(folder.parent), TMP=str(folder.parent),
               APPDATA=str(folder.parent/'profile'), LOCALAPPDATA=str(folder.parent/'profile'))
    local = folder/'balance.json'
    log = folder.parent/'balance-result.log'
    def check(code, *lines):
        result = subprocess.run([str(folder/'Rainshadow.exe'),'--headless','--log-file',str(log),
                                 '--accessibility-driver','dummy','--','--check-balance'],
                                cwd=folder,env=env,creationflags=subprocess.CREATE_NO_WINDOW,timeout=40,
                                capture_output=True)
        output = log.read_text(encoding='utf8') + (result.stdout+result.stderr).decode('utf8',errors='replace')
        assert result.returncode == code and all(s in output for s in lines) and 'ERROR:' not in output and 'WARNING:' not in output, (result.returncode,output[:900])
        print('PASS',', '.join(lines))
    def editor(comparison,changes):
        before = local.read_bytes() if local.exists() else None
        command = [str(folder/'Rainshadow.exe'),'--headless','--log-file',str(log),
                   '--accessibility-driver','dummy','--resolution','1280x720','--quit-after','8',
                   '--','--edit-balance']
        if comparison: command.append('--compare')
        result = subprocess.run(command,cwd=folder,env=env,creationflags=subprocess.CREATE_NO_WINDOW,timeout=45,
                                capture_output=True)
        output = log.read_text(encoding='utf8') + (result.stdout+result.stderr).decode('utf8',errors='replace')
        mode='Compare forces' if comparison else 'Single entry'
        line=f'Balance editor ready  /  {mode}  /  {changes} changes'
        assert result.returncode==0 and line in output and 'ERROR:' not in output and 'WARNING:' not in output,(result.returncode,output[:900])
        assert before==(local.read_bytes() if local.exists() else None) and not (folder/'balance.json.bak').exists()
        print('PASS',line)
    editor(False,0)
    check(0,'Balance file built-in','Balance errors 0')
    data = json.loads((root/'data'/'balance.json').read_text(encoding='utf8'))
    shutil.copyfile(root/'data'/'balance.json',local)
    check(0,'Balance errors 0',f"NATO / scouts   cost {data['NATO']['scouts']['cost']}")
    local.write_text(json.dumps({'_notice':'[FICTIONAL] Test override','NATO':{'scouts':{'cost':72,'contact':16,'hp':111}},
                                 'credits_per_hectare':2.8,'sites':{'barracks':{'cost':83}},'rules':{'fortification_price':37}}))
    check(0,'NATO / scouts   cost 72   hp 111   contact 16','Income per hectare 2.8','Fortification price 37','Barracks price 83')
    diff=sum(data['NATO']['scouts'][k]!=v for k,v in {'cost':72,'contact':16,'hp':111}.items())
    diff+=sum([data['credits_per_hectare']!=2.8,data['sites']['barracks']['cost']!=83,data['rules']['fortification_price']!=37])
    editor(True,diff)
    local.write_text('{"NATO":{"scouts":{"hp":-2,"cost":78}}}')
    check(1,'Invalid NATO / scouts / hp',f"NATO / scouts   cost 78   hp {data['NATO']['scouts']['hp']}")
    local.write_text('{"NATO":{')
    check(1,'Balance file error',f"NATO / scouts   cost {data['NATO']['scouts']['cost']}")




if __name__=='__main__':
    if len(sys.argv)==1:
        raise SystemExit(subprocess.call([sys.executable,'-B',root/'tests/check.py','--release','--only','packaged']))
    run=Path(sys.argv[1]).resolve()
    folder=run/'player'
    if (run.parent!=scratch or not run.name.startswith('check-') or folder.resolve()!=folder
            or not (folder/'Rainshadow.exe').samefile(root/'player/Rainshadow.exe')
            or any(os.path.lexists(folder/name) for name in ('balance.json','balance.json.bak','display.cfg'))):
        raise SystemExit('Expected a fresh scratch player from tests/check.py')
    try:
        verify(folder)
    finally:
        (folder/'balance.json').unlink(missing_ok=True)
