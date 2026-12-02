---
name: authenticate-user
description: >-
  Sign up or log in to Kite Passport. Invoke when the user needs an account, wants
  to sign in, or when any other Kite Passport skill returns an auth error (exit
  code 3). This is the gateway skill -- required before payments, shopping checkout,
  wallet operations, or session creation. Invoke proactively if the user has not
  authenticated yet and a Passport capability is needed.
user-invocable: true
allowed-tools:
  - "Bash(bash */setup.sh*)"
  - "Bash(kpass login --output json)"
  - "Bash(kpass login status*)"
  - "Bash(kpass login pair*)"
  - "Bash(kpass logout*)"
  - "Bash(kpass me*)"
  - "Bash(kpass allowance status*)"
---

# Authenticate User

Sign up a new user or log in a returning user to Kite Passport. This skill is a prerequisite for all other Passport skills (`request-session`, `x402-execute`, `wallet-send`).

> **Reference files** (read when you need exact detail):
> - `@references/commands.md` — full command reference: every flag, validation rule, and JSON output shape for `login`, `login status`, `login pair`, `logout` and `me`, plus the exhaustive Error Handling reference and Input Validation Checklist.
> - `@references/examples.md` — complete worked examples (browser sign-in, a sign-in picked up after the run stopped, and pairing on a machine with no browser).
> - `../docs/login-step-counts.md` — how many emails, codes, redirects and tabs each flow costs the user. The CLI rows are what this skill has to deliver.

## Step 0: Ensure CLI is Installed — MANDATORY

**CRITICAL: Before running ANY kpass command, you MUST run the setup script first. This is NOT optional. Do not skip this step. Do not run any kpass command before setup completes successfully.**

```bash
bash <skill-directory>/scripts/setup.sh
```

Where `<skill-directory>` is the directory containing this SKILL.md file (e.g., the directory this skill is installed in).

This script ensures `kpass` is installed and available on PATH. It will attempt to install it automatically if not found.

**If setup succeeds** (`status: "ok"` in JSON output): proceed to the next step.

**If setup fails** (`status: "error"`): **STOP immediately.** Show the user the error message and the installation instructions from the setup output. Do NOT search for the binary elsewhere. Do NOT try to build from source. Do NOT look in other directories. Just show the error and ask the user to install the CLI manually.

## When to Use This Skill

- The user says "sign up", "create an account", "register", or similar.
- The user says "sign in", "log in", "authenticate", or similar.
- The user says "log out", "sign out", or similar.
- Any other skill returns exit code `3` (auth error) with a message like "Not logged in" or "JWT is expired".
- You need to check who is currently logged in.

## Defaults (Do Not Ask the User Unless They Specify Otherwise)

| Setting | Default value | Override |
|---------|--------------|---------|
| Output format | `--output json` | Always use JSON output. Never omit this flag. |
| Base URL | Omit (uses built-in default) | Only pass `--base-url` if the user explicitly provides a custom backend URL. |

**Run the three sign-in commands exactly as written.** They are `kpass login --output json`, `kpass login status --wait 50 --output json` and `kpass login pair --code <CODE> --output json`. None of them takes `--client` or `--no-interactive`.

**Note on `hint` and `next_command`:** a CLI hint may still name `kpass login init` or `kpass signup init`. Ignore it. This skill signs in with `kpass login` and finishes with `login status` or `login pair`, and nothing else. CLI hints are starting points, not literal commands.

## Display Cards — MANDATORY

**CRITICAL: You MUST display the formatted status cards shown in this skill after every major step. This is NOT optional. Never skip, summarize, or replace these cards with plain text. The exact horizontal-rule format must be used every time — no exceptions.**

If a command succeeds and has a display card template below, you MUST output that card before doing anything else. Do not proceed to the next step until the card is displayed.

## Where the login is saved

With a global install, kpass keeps one login in the home folder (`.kite-passport/` there) and uses it from every folder, so run `kpass me` before you start a sign-in. With a local (project) install, each project keeps its own login in its `.kite-passport/` folder.

## Sign In: Browser Approval, or Pairing When There Is No Browser

**There is no separate sign-up step.** A new user and a returning user take the same path, and the browser registers whoever is not registered yet. Never ask the user whether they already have an account.

`kpass login` is the only way in. On a machine with a browser, kpass opens one and you read the result with `login status`. On a machine without one, kpass gives you a link the user approves on another device and a pairing code they read back to you. The `action` field in the response tells you which of the two you got.

### Step 0: Check whether they are already signed in

```bash
kpass me --output json
```

If it succeeds, the user is signed in already: display the Welcome Back card and stop. With a global install the login lives in the home folder, so a second project on the same machine needs no sign-in at all. Exit code 3 here means nobody is signed in — go to step 1.

### Step 1: Start the sign-in

```bash
kpass login --output json
```

Both answers carry an `approve_url`, and one field separates them:

| Response | What it means | Where to go |
|---|---|---|
| `login_status: "pending"` with a `request_id`, and no `action` field | kpass opened the browser on this machine | Step 2 |
| `action: "enter_pairing_code"` | This machine has no browser, so the user approves on another device | Step 3 |

**Put the `approve_url` in your reply before you run anything else.** The user sees your message, not kpass output. In the Step 2 case, say:

> Approve the sign-in in your browser: {approve_url}

Step 3 has its own wording, because there the user also reads a code back to you.

### Step 2: Ask kpass what happened

```bash
kpass login status --wait 50 --output json
```

This blocks server-side for up to 50 seconds and then answers. **The sign-in state is the `login_status` field.** If a response carries no `login_status`, read the envelope's `status` instead and map it: `success` means `signed_in`, `pending` means `pending`, `expired` means `expired`, and `error` means `failed`. Then act on the state:

| State | What it means | What you do |
|---|---|---|
| `pending` | The user has not approved yet | Run `kpass login status --wait 50 --output json` again. Repeat while it stays `pending`. Repeat the `approve_url` in your reply every few rounds so the user still has it. |
| `signed_in` | Done | Display the Welcome Back card with the `email` and `user_id` from the response, and stop. **No email was sent and no code is needed. Do not start a second sign-in.** |
| `expired` | Nobody approved it in time | Run `kpass login --output json` once more and go back to step 1. The browser is usually signed in by now, so it is one click. |
| `failed` | The browser sign-in did not complete | Same as `expired`: run `kpass login --output json` once more. If the second attempt also comes back `failed`, tell the user and stop. There is no second route to try. |

**The sign-in does not depend on you waiting.** If your run stops between those two commands, the approval still lands server-side. When you come back, run `kpass login status --wait 50 --output json` first — do not start a fresh `kpass login`, and do not assume the attempt was lost.

### Step 3 (only when `action` is `enter_pairing_code`): pairing

A container, an SSH session and a CI box have no browser kpass can open. There `kpass login` answers with `action: "enter_pairing_code"` and an `approve_url`, and the sign-in finishes with a pairing code the approval page shows the user. **No email is sent, and you never ask for an email address.**

Tell the user, with the real link in it:

> Open this link on a device that has a browser and approve the sign-in: {approve_url}
> The page then shows a pairing code. Paste that code back to me.

Wait for the code, then finish the sign-in:

```bash
kpass login pair --code <CODE> --output json
```

Pass the code exactly as the user typed it. On success the response carries `email` and `user_id`: display the Welcome Back card and stop.

If the code is rejected (exit code 3), read it back with the user and run `login pair` again. Start over with `kpass login --output json` only when the response says the request itself expired, so the user is not sent to approve a second time for a typo.

**Do not run `kpass login init`, `kpass login verify` or any `kpass signup` command here.** Pairing is the whole of the no-browser flow.

If this kpass answers `kpass login pair` with an unknown-command error, the user's CLI predates pairing. `skills.json` still pins `min_kpass_version` at the release before pairing, so Step 0 does not catch that for you. Tell the user their kpass is too old for a sign-in without a browser, and use the **`upgrade-passport`** skill to update it.

---

## Display Card: Welcome Back

**MANDATORY — As soon as the user is signed in, you MUST display this card. That is when `kpass login status` reports `signed_in`, or when `kpass login pair` succeeds. Do not skip this. Do not summarize. Do not replace with plain text:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👋 Welcome back!

📧 {email}
🆔 {user_id}
🔓 Session active
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

| Placeholder | Source |
|---|---|
| `{email}` | From JSON response field `email` |
| `{user_id}` | From JSON response field `user_id` |

**You MUST always display this card after a successful sign-in. No exceptions.** Fill in all placeholders from the JSON output. See `@references/commands.md` for the full success JSON shape these placeholders are pulled from, and `@references/examples.md` for the card shown in context.

---

## When kpass Asks for a New Key to Be Approved

A command that needs a new spending key comes back with `error_code: "allowance_key_approval_pending"` and a `user_message` that carries the approve link.

**Put that `user_message` in your reply as it is, link included, and then stop and wait.** The user sees your reply, not kpass output, so a summary without the link leaves them with nothing to click. Once the user says they approved it, run the **same command again** — do not start the sign-in over.

`allowance_key_approval_expired` and `allowance_key_approval_denied` arrive the same way. Give the user the `user_message`, and only on their go-ahead run the command again to raise a fresh request. Match on `error_code`; do not key this off the exit code.

---

## Error Handling

| Exit Code | Meaning | Error Message Pattern | Recovery Action |
|-----------|---------|----------------------|-----------------|
| 0 | Success or human action required | `status: "human_action_required"` | This is NOT an error. Follow `next_command`, unless it names `login init`, `login verify` or a `signup` sub-command — see the note on `hint` and `next_command` above. |
| 1 | Network error | `network error: ...` | Check connectivity. Retry after a brief pause. |
| 2 | Usage error | `--code is required`, `unknown option` | Fix the command syntax. Check required flags. |
| 3 | Auth error | `Not logged in`, `JWT is expired`, a rejected pairing code, an expired request | From `kpass me` or another skill, nobody is signed in: start at Step 1. From `login pair`, re-read the code with the user and run it again; if the response says the request expired, run `kpass login --output json` and give them the new link. |
| 5 | Rate limited | `rate limit` | Wait 30 seconds, then retry. |
| 6 | Session policy violation | N/A for authenticate-user | This exit code is not expected from authentication commands. If encountered, it indicates a session delegation issue — use **`request-session`** to create a new session. |
| Non-zero | A new spending key needs approval | `error_code: "allowance_key_approval_pending"`, `_expired`, `_denied` | Give the user the response's `user_message` with its approve link, then re-run the same command. See the section above. Match on `error_code`, not on the number. |

See `@references/commands.md` for the exact JSON error envelope of every command and the full Specific Error Scenarios reference (a rejected pairing code, an expired approval request, a browser sign-in that came back `failed`).

---

## Commands This Skill Never Runs

Do NOT attempt any of the following:

- `kpass login init` and `kpass login verify` -- the emailed code is not this skill's flow. A machine with no browser pairs instead, per Step 3
- `kpass signup` and every `signup` sub-command -- there is no separate sign-up. `kpass login` registers a new user, and so does `kpass login pair`
- `kpass login poll` -- does not exist; read the browser sign-in with `login status`
- `kpass login exchange` -- does not exist
- `kpass login approve` -- does not exist; the user approves in a browser, and you either read `login status` or pass the pairing code to `login pair`
- `kpass register` -- does not exist
- `kpass auth` -- does not exist
- `kpass signin` -- does not exist; use `kpass login`
- Any command with `--json` -- the correct flag is `--output json` (two separate tokens)
- Any command with `--interactive` or `--no-interactive` -- no command in this flow takes either
- Any command with `--exchange-token` -- this flag was removed

---

## Cross-Skill References

### After Successful Authentication (what to do next)

Once the user is logged in, immediately resume the task that required authentication:

- **If the original task involves shopping or buying products:** Invoke the **`shopping`** skill.
- **Right after sign-up or log-in, check the account allowance:** `kpass allowance status --output json` (free). If `state` is `none`, offer once to set one up at its `dashboard_url`: paid calls inside the allowance then need no approval. The rules are in the **`kite-passport`** skill, "How the Account Allowance Works".
- **If the original task involves a paid API or service:** go to **`x402-execute`**; it pays from the account allowance with no session step and no question. Use **`request-session`** only when the CLI says the allowance can't pay or the user asks for a separate spending session.
- **If the original task involves sending tokens or checking balance:** Invoke the **`wallet-send`** skill.
- **If the user just wanted to log in:** Confirm success and mention available capabilities: "You're logged in. I can now shop for products, make payments, transfer tokens, or check your account activity."
- **To check whether the user is logged in,** run `kpass me --output json`. There is no `kpass whoami`.

### Related Skills

- To register the agent and create a spending session, use the **`request-session`** skill.
- To make direct wallet transfers (no session needed) or request test tokens from the faucet, use the **`wallet-send`** skill.
- To execute x402 paid API requests through a session, use the **`x402-execute`** skill.
- To inspect registered agents and session history, use the **`manage-agents`** skill.
