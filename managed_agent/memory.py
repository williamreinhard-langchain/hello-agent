"""Durable memory, backed by Context Hub.

* agent layer -> /memories/agent/ : shared by every caller of the deployment
* user layer  -> /memories/user/  : one authenticated person. Mounts only for callers
  verified as people (Studio, Slack DMs), never for LangSmith API-key callers.
"""

from managed_deepagents import MemoryLayer, define_memory

memory = define_memory(agent=MemoryLayer(), user=MemoryLayer())
