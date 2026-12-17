"""Existing My Gym CLI, backed by the sibling Super-Codex checkout."""
import sys
sys.dont_write_bytecode = True
from dispatch_project import MyGym
from agent_dispatch.cli import main

if __name__ == '__main__':
    main(MyGym)
