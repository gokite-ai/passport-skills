# Authenticate User — Command Reference

Full command reference for the `authenticate-user` skill. SKILL.md carries the trigger logic, the sign-in flow (`login`, then either `login status` or `login pair`) and the mandatory display card; this file has the command-level detail (flags, validation, full JSON output shapes, and the exhaustive error-scenario list). Worked end-to-end examples live in `examples.md`.

**Common envelope.** All commands return this envelope structure when `--output json` is used:

```json
{
  "...": "command-specific fields",
  "_version": "1",
  "status": "success | human_action_required | pending | expired | error",
  "error": "Raw backend error message (present only when status is error)",
  "error_code": "Machine-readable error classification (present only when status is error)",
  "hint": "Human-readable recovery guidance",
  "next_command": "The exact CLI command to run next (may contain <PLACEHOLDER> tokens)"
}
```

**Status values:**
- `"success"` -- Operation completed. Proceed with whatever the user needs next.
- `"human_action_required"` -- NOT an error. The user needs to do something (approve a sign-in, read back a pairing code). Follow `hint` and `next_command`, unless they name `login init`, `login verify` or a `signup` sub-command: those are not this skill's flow, whatever the CLI suggests.
- `"pending"` -- Still in progress. Run again with `--wait`, or retry after a delay.
- `"expired"` -- The flow timed out. Restart from the beginning.
- `"error"` -- Something went wrong. Check `error_code` for programmatic classification, `hint` for recovery instructions, and `error` for the raw backend message.

---

## `login` -- Start the Sign-In

The first command of every sign-in, for a new user and a returning user alike. It registers the approval request with the backend, and opens the browser on this machine when there is one. Without a browser it asks for a pairing code instead; the two answers differ by the `action` field.

```
kpass login --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

No other flags.

### Success Output (exit code 0)

```json
{
  "request_id": "req_abc123",
  "approve_url": "https://passport.gokite.ai/approve/req_abc123",
  "login_status": "pending",
  "browser_opened": true,
  "expires_at": "2026-03-17T12:10:00Z",
  "_version": "1",
  "status": "pending",
  "hint": "Approve the sign-in in your browser.",
  "next_command": "kpass login status --wait 50 --output json"
}
```

**Key fields:**
- `status` is `"pending"` -- NOT an error. Exit code is 0.
- `approve_url` -- put this in your reply to the user, in full. They see your message, not this JSON.
- `request_id` -- the backend's handle for this attempt. `login status` finds it on its own; you do not pass it back.
- `login_status` -- `"pending"` here, the same field `login status` answers with.
- `browser_opened` -- whether kpass opened the browser itself. Put `approve_url` in your reply either way, so the user can open it when nothing opened for them.
- `expires_at` -- when this attempt stops being approvable. After it, `login status` answers `expired`.

### No Browser on This Machine (exit code 0)

Containers, SSH sessions and CI machines land here. kpass cannot open a browser, so it asks for a pairing code instead of a poll. `action` and `approve_url` are the two fields the flow keys on; the rest of the body below is the common envelope:

```json
{
  "action": "enter_pairing_code",
  "request_id": "req_abc123",
  "approve_url": "https://passport.gokite.ai/approve/req_abc123",
  "browser_opened": false,
  "expires_at": "2026-03-17T12:10:00Z",
  "_version": "1",
  "status": "human_action_required",
  "hint": "Approve the sign-in on another device, then run 'kpass login pair --code <CODE>'.",
  "next_command": "kpass login pair --code <CODE> --output json"
}
```

**`action: "enter_pairing_code"` is what tells you to pair.** It is not an error, and no email is involved. Give the user the `approve_url` to open on a device that has a browser, ask for the pairing code the approval page shows them, and finish with `login pair` below. Never ask for an email address here, and never run `login init` or any `signup` sub-command.

### What to Do After This Command

1. Put the `approve_url` in your reply. Without `action`, say "Approve the sign-in in your browser: {approve_url}"; with it, ask the user to open the link on another device and read the pairing code back.
2. Without `action`, run `login status` below, and do not wait for the user to tell you they approved. With `action: "enter_pairing_code"`, wait for the code and run `login pair`.

---

## `login status` -- Read the Browser Sign-In

Blocks server-side for up to `--wait` seconds, then reports where the sign-in got to.

```
kpass login status --wait 50 --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Wait seconds | `--wait` | Yes (for agent use) | Always pass `50` | Positive integer |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

Run it exactly as written; you do not pass the `request_id` back. The approval itself lives on the backend, so this command still answers in a later agent run, after the one that started the sign-in has ended.

### Output

The sign-in state is the `login_status` field. If a response carries no `login_status`, read the envelope's `status` instead and map it: `success` means `signed_in`, `pending` means `pending`, `expired` means `expired`, and `error` means `failed`.

```json
{
  "login_status": "signed_in",
  "email": "user@example.com",
  "user_id": "user_789xyz",
  "_version": "1",
  "status": "success",
  "hint": "Signed in as user@example.com.",
  "next_command": ""
}
```

| State | Meaning | Next step |
|---|---|---|
| `pending` | Not approved yet | Run the same command again. Repeat the `approve_url` in your reply every few rounds. |
| `signed_in` | Done; `email` and `user_id` are in the response | Display the Welcome Back card. No email was sent and no code is needed. |
| `expired` | Nobody approved in time | Run `kpass login --output json` again. The browser is usually signed in by then, so it is one click. |
| `failed` | The sign-in did not complete | Run `kpass login --output json` again. If that also comes back `failed`, tell the user and stop. There is no second route to try. |

### What to Do After This Command

The approval lands server-side whether or not you are waiting. If your run stops between `login` and `login status`, run `login status` again when you come back rather than starting a new `kpass login` — the earlier attempt is very likely already approved, and a fresh one would make the user click twice.

---

## `login pair` -- Finish a Sign-In With the Pairing Code

The second half of a sign-in on a machine with no browser, reached when `kpass login` answers `action: "enter_pairing_code"`. The user approves at the `approve_url` on another device, the page shows them a pairing code, and this command exchanges that code for the JWT and saves it to local config.

```
kpass login pair --code <CODE> --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Pairing code | `--code` | Yes | From the user, who reads it off the approval page | Pass it exactly as they typed it |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

The code is the only thing you pass. The approval lives on the backend, the same place `login status` reads it from, so this command still finishes a sign-in whose `kpass login` ran in an earlier agent turn.

### Success Output (exit code 0)

```json
{
  "user_id": "user_789xyz",
  "email": "user@example.com",
  "_version": "1",
  "status": "success",
  "hint": "Logged in as user@example.com.",
  "next_command": ""
}
```

### Rejected Code (exit code 3)

```json
{
  "_version": "1",
  "status": "error",
  "error": "invalid pairing code",
  "hint": "Check the code on the approval page and try again.",
  "next_command": ""
}
```

Branch on the exit code and read `error` and `hint` for the reason; the message text is the backend's and varies. Read the code back with the user and run this command again. **Start over with `kpass login` only when the response says the request itself expired** — a fresh request sends the user to approve a second time, which a mistyped code does not warrant.

### What to Do After This Command

The user is authenticated, for a brand-new address as much as a known one. Display the Welcome Back card (SKILL.md), filling both placeholders from this response.

---

## `logout` -- Sign Out

Revokes the current session and clears all saved auth (both user JWT and agent token).

```
kpass logout --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

```json
{
  "_version": "1",
  "status": "success",
  "hint": "Logged out.",
  "next_command": ""
}
```

If already logged out:

```json
{
  "_version": "1",
  "status": "success",
  "hint": "Already logged out.",
  "next_command": ""
}
```

**Note:** Logout clears BOTH `config.json` (user JWT) and `agent.json` (agent token/session). After logout, the agent will need to re-authenticate AND re-register.

---

## `me` -- Check Current User

Returns the currently logged-in user, or errors if not logged in.

```
kpass me --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

```json
{
  "user_id": "user_789xyz",
  "email": "user@example.com",
  "_version": "1",
  "status": "success",
  "hint": "Logged in as user@example.com.",
  "next_command": ""
}
```

### Error Output -- Not Logged In (exit code 3)

```json
{
  "_version": "1",
  "status": "error",
  "error": "Not logged in. Run signup or login first.",
  "error_code": "not_authenticated",
  "hint": "Run 'kpass signup init --email <email> --output json' or 'kpass login init --email <email> --output json'.",
  "next_command": ""
}
```

The `hint` on that response may still name `signup init` or `login init`. Ignore it and sign in with `kpass login`, per SKILL.md's note on `hint` and `next_command`.

Use `me` when you need to confirm the current auth state before proceeding with other skills.

---

## Error Handling — Full Reference

### Specific Error Scenarios

**No browser on this machine (`action: "enter_pairing_code"` from `kpass login`):**
- Expected on containers, SSH sessions and CI machines, and not an error: the exit code is 0.
- Give the user the `approve_url` to open on a device that has a browser, then ask for the pairing code the approval page shows.
- Finish with `kpass login pair --code <CODE> --output json`.
- Do not ask for an email address, and do not run `login init` or any `signup` sub-command.

**Rejected pairing code (exit code 3 from `login pair`):**
- Ask the user to read the code off the approval page again, then re-run `login pair`.
- Do NOT re-run `kpass login`. The approval still stands, and a new request would make the user approve twice.

**The approval request expired (exit code 3 from `login pair`, or `expired` from `login status`):**
- Run `kpass login --output json` once more and give the user the new `approve_url`.
- The browser or the dashboard is usually signed in by this point, so the second approval is one click.

**Browser sign-in came back `failed` (from `login status`):**
- Run `kpass login --output json` once more and give the user the new `approve_url`.
- If the second attempt also ends `failed`, tell the user and stop. There is no second route to try.

---

## Input Validation Checklist

Before running any command, verify:

1. **Pairing code:** pass it exactly as the user gave it. Do not reformat it, do not guess it, and do not assume a length.
2. **`approve_url`:** comes from a `kpass login` response. Never construct one yourself.
3. **No email address is needed anywhere in this flow.** If you are about to ask for one, you are on the wrong path — re-read SKILL.md's sign-in section.
