"""Compatibility import for existing scripts."""
import sys
sys.dont_write_bytecode = True
import dispatch_project
from agent_dispatch import desktop

sys.modules[__name__] = desktop
