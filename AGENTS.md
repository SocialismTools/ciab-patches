# AGENTS.md

Rules for AI agents working in this repository. README.md describes how it works.

- A patch file is destined for upstream. Its commit message follows upstream's conventions
  (conventional commits for OpenCloud) and carries `Assisted-by: AGENT_NAME:MODEL_VERSION`.
  Never put `Co-authored-by` for an AI tool or `Signed-off-by` in a patch; the build rejects both.
- Never open, comment on or push to an upstream issue or pull request unless a person has reviewed
  the content and asked for it. Never force-push a branch that has an open upstream pull request.
- When a patch stops applying or its test fails, fix the patch, not the test. Show the reviewer
  `git range-diff` between the old and new patch.
- Never edit `work/`; it is rebuilt by `scripts/apply.sh`.
- After changing anything under `patches/`, run `scripts/status.sh`.
- Production runs from a clone of this repository, but a merged change reaches it only when a person
  applies it there. Applying anything to production needs a person's go-ahead.
