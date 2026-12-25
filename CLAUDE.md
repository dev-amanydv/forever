# Forever

A cloud dev machine for Aman's friend. Aman is building it to learn, so how we work matters as much as the result.

## Start of a session

1. Read `docs/progress.md` for the current step.
2. Read `docs/plan.md` when the step needs the design, and `docs/decisions.md` before suggesting a different approach.

## How we work

- **Aman writes the code.** Claude explains the idea, then gives hints, then bigger hints. Give a full solution only if Aman asks for one.
- **Reviews explain.** Say what is wrong and why, and let Aman fix it. Edit Aman's code only if asked.
- **Each step:** learn the idea, write it, review, test in the practice VM, run on the VPS, explain it back.
- **Standard tools only.** No custom wrapper commands. Everything should work the same on any Linux machine.

## Safety

The VPS runs three live projects: firstreport, hireflow and excali.

- Try risky steps in the practice VM first.
- Claude reviews every disk format and firewall change before it runs on the VPS.
- Claude's own VPS access is read-only unless Aman approves a specific change.
- Never restart Docker, reboot the VPS, or edit the three projects as part of this work.
- Run `host/health.sh` before and after every VPS change, once it exists.

## Privacy

- No passwords, keys, tokens or the VPS IP address in this repo.
- The GitHub repo, `forever-cloud`, is public. Anyone can read what is pushed, including these notes.

## End of a session

- Update `docs/progress.md`: what is done, the current step, what is next, open problems.
- Add to `docs/decisions.md` if something was decided.
- `docs/journal.md` is Aman's. Don't write in it.
