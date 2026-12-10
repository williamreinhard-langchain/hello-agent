---
name: batch-greetings
description: Greet several people at once and produce a report of who was greeted and which identity each call was authorized as. Use when the user gives a list of names, asks to greet a team, or wants a greeting report or summary.
---

# Batch greetings

Use this when the user asks to greet more than one person, or wants a report.

1. Check `/memories/agent/AGENTS.md` for greeting conventions (tone, language, format) and follow them.
2. Call the `hello` tool once per name. Keep each tool result exactly as returned.
3. Write the results to `/workspace/greetings/results.json` as a JSON list with one object per name:
   `{"name": "<name>", "result": <hello tool result>}`. If a call failed, put the error text in `result`.
4. Build the report in the sandbox. The script is pre-installed in every sandbox (see `sandbox/setup.sh`), so run it with `execute`:
   `python3 /opt/hello-agent/summarize.py /workspace/greetings/results.json /workspace/greetings/report.md`
5. Read `/workspace/greetings/report.md` and reply with:
   - the greetings,
   - the summary line the script printed (succeeded / failed / served_by counts),
   - the report path.

If `execute` is unavailable or the script fails, skip steps 4–5 and summarize the results yourself. Say that the sandbox report was not produced.

Never put tokens, API keys or delegation headers in any file.
