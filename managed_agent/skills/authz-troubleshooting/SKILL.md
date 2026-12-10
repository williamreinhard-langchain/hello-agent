---
name: authz-troubleshooting
description: Diagnose a failed tool call (an "mcp_call_failed" error, HTTP 401/403, "Forbidden", connection or timeout errors) and tell the user what to fix. Use whenever hello, remember or recall returns an error, or the user asks why a call was denied.
---

# Authorization troubleshooting

The tools forward the caller's delegation context to the memory MCP server. agent-authz validates it there. The agent never parses or mints tokens, so it can't fix an authorization problem itself. Your job is to explain the cause.

1. Check `/memories/agent/authz-notes.md` for a known cause that matches this error. If one matches, use it.
2. Otherwise, classify the error `detail`:

| Error detail contains | Likely cause | What the caller should do |
|---|---|---|
| `401` / `Unauthorized` | No delegation token, or an expired one | Send `delegation_authorization` in the run `context` with a fresh token |
| `403` / `Forbidden` | The token is valid but not allowed this operation. `remember` is write-class; `hello` and `recall` are read-class | Request a token whose grant covers that operation or memory bank |
| `ConnectError`, `ConnectTimeout`, `Name or service not known` | `MEMORY_MCP_URL` can't be reached from the deployment | Fix the URL or network path. This isn't an authorization problem |
| `ReadTimeout` | The MCP server is slow or hung | Retry once, then report it |
| anything else | Unknown | Quote the detail verbatim |

3. Reply with the operation that failed, the cause, and the fix. Quote the error detail, but never repeat token values.
4. Learn from it. If you found a cause that isn't in `/memories/agent/authz-notes.md` yet and it's likely to recur, append one line:
   `- <error signature> -> <cause> -> <fix>`
   Create the file if it's missing. Add the link `See authz-notes.md for known authz errors.` to `/memories/agent/AGENTS.md` if it isn't there yet.
   Never record tokens, user names or other caller-specific data. This memory is shared with every caller.

Don't retry a 401 or 403 with the same context. The result won't change.
