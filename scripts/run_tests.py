# 实现责任人：钟启隽
"""Run pytest from any directory using the current interpreter."""

import subprocess
import sys
from pathlib import Path

if __name__ == "__main__":
    result = subprocess.run(
        [sys.executable, "-m", "pytest", *sys.argv[1:]],
        cwd=Path(__file__).resolve().parents[1],
        check=False,
    )
    sys.exit(result.returncode)
