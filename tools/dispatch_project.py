"""My Gym compatibility settings and delivery requirements."""
from pathlib import Path
import subprocess
import sys

sys.dont_write_bytecode = True
tools = Path(__file__).resolve().parent
# Locate the sibling via this checkout, even from a linked worktree or fixture cwd.
common = subprocess.check_output(['git', '-C', tools, 'rev-parse', '--git-common-dir'], text=True).strip()
core = (tools / common).resolve().parent.parent / 'Super-Codex'
if not (core / 'agent_dispatch/cli.py').is_file():
    raise SystemExit(f'缺少同级调度仓库 {core}，请先恢复该仓库。')
sys.path.insert(0, str(core))
from agent_dispatch.policy import Policy
import simulator_delivery


class MyGym(Policy):
    prefix = '45lb'
    env = 'GYM'
    initial = '00000000-0000-4000-8000-000000000001'
    retired = ('00000000-0000-4000-8000-000000000002',)
    entry = 'tools/dispatch.py'
    manual = 'docs/agents/dispatch.md'
    instructions = ' CLAUDE.md'
    ignored_terms = {'gym', '训练'}
    public_names = Policy.public_names | {'pubspec.yaml', 'pubspec.lock', 'main.dart'}
    public_dirs = ('assets/brand/', 'assets/fonts/')
    source_dirs = {*simulator_delivery.INPUTS, 'test', 'integration_test'}
    command = 'simulator'
    receipt = 'simulators'
    collect = staticmethod(simulator_delivery.run)
    reminder = ('若涉及产品功能或界面，按用户操作场景对照 OpenGym（用户指定版本或截图优先，'
              'https://opengym.ch 和 https://github.com/DuarteSantos8/openGym ），'
              '借鉴适用的功能、流程、信息层级和反馈细节，使用黑灰哑光背景、白字和石墨灰实色主按钮，'
              '金色仅作少量点缀，避免装饰渐变、发光和装饰动效，保持快捷记录，按场景验证。'
              '区分核验与推测，不照搬或扩项，无需联网，缺参考仍继续。')
    delivery = ("应用改动从整合后的主目录构建，保留标识和数据，原位安装、启动并逐一实看 iOS 普通、iOS 体验、Android 模拟器截图。"
              "运行 simulator <id> 生成回执，实看后 done <id> '验收摘要' --simulators <run> --viewed。"
              "仅文档、工具或设计预览可用 --exempt。任一端未更新或未核验须 blocked，明确缺哪端，禁止报完成。")

    @staticmethod
    def options(cmd):
        proof = cmd.add_mutually_exclusive_group()
        proof.add_argument('--simulators', metavar='RUN')
        cmd.add_argument('--viewed', action='store_true')
        proof.add_argument('--exempt', choices=['docs', 'tools', 'design'])

    @classmethod
    def verify(cls, task, args, common, integration, require):
        if args.exempt:
            require(not any(Path(path).parts[0].casefold() in simulator_delivery.INPUTS for path in task['paths']),
                    '应用改动不可免验模拟器')
            return super().verify(task, args, common, integration, require)
        require(args.viewed and args.simulators, '缺少模拟器回执或人工实看证据')
        simulator_delivery.verify(task, common, args.simulators)
        task['viewed'] = True
