"""Fetch the pinned Qwen3 keyboard test model and verify its SHA-256."""
import hashlib
import urllib.request
from pathlib import Path

root = Path(__file__).resolve().parent.parent
folder = root / 'ios' / 'Models'
folder.mkdir(exist_ok=True)
name = 'Qwen_Qwen3-0.6B-Q4_K_M.gguf'
sha = '9acfc1e001311f34b4252001b626f2e466d592a42065f66571bff3790d4e1b14'
url = 'https://huggingface.co/bartowski/Qwen_Qwen3-0.6B-GGUF/resolve/60b85c0e3d8fe0f6474f406922a26d12aca4550d/' + name
output = folder / name
def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()

if not output.exists():
    temporary = output.with_suffix('.part')
    if not temporary.exists():
        urllib.request.urlretrieve(url, temporary)
    if digest(temporary) != sha:
        temporary.unlink()
        raise RuntimeError('Model checksum mismatch')
    temporary.rename(output)
assert digest(output) == sha
print(f'Verified {output} ({output.stat().st_size:,} bytes)')
