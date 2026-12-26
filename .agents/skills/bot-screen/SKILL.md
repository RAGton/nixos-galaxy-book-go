---
name: bot-screen
description: "Use Hermes Bot Screen efficiently for visual tasks and human handoffs."
version: 1.0.0
metadata:
  hermes:
    tags: [hermes, bot-screen, computer-use, linux]
    category: productivity
---

# Hermes Bot Screen

## When to Use

Use the per-profile Bot Screen when a task needs a visible Linux desktop, a
native application, or a human handoff for sign-in, 2FA, CAPTCHA, or payment.
For ordinary websites, prefer Hermes' browser tools: they are faster and use
less screenshot context than visual desktop control.

## Procedure

1. Check the current profile's screen:

   ```bash
   hermes computer-use screen status
   ```

2. If it is installed but stopped, start it for this profile:

   ```bash
   hermes computer-use screen start
   ```

   For a named profile, use `hermes -p <profile> computer-use screen start`.
   The screen is per profile; starting one profile's screen does not start the
   others.

3. Open that profile's **Screen** pane in Hermes Desktop to watch or take over.
   If the desktop is missing packages, use the host's native configuration
   manager. On NixOS, add the required packages to the system flake and rebuild;
   `hermes computer-use screen install` only supports apt, dnf, and pacman.

4. For web pages, use `browser_exec` for page content and forms. Use
   `computer_use` for desktop chrome, native apps, or visual controls that the
   browser tool cannot reach. Capture the target app first, act on fresh
   accessibility element indices when available, then verify the result with a
   new capture.

5. When the bot reaches a human-only step, stop and ask the user to take over.
   The user enters credentials or completes the challenge in the Screen pane,
   then selects **Hand back**. Re-capture and continue only after control has
   returned to the bot.

6. Confirm completion in the Screen pane or with
   `hermes computer-use screen status`. Use `hermes computer-use doctor` if
   the screen starts but `computer_use` cannot capture or act.

## Efficiency and Safety

- Keep automatic start off unless this profile is intentionally headless and
  needs a screen on its first headed-browser or `computer_use` call. Start the
  screen on demand otherwise.
- Let the default 30-minute idle stop release resources. An idle Xfce desktop
  uses roughly 220 MB; a headed browser can add 0.5–1 GB or more.
- Prefer one capture per decision, then re-capture after state-changing
  actions. Do not reuse element indices from an earlier capture.
- Never ask the agent to type a password or to dismiss a security challenge.
  Do not leave a human-control lease active; hand control back when finished.
- A screen is a shared-user work surface, not a security boundary. Other
  processes running as the gateway user can access its display and browser
  profile.

## Verification

`hermes computer-use screen status` reports the screen as installed and
running. The Hermes Desktop Screen pane shows a live preview and the current
control holder.

## Official References

- https://hermes-agent.nousresearch.com/docs/user-guide/features/bot-screen
- https://hermes-agent.nousresearch.com/docs/user-guide/features/computer-use
