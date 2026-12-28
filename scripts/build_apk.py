"""Build APK Android trên máy này: python scripts/build_apk.py [số build]

Dự án không giữ thư mục android/, nên script tạo khung Android mới trong
build/apk_src rồi build ở đó. Khóa AI trong assets/config/ai_local.json KHÔNG
được đóng gói. APK ký bằng ~/.android/debug.keystore của máy này; muốn cài đè
bản cũ thì các lần sau phải build trên cùng máy.
"""
import re
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
WORK = ROOT / 'build' / 'apk_src'
OUT = ROOT / 'build' / 'apk' / 'TinhDet.apk'


def run(*args, cwd=WORK):
    print('>', *args, flush=True)
    subprocess.run([shutil.which(args[0]), *args[1:]], cwd=cwd, check=True)


def replace_once(path, old, new):
    text = path.read_text(encoding='utf-8')
    if text.count(old) != 1:
        raise SystemExit(f'{path}: cần đúng 1 chỗ "{old}"')
    path.write_text(text.replace(old, new), encoding='utf-8')


def prepare():
    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.parent.mkdir(exist_ok=True)
    run('flutter', 'create', '--platforms=android', '--project-name', 'det_app',
        '--org', 'com.detmay', '--no-pub', str(WORK), cwd=ROOT)
    for name in ('lib', 'assets', 'test'):
        shutil.rmtree(WORK / name, ignore_errors=True)
    shutil.copytree(ROOT / 'lib', WORK / 'lib')
    shutil.copytree(ROOT / 'assets', WORK / 'assets',
                    ignore=shutil.ignore_patterns('ai_local.json'))
    for name in ('pubspec.yaml', 'pubspec.lock'):
        shutil.copy(ROOT / name, WORK / name)


def configure():
    main = WORK / 'android' / 'app' / 'src' / 'main'
    manifest = main / 'AndroidManifest.xml'
    replace_once(manifest, 'android:label="det_app"', 'android:label="YIDOAN"')
    # permission_handler cần biên dịch với Android 37 trở lên.
    replace_once(WORK / 'android/app/build.gradle.kts',
                 'compileSdk = flutter.compileSdkVersion', 'compileSdk = 37')
    # Khung mặc định chỉ có quyền mạng ở bản debug; bản release cần để gọi AI.
    # App chỉ chụp ảnh nên bỏ quyền micro mà plugin camera tự thêm.
    text = manifest.read_text(encoding='utf-8')
    text = re.sub(
        r'<manifest [^>]*>',
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    xmlns:tools="http://schemas.android.com/tools">\n'
        '    <uses-permission android:name="android.permission.INTERNET"/>\n'
        '    <uses-permission android:name="android.permission.RECORD_AUDIO"'
        ' tools:node="remove"/>\n'
        '    <uses-feature android:name="android.hardware.camera"'
        ' android:required="false"/>',
        text, count=1)
    manifest.write_text(text, encoding='utf-8')

    icon = Image.open(ROOT / 'assets/icon/app_icon.png').convert('RGB')
    for folder, scale in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2),
                          ('xxhdpi', 3), ('xxxhdpi', 4)):
        res = main / 'res' / f'mipmap-{folder}'
        size = round(48 * scale)
        icon.resize((size, size), Image.LANCZOS).save(res / 'ic_launcher.png')
        # Icon thích ứng: phần nhìn thấy là 72/108 ở giữa.
        full, inner = round(108 * scale), round(72 * scale)
        layer = Image.new('RGBA', (full, full))
        layer.paste(icon.resize((inner, inner), Image.LANCZOS),
                    ((full - inner) // 2,) * 2)
        layer.save(res / 'ic_launcher_foreground.png')
    adaptive = main / 'res' / 'mipmap-anydpi-v26'
    adaptive.mkdir(exist_ok=True)
    (adaptive / 'ic_launcher.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android='
        '"http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n', encoding='utf-8')
    (main / 'res/values/ic_launcher_background.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <color name="ic_launcher_background">#2563EB</color>\n'
        '</resources>\n', encoding='utf-8')


def main():
    number = sys.argv[1] if len(sys.argv) > 1 else '1'
    prepare()
    configure()
    run('flutter', 'pub', 'get')
    run('flutter', 'build', 'apk', '--release', '--build-number', number)
    OUT.parent.mkdir(exist_ok=True)
    shutil.copy(WORK / 'build/app/outputs/flutter-apk/app-release.apk', OUT)
    print(OUT, f'{OUT.stat().st_size / 1e6:.1f} MB')


if __name__ == '__main__':
    main()
