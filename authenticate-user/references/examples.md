# Authenticate User — Worked Examples

End-to-end walkthroughs for the `authenticate-user` skill. Per-command syntax, flags, and JSON shapes live in `commands.md`; the sign-in flow and the mandatory display card live in `SKILL.md`.

Three examples cover the whole skill: the browser sign-in, the same sign-in picked up after the run stopped, and pairing on a machine with no browser.

---

## Complete Worked Example: Browser Sign-In (New or Returning User)

```
Agent                                  CLI                              User
  |                                     |                                |
  |-- kpass login --output json ------->|                                |
  |<- {status:"pending",                |                                |
  |    request_id:"req_abc123",         |                                |
  |    approve_url:"https://..."}       |                                |
  |                                     |                                |
  |-- "Approve the sign-in in your   ---------------------------------->|
  |    browser: https://..."            |                     [approves  |
  |-- kpass login status --wait 50 ---->|                      in the    |
  |                                     |                      browser]  |
  |<- {login_status:"signed_in",        |                                |
  |    email:"user@example.com",        |                                |
  |    user_id:"user_789xyz"}           |                                |
  |                                     |                                |
  |-- "Welcome back" card ---------------------------------------------->|
```

**Step 1:** Start the sign-in. The same command serves a user who has never signed up.
```bash
kpass login --output json
```
Output:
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
Say, with the real link in it: "Approve the sign-in in your browser: <https://passport.gokite.ai/approve/req_abc123>". Do not ask the user to tell you when they are done.

**Step 2:** Read the result. Run this again, unchanged, for as long as it answers `pending`.
```bash
kpass login status --wait 50 --output json
```
Output:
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

Done. Display the Welcome Back card. If the dashboard was already signed in, that was one click and nothing else: no email, no code. If it was not, the dashboard asked for the email and code itself, and it stays signed in for next time.

If `login_status` comes back `expired` or `failed`, run `kpass login --output json` again and give the user the new link. The browser is signed in by then, so it is one click. If the second attempt fails too, tell the user and stop. There is no second route to try.

---

## Complete Worked Example: The Run Stopped Mid-Sign-In

**Context:** You ran `kpass login`, gave the user the link, and your turn ended before `login status` answered. The user approved it in the meantime.

**Step 1:** Ask for the result, not for a new sign-in.
```bash
kpass login status --wait 50 --output json
```
Output:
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

The approval lives on the backend, not in your process, so it survived the gap. Display the Welcome Back card.

**Do not open with `kpass login` here.** A second request makes the user click a second time for a sign-in they already finished.

---

## Complete Worked Example: No Browser on the Machine

**Context:** A container, an SSH session or a CI box. Works the same for a brand-new email address, and sends no email at all.

```
Agent                                  CLI                              User
  |                                     |                                |
  |-- kpass login --output json ------->|                                |
  |<- {status:"human_action_required",  |                                |
  |    action:"enter_pairing_code",     |                                |
  |    approve_url:"https://..."}       |                                |
  |                                     |                                |
  |-- "Approve at https://... on a    ---------------------------------->|
  |    device with a browser, then      |                  [approves on   |
  |    paste the pairing code"          |                   their phone,  |
  |                                     |                   reads code]   |
  |<- "A1B2C3D4" ------------------------------------------------------- |
  |                                     |                                |
  |-- kpass login pair                  |                                |
  |     --code A1B2C3D4 -------------->|                                |
  |<- {status:"success",                |                                |
  |    user_id:"user_789xyz",           |                                |
  |    email:"user@example.com"}        |                                |
  |                                     |                                |
  |-- "Welcome back" card ---------------------------------------------->|
```

**Step 1:** Try `kpass login` here as anywhere else — the check is the command.
```bash
kpass login --output json
```
Output (exit code 0):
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
`action: "enter_pairing_code"` is the signal to pair. Say, with the real link in it: "Open <https://passport.gokite.ai/approve/req_abc123> on a device that has a browser and approve the sign-in. The page then shows a pairing code — paste it back to me." Do not ask for an email address.

**Step 2:** The user approves and gives you the code (shown here as "A1B2C3D4"; its shape is the approval page's, so pass whatever they give you verbatim). Finish the sign-in.
```bash
kpass login pair --code A1B2C3D4 --output json
```
Output:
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

Done, whether or not that address had an account before. Display the Welcome Back card.

If the code comes back rejected (exit code 3), ask the user to read it off the page again and re-run `login pair`. The approval still stands, so do not start a fresh `kpass login` and make them approve twice.
