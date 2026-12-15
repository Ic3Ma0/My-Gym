"""Run with python3 tools/test_dispatch.py. Uses disposable repositories only."""
import fcntl
import json
import os
import sqlite3
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest

SCRIPT = Path(__file__).with_name('dispatch.py').resolve()


COORD = '00000000-0000-4000-8000-000000000001'

# All protocol calls stay inside a disposable repository, including done-triggered wakes.
FAKE = """
import sys,os,json,runpy,contextlib
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(sys.argv[1]).parent))
import codex_desktop
root = Path(os.environ['FIXTURE'])
mode = os.environ['MODE']
import time
now = time.time()
if mode in ('failed', 'approval', 'other-turn', 'bad-request'):
    time.time = lambda: now + 125
@contextlib.contextmanager
def connect():
    if mode == 'offline': raise RuntimeError('offline')
    def request(method, **params):
        if method == 'thread/read' and params['threadId'] != 'one':
            return dict(thread=dict(id=params['threadId'], cwd=str(root), ephemeral=False,
                path=str(root/'sessions'/('rollout-x-'+params['threadId']+'.jsonl')), originator='codex_work_desktop'))
        status = dict(type='notLoaded' if mode=='unloaded' else 'idle')
        if mode == 'approval':
            status['activeFlags'] = ['waitingOnApproval']
        if method == 'thread/read':
            return dict(thread=dict(id=params['threadId'], cwd=str(root if mode=='wrong' else root.parent/'worker'),
                originator='Codex Desktop', ephemeral=False, status=status, canAcceptDirectInput=True))
        if method == 'thread/list':
            return dict(data=[dict(id=params['includedThreadIds'][0],status=status)])
        if method == 'thread/turns/list':
            if mode == 'stop-scan':
                import signal
                os.kill(os.getpid(), signal.SIGTERM)
            state = {'busy':'inProgress', 'stop':'interrupted'}.get(mode, 'completed')
            if mode in ('failed','approval','other-turn','bad-request'):
                state = 'failed'
            err = 'badRequest' if mode=='bad-request' else 'serverOverloaded'
            return dict(data=[dict(status=state,id='other' if mode=='other-turn' else 'turn1',
                                   completedAt=int(now), error=dict(codexErrorInfo=err))])
        if method == 'thread/queue/list':
            return dict(data=[{}] if mode=='queued' else [])
        assert method == 'turn/start'
        with (root.parent/'sent').open('a') as f: print(json.dumps(params),file=f)
        if mode=='timeout': raise TimeoutError('no reply')
        return dict(turn=dict(id='turn1',status='inProgress'))
    yield request
codex_desktop.connect=connect
sys.argv=sys.argv[1:]
runpy.run_path(sys.argv[0],run_name='__main__')
"""


class DispatchTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.repo = Path(tmp.name) / 'repo'
        self.repo.mkdir()
        self.worker = Path(tmp.name) / 'worker'
        self.git('init', '-q')
        self.git('config', 'user.name', 'Test')
        self.git('config', 'user.email', 'test@example.invalid')
        self.git('config', 'commit.gpgsign', 'false')
        self.git('config', 'core.hooksPath', '/dev/null')
        self.git('commit', '-qm', 'base', '--allow-empty')
        self.git('worktree', 'add', '-qb', 'codex/a', self.worker)
        self.plan = ['--base', 'HEAD', '--goal', 'sample', '--accept', 'verify']

    def git(self, *args):
        subprocess.run(['git', *args], cwd=self.repo, check=True)

    def call_cli(self, *args, error=None, current=None, cwd=None, mode='idle', data=None):
        managers = ('patrol', 'desktop', 'handoff', 'plan', 'activate', 'bind', 'prompt', 'send', 'ack')
        if current is None:
            current = COORD if args[0] in managers else 'one'
        env = dict(os.environ, CODEX_THREAD_ID=current, FIXTURE=str(self.repo.resolve()), MODE=mode, CODEX_HOME=str(self.repo.resolve()))
        result = subprocess.run([sys.executable, '-c', FAKE, SCRIPT, *args], cwd=cwd or self.repo,
                                env=env, input=data, text=True, capture_output=True)
        if error:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(error, result.stderr)
        else:
            self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def claim(self, key):
        text = self.call_cli('prompt', key)
        self.call_cli('claim', key, cwd=self.worker)
        return text

    def test_handoff(self):
        run = self.call_cli
        other = '00000000-0000-4000-9000-000000000002'
        self.assertIn('次数未知', run('brief', current=COORD))
        sessions = self.repo / 'sessions'
        sessions.mkdir()
        log = sessions / ('rollout-x-' + COORD + '.jsonl')
        log.write_text('{"timestamp":"t","ordinal":1,"type":"event_msg","payload":{"type":"compacted"}}\n'
                       '{"timestamp":"t","ordinal":2,"type":"compacted","payload":{}}\n')
        self.assertNotIn('交接优先', run('brief', current=COORD))
        with log.open('a') as f:
            f.write('{"ordinal":3,"payload":{},"timestamp":"t","type":"compacted"}\n')
        before = log.read_bytes()
        self.assertIn('2 次，交接优先', run('brief', current=COORD))
        self.assertEqual(before, log.read_bytes())
        run('plan', 'a', *self.plan, '--readonly')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        self.assertTrue(json.loads(run('handoff', 'reserve'))['create'])
        self.assertFalse(json.loads(run('handoff', 'reserve'))['create'])
        run('plan', 'b', *self.plan, '--readonly', error='交接中')
        run('handoff', 'offer', other)
        run('handoff', 'accept', current='wrong', error='非指定')
        run('review', 'a', 'checked')
        run('handoff', 'accept', current=other)
        self.assertFalse(json.loads(run('handoff', 'accept', current=other))['create'])
        run('plan', 'b', *self.plan, '--readonly', error='总指挥')
        run('plan', 'b', *self.plan, '--readonly', current=other)
        for thread in (other, COORD, '00000000-0000-4000-8000-000000000002'):
            run('bind', 'b', thread, self.worker, current=other, error='总指挥')
        run('done', 'a', 'verified')
        self.assertIn('次数未知', run('brief', current=other))

    def test_coordinator(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'docs', current='other', error='总指挥')
        run('plan', 'a', *self.plan, '--scope', 'docs', current='', error='总指挥')
        run('plan', 'a', *self.plan, '--scope', 'docs')
        run('bind', 'a', COORD, self.worker, error='总指挥')
        run('bind', 'a', 'one', self.worker)
        run('review', 'a', 'skip', current=COORD, error='仅限绑定')
        run('review', 'a', 'skip', error='claim')
        run('send', 'a', current='other', error='总指挥')
        self.assertEqual(json.loads(run('send', 'a', mode='timeout'))['delivery'], 'uncertain')
        self.assertTrue(json.loads(run('send', 'a'))['skipped'])
        run('prompt', 'a', error='重复投递')
        run('claim', 'a', error='工作树')
        run('claim', 'a', cwd=self.worker, current='other', error='工作树')
        run('claim', 'a', cwd=self.worker)
        run('claim', 'a', cwd=self.worker, error='重复执行')
        self.assertEqual(len((self.repo.parent/'sent').read_text().splitlines()), 1)

    def test_follow(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'docs')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        for key in ('b', 'c'):
            result = json.loads(run('plan', key, '--follow', 'a', *self.plan[2:], '--scope', 'docs'))
            self.assertEqual(result['state'], 'waiting')
        for key, following in [('a', 'b'), ('b', 'c')]:
            (self.worker / 'docs').write_text(key + '\n')
            self.git('-C', self.worker, 'add', 'docs')
            self.git('-C', self.worker, 'commit', '-qm', key)
            run('review', key, 'ok')
            self.git('merge', '--ff-only', '--quiet', 'codex/a')
            status = json.loads(run('recover', key))
            self.assertEqual(status['integration'], 'integrated')
            run('deliver', key, 'true', error='已整合')
            run('deliver', '--resume', key, 'true')
            result = json.loads(run('done', key, 'ok', '--exempt', 'docs'))
            self.assertIn('claim ' + following, result['continue'])
            claimed = json.loads(run('claim', following, cwd=self.worker))
            self.assertEqual(claimed['base'], result['head'])
            self.assertEqual(claimed['reuse'], key)
        self.assertFalse((self.repo.parent/'sent').exists())

    def observe(self, key, status='idle', flags=None, age=0, mode='unloaded', error=None):
        row = dict(kind='codex', hostId='local', id='one', cwd=str(self.worker.resolve()),
                   observed_at=time.time()-age, status=status, activeFlags=flags or [])
        return self.call_cli('desktop', key, '--prepare', mode=mode, error=error, data=json.dumps(row))

    def child(self, *args, mode='idle', worker=False):
        env = dict(os.environ, CODEX_THREAD_ID='one' if worker else COORD,
                   FIXTURE=str(self.repo.resolve()), MODE=mode, CODEX_HOME=str(self.repo.resolve()))
        proc = subprocess.Popen([sys.executable, '-c', FAKE, SCRIPT, *args], env=env,
                                cwd=self.worker if worker else self.repo,
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        def stop():
            if proc.poll() is None:
                proc.terminate()
            proc.communicate(timeout=5)
        self.addCleanup(stop)
        return proc

    def queued(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'docs')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        (self.worker / 'docs').write_text('a\n')
        self.git('-C', self.worker, 'add', 'docs')
        self.git('-C', self.worker, 'commit', '-qm', 'a')
        run('review', 'a', 'ok')
        run('done', 'a', 'ok', '--exempt', 'docs')
        run('plan', 'busy', *self.plan, '--scope', 'docs')
        run('plan', 'b', '--follow', 'a', *self.plan[2:], '--scope', 'docs')

    def test_standby(self):
        run = self.call_cli
        self.queued()
        self.observe('b', status='active', error='空闲')
        self.observe('b', flags=['waitingOnApproval'], error='空闲')
        self.observe('b', age=60, error='过期')
        self.observe('b', mode='stop', error='空闲')
        self.assertIn('wait-ready b', self.observe('b'))
        self.observe('b', error='不能重复')
        run('plan', 'other', *self.plan, '--readonly')
        run('bind', 'other', 'one', self.worker, error='占用')
        waiter = self.child('wait-ready', 'b', '--seconds', '8', worker=True)
        for _ in range(40):
            if '"standby": "waiting"' in run('list'):
                break
            time.sleep(.05)
        else:
            self.fail('没有进入等待')
        run('wait-ready', 'b', cwd=self.worker, error='已开始')
        released = json.loads(run('cancel', 'busy', 'withdrawn', current=COORD))
        self.assertEqual(released['standby'], ['b'])
        out, err = waiter.communicate(timeout=6)
        self.assertEqual(waiter.returncode, 0, err)
        self.assertIn('claim b', out)
        run('claim', 'b', cwd=self.worker)
        run('claim', 'b', cwd=self.worker, error='重复执行')
        self.assertFalse((self.repo.parent/'sent').exists())

    def test_standby_timeout(self):
        self.queued()
        self.observe('b')
        self.call_cli('wait-ready', 'b', '--seconds', '1', cwd=self.worker, error='未认领')
        self.call_cli('cancel', 'busy', 'withdrawn', current=COORD)
        self.call_cli('patrol', '--apply')
        self.assertFalse((self.repo.parent/'sent').exists())

    def test_patrol_timer(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--readonly')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        proc = self.child('patrol', '--ticks', '10', '--interval', '1', mode='offline')
        self.assertIn('待核实', proc.stdout.readline())
        run('patrol', error='已有巡检')
        self.assertIn('退避', proc.stdout.readline())
        proc.terminate()
        proc.wait(timeout=4)
        self.assertEqual(proc.returncode, 0)
        run('blocked', 'a', 'waiting on user')
        self.assertIn('blocked', run('patrol', '--apply'))
        self.assertFalse((self.repo.parent/'sent').exists())
        run('cancel', 'a', 'withdrawn')
        self.assertEqual(len(run('patrol', '--ticks', '3').splitlines()), 1)

    def test_patrol_wake(self):
        self.queued()
        run = self.call_cli
        run('cancel', 'busy', 'withdrawn', current=COORD, mode='unloaded')
        self.assertIn('待首次投递', run('patrol'))
        run('patrol', '--apply', mode='stop-scan')
        self.assertFalse((self.repo.parent/'sent').exists())
        self.assertIn('sent', run('patrol', '--apply'))
        run('patrol', '--apply')
        self.assertEqual(len((self.repo.parent/'sent').read_text().splitlines()), 1)

    def test_patrol_checkpoint(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'docs')
        run('bind', 'a', 'one', self.worker)
        run('send', 'a')
        run('claim', 'a', cwd=self.worker)
        (self.worker / 'docs').write_text('a\n')
        self.git('-C', self.worker, 'add', 'docs')
        self.git('-C', self.worker, 'commit', '-qm', 'a')
        token = json.loads(run('review', 'a', 'checked'))['review_token']
        self.git('merge', '--ff-only', '--quiet', 'codex/a')
        run('checkpoint', 'a', token, 'integrated', 'test', '--recoverable')
        for mode in ('unloaded', 'busy', 'stop', 'queued', 'approval', 'other-turn', 'bad-request', 'idle'):
            run('patrol', '--apply', mode=mode)
        self.assertIn('可核实断点', run('patrol', mode='failed'))
        with (self.repo / '.git/45lb-delivery.lock').open('a') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertIn('整合安装中', run('patrol', '--apply', mode='failed'))
        sent = self.repo.parent/'sent'
        self.assertEqual(len(sent.read_text().splitlines()), 1)
        self.assertIn('sent', run('patrol', '--apply', mode='failed'))
        run('patrol', '--apply', mode='failed')
        self.assertEqual(len(sent.read_text().splitlines()), 2)
        status = json.loads(run('watch', 'a').splitlines()[0])
        token = status['rescue']['token']
        run('done', 'a', 'skip', '--exempt', 'docs', error='先认领')
        run('claim-recovery', 'a', token, current='other', error='仅限绑定')
        self.assertIn('integrated', run('claim-recovery', 'a', token))
        run('claim-recovery', 'a', token, error='已认领')
        run('done', 'a', 'ok', '--exempt', 'docs')

    def test_external_wake(self):
        self.queued()
        run = self.call_cli
        result = json.loads(run('cancel', 'busy', 'withdrawn', current=COORD))
        self.assertEqual(result['dispatch'][0]['turn_id'], 'turn1')
        sent = json.loads((self.repo.parent/'sent').read_text())
        self.assertEqual(sent['threadId'], 'one')
        self.assertIn('claim b', sent['input'][0]['text'])
        self.assertTrue(json.loads(run('send', 'b'))['skipped'])
        run('claim', 'b', cwd=self.worker)

    def test_native_fallback(self):
        run = self.call_cli
        run('plan', 'wrong', *self.plan, '--readonly')
        run('bind', 'wrong', 'one', self.worker)
        self.assertEqual(json.loads(run('send', 'wrong', mode='wrong'))['delivery'], 'mismatch')
        run('prompt', 'wrong', error='禁止重复')
        run('cancel', 'wrong', 'incorrect binding', current=COORD)
        for mode in ('unloaded', 'busy', 'queued'):
            run('plan', mode, *self.plan, '--readonly')
            run('bind', mode, 'one', self.worker)
            self.assertEqual(json.loads(run('send', mode, mode=mode))['delivery'], 'native')
            run('prompt', mode, error='核对桌面')
            if mode == 'unloaded':
                self.assertIn('claim ' + mode, self.observe(mode))
                run('claim', mode, cwd=self.worker)
            else:
                self.observe(mode, mode=mode, error='空闲')
            run('cancel', mode, 'withdrawn')
        self.assertFalse((self.repo.parent/'sent').exists())

    def test_brief(self):
        run = self.call_cli
        empty = run('brief')
        self.assertIn(str(self.repo.resolve()), empty)
        self.assertIn('.scratch/handoffs/orchestrator.md', empty)
        self.assertFalse((self.repo / '.git/45lb-dispatch.sqlite3').exists())
        run('plan', 'a', *self.plan, '--scope', 'lib')
        run('bind', 'a', 'one', self.worker)
        run('blocked', 'a', '原因\n' + 'x' * 150)
        run('plan', 'b', *self.plan[2:], '--after', 'a', '--readonly')
        summary = run('brief')
        self.assertIn('a | blocked | sample | one | ' + str(self.worker.resolve()) + ' | 原因 x', summary)
        self.assertIn('b | waiting', summary)
        self.assertIn('等待 a=blocked', summary)
        self.assertNotIn('x' * 100, summary)

    def test_watch(self):
        run = self.call_cli
        run('watch', 'a', error='未知任务')
        self.assertFalse((self.repo / '.git/45lb-dispatch.sqlite3').exists())
        run('plan', 'a', *self.plan, '--scope', 'lib')
        run('watch', 'a', error='已绑定')
        task = json.loads(run('bind', 'a', 'one', self.worker))
        prepared = run('prompt', 'a')
        task['delivery'] = 'prepared'
        before = run('list')
        prompt = run('watch', 'a')
        self.assertEqual(json.loads(prompt.splitlines()[0]), dict(task, branch='codex/a'))
        for message in (prompt, prepared):
            for phrase in ('当前执行会话', '不回传', 'deliver a', 'iOS 普通', 'iOS 体验', 'Android', 'blocked'):
                self.assertIn(phrase, message)
            for phrase in ('wait_threads', 'collaboration.', '验收代理', '心跳'):
                self.assertNotIn(phrase, message)
        self.assertEqual(prompt, run('watch', 'a'))
        self.assertEqual(before, run('list'))
        run('blocked', 'a', 'needs input')
        self.assertIn('needs input', run('watch', 'a'))
        run('cancel', 'a', 'withdrawn')
        run('watch', 'a', error='已绑定')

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
def fake(*args):
    line = ' '.join(map(str, args))
    with open('commands.log', 'a') as out:
        print(line, file=out)
    if failure and failure in line:
        raise RuntimeError('fixture failure')
    if line.startswith('zsh '):
        return b'iphone emulator-5554'
    if 'get_app_container' in line:
        return args[-2].encode()
    if 'build ios' in line:
        app = Path('build/ios/iphonesimulator/Runner.app')
        app.mkdir(parents=True, exist_ok=True)
        (app/'Info.plist').write_bytes(plistlib.dumps(dict(CFBundleIdentifier=sim.IOS)))
    elif 'dump badging' in line:
        return ("package: name='" + sim.ANDROID + "'").encode()
    elif line.startswith('ditto '):
        shutil.copytree(args[1], args[2])
    elif 'simctl install' in line:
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

    def test_owner_delivery(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'lib')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        (self.worker / 'lib').write_text('ok\n')
        self.git('-C', self.worker, 'add', 'lib')
        self.git('-C', self.worker, 'commit', '-qm', 'change')
        run('review', 'a', 'checked', current='other', error='仅限绑定')
        run('review', 'a', 'checked', current='one')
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

    def test_tools_exemption(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'tools')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        (self.worker / 'tools').mkdir()
        (self.worker / 'tools/check.py').write_text('pass\n')
        self.git('-C', self.worker, 'add', 'tools/check.py')
        self.git('-C', self.worker, 'commit', '-qm', 'tool')
        run('review', 'a', 'checked')
        result = run('deliver', 'a', sys.executable, SCRIPT, 'done', 'a', 'verified', '--exempt', 'tools')
        self.assertEqual(json.loads(result)['exempt'], 'tools')
        self.assertEqual(run('unread'), '')

    def test_checkpoint(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'lib')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        point = ['checkpoint', 'a', 'invalid', 'integrated', 'run tests']
        run(*point, error='仅验收中')
        (self.worker / 'lib').write_text('ok\n')
        self.git('-C', self.worker, 'add', 'lib')
        self.git('-C', self.worker, 'commit', '-qm', 'change')
        review = json.loads(run('review', 'a', 'checked'))
        point[2] = review['review_token']
        saved = json.loads(run(*point))
        self.assertEqual(saved['state'], 'review')
        self.assertEqual(run('unread'), '')
        self.assertIn('integrated | 下一步 | run tests', run('brief'))
        recovered = json.loads(run('watch', 'a').splitlines()[0])
        self.assertEqual(recovered['checkpoint'], saved['checkpoint'])
        self.assertEqual(recovered['review_token'], saved['review_token'])
        run(*point, error='令牌过期')
        point[2] = saved['review_token']
        run('resume', 'a', 'recheck')
        run(*point, error='仅验收中')
        again = json.loads(run('review', 'a', 'rechecked'))
        self.assertEqual(again['head'], review['head'])
        self.assertNotIn('checkpoint', again)
        self.assertNotIn('integrated', run('brief') + run('watch', 'a'))
        run(*point, error='令牌过期')
        point[2] = again['review_token']
        self.git('-C', self.worker, 'commit', '--allow-empty', '-qm', 'changed HEAD')
        run(*point, error='验收对象变化')
        self.assertEqual(run('unread'), '')

    def test_delivery(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'docs')
        planned = run('prompt', 'a')
        self.assertIn('等待', planned)
        self.assertNotIn('OpenGym', planned)
        queued = json.loads(run('plan', 'b', *self.plan, '--scope', 'Docs/a'))
        self.assertEqual(queued['behind'], ['a'])
        self.assertEqual(queued['state'], 'waiting')
        run('bind', 'a', 'one', self.repo, error='主目录')
        run('bind', 'a', 'one', self.worker)
        self.assertIn('OpenGym', self.claim('a'))
        run('done', 'a', 'skip', error='状态不符')
        run('blocked', 'a', 'dependency')
        run('resume', 'a', 'ready')
        (self.worker / 'docs').mkdir()
        (self.worker / 'docs/a').write_text('ok\n')
        self.git('-C', self.worker, 'add', 'docs/a')
        self.git('-C', self.worker, 'commit', '-qm', 'change')
        review = json.loads(run('review', 'a', 'checked'))
        self.assertIn(review['head'], run('watch', 'a'))
        self.git('merge', '--ff-only', '--quiet', 'codex/a')
        self.assertEqual((self.repo / 'docs/a').read_text(), 'ok\n')
        self.assertEqual(json.loads(run('done', 'a', 'verified', '--exempt', 'docs'))['ready'], ['b'])
        self.assertIn('就绪', run('brief'))
        run('activate', 'b', '--base', 'HEAD^', error='基线未包含')
        run('activate', 'b', '--base', 'HEAD')
        run('watch', 'a', error='已绑定')
        self.assertIn('"state": "done"', run('list'))

        self.assertIn('a | sample | one | ' + str(self.worker.resolve()) + ' | codex/a', run('brief'))

    def test_reuse(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'docs')
        run('bind', 'a', 'one', self.worker, current='one', error='当前会话')
        run('bind', 'a', 'one', self.worker, current=COORD)
        self.claim('a')
        follow = ['plan', 'b', '--reuse', 'a', *self.plan[2:], '--scope', 'docs']
        run(*follow, error='已完成')
        for key in ('a', 'b'):
            (self.worker / 'docs').write_text(key + '\n')
            self.git('-C', self.worker, 'add', 'docs')
            self.git('-C', self.worker, 'commit', '-qm', key)
            run('review', key, 'checked')
            previous = json.loads(run('done', key, 'verified', '--exempt', 'docs'))
            if key == 'a':
                run(*follow, current='one', error='当前会话')
                run('plan', 'busy', *self.plan, '--scope', 'Docs/file')
                self.assertEqual(json.loads(run(*follow))['state'], 'waiting')
                run('prompt', 'b', error='不可派发')
                activate = ['activate', 'b', '--base', previous['head']]
                run(*activate, error='依赖未完成')
                run('cancel', 'busy', 'withdrawn', current=COORD)
                (self.worker / 'docs').write_text('dirty')
                run(*activate, error='干净')
                run(*activate, current='one', error='当前会话')
                (self.worker / 'docs').write_text('a\n')
                result = json.loads(run(*activate, current=COORD))
                self.assertIn('使用分支 codex/a', self.claim('b'))
                run('plan', 'other', '--reuse', 'a', *self.plan[2:], '--scope', 'other',
                    error='已占用')
            else:
                run('plan', 'c', '--reuse', 'a', *self.plan[2:], '--scope', 'docs', error='基线')
                result = json.loads(run('plan', 'c', '--reuse', 'b', *self.plan[2:], '--scope', 'docs'))
            self.assertEqual(result['base'], previous['head'])
            self.assertEqual(result['branch'], 'codex/a')
            self.assertEqual(result['state'], 'running')
            self.assertEqual(result['thread'], 'one')
            self.assertEqual(result['directory'], str(self.worker.resolve()))

    def test_queued_reuse_follows_delivery_not_ack(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'docs')
        run('bind', 'a', 'one', self.worker)
        reuse = ['--reuse', 'a', *self.plan[2:], '--scope', 'docs']
        for key in ('a', 'b'):
            if key == 'b':
                run('plan', 'b', *reuse)
                self.assertEqual(json.loads(run('plan', 'c', *reuse))['state'], 'waiting')
            self.claim(key)
            (self.worker / 'docs').write_text(key + '\n')
            self.git('-C', self.worker, 'add', 'docs')
            self.git('-C', self.worker, 'commit', '-qm', key)
            run('review', key, 'checked')
            done = json.loads(run('done', key, 'verified', '--exempt', 'docs'))
            if key == 'a':
                first = done
        self.assertEqual(done['ready'], ['c'])
        run('ack', str(first['event_id']))
        self.assertIn('b | sample | one', run('brief'))
        self.assertEqual(run('unread'), '')
        run('activate', 'c', '--base', first['head'], error='基线未包含')
        activated = json.loads(run('activate', 'c', '--base', done['head']))
        self.assertEqual((activated['state'], activated['reuse'], activated['thread']), ('running', 'b', 'one'))
        run('plan', 'd', *reuse)
        run('cancel', 'c', 'withdrawn')
        self.git('-C', self.worker, 'commit', '--allow-empty', '-qm', 'unreviewed')
        run('activate', 'd', '--base', 'codex/a', error='续派基线不匹配')
        run('activate', 'd', '--base', done['head'], error='基线一致')

    def test_fifo(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'lib/a')
        run('plan', 'b', *self.plan, '--scope', 'Lib')
        run('plan', 'c', *self.plan, '--scope', 'lib/c')
        self.assertEqual(json.loads(run('plan', 'd', *self.plan, '--scope', 'library'))['state'], 'planned')
        self.assertEqual(json.loads(run('cancel', 'a', 'withdrawn', current=COORD))['ready'], ['b'])
        run('activate', 'c', '--base', 'HEAD', error='依赖未完成 b')
        run('prompt', 'b', error='不可派发')
        run('activate', 'b', '--base', 'HEAD')
        run('activate', 'c', '--base', 'HEAD', error='依赖未完成 b')
        run('cancel', 'b', 'withdrawn', current=COORD)
        run('activate', 'c', '--base', 'HEAD')
        self.assertIn('查已建会话', run('brief'))

    def test_unread(self):
        run = self.call_cli
        with sqlite3.connect(self.repo / '.git/45lb-dispatch.sqlite3') as db:
            db.execute('CREATE TABLE events (id TEXT, data TEXT, at TEXT DEFAULT CURRENT_TIMESTAMP)')
            db.execute('INSERT INTO events(id,data) VALUES (?,?)',
                       ('old', json.dumps(dict(id='old', state='done', scope=[], done='old'))))
        self.assertEqual(run('unread'), '')
        self.assertNotIn('未读完成', run('brief'))
        ids = []
        for key in ('a', 'b'):
            run('plan', key, *self.plan, '--readonly')
            run('bind', key, 'one', self.worker)
            self.claim(key)
            self.assertIn('核实指令送达', run('brief'))
            run('review', key, 'checked')
            self.assertIn('整合结果', run('brief'))
            delivered = json.loads(run('done', key, 'verified'))
            self.assertEqual(run('unread').count('event_id'), len(ids))
            # Simulate pre-owner deliveries so outstanding historical notifications survive.
            delivered.pop('acked')
            delivered.pop('ready')
            with sqlite3.connect(self.repo / '.git/45lb-dispatch.sqlite3') as db:
                db.execute('INSERT INTO events(id,data) VALUES (?,?)', (key, json.dumps(delivered)))
            ids.append(str(delivered['event_id']))
        self.assertEqual(len(run('unread').splitlines()), 2)
        run('ack', '1', error='未知完成事件')
        run('ack', ids[1])
        run('ack', ids[1])
        self.assertIn('未读完成 | ' + ids[0], run('brief'))
        self.assertEqual(json.loads(run('unread'))['id'], 'a')
        run('ack', ids[0])
        self.assertEqual(run('unread'), '')

    def test_scope(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'lib')
        run('bind', 'a', 'one', self.worker)
        run('plan', 'b', *self.plan, '--readonly')
        run('bind', 'b', 'two', self.worker, error='已占用')
        self.claim('a')
        (self.worker / 'outside').write_text('unexpected')
        run('review', 'a', 'checked', error='超出任务范围')

    def test_queue(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--scope', 'docs')
        run('plan', 'b', *self.plan[2:], '--after', 'a', '--scope', 'docs')
        run('prompt', 'b', error='不可派发')
        run('activate', 'b', '--base', 'HEAD', error='依赖未完成')
        run('plan', 'c', *self.plan, '--scope', 'other')
        run('bind', 'a', 'one', self.worker)
        self.claim('a')
        (self.worker / 'docs').write_text('ok\n')
        self.git('-C', self.worker, 'add', 'docs')
        self.git('-C', self.worker, 'commit', '-qm', 'change')
        run('review', 'a', 'checked')
        self.git('merge', '--ff-only', '--quiet', 'codex/a')
        run('done', 'a', 'verified', '--exempt', 'docs')
        self.assertIn('可选基线', run('board'))
        run('activate', 'b', '--base', 'HEAD^', error='基线未包含')
        run('activate', 'b', '--base', 'HEAD')
        self.assertIn('b | planned', run('board'))

    def test_cancelled_dependency(self):
        run = self.call_cli
        run('plan', 'a', *self.plan, '--readonly')
        run('plan', 'b', *self.plan[2:], '--after', 'a', '--readonly')
        run('cancel', 'a', 'withdrawn', current=COORD)
        self.assertIn('a=cancel', run('board'))
        run('activate', 'b', '--base', 'HEAD', error='依赖未完成')


if __name__ == '__main__':
    unittest.main()
