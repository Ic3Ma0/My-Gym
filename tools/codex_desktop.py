"""Connect only to an already running, local Codex app server."""
from contextlib import contextmanager, ExitStack
import json
from pathlib import Path
import subprocess
import time


class Mismatch(ValueError):
    pass


@contextmanager
def connect():
    from websockets.sync.client import unix_connect
    server = json.loads(subprocess.check_output(
        ['codex', 'app-server', 'daemon', 'version'], timeout=3, stderr=subprocess.DEVNULL))
    if server['status'] != 'running':
        raise RuntimeError('App Server 未运行')
    with unix_connect(server['socketPath'], open_timeout=2, close_timeout=1) as ws:
        seq = 0

        def call(method, **params):
            nonlocal seq
            seq += 1
            ws.send(json.dumps(dict(method=method, params=params, id=seq)))
            deadline = time.monotonic() + 4
            while True:
                reply = json.loads(ws.recv(timeout=max(0, deadline - time.monotonic())))
                if reply.get('id') == seq:
                    if 'error' in reply:
                        raise RuntimeError(method + ' 调用失败')
                    return reply['result']

        call('initialize', clientInfo=dict(name='gym_dispatch', version='1'),
             capabilities=dict(experimentalApi=True))
        ws.send(json.dumps(dict(method='initialized', params={})))
        yield call


def inspect(call, task):
    key = task['thread']
    thread = call('thread/read', threadId=key, includeTurns=False)['thread']
    if (thread['id'] != key or thread['originator'] not in ('Codex Desktop', 'codex_work_desktop')
            or Path(thread['cwd']).resolve(strict=True) != Path(task['directory'])
            or thread['ephemeral'] or thread.get('attachedToThreadId')):
        raise Mismatch('桌面会话与工作树不匹配')
    listed = call('thread/list', includedThreadIds=[key], limit=1, archived=False,
                  sourceKinds=['vscode'])['data']
    if not listed or listed[0]['id'] != key:
        raise Mismatch('未找到未归档的原会话')
    turns = call('thread/turns/list', threadId=key, limit=1, sortDirection='desc',
                 itemsView='notLoaded')['data']
    queue = call('thread/queue/list', threadId=key, limit=1)
    status = thread['status']['type']
    last = turns[0] if turns else {}
    turn = last.get('status')
    queued = bool(queue['data'] or queue.get('nextCursor'))
    clear = (not queued and status == listed[0]['status']['type']
             and not thread['status'].get('activeFlags') and not listed[0]['status'].get('activeFlags'))
    direct = clear and status == 'idle' and thread.get('canAcceptDirectInput') is True
    error = (last.get('error') or {}).get('codexErrorInfo')
    transient = (error in ('serverOverloaded', 'internalServerError') or
                 isinstance(error, dict) and any(k in error and error[k].get('httpStatusCode') in (None, 500, 502, 503, 504)
                     for k in ('responseStreamDisconnected', 'responseStreamConnectionFailed', 'httpConnectionFailed')))
    return dict(thread=key, cwd=thread['cwd'], status=status, last_turn=turn, queued=queued,
                turn_id=last.get('id'), completed=last.get('completedAt'),
                idle=direct and turn == 'completed',
                native_safe=clear and (direct or status == 'notLoaded') and turn == 'completed',
                recoverable=direct and turn == 'failed' and transient)


@contextmanager
def checked(task):
    # Retry only connection setup, never a submission with an unknown outcome.
    with ExitStack() as stack:
        for delay in (0, .2, .6):
            if delay:
                time.sleep(delay)
            try:
                call = stack.enter_context(connect())
                break
            except (OSError, subprocess.TimeoutExpired):
                if delay == .6:
                    raise
        yield call, inspect(call, task)


def start(call, task, text):
    result = call('turn/start', threadId=task['thread'], clientUserMessageId=task['dispatch_id'],
                  input=[dict(type='text', text=text, text_elements=[])])
    turn = result['turn']
    if not turn.get('id') or turn['status'] not in ('inProgress', 'completed'):
        raise RuntimeError('未确认接收')
    return turn['id']


def main_thread(thread_id, root):
    with connect() as call:
        thread = call('thread/read', threadId=thread_id, includeTurns=False)['thread']
    if (thread['id'] != thread_id or thread['originator'] not in ('Codex Desktop', 'codex_work_desktop')
            or Path(thread['cwd']).resolve(strict=True) != root or thread['ephemeral']
            or 'archived_sessions' in Path(thread['path']).parts):
        raise ValueError('接力会话与主项目不匹配')
    return thread


def compactions(thread_id, root):
    """Only inspect top-level rollout headers for this exact thread."""
    import mmap
    import os
    import re

    try:
        thread = main_thread(thread_id, root)
        sessions = Path(os.environ.get('CODEX_HOME', Path.home() / '.codex'), 'sessions').resolve()
        path = Path(thread['path']).resolve(strict=True)
        if sessions not in path.parents or not path.name.endswith('-' + thread_id + '.jsonl'):
            return None
        header = re.compile(rb'\{\s*(?:(?:"timestamp"\s*:\s*"[^"]+"|"ordinal"\s*:\s*\d+)\s*,\s*)*"type"\s*:\s*"([^"]+)"')
        with path.open('rb') as stream, mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as data:
            offset = count = 0
            while offset < len(data):
                end = data.find(b'\n', offset)
                if end < 0:
                    end = len(data)
                match = header.match(data, offset, min(end, offset + 256))
                if match:
                    count += match[1] == b'compacted'
                elif data[offset:offset + 10] == b'{"ordinal"':
                    # Some records serialize top-level keys alphabetically, with type last.
                    tail = re.search(rb',"type":"([^"]+)"}$', data[max(offset, end - 96):end])
                    if not tail:
                        return None
                    count += tail[1] == b'compacted'
                else:
                    return None
                offset = end + 1
            return count
    except Exception:
        return None
