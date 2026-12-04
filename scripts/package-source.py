"""Package reproducible sources without dependencies, build products or models."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parent.parent
excluded_dirs = {'.git', 'node_modules', 'Pods', 'build', '.yarn-cache', 'test-models', 'coverage', 'xcuserdata', '.yarn'}
excluded_files = {'.DS_Store', '.env', '.xcode.env.local', 'Env.xcconfig', 'WindowMoew-iOS-source.zip'}
output = root / 'WindowMoew-iOS-source.zip'
with ZipFile(output, 'w', ZIP_DEFLATED) as archive:
    def add(directory):
        for path in sorted(directory.iterdir()):
            if path.is_symlink():
                continue
            if path.is_dir():
                if path.name not in excluded_dirs:
                    add(path)
            elif path.name not in excluded_files and path.suffix not in {'.gguf', '.part'}:
                archive.write(path, Path('WindowMoew-iOS') / path.relative_to(root))
    for folder in ('desktop-reference', 'ios', 'mobile', 'scripts', 'docs'):
        add(root / folder)
    for file in ('README.md', 'IOS_MIGRATION_PLAN.md', '.gitignore'):
        archive.write(root / file, Path('WindowMoew-iOS') / file)
print(output)
