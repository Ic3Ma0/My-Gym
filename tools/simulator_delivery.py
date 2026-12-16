"""Local My Gym simulator delivery. Caller holds the shared integration lock."""
import hashlib
import os
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile
import time

IOS = 'app.fortyfivelb.fortyFiveLb'
ANDROID = 'app.fortyfivelb.forty_five_lb'
INPUTS = ('lib', 'assets', 'android', 'ios', 'pubspec.yaml', 'pubspec.lock')
LABELS = {'ios': 'iOS 普通', 'experience': 'iOS 体验', 'android': 'Android'}


def check(ok, reason):
    if not ok:
        raise SystemExit(reason)


def fingerprint(task):
    patch = subprocess.check_output(['git', 'diff', '--binary', '--no-renames', task['base'], task['head'], '--'])
    result = subprocess.run(['git', 'apply', '--reverse', '--check', '-'], input=patch)
    check(result.returncode == 0, '主目录未完整整合本次增量或存在冲突')
    digest = hashlib.sha256(subprocess.check_output(['git', 'rev-parse', 'HEAD']))
    files = subprocess.check_output(['git', 'ls-files', '-z', '--cached', '--others',
                                     '--exclude-standard', '--', *INPUTS])
    for name in sorted(set(files.split(b'\0')) - {b''}):
        path = Path(os.fsdecode(name))
        if path.is_file():
            digest.update(name + b'\0' + hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def command(*args):
    result = subprocess.run(args, capture_output=True)
    if result.returncode:
        raise RuntimeError((result.stderr or result.stdout).decode(errors='replace')[-800:] or str(args[0]))
    return result.stdout


def screenshot(path):
    if not path.is_file() or path.is_symlink():
        raise ValueError('缺少截图')
    data = path.read_bytes()
    if not data.startswith(b'\x89PNG\r\n\x1a\n') or not data.endswith(b'IEND\xaeB`\x82'):
        raise ValueError('截图不是完整 PNG')
    stat = path.stat()
    return dict(path=str(path), sha256=hashlib.sha256(data).hexdigest(),
                modified=stat.st_mtime_ns, inode=stat.st_ino)


def binding(task):
    return dict(id=task['id'], base=task['base'], head=task['head'],
                review_id=task.get('review_id', task.get('review_revision', 'legacy')))


def ios_snapshot(sim, device):
    # simctl may assign a new container UUID during an in-place update.
    # Compare app-owned persistent files per bundle, excluding OS caches.
    roots = []
    snapshot = {}
    for package in (IOS, IOS + '.tryprogress'):
        raw = command(*sim, 'get_app_container', device, package, 'data').strip()
        check(raw, '未找到 iOS 数据容器 ' + package)
        root = Path(os.fsdecode(raw)).resolve(strict=True)
        check(root.is_dir() and not any(root.samefile(other) for other in roots),
              '请核实普通和体验版独立数据容器')
        roots.append(root)
        support = root / 'Library/Application Support'
        files = [support / name for name in (
            'training-sets-v1.json', 'gym-options-v1.json', 'gym-equipment.json', 'demo-figure.txt',
            'bench-collapsed.txt', 'today-plan.json')]
        files.extend((support / 'lock-sets').glob('*.json'))
        snapshot[package] = {
            str(path.relative_to(support)): hashlib.sha256(path.read_bytes()).digest()
            for path in files if path.exists()
        }
    return snapshot


def run(task, common):
    root = common / '45lb-simulators'
    root.mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(dir=root))
    # Invalidate earlier installs even if the next build or install is interrupted.
    (root / 'latest').write_text(out.name)
    source = fingerprint(task)
    receipt = dict(binding(task), run=out.name, source=source, captures={})
    sdk = Path(os.environ.get('ANDROID_HOME') or os.environ.get('ANDROID_SDK_ROOT')
               or Path.home() / 'Library/Android/sdk')
    stage = 'iOS / Android 设备检查'
    try:
        devices = command('zsh', '.worktrees/双端预览.command', '--check').decode().splitlines()
        ios, pixel = devices[-1].split()
        if not re.fullmatch(r'emulator-\d+', pixel):
            raise ValueError('目标不是 Android 模拟器')
        adb = (sdk / 'platform-tools/adb', '-s', pixel)
        sim = ('xcrun', 'simctl')

        stage = 'iOS 普通 / 体验数据检查'
        original = ios_snapshot(sim, ios)
        stage = 'iOS 普通 / 体验构建'
        command('flutter', 'build', 'ios', '--simulator', '--debug', '--no-pub')
        app = Path('build/ios/iphonesimulator/Runner.app')
        info = plistlib.loads((app / 'Info.plist').read_bytes())
        if info['CFBundleIdentifier'] != IOS:
            raise ValueError('普通版包名不匹配')
        stage = 'Android 构建'
        command('flutter', 'build', 'apk', '--debug', '--no-pub')
        apk = Path('build/app/outputs/flutter-apk/app-debug.apk')
        aapt = max((sdk / 'build-tools').glob('*/aapt'), key=lambda p: p.parent.name)
        if not command(aapt, 'dump', 'badging', apk).startswith(f"package: name='{ANDROID}'".encode()):
            raise ValueError('APK 包名不匹配')
        stage = 'iOS 体验签名'
        with tempfile.TemporaryDirectory() as tmp:
            experience = Path(tmp) / 'Experience.app'
            command('ditto', app, experience)
            info.update(CFBundleIdentifier=IOS + '.tryprogress',
                        CFBundleDisplayName='My Gym 体验', CFBundleName='My Gym 体验')
            (experience / 'Info.plist').write_bytes(plistlib.dumps(info, fmt=plistlib.FMT_BINARY))
            command('codesign', '--force', '--sign', '-', experience)
            check(fingerprint(task) == source, '构建期间主目录发生变化，停止安装')
            for key, bundle, package in [('ios', app, IOS), ('experience', experience, IOS + '.tryprogress')]:
                stage = LABELS[key]
                command(*sim, 'install', ios, bundle)
                launch = command(*sim, 'launch', '--terminate-running-process', ios, package)
                if not launch.strip().startswith((package + ':').encode()):
                    raise ValueError('未确认启动成功')
                time.sleep(4)
                path = out / (key + '.png')
                command(*sim, 'io', ios, 'screenshot', path)
                receipt['captures'][key] = dict(screenshot(path), device=ios, package=package)
        stage = 'iOS 普通 / 体验数据检查'
        current = ios_snapshot(sim, ios)
        for package, files in original.items():
            check(current[package] == files, package + ' 训练记录或偏好已变化，请核实数据')
        stage = 'Android'
        if command(*adb, 'emu', 'avd', 'name').splitlines()[0] != b'Pixel_API_36_ARM64':
            raise ValueError('Pixel 设备已变化')
        if b'Success' not in command(*adb, 'install', '-r', apk).splitlines():
            raise ValueError('未确认原位安装成功')
        launch = command(*adb, 'shell', 'am', 'start', '-S', '-W', '-n', ANDROID + '/.MainActivity')
        if b'Status: ok' not in launch.splitlines():
            raise ValueError('未确认启动成功')
        time.sleep(4)
        path = out / 'android.png'
        path.write_bytes(command(*adb, 'exec-out', 'screencap', '-p'))
        receipt['captures']['android'] = dict(screenshot(path), device=pixel, package=ANDROID)
    except (OSError, ValueError, RuntimeError, IndexError, KeyError, plistlib.InvalidFileException) as exc:
        raise SystemExit(f'{stage} 交付失败，不能结项：{exc}') from exc
    check(fingerprint(task) == source, '安装期间主目录发生变化，需重新构建')
    return receipt


def verify(task, common, run_id):
    receipt = task.get('simulators', {})
    root = common / '45lb-simulators'
    check(run_id and receipt.get('run') == run_id and (root / 'latest').is_file()
          and (root / 'latest').read_text() == run_id
          and all(receipt.get(k) == v for k, v in binding(task).items()), '模拟器回执缺失或过期')
    check(fingerprint(task) == receipt['source'], '主目录已变化，模拟器回执过期')
    for key, label in LABELS.items():
        try:
            proof = screenshot(root / run_id / (key + '.png'))
        except (ValueError, OSError) as exc:
            raise SystemExit(f'{label} 截图无效：{exc}') from exc
        check(all(receipt['captures'][key].get(k) == v for k, v in proof.items()), label + ' 截图已变化')
