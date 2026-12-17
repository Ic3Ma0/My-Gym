"""Run the shared contract suite with the My Gym CLI plus device fixtures."""
import importlib.util
import json
from pathlib import Path
import sys
import unittest

sys.dont_write_bytecode = True
from dispatch_project import MyGym, core

spec = importlib.util.spec_from_file_location('dispatch_contract', core / 'test_dispatch.py')
contract = importlib.util.module_from_spec(spec)
spec.loader.exec_module(contract)
SCRIPT = contract.SCRIPT = Path(__file__).with_name('dispatch.py').resolve()
contract.COORD = MyGym.initial
contract.RETIRED = MyGym.retired
contract.PREFIX = MyGym.prefix
contract.INITIALIZE = False
contract.REMINDER = 'OpenGym'
contract.DELIVERY = ('iOS 普通', 'iOS 体验', 'Android')


class DispatchTest(contract.DispatchContract, unittest.TestCase):
    def test_gym_native_request(self):
        self.call_cli('plan', 'a', *self.plan, '--scope', 'lib')
        result = json.loads(self.call_cli('bind', 'a', 'one', self.worker, '--send', '--desktop',
                                          data=self.packet(), mode='unloaded'))
        prompt = result['request']['arguments']['prompt']
        for term in ('黑灰哑光', 'OpenGym', 'tools/dispatch.py', 'claim a', *contract.DELIVERY):
            self.assertIn(term, prompt)
        self.assertIn('tools/dispatch.py', result['receipt'])
        self.assertEqual(result['request']['arguments']['threadId'], 'one')
        self.call_cli('confirm-native', 'a', result['token'], mode='unloaded', data=self.packet())
        self.call_cli('claim', 'a', cwd=self.worker)
        receipt = json.loads(self.call_cli('receipt', 'a', result['token'], data=self.reply()))
        self.assertEqual((receipt['delivery'], receipt['result']), ('claimed', 'accepted'))
        self.assertNotIn('never-store-this', self.call_cli('list'))

    def simulate(self, failure='', error=None):
        # Run the real CLI and Git checks. Replace only the device/build command boundary.
        script = r"""
import os, plistlib, runpy, shutil, sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(sys.argv[1]).parent))
import simulator_delivery as sim
sim.time.sleep = lambda _: None
os.environ['ANDROID_HOME'] = str(Path('sdk').resolve())
aapt = Path('sdk/build-tools/36/aapt')
aapt.parent.mkdir(parents=True, exist_ok=True)
aapt.touch()
failure = sys.argv[2]
png = b'\x89PNG\r\n\x1a\n' + b'fixture' + b'IEND\xaeB`\x82'
installed = False
def fake(*args):
    global installed
    line = ' '.join(map(str, args))
    with open('commands.log', 'a') as out:
        print(line, file=out)
    if failure and failure in line:
        raise RuntimeError('fixture failure')
    if line.startswith('zsh '):
        return b'iphone emulator-5554'
    if 'get_app_container' in line:
        package = args[-2]
        root = Path('containers') / package
        if installed:
            root = Path('updated') / package
            if failure == 'shared':
                root = Path('updated') / sim.IOS
        support = root / 'Library/Application Support'
        support.mkdir(parents=True, exist_ok=True)
        data = support / 'training-sets-v1.json'
        data.write_text(package)
        for name in ('bench-collapsed.txt', 'today-plan.json'):
            (support / name).write_text('changed' if installed and name == failure else 'original')
        if installed and package == sim.IOS:
            if failure == 'lost':
                data.unlink()
            elif failure == 'changed':
                data.write_text('different')
        return os.fsencode(root.resolve())
    if 'build ios' in line:
        app = Path('build/ios/iphonesimulator/Runner.app')
        app.mkdir(parents=True, exist_ok=True)
        (app/'Info.plist').write_bytes(plistlib.dumps(dict(CFBundleIdentifier=sim.IOS)))
    elif 'dump badging' in line:
        return ("package: name='" + sim.ANDROID + "'").encode()
    elif line.startswith('ditto '):
        shutil.copytree(args[1], args[2])
    elif 'simctl install' in line:
        installed = True
        name = plistlib.loads((args[-1]/'Info.plist').read_bytes())['CFBundleIdentifier']
        assert name == sim.IOS + ('.tryprogress' if args[-1].name == 'Experience.app' else '')
    elif 'simctl launch' in line:
        return (args[-1] + ': 102').encode()
    elif 'screenshot' in line:
        args[-1].write_bytes(png)
    elif 'emu avd' in line:
        return b'Pixel_API_36_ARM64'
    elif 'install -r' in line:
        return b'Success'
    elif 'am start' in line:
        return b'Status: ok'
    elif 'screencap' in line:
        return png
    return b''
sim.command = fake
sys.argv = [sys.argv[1], 'simulator', 'a']
runpy.run_path(sys.argv[0], run_name='__main__')
"""
        return self.call_cli('deliver', '--resume', 'a', 'bash', '-eu', '-c', 'exec "$@"', 'fixture',
                             sys.executable, '-c', script, SCRIPT, failure, current='one', error=error)

    def test_small_change_isolated(self):
        run = self.call_cli
        args = ['--goal', '微调按钮', '--accept', '核实按钮', '--scope', 'lib/sample.dart']
        first = json.loads(run('plan', 'a', *args))
        self.assertEqual(first['request']['environment'], {'type': 'worktree'})
        run('bind', 'a', 'one', self.repo, error='主目录')
        run('bind', 'a', 'one', self.worker)
        self.assertIn('黑灰哑光', self.claim('a'))
        fork = json.loads(run('plan', 'b', '--follow', 'a', *args))
        self.assertEqual(fork['request']['arguments'], {'threadId': 'one', 'environment': {'type': 'worktree'}})
        self.assertNotIn('thread', fork)
        self.assertFalse((self.repo.parent / 'sent').exists())

    def test_owner_delivery(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'lib')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        (self.worker / 'lib').write_text('ok\n')
        self.git('-C', self.worker, 'add', 'lib')
        self.git('-C', self.worker, 'commit', '-qm', 'change')
        run('review', 'a', 'checked', current='other', error='仅限绑定')
        run('done', 'a', 'checked', '--exempt', 'tools', error='状态不符')
        approved = json.loads(run('review', 'a', 'checked', current='one'))
        self.assertNotIn('panel', approved)
        self.assertEqual(approved['local_review']['paths'], ['lib'])
        self.assertFalse((self.repo.parent / 'model-called').exists())
        run('deliver', 'a', 'true', current='other', error='仅限绑定')
        run('deliver', 'a', sys.executable, SCRIPT, 'deliver', 'a', 'true', error='整合安装中')
        self.assertIn(str(self.repo.resolve()), run('deliver', 'a', 'pwd', current='one'))
        run('done', 'a', 'invalid', '--exempt', 'tools', error='不可免验')
        run('done', 'a', 'built only', error='实看证据')
        run('done', 'a', 'missing', '--simulators', 'ios', 'try', 'android', error='unrecognized')
        run('done', 'a', 'missing', '--simulators', 'fake', '--viewed', error='回执缺失')
        self.simulate(error='未完整整合')
        self.git('merge', '--ff-only', '--quiet', 'codex/a')
        receipt = json.loads(self.simulate())
        finish = ['done', 'a', 'verified', '--simulators', receipt['run'], '--viewed']
        run(*finish[:-1], error='实看证据')
        for name in ('bench-collapsed.txt', 'today-plan.json'):
            self.simulate(name, error='训练记录或偏好已变化')
        self.simulate('shared', error='独立数据容器')
        self.simulate('lost', error='训练记录或偏好已变化')
        self.simulate('changed', error='训练记录或偏好已变化')
        self.simulate('install -r', error='Android')
        run(*finish, error='回执缺失')
        self.simulate('launch --terminate-running-process iphone app.fortyfivelb.fortyFiveLb.tryprogress',
                      error='iOS 体验')
        self.simulate('build ios', error='iOS 普通')
        receipt = json.loads(self.simulate())
        finish[-2] = receipt['run']
        (self.repo / 'pubspec.yaml').write_text('changed')
        run(*finish, error='回执过期')
        (self.repo / 'pubspec.yaml').rename(self.repo / 'fixture.yaml')
        (self.repo / 'lib').write_text('changed')
        run(*finish, error='未完整整合')
        (self.repo / 'lib').write_text('ok\n')
        shot = Path(receipt['captures']['experience']['path'])
        shot.rename(shot.with_suffix('.saved'))
        run(*finish, error='iOS 体验 截图无效')
        shot.with_suffix('.saved').rename(shot)
        Path(receipt['captures']['android']['path']).write_bytes(b'broken')
        run(*finish, error='Android 截图无效')
        finish[-2] = json.loads(self.simulate())['run']
        run('blocked', 'a', 'Experience unavailable', current='one')
        run('deliver', 'a', 'true', error='验收中')
        run('resume', 'a', 'ready')
        run('review', 'a', 'checked')
        run(*finish, error='回执缺失')
        final = json.loads(self.simulate())
        run(*finish, error='回执缺失')
        finish[-2] = final['run']
        watched = json.loads(run('watch', 'a').splitlines()[0])
        self.assertEqual(watched['simulators'], final)
        run('checkpoint', 'a', watched['review_token'], 'installed', 'inspect screenshots')
        done = json.loads(run(*finish, current='one'))
        self.assertEqual(done['simulators'], final)
        self.assertEqual(final['head'], done['head'])
        self.assertEqual(len({v['path'] for v in final['captures'].values()}), 3)
        log = (self.repo / 'commands.log').read_text()
        for step in ('build ios', 'build apk', 'simctl install', 'simctl launch', 'install -r', 'am start', 'screencap'):
            self.assertIn(step, log)
        self.assertNotIn('uninstall', log)
        self.assertEqual(run('unread'), '')


if __name__ == '__main__':
    unittest.main()
