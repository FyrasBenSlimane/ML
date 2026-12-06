"""Put Richa's reading room in the cloud: a free, public Hugging Face Docker Space (CPU), so the phone can reach her
even when this PC is off.

Usage (from ml/ryma, or double-click deploy_richa_cloud.bat):  python deploy_richa_cloud.py [space-name]
The first time it asks for a Hugging Face token with WRITE access (huggingface.co/settings/tokens) and remembers it.
It uploads the server + the half-precision weights + the demo mammograms, then writes the Space's address into
lib/parts/ryma/richa_address.dart, so the next build of the app knows where Richa lives. Run it again after any
change to the server: it only uploads what changed.
"""
import re
import shutil
import sys
import tempfile
from getpass import getpass
from pathlib import Path

from huggingface_hub import HfApi, get_token, login

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
DART = REPO / 'lib' / 'parts' / 'ryma' / 'richa_address.dart'
NAME = sys.argv[1] if len(sys.argv) > 1 else 'richa-reading-room'
CODE = ['richa_server.py', 'richa_pipeline.py', 'richa_eyes.py', 'richa_finder.py', 'richa_data.py', 'pinky_infer.py', 'ryma_model.json']


def stage(to: Path):
    """The Space's files: the cloud recipe (Dockerfile, README, requirements) + the server code, weights and demos."""
    for f in (HERE / 'richa_cloud').iterdir():
        shutil.copy2(f, to / f.name)
    for f in CODE:
        shutil.copy2(HERE / f, to / f)
    shutil.copytree(HERE / 'richa_models', to / 'richa_models')
    shutil.copytree(HERE / 'richa_demo', to / 'richa_demo')


def main():
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')  # emojis in any Windows console
    if not get_token():
        print('🔑 Paste a Hugging Face token with WRITE access (huggingface.co/settings/tokens → New token → Write).')
        print('   (nothing shows while you paste: that is normal, then press Enter)')
        login(token=getpass('token: ').strip(), add_to_git_credential=False)
    api = HfApi()
    user = api.whoami()['name']
    repo = f'{user}/{NAME}'
    api.create_repo(repo, repo_type='space', space_sdk='docker', exist_ok=True, private=False)
    with tempfile.TemporaryDirectory() as tmp:
        stage(Path(tmp))
        print(f'⬆️  uploading to https://huggingface.co/spaces/{repo} (≈ 90 MB the first time)…')
        api.upload_folder(repo_id=repo, repo_type='space', folder_path=tmp, commit_message='Richa reading room')
    host = getattr(api.space_info(repo), 'host', None) or f"https://{re.sub(r'[^a-z0-9]+', '-', repo.lower())}.hf.space"
    DART.write_text(re.sub(r"const richaCloud = '[^']*';", f"const richaCloud = '{host}';", DART.read_text(encoding='utf-8')),
                    encoding='utf-8')
    print(f'\n🧚 Done. Richa will live at {host}')
    print('   The first start builds the server in the cloud: give it ~5–10 minutes, then open')
    print(f'   {host}/health  → it must say {{"ok": true, ...}}')
    print(f'   The address was written into {DART.relative_to(REPO)}: rebuild the app once.')


if __name__ == '__main__':
    main()
