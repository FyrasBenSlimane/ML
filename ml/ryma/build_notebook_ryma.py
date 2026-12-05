"""Builds a notebook from a cells file ("# %%" separators), then runs it top to bottom.
Usage (from ml/ryma):
  python build_notebook_ryma.py                                                  # main notebook
  python build_notebook_ryma.py cells_ryma_trial.py Fulla_ryma_paper_trial.ipynb  # the paper on trial"""
import re
import sys
from pathlib import Path

import nbformat
from nbconvert.preprocessors import ExecutePreprocessor

cells_file, out = (sys.argv[1], sys.argv[2]) if len(sys.argv) == 3 else ('cells_ryma.py', 'Fulla_ryma_pinky_promise.ipynb')
src = Path(cells_file).read_text(encoding='utf-8')
cells = []
for block in re.split(r'^# %%', src, flags=re.M)[1:]:
    head, _, body = block.partition('\n')
    if head.strip() == '[markdown]':
        text = '\n'.join(line[2:] if line.startswith('# ') else line.lstrip('#') for line in body.strip().splitlines())
        cells.append(nbformat.v4.new_markdown_cell(text))
    else:
        cells.append(nbformat.v4.new_code_cell(body.strip()))

nb = nbformat.v4.new_notebook(cells=cells, metadata={'language_info': {'name': 'python'}})
ExecutePreprocessor(timeout=1200, kernel_name='python3').preprocess(nb, {'metadata': {'path': '.'}})
nbformat.write(nb, out)
print('ok ·', len(cells), 'cells')
