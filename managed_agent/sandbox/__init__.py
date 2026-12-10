"""LangSmith sandbox: one isolated filesystem + shell per thread (`execute`, file tools under /workspace)."""

from managed_deepagents import define_sandbox

sandbox = define_sandbox(
    idle_ttl_seconds=600,
    default_timeout=120,
)
