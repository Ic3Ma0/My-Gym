"""45 LB local dispatch ledger. Execution threads own review and delivery."""
import argparse
from contextlib import contextmanager, nullcontext, redirect_stdout
import fcntl
import json
import os
from pathlib import Path
import re
import sqlite3
import subprocess
import sys
import time
import uuid
from io import StringIO

sys.dont_write_bytecode = True
import simulator_delivery
import codex_desktop

# Initial snapshot of the confirmed project handoff. Subsequent changes live in SQLite.
INITIAL = '00000000-0000-4000-8000-000000000001'
RETIRED = '00000000-0000-4000-8000-000000000002'


def control_default():
    return dict(current=INITIAL, retired=[RETIRED], pending=None)


def control(db):
    if db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='coordinator'").fetchone():
        row = db.execute('SELECT data FROM coordinator WHERE id=1').fetchone()
        if row:
            return json.loads(row[0])
    return control_default()


def authority(ledger):
    if not ledger.exists():
        return control_default()
    with sqlite3.connect(ledger.as_uri() + '?mode=ro', uri=True) as db:
        return control(db)


def coordinator(state):
    require(os.environ.get('CODEX_THREAD_ID') == state['current'] and Path.cwd() == common.parent,
            '当前会话不是主目录总指挥')
    require(state['pending'] is None, '交接中，暂停派单，勿重复创建')


def notice(state):
    if os.environ.get('CODEX_THREAD_ID') != state['current']:
        return
    if state['pending']:
        return '交接中，勿重复创建 ' + state['pending']
    count = codex_desktop.compactions(state['current'], common.parent)
    if count is None:
        return '压缩次数未知，不猜测'
    return f'本聊天压缩 {count} 次' + ('，交接优先，最近安全节点运行 handoff reserve' if count >= 2 else '')


def handoff(db, args):
    state = control(db)
    actor = os.environ.get('CODEX_THREAD_ID')
    require(Path.cwd() == common.parent, '请在主目录交接')
    if args.step == 'accept':
        if actor == state['current'] and not state['pending']:
            return dict(state, create=False)
        require(actor == state['pending'] and actor and actor != 'creating', '非指定接班会话')
        codex_desktop.main_thread(actor, common.parent)
        state['retired'].append(state['current'])
        state.update(current=actor, pending=None)
    else:
        require(actor == state['current'], '当前会话不是总指挥')
        if args.step == 'reserve':
            if state['pending']:
                return dict(state, create=False)
            state['pending'] = 'creating'
        else:
            key = args.thread
            require(key and state['pending'] in ('creating', key), '先预留交接，禁止更换已指定的接班人')
            target(key)
            require(re.fullmatch('[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}', key), '接班 ID 无效')
            require(not any(t.get('thread') == key for t in latest_tasks(db).values()), '执行会话不能接班')
            codex_desktop.main_thread(key, common.parent)
            state['pending'] = key
    db.execute('CREATE TABLE IF NOT EXISTS coordinator (id INTEGER PRIMARY KEY, data TEXT)')
    db.execute('INSERT OR REPLACE INTO coordinator VALUES (1,?)', (json.dumps(state),))
    return dict(state, create=args.step == 'reserve')


def target(thread):
    require(thread and thread.casefold() not in protected, '不能绑定总指挥')


def git(*args, cwd='.'):
    return subprocess.check_output(['git', *args], cwd=cwd).decode().rstrip('\n')


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def overlaps(a, b):
    return any(x == y or x in y.parents or y in x.parents
               for x in (Path(s.casefold()) for s in a)
               for y in (Path(s.casefold()) for s in b))


def commit(revision):
    return git('rev-parse', '--verify', '--end-of-options', revision + '^{commit}')


def require_ancestor(ancestor, base, message):
    result = subprocess.run(['git', 'merge-base', '--is-ancestor', ancestor, base])
    require(result.returncode == 0, message)


def reserve(task, revision, active):
    for other in active:
        require(not overlaps(task['scope'], other['scope']), '写入范围冲突 ' + other['id'])
    task.update(state='planned', base=commit(revision))


def pending(task, tasks):
    missing = [key for key in task.get('after', []) if tasks[key]['state'] != 'done']
    missing.extend(key for key in task.get('behind', []) if tasks[key]['state'] not in ('done', 'cancel'))
    # Older waiting records lack queue metadata and can overlap active writers.
    return missing or [k for k, t in tasks.items() if t['state'] not in ('waiting', 'done', 'cancel')
                       and overlaps(task['scope'], t['scope'])]


def waiting_note(task, tasks):
    missing = pending(task, tasks)
    if any(tasks[k]['state'] == 'cancel' for k in missing):
        return '依赖取消，需重排 ' + ', '.join(k + '=' + tasks[k]['state'] for k in missing)
    if missing:
        return '等待 ' + ', '.join(k + '=' + tasks[k]['state'] for k in missing)
    return '就绪，可选基线并 activate' + ('，复核续派 ' + task['reuse'] if task.get('reuse') else '')


def branch(task):
    return task.get('branch', 'codex/' + task['id'])


def bind(task, thread, directory, active, continuation=False):
    thread = thread.strip()
    target(thread)
    require(continuation or thread != os.environ.get('CODEX_THREAD_ID'), '不能派给当前会话或空会话')
    root = Path(directory).resolve()
    require(root != common.parent, '不能占用主目录')
    for other in active:
        require(other.get('directory') != str(root) and other.get('thread') != thread,
                '工作树或会话已占用')
    require(root.is_dir(), '工作树不存在')
    task.update(thread=thread, directory=str(root), state='running',
                dispatch_id=str(uuid.uuid4()), delivery='pending')
    clean_start(task)


def clean_start(task):
    root = task['directory']
    require(not git('status', '--porcelain', '--untracked-files=all', cwd=root), '起点必须干净')
    require(git('rev-parse', 'HEAD', cwd=root) == task['base']
            and inspect(task) == (task['base'], []), '起点必须干净且与基线一致')


def inspect(task):
    root = task['directory']
    def run(*args):
        return git(*args, cwd=root)

    require(Path(run('rev-parse', '--show-toplevel')).resolve() == Path(root)
            and Path(root, run('rev-parse', '--git-common-dir')).resolve() == common,
            '工作树不属于此仓库')
    base = task['base']
    head = run('rev-parse', 'HEAD')
    if task['scope']:
        require(run('branch', '--show-current') == branch(task), '分支不匹配')
        run('merge-base', '--is-ancestor', base, head)
    else:
        require(head == base, '只读基线发生变化')
    paths = set(run('diff', '--no-renames', '--name-only', '-z', base, '--').split('\0'))
    paths.update(run('ls-files', '-z', '--others', '--exclude-standard').split('\0'))
    paths.discard('')
    for path in sorted(paths):
        require(any(Path(s) in Path(path).parents or s == path for s in task['scope']),
                '超出任务范围 ' + path)
    require(not run('ls-files', '-u'), '存在未解决冲突')
    run('diff', '--check', base, '--')
    return head, sorted(paths)


def latest_tasks(db):
    rows = db.execute('''SELECT rowid,data FROM events WHERE rowid IN
                         (SELECT max(rowid) FROM events GROUP BY id)''')
    latest = [(rowid, json.loads(data)) for rowid, data in rows]
    # Keep the original delivery order even after a later acknowledgement.
    latest.sort(key=lambda pair: pair[1].get('event_id', pair[0]))
    return {item['id']: item for _, item in latest}


def snapshot(ledger):
    if not ledger.exists():
        return {}
    with sqlite3.connect(ledger.as_uri() + '?mode=ro', uri=True) as db:
        return latest_tasks(db)


def unread(tasks):
    for item in tasks.values():
        if item.get('event_id') and not item.get('acked'):
            yield item


def review_token(task):
    # Existing reviews predate checkpoint revisions. Their first write upgrades them.
    return task['head'] + '@' + str(task.get('review_revision', task['id'] + '-legacy'))


def brief(ledger):
    def short(value):
        line = ' '.join(value.split())
        return line if len(line) <= 96 else line[:95] + '…'

    print(Path.cwd(), git('branch', '--show-current') or 'detached', git('rev-parse', 'HEAD'), sep=' | ')
    state = authority(ledger)
    print('主目录交接 .scratch/handoffs/orchestrator.md', state['current'])
    note = notice(state)
    if note:
        print(note)
    tasks = snapshot(ledger)
    for item in unread(tasks):
        print('未读完成', item['event_id'], item['id'], short(item['done']), sep=' | ')
    print('派单前核对相关任务、原会话与工作树，勿重复派发')
    recent = {}
    for key, item in reversed(tasks.items()):
        state = item['state']
        if state == 'done' and item['scope'] and len(recent) < 3:
            recent.setdefault(item['thread'], item)
        if state in ('done', 'cancel'):
            continue
        if state == 'waiting':
            note = item.get('hold') or waiting_note(item, tasks)
            if item.get('standby'):
                note += ' 已预留，核实原会话，勿补发'
        elif state == 'blocked':
            note = item['blocked'][:72] + '，解阻后 resume'
        else:
            note = {'planned': '查已建会话再 bind', 'running': '核实指令送达 ' + item.get('delivery', '旧记录') + ' ' + item.get('reason', ''),
                    'review': '核对 ' + item.get('head', '')[:12] + ' 和整合结果，done 或返工'}[state]
        print(key, state, short(item['goal']), item.get('thread', '-'), item.get('directory', '-'),
              short(note), sep=' | ')
        if state == 'review' and 'checkpoint' in item:
            point = item['checkpoint']
            print('  已验', short(point['verified']), '下一步', short(point['next']), sep=' | ')
    print('近期验收（续派前核对）')
    for thread, item in recent.items():
        print(item['id'], short(item['goal']), thread, item['directory'], branch(item), item['head'][:12], sep=' | ')


def watch(ledger, key):
    require(ledger.exists(), '未知任务')
    with sqlite3.connect(ledger.as_uri() + '?mode=ro', uri=True) as db:
        row = db.execute('SELECT data FROM events WHERE id=? ORDER BY rowid DESC LIMIT 1', (key,)).fetchone()
    require(row, '未知任务')
    task = json.loads(row[0])
    state = task['state']
    require(state in ('running', 'blocked', 'review') and task.get('thread') and task.get('directory'),
            '仅可交接已绑定的在办任务')
    fields = ['id', 'state', 'thread', 'directory', 'base', 'scope', 'goal', 'accept']
    if state == 'blocked':
        fields.append('blocked')
    info = {field: task[field] for field in fields}
    if state == 'review':
        info.update(head=task['head'], review_token=review_token(task))
        if 'rescue' in task:
            info['rescue'] = task['rescue']
        if 'simulators' in task:
            info['simulators'] = task['simulators']
        if 'checkpoint' in task:
            info['checkpoint'] = task['checkpoint']
    if task['scope']:
        info['branch'] = branch(task)
    for field in ('dispatch_id', 'delivery', 'turn_id', 'reason'):
        if field in task:
            info[field] = task[field]
    print(json.dumps(info, ensure_ascii=False))
    delivery_prompt(task)
    print("恢复时查本轮提交、进程、整合差异与测试证据，避免重复写入。断点用 checkpoint <id> <review_token> '已验' '下一步'。")


def delivery_prompt(task):
    print(f"你负责本任务验收，只在当前执行会话交付结果或阻塞，不回传主聊天、不递归派发。"
          f"在主目录 {common.parent} 按 docs/agents/dispatch.md 用 python3 tools/dispatch.py 仅操作本 ID。")
    if task['scope']:
        print(f"独立工作树内仅改 scope，使用分支 {branch(task)}，测试并本地提交后 review。"
              f"用 deliver {task['id']} bash -eu 持锁，在最新主目录仅整合本次增量、复测并自行 done。"
              "应用改动从整合后的主目录构建，保留标识和数据，原位安装、启动并逐一实看 iOS 普通、iOS 体验、Android 模拟器截图。"
              "运行 simulator <id> 生成回执，实看后 done <id> '验收摘要' --simulators <run> --viewed。"
              "仅文档、工具或设计预览可用 --exempt。任一端未更新或未核验须 blocked，明确缺哪端，禁止报完成。")
    else:
        print("项目文件全程只读，无需整合或安装。仅登记自己的 review 和 done，受阻用 blocked。")
    print("不符即停报。禁止覆盖已有改动、删除原件、发布或推送。")


def prompt(task):
    state = task['state']
    print(json.dumps(task, ensure_ascii=False))
    print('先读 CLAUDE.md，核实独立工作树、基线和干净状态。')
    if state == 'planned':
        print('仅回报路径、分支、提交和状态，等待总指挥绑定后再执行。禁止改动或派发。')
    else:
        print('若涉及产品功能或界面，按用户操作场景对照 OpenGym（用户指定版本或截图优先，'
              'https://opengym.ch 和 https://github.com/DuarteSantos8/openGym ），'
              '借鉴适用的功能、流程、信息层级和反馈细节，使用黑灰哑光背景、白字和石墨灰实色主按钮，'
              '金色仅作少量点缀，避免装饰渐变、发光和装饰动效，保持快捷记录，按场景验证。'
              '区分核验与推测，不照搬或扩项，无需联网，缺参考仍继续。')
        print(f"开工前在绑定工作树执行 python3 '{common.parent}/tools/dispatch.py' claim {task['id']}。"
              "已认领、身份或目录不符即停，勿重复执行。done 返回 continue 时按其中总指挥预派的任务继续认领。")
        delivery_prompt(task)


def require_owner(task):
    current = os.environ.get('CODEX_THREAD_ID')
    require(Path.cwd() == common.parent, '请在主目录执行')
    target(task.get('thread'))
    require(current and current == task.get('thread'), '仅限绑定的执行会话')


@contextmanager
def delivery_lock(key, nested=True):
    path = common / '45lb-delivery.lock'
    if nested and os.environ.get('GYM_DELIVERY_TASK') == key:
        fd = int(os.environ['GYM_DELIVERY_FD'])
        require(os.path.samestat(os.fstat(fd), path.stat()), '交付锁不匹配')
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        yield fd
        return
    with path.open('a') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit('整合安装中，请等待锁释放后重新核对主目录')
        yield lock.fileno()


def reviewed(ledger, key):
    task = snapshot(ledger).get(key)
    require(task and task['state'] == 'review' and task['scope'], '仅验收中的写任务可整合')
    require_owner(task)
    require(not task.get('rescue') or task['rescue']['state'] == 'claimed', '须先认领断点恢复')
    require(inspect(task) == (task['head'], task['paths'])
            and not git('status', '--porcelain', cwd=task['directory']), '验收对象变化')
    return task


def deliver(ledger, key, command, resume):
    require(command, '请提供整合命令')
    with delivery_lock(key, nested=False) as fd:
        task = reviewed(ledger, key)
        stage = integration(task)
        require(resume or stage != 'integrated', '已整合，核实后用 deliver --resume 跳过重复整合')
        env = dict(os.environ, GYM_DELIVERY_TASK=key, GYM_DELIVERY_FD=str(fd), GYM_INTEGRATION=stage)
        raise SystemExit(subprocess.run(command, pass_fds=(fd,), env=env).returncode)


def simulator(ledger, key):
    with delivery_lock(key):
        task = reviewed(ledger, key)
        receipt = simulator_delivery.run(task, common)
        with sqlite3.connect(ledger) as db:
            db.execute('BEGIN IMMEDIATE')
            require(reviewed(ledger, key) == task, '任务已变化，未登记回执')
            task['simulators'] = receipt
            db.execute('INSERT INTO events(id,data) VALUES (?,?)', (key, json.dumps(task)))
        print(json.dumps(receipt, ensure_ascii=False))


def activate(task, tasks, active, revision, continuation=False):
    missing = pending(task, tasks)
    require(not missing, '依赖未完成 ' + ', '.join(missing))
    original = task.get('base')
    reserve(task, revision, active)
    if original:
        require_ancestor(original, task['base'], '基线未包含原计划提交')
    for dep in task.get('after', []) + task.get('behind', []):
        if tasks[dep]['state'] == 'done' and tasks[dep]['scope']:
            require_ancestor(tasks[dep]['head'], task['base'], '基线未包含依赖提交 ' + dep)
    if task.get('reuse'):
        previous = tasks[task['reuse']]
        latest = next(t for t in reversed(tasks.values()) if t['state'] == 'done' and t['scope']
                      and t['thread'] == previous['thread'] and t['directory'] == previous['directory']
                      and branch(t) == branch(previous))
        require(task['base'] == latest['head'], '续派基线不匹配')
        task['reuse'] = latest['id']
        bind(task, latest['thread'], latest['directory'], active, continuation)


def save(db, task):
    db.execute('INSERT INTO events(id,data) VALUES (?,?)', (task['id'], json.dumps(task)))


def message(task):
    output = StringIO()
    with redirect_stdout(output):
        prompt(task)
    return output.getvalue()


def release(db, finished):
    # Only a previously authorized follow-up may run without a new coordinator decision.
    tasks = latest_tasks(db)
    result = dict(finished, ready=[])
    for key, queued in tasks.items():
        if queued['state'] != 'waiting' or pending(queued, tasks):
            continue
        if not queued.get('follow') or finished['id'] not in queued['after'] + queued.get('behind', []):
            result['ready'].append(key)
            continue
        candidate = queued.copy()
        previous = tasks[queued['reuse']]
        owner = previous['thread']
        same = owner == os.environ.get('CODEX_THREAD_ID')
        try:
            active = [t for t in tasks.values() if t['state'] not in ('waiting', 'done', 'cancel')]
            latest = next(t for t in reversed(tasks.values()) if t['state'] == 'done' and t['scope']
                          and t['thread'] == owner and t['directory'] == previous['directory']
                          and branch(t) == branch(previous))
            activate(candidate, tasks, active, latest['head'], continuation=same)
        except (SystemExit, OSError, subprocess.CalledProcessError, StopIteration) as exc:
            queued['hold'] = '待核查 ' + str(exc)[:140]
            save(db, queued)
            result['ready'].append(key)
            continue
        if same or candidate.get('standby'):
            candidate['delivery'] = 'continue'
            if same:
                result['continue'] = message(candidate)
            else:
                result.setdefault('standby', []).append(key)
        else:
            candidate['released_by'] = finished['id']
            result.setdefault('wake', []).append(key)
        save(db, candidate)
        tasks[key] = candidate
    return result


def transition(ledger, task, expected, state, **details):
    with sqlite3.connect(ledger) as db:
        db.execute('BEGIN IMMEDIATE')
        current = latest_tasks(db)[task['id']]
        # A fast recipient can claim before turn/start returns the turn ID.
        if (state == 'sent' and current.get('delivery') == 'claimed'
                and current.get('dispatch_id') == task['dispatch_id'] and current['state'] == 'running'):
            current.update(**details)
            save(db, current)
            return True
        if (current['state'] != 'running' or current.get('delivery') != expected
                or current.get('dispatch_id') != task['dispatch_id']):
            return False
        if state == 'sending':
            if os.environ.get('CODEX_THREAD_ID') in protected:
                coordinator(control(db))
            clean_start(current)
        current.update(delivery=state, **details)
        save(db, current)
        return True


def send(ledger, key, expected=None, stop=None):
    task = snapshot(ledger).get(key)
    require(task and task['state'] == 'running', '仅可投递已绑定的在办任务')
    target(task['thread'])
    before = task.get('delivery')
    if (expected is not None and task != expected) or (before != 'pending' and not (expected and before == 'native')):
        return dict(id=key, delivery=task.get('delivery', 'legacy'), skipped=True)
    submitted = False
    idle_turn = None
    try:
        with codex_desktop.checked(task) as (call, status):
            if expected and before == 'native' and task.get('idle_turn') != status['turn_id']:
                return dict(id=key, delivery='native', skipped=True)
            if not status['idle']:
                if status['native_safe']:
                    idle_turn = status.get('turn_id')
                raise ValueError('未确认桌面空闲 ' + status['status'])
            if stop and stop.is_set():
                return dict(id=key, delivery='stopped')
            if not transition(ledger, task, before, 'sending'):
                return dict(id=key, skipped=True)
            submitted = True
            turn = codex_desktop.start(call, task, message(task))
            transition(ledger, task, 'sending', 'sent', turn_id=turn)
            return dict(id=key, delivery='sent', turn_id=turn)
    except (Exception, SystemExit) as exc:
        state = 'uncertain' if submitted else 'native'
        if not submitted and isinstance(exc, codex_desktop.Mismatch):
            state = 'mismatch'
        reason = str(exc)[:160] or type(exc).__name__
        changed = transition(ledger, task, 'sending' if submitted else before, state, reason=reason, idle_turn=idle_turn)
        return dict(id=key, delivery=state, reason=reason) if changed else dict(id=key, skipped=True)


def integration(task):
    if not task['scope']:
        return 'readonly'
    patch = subprocess.check_output(['git', 'diff', '--binary', task['base'], task['head']])
    for options, status in [(['--reverse'], 'integrated'), ([], 'pending')]:
        if not subprocess.run(['git', 'apply', '--check', *options, '-'], input=patch,
                              stderr=subprocess.DEVNULL).returncode:
            return status
    return 'inspect'


def recover(ledger, key, probe):
    task = snapshot(ledger).get(key)
    require(task and task.get('thread'), '任务尚未绑定')
    if os.environ.get('CODEX_THREAD_ID') != authority(ledger)['current']:
        require_owner(task)
    target(task['thread'])
    info = {k: task[k] for k in ('id', 'state', 'delivery', 'turn_id', 'checkpoint', 'reason') if k in task}
    try:
        with codex_desktop.checked(task) as (_, status):
            info['desktop'] = status
    except Exception as exc:
        info['unavailable'] = str(exc)[:160]
    if not probe:
        try:
            with delivery_lock(key, nested=False):
                info['lock'] = 'free'
        except SystemExit:
            info['lock'] = 'busy'
        if task['state'] == 'review':
            info['integration'] = integration(task)
            info['review_token'] = review_token(task)
        info['next'] = {'mismatch': '目录或会话不匹配，停止派单', 'pending': '总指挥核对后 send', 'native': '核实原生状态后 desktop --prepare',
                        'continue': '原会话核对后 claim', 'claimed': '原会话核对进程、已验步骤再接续'}.get(
                            task.get('delivery'), '核对原线程本轮记录，禁止自动重发')
        if task['state'] != 'running':
            info['next'] = {'review': '先核对进程及整合结果，禁止重复整合',
                            'blocked': '解除阻塞后 resume'}.get(task['state'], '已结束')
    print(json.dumps(info, ensure_ascii=False))


def desktop(ledger, key, prepare):
    """Correlate a fresh, minimal list_threads observation without persisting chat content."""
    tasks = snapshot(ledger)
    item = tasks.get(key)
    require(item and item['state'] in ('waiting', 'running', 'review'), '仅限在办任务')
    waiting = item['state'] == 'waiting'
    owner = tasks.get(item.get('reuse')) if waiting else item
    require(owner and owner.get('thread'), '没有已绑定的目标')
    target(owner['thread'])
    if os.environ.get('CODEX_THREAD_ID') != owner['thread'] or prepare:
        coordinator(authority(ledger))
    try:
        row = json.load(sys.stdin)
        require(row['kind'] == 'codex' and row['hostId'] == 'local' and row['id'] == owner['thread']
                and Path(row['cwd']).resolve(strict=True) == Path(owner['directory'])
                and 0 <= time.time() - row['observed_at'] <= 30, '桌面观察过期或身份、目录不匹配')
    except (KeyError, ValueError, TypeError, OSError):
        raise SystemExit('缺少完整的桌面观察')
    with codex_desktop.checked(owner) as (_, status):
        idle = (row.get('status') == 'idle' and row.get('activeFlags') == []
                and status['native_safe'] and time.time() - row['observed_at'] <= 30)
    if not prepare:
        print(json.dumps(dict(desktop=row.get('status'), server=status['status'],
                              last_turn=status['last_turn'], eligible=idle)))
        return
    require(idle, '未确认桌面空闲，禁止投递')
    with sqlite3.connect(ledger) as db:
        db.execute('BEGIN IMMEDIATE')
        coordinator(control(db))
        fresh = latest_tasks(db)
        require(fresh[key] == item and fresh[owner['id']] == owner, '任务已变化')
        if waiting:
            require(item.get('follow') and owner['state'] == 'done' and not item.get('standby')
                    and pending(item, fresh) and all(fresh[k]['state'] != 'cancel' for k in item['after']),
                    '不能重复预留或前置已取消')
            occupied = [t for t in fresh.values() if t['state'] not in ('done', 'cancel')
                        and (t.get('thread') == owner['thread'] or t.get('directory') == owner['directory']
                             or t.get('standby') and fresh[t['reuse']]['thread'] == owner['thread'])]
            require(not occupied, '目标会话或目录已占用')
            clean_start(dict(owner, base=owner['head']))
            item['standby'] = 'offered'
            save(db, item)
            print(f"仅在 {owner['directory']} 运行 python3 '{common.parent}/tools/dispatch.py' wait-ready {key}。"
                  "限时等待预派任务。只有返回启动词才可按词认领，超时、中断、失败即停，不重发。")
        else:
            require(item['state'] == 'running' and item.get('delivery') in ('pending', 'native'),
                    '禁止重复投递')
            clean_start(item)
            item['delivery'] = 'prepared'
            save(db, item)
            prompt(item)


def wait_ready(ledger, key, seconds):
    require(1 <= seconds <= 900, '等待上限为 900 秒')
    with sqlite3.connect(ledger) as db:
        db.execute('BEGIN IMMEDIATE')
        tasks = latest_tasks(db)
        task = tasks.get(key)
        require(task and task.get('standby') == 'offered', '没有预留或已开始等待')
        owner = tasks[task['reuse']]
        target(owner['thread'])
        require(os.environ.get('CODEX_THREAD_ID') == owner['thread']
                and Path.cwd() == Path(owner['directory']), '非绑定会话或工作树')
        require(task['state'] == 'waiting' or task.get('delivery') == 'continue', '任务已变化')
        task['standby'] = 'waiting'
        save(db, task)
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        task = snapshot(ledger)[key]
        if task['state'] == 'running' and task.get('delivery') == 'continue':
            require(task['thread'] == owner['thread'] and task['directory'] == owner['directory'], '目标已变')
            clean_start(task)
            prompt(task)
            return
        require(task['state'] == 'waiting' and not task.get('hold'), '任务已取消或需人工核对')
        time.sleep(min(1, max(0, deadline - time.monotonic())))
    raise SystemExit('限时等待结束，未认领，保留待办且不自动补发')


def rescue(ledger, task, call, status, stop):
    """Reserve one continuation before sending. Never retry an ambiguous submission."""
    key = task['id']
    token = str(uuid.uuid4())
    with delivery_lock(key, nested=False):
        with sqlite3.connect(ledger) as db:
            db.execute('BEGIN IMMEDIATE')
            coordinator(control(db))
            require(latest_tasks(db)[key] == task and integration(task) == 'integrated',
                    '断点已变或整合未确认')
            require(inspect(task) == (task['head'], task['paths'])
                    and not git('status', '--porcelain', cwd=task['directory']), '验收对象变化')
            if stop.is_set():
                return 'stopped'
            task['rescue'] = dict(token=token, failed=status['turn_id'], state='sending')
            save(db, task)
        text = (f"仅恢复 {key} 已整合的验收断点。先在主目录 {common.parent} 运行 "
                f"python3 tools/dispatch.py claim-recovery {key} {token}，失败即停。"
                "核实原进程、已验步骤及证据，只补缺失验证，不重复整合。使用 deliver --resume 持锁，"
                "遵守模拟器门禁，只在本会话交付。")
        try:
            turn = codex_desktop.start(call, dict(task, dispatch_id=token), text)
            result = dict(state='sent', turn_id=turn)
        except Exception:
            result = dict(state='uncertain')
        with sqlite3.connect(ledger) as db:
            db.execute('BEGIN IMMEDIATE')
            current = latest_tasks(db)[key]
            if current == task:
                current['rescue'].update(result)
                save(db, current)
        return result['state']


def patrol_task(ledger, task, apply, stop):
    if task['state'] not in ('review', 'running'):
        return task['state']
    target(task['thread'])
    if task.get('rescue'):
        return '恢复已登记 ' + task['rescue']['state']
    if task.get('delivery') in ('sending', 'uncertain', 'prepared', 'continue'):
        return '原会话待核对，不重发'
    with codex_desktop.checked(task) as (call, status):
        if task['state'] == 'running':
            if (task.get('released_by') and task.get('follow') and status['idle']
                    and (task.get('delivery') == 'pending' or
                         task.get('delivery') == 'native' and status['turn_id']
                         and task.get('idle_turn') == status['turn_id'])):
                if not apply:
                    return '待首次投递'
                return send(ledger, task['id'], expected=task, stop=stop)['delivery']
            return status['status'] + '/' + str(status['last_turn']) + '，不重发'
        point = task.get('checkpoint', {})
        completed = status.get('completed')
        if not (point.get('recoverable') and status['recoverable'] and task.get('turn_id')
                and status['turn_id'] == task['turn_id'] and completed
                and point['at'] <= completed and 60 <= time.time() - completed <= 3600):
            return status['status'] + '/' + str(status['last_turn']) + '，保留断点'
        if not apply:
            return '可核实断点'
        return rescue(ledger, task, call, status, stop)


def patrol(ledger, args):
    import signal
    from threading import Event
    require(1 <= args.ticks <= 288 and 1 <= args.interval <= 3600, '巡检次数或间隔超出范围')
    require(not args.apply or args.ticks == 1 or args.interval >= 30, '自动巡检间隔至少 30 秒')
    stop = Event()
    for sig in (signal.SIGTERM, signal.SIGINT):
        signal.signal(sig, lambda *_: stop.set())
    delays = {}
    with (common / '45lb-patrol.lock').open('a') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit('已有巡检运行')
        for index in range(args.ticks):
            if stop.is_set():
                break
            coordinator(authority(ledger))
            tasks = snapshot(ledger)
            report = {}
            for key, task in tasks.items():
                if stop.is_set():
                    break
                if task['state'] in ('done', 'cancel'):
                    continue
                failures, retry = delays.get(key, (0, 0))
                if index < retry:
                    report[key] = '退避'
                    continue
                try:
                    report[key] = patrol_task(ledger, task, args.apply, stop)
                    delays.pop(key, None)
                except (SystemExit, Exception) as exc:
                    report[key] = '待核实 ' + str(exc)[:120]
                    delays[key] = (failures + 1, index + min(2 ** (failures + 1), 16))
            print(json.dumps(dict(tick=index + 1, tasks=report), ensure_ascii=False), flush=True)
            if not report or index + 1 == args.ticks or stop.wait(args.interval):
                break


def main():
    global protected
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='action', required=True)
    swap = commands.add_parser('handoff')
    swap.add_argument('step', choices=('reserve', 'offer', 'accept'))
    swap.add_argument('thread', nargs='?')
    commands.add_parser('list')
    commands.add_parser('board')
    commands.add_parser('brief')
    commands.add_parser('unread')
    commands.add_parser('ack').add_argument('event_id', type=int)
    for name in ('simulator', 'send', 'probe', 'recover'):
        commands.add_parser(name).add_argument('id')
    timer = commands.add_parser('patrol')
    timer.add_argument('--ticks', type=int, default=1)
    timer.add_argument('--interval', type=int, default=300)
    timer.add_argument('--apply', action='store_true')
    rescue_claim = commands.add_parser('claim-recovery')
    rescue_claim.add_argument('id')
    rescue_claim.add_argument('token')
    native = commands.add_parser('desktop')
    native.add_argument('id')
    native.add_argument('--prepare', action='store_true')
    wait = commands.add_parser('wait-ready')
    wait.add_argument('id')
    wait.add_argument('--seconds', type=int, default=600)
    delivery = commands.add_parser('deliver')
    delivery.add_argument('--resume', action='store_true')
    delivery.add_argument('id')
    delivery.add_argument('command', nargs=argparse.REMAINDER)
    for name in ['plan', 'activate', 'prompt', 'watch', 'claim', 'bind', 'review', 'checkpoint', 'blocked', 'resume', 'done', 'cancel']:
        cmd = commands.add_parser(name)
        cmd.add_argument('id')
        if name == 'plan':
            start = cmd.add_mutually_exclusive_group(required=True)
            start.add_argument('--base')
            start.add_argument('--reuse', metavar='DONE_ID')
            start.add_argument('--follow', metavar='OWNER_TASK')
            start.add_argument('--after', nargs='+')
            for key in ['goal', 'accept']:
                cmd.add_argument('--' + key, required=True)
            mode = cmd.add_mutually_exclusive_group(required=True)
            mode.add_argument('--scope', nargs='+')
            mode.add_argument('--readonly', action='store_true')
        if name == 'activate':
            cmd.add_argument('--base', required=True)
        if name == 'bind':
            cmd.add_argument('thread')
            cmd.add_argument('directory', type=Path)
        if name == 'done':
            proof = cmd.add_mutually_exclusive_group()
            proof.add_argument('--simulators', metavar='RUN')
            cmd.add_argument('--viewed', action='store_true')
            proof.add_argument('--exempt', choices=['docs', 'tools', 'design'])
        if name == 'checkpoint':
            cmd.add_argument('token')
            cmd.add_argument('verified')
            cmd.add_argument('next_step')
            cmd.add_argument('--recoverable', action='store_true')
        if name in ('review', 'done', 'blocked', 'resume', 'cancel'):
            cmd.add_argument('evidence')
    args = parser.parse_args()
    action = args.action
    ledger = common / '45lb-dispatch.sqlite3'
    role = authority(ledger)
    protected = {role['current'], *role['retired']}
    managing = action in ('plan', 'activate', 'bind', 'prompt', 'send', 'ack')
    if managing:
        coordinator(role)
        if action in ('plan', 'send', 'activate', 'bind'):
            print(notice(role), file=sys.stderr)
    if action == 'patrol':
        return patrol(ledger, args)
    if action == 'desktop':
        return desktop(ledger, args.id, args.prepare)
    if action == 'wait-ready':
        return wait_ready(ledger, args.id, args.seconds)
    if action == 'send':
        print(json.dumps(send(ledger, args.id), ensure_ascii=False))
        return
    if action in ('probe', 'recover'):
        return recover(ledger, args.id, action == 'probe')
    if action == 'simulator':
        return simulator(ledger, args.id)
    if action == 'deliver':
        return deliver(ledger, args.id, args.command, args.resume)
    if action == 'brief':
        return brief(ledger)
    if action == 'unread':
        for item in unread(snapshot(ledger)):
            print(json.dumps({k: item[k] for k in ('event_id', 'id', 'head', 'done')}, ensure_ascii=False))
        return
    if action == 'watch':
        return watch(ledger, args.id)
    lock = delivery_lock(args.id) if action == 'done' and args.simulators else nullcontext()
    with lock, sqlite3.connect(ledger) as db:
        db.execute('CREATE TABLE IF NOT EXISTS events (id TEXT, data TEXT, at TEXT DEFAULT CURRENT_TIMESTAMP)')
        db.execute('BEGIN IMMEDIATE')
        if managing:
            coordinator(control(db))
        if action == 'handoff':
            print(json.dumps(handoff(db, args)))
            return
        tasks = latest_tasks(db)
        if action == 'ack':
            task = next((t for t in tasks.values() if t.get('event_id') == args.event_id), None)
            require(task and task['state'] == 'done', '未知完成事件')
            if not task.get('acked'):
                task['acked'] = True
                db.execute('INSERT INTO events(id,data) VALUES (?,?)', (task['id'], json.dumps(task)))
            print('已确认', args.event_id, task['id'])
            return
        if action == 'board':
            for item in tasks.values():
                state = item['state']
                if state in ('done', 'cancel'):
                    continue
                note = item.get('thread', '')
                if state == 'waiting':
                    note = waiting_note(item, tasks)
                if state == 'blocked':
                    note += ' ' + item['blocked']
                print(item['id'], state, item['goal'], note, sep=' | ')
            return
        if action == 'list':
            print(git('-c', 'core.quotePath=false', 'worktree', 'list'))
            for item in tasks.values():
                print(json.dumps(item, ensure_ascii=False))
            return
        key = args.id
        task = tasks.get(key)
        active = [t for t in tasks.values() if t['state'] not in ('done', 'cancel', 'waiting')]
        if action in ('plan', 'bind', 'activate'):
            for queued in tasks.values():
                if queued.get('standby') and queued['state'] == 'waiting' and queued['id'] != key:
                    owner = tasks[queued['reuse']]
                    active.append(dict(id=queued['id'], scope=[], thread=owner['thread'], directory=owner['directory']))
        if action == 'plan':
            require(not task and re.fullmatch('[a-z0-9][a-z0-9-]*', key), '任务名重复或无效')
            scope = args.scope or []
            for s in scope:
                require(s and s != '.' and not Path(s).is_absolute() and '..' not in Path(s).parts
                        and str(Path(s)) == s, '范围须为仓库相对路径')
            task = dict(id=key, state='waiting', goal=args.goal, accept=args.accept, scope=scope)
            if args.after:
                for dep in args.after:
                    require(dep in tasks and tasks[dep]['state'] != 'cancel', '依赖不存在或已取消 ' + dep)
                task['after'] = args.after
            elif args.follow is not None:
                previous = tasks.get(args.follow)
                require(previous and previous['state'] in ('running', 'review', 'blocked', 'done')
                        and previous['scope'] and scope, '需指定已绑定的写任务')
                target(previous['thread'])
                task.update(reuse=args.follow, branch=branch(previous), follow=True, after=[args.follow])
            elif args.reuse is not None:
                previous = tasks.get(args.reuse)
                require(previous and previous['state'] == 'done' and previous['scope'] and scope,
                        '仅能从已完成的写任务续派写任务')
                target(previous['thread'])
                require(previous['thread'] != os.environ.get('CODEX_THREAD_ID'), '不能派给当前会话')
                task.update(reuse=args.reuse, branch=branch(previous))
            behind = [k for k, t in tasks.items() if t['state'] not in ('done', 'cancel')
                      and k not in task.get('after', [])
                      and (overlaps(scope, t['scope']) or (args.follow and
                           (t.get('thread') or tasks.get(t.get('reuse'), {}).get('thread')) == previous['thread']))]
            if behind:
                task['behind'] = behind
            if args.follow and not pending(task, tasks):
                activate(task, tasks, active, previous['head'])
            elif not args.after and not args.follow:
                revision = previous['head'] if args.reuse else args.base
                if behind:
                    task['base'] = commit(revision)
                else:
                    reserve(task, revision, active)
                if args.reuse and not behind:
                    bind(task, previous['thread'], previous['directory'], active)
        else:
            require(task, '未知任务')
            state = task['state']
            if action == 'prompt':
                require(state in ('planned', 'running'), '当前状态不可派发')
                if state == 'running':
                    require(task.get('delivery') != 'native', '需先核对桌面状态并用 desktop --prepare')
                    require(task.get('delivery') == 'pending', '已派发或状态不明，禁止重复投递')
                    clean_start(task)
                    task['delivery'] = 'prepared'
                    save(db, task)
                prompt(task)
                return
            if action == 'activate':
                require(state == 'waiting', '仅能激活等待中的任务')
                activate(task, tasks, active, args.base)
            elif action == 'claim-recovery':
                require_owner(task)
                record = task.get('rescue', {})
                require(state == 'review' and record.get('token') == args.token
                        and record.get('state') in ('sending', 'sent', 'uncertain'), '断点失效或已认领')
                require(integration(task) == 'integrated' and inspect(task) == (task['head'], task['paths'])
                        and not git('status', '--porcelain', cwd=task['directory']), '验收对象变化')
                record['state'] = 'claimed'
            elif action == 'claim':
                target(task.get('thread'))
                require(task.get('thread') == os.environ.get('CODEX_THREAD_ID')
                        and Path.cwd() == Path(task['directory']), '非绑定会话或工作树')
                require(state == 'running' and task.get('delivery') in ('prepared', 'sending', 'sent', 'continue', 'uncertain'),
                        '未送达或已认领，禁止重复执行')
                clean_start(task)
                task['delivery'] = 'claimed'
                task.pop('reason', None)
            elif action == 'bind':
                require(state == 'planned', '任务已派发或已结束')
                bind(task, args.thread, args.directory, active)
            else:
                if action == 'cancel' and (not task.get('thread') or
                        (os.environ.get('CODEX_THREAD_ID') == role['current']
                         and task.get('delivery') in ('pending', 'native', 'mismatch'))):
                    coordinator(control(db))
                else:
                    require_owner(task)
                if action in ('checkpoint', 'done') and task.get('rescue'):
                    require(task['rescue']['state'] == 'claimed', '须先认领断点恢复')
                if action == 'review':
                    require(task.get('delivery', 'claimed') == 'claimed', '请先在绑定工作树 claim')
                allowed = {'review': ['running'], 'done': ['review'], 'resume': ['blocked', 'review'],
                           'blocked': ['running', 'review'], 'cancel': ['waiting', 'planned', 'running', 'blocked', 'review']}
                if action == 'checkpoint':
                    require(state == 'review' and args.verified.strip() and args.next_step.strip(),
                            '仅验收中可记录断点，须填写已验摘要和下一步')
                    require(args.token == review_token(task), '断点令牌过期或提交不符')
                else:
                    require(state in allowed[action] and args.evidence.strip(), '状态不符或缺少证据')
                if action in ('review', 'checkpoint', 'done'):
                    head, paths = inspect(task)
                    require(not git('status', '--porcelain', cwd=task['directory']), '工作树仍有未提交改动')
                    require(not task['scope'] or paths, '写任务无差异')
                    if action != 'review':
                        require(head == task['head'] and paths == task['paths'], '验收对象变化')
                    task.update(head=head, paths=paths)
                if action == 'done':
                    if task['scope']:
                        if args.exempt:
                            require(not any(Path(path).parts[0].casefold() in simulator_delivery.INPUTS for path in paths),
                                    '应用改动不可免验模拟器')
                            task['exempt'] = args.exempt
                        else:
                            require(args.viewed and args.simulators, '缺少模拟器回执或人工实看证据')
                            simulator_delivery.verify(task, common, args.simulators)
                            task['viewed'] = True
                    task['acked'] = True
                if action == 'checkpoint':
                    task.setdefault('review_id', task.get('review_revision', 'legacy'))
                    task['checkpoint'] = dict(verified=args.verified.strip(), next=args.next_step.strip())
                    if args.recoverable:
                        require(task['scope'] and task.get('turn_id') and task.get('delivery') == 'claimed'
                                and integration(task) == 'integrated', '未核实执行轮次或整合结果，不可自动恢复')
                        task['checkpoint'].update(recoverable=True, at=int(time.time()))
                else:
                    task.update(state='running' if action == 'resume' else action)
                    task[action] = args.evidence
                    if action == 'resume':
                        for field in ('rescue', 'simulators', 'checkpoint', 'review_id', 'review_revision', 'review', 'head', 'paths'):
                            task.pop(field, None)
                if action in ('review', 'checkpoint', 'done'):
                    field = 'event_id' if action == 'done' else 'review_revision'
                    task[field] = db.execute('SELECT max(rowid) + 1 FROM events').fetchone()[0]
        save(db, task)
        if action in ('review', 'checkpoint'):
            task = dict(task, review_token=review_token(task))
        if action in ('done', 'cancel'):
            task = release(db, task)
            db.commit()
            for next_id in task.get('wake', []):
                task.setdefault('dispatch', []).append(send(ledger, next_id))
        print(json.dumps(task, ensure_ascii=False))


if __name__ == '__main__':
    common = Path(git('rev-parse', '--git-common-dir')).resolve()
    main()
