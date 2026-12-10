# hello-agent (Managed Deep Agents)

The same hello-world agent-authz agent as the repo root, packaged as a [Managed Deep Agent](https://docs.langchain.com/langsmith/python/managed-deep-agents-overview). LangSmith hosts the runtime, so there's no `langgraph.json` or graph factory to maintain. `mda` generates them.

```
agent.py                  # define_deep_agent(...): model, tools, middleware, context schema
instructions.md           # system prompt + memory policy (synced to Context Hub on deploy)
identity.py               # callers authenticate with a LangSmith API key (x-api-key)
memory.py                 # durable memory: agent layer (shared) + user layer (signed-in people only)
sandbox/__init__.py       # LangSmith sandbox per thread (filesystem + `execute`)
sandbox/setup.sh          # baked into the sandbox snapshot: installs /opt/hello-agent/summarize.py
skills/batch-greetings/   # greet a list of names, build a report in the sandbox
skills/authz-troubleshooting/ # diagnose tool errors; records new causes in agent memory
tools/memory.py           # hello / remember / recall: remote MCP call or in-process fallback
middleware/tool_errors.py # MCP 401/403s come back as tool output, not a failed run
scripts/check_byoc.sh     # read-only BYOC pre-deploy check (not used by the agent)
```

This directory is self-contained because `mda build` only copies the project directory.

## Skills, sandbox and memory

| Capability | How it's used | Try it |
|---|---|---|
| `batch-greetings` skill + sandbox | Calls `hello` per name, writes `/workspace/greetings/results.json`, runs the snapshot-baked `summarize.py` with `execute`, returns `report.md` | "Greet Ada, Grace and Linus, and give me a report." |
| `authz-troubleshooting` skill | Classifies `mcp_call_failed` / 401 / 403 / connection errors. Appends new recurring causes to `/memories/agent/authz-notes.md` | "My remember call failed with 403 Forbidden. Why?" |
| Agent memory (`/memories/agent/`) | Team conventions, such as greeting style, in hot `AGENTS.md`; longer notes in cold files | "Team convention: always greet in French. Remember that." then, in a new thread, "Greet Margaret." |
| User memory (`/memories/user/`) | Personal preferences. Mounts only for people (Studio, Slack DMs), never for API-key callers | Studio on the deployment |

Agent memory is shared by **every caller** of the deployment, and every caller can change it. `instructions.md` tells the agent never to store tokens or personal data there, but that's guidance, not enforcement. To review writes first, add a `FilesystemPermission(operations=["write"], paths=["/memories/**"], mode="interrupt")` rule.

Skills are opened by the model, so a weak model may ignore them. `gpt-4o-mini` did in testing; `MODEL=langsmith:openai/gpt-5.4-mini` follows them.

Local `mda dev` needs a personal (user-owned) LangSmith key for its region, so that it can resolve your developer identity for memory. A service key works for `mda deploy` but not for `mda dev`. Use `mda dev --env-file .env.local` with a personal key.

## Differences from the root agent

| Concern | Root agent (LangSmith Deployment) | Managed Deep Agent |
|---|---|---|
| Harness | `create_agent` | Deep Agents harness (`create_deep_agent`, compiled by the managed runtime) |
| Delegation headers in | `http.configurable_headers` copies inbound HTTP headers | **Run `context`**. MDA owns the generated `langgraph.json` and doesn't pass custom inbound headers through |
| Delegation headers out | Per-run `MultiServerMCPClient` with tool discovery | Each tool call opens an MCP session with the run's headers. The tool set is fixed (`hello`, `remember`, `recall`) |
| Caller auth | None (open for Studio) | `identity.py`: LangSmith API key. Studio is unaffected |
| Local identity (no MCP) | Unverified values from `configurable` | Verified caller from `runtime.server_info.principal` |
| `SKILLS_MCP_URL` | Optional second server, tools discovered | Not ported. Add tools for it to `tools/memory.py` once its tool names are known |

### Passing delegation context

| `context` key | Forwarded as header |
|---|---|
| `delegation_authorization` | `x-delegation-authorization` |
| `authorization` | `authorization` |
| `session_id` | `x-session-id` |
| `request_id` | `x-request-id` |
| `traceparent` / `tracestate` | `traceparent` / `tracestate` |

```python
from langgraph_sdk import get_client

client = get_client(url=DEPLOYMENT_URL, api_key=LANGSMITH_API_KEY)
thread = await client.threads.create()
await client.runs.wait(
    thread["thread_id"],
    "hello-agent-mda",
    input={"messages": [{"role": "user", "content": "Greet Ada"}]},
    context={"delegation_authorization": "Bearer <token>", "session_id": "s1"},
)
```

Run context is application data, so MDA doesn't verify it. The token is still validated downstream by agent-authz (verify mode), the same as in the root agent.

## Run locally

```bash
cd managed_agent
cp .env.example .env   # set LANGSMITH_API_KEY and LANGSMITH_GATEWAY_API_KEY
uv sync
uv run mda dev         # opens LangSmith Studio
```

To use the real MCP backend, start it from the repo root with `PORT=8000 uv run python mcp_server/server.py`. Then set `MEMORY_MCP_URL=http://localhost:8000/mcp` in `.env`.

## Deploy

```bash
uv run mda deploy
```

This syncs `instructions.md` to Context Hub, forwards non-reserved `.env` values as deployment secrets, and builds a hosted deployment named `hello-agent-mda`. Forwarded values include `MODEL`, `LANGSMITH_GATEWAY_API_KEY` and `MEMORY_MCP_URL`. `MEMORY_MCP_URL` has to be reachable from LangSmith Cloud.

### Deploy to a BYOC data plane (Azure)

BYOC doesn't support remote builds (HTTP 501) or Serverless, so build and push the image yourself and deploy as Dedicated:

```bash
./scripts/check_byoc.sh    # read-only: data plane APIs + gateway key, prints status codes only
env -u LANGSMITH_API_KEY -u LANGSMITH_GATEWAY_API_KEY -u LANGSMITH_GATEWAY \
  uv run mda deploy --deployment-type dedicated --push-to <dockerhub-user>/hello-agent-mda:<tag> --yes
```

| `.env` key | Value |
|---|---|
| `LANGSMITH_ENDPOINT` | The data plane's `api_url` (`GET https://azure.api.smith.langchain.com/orgs/current/data-planes?view=SUMMARY`), not `azure.api.smith.langchain.com` |
| `LANGSMITH_WORKSPACE_ID` | The workspace **linked to that data plane** (listed in the same response). Other workspaces get 403 from the data plane |
| `LANGSMITH_API_KEY` | A key with access to that workspace |
| `LANGSMITH_GATEWAY` | `<data plane api_url>/gateway`. The US gateway doesn't accept BYOC keys |
| `LANGSMITH_GATEWAY_API_KEY` | A key scoped to that workspace with a role that has `gateway:invoke` (Admin or Deployment Runtime) |

The `env -u …` prefix matters: `mda` prefers exported shell variables over `.env`. The image registry must be pullable by the data plane, so make the repo public or add registry credentials.
