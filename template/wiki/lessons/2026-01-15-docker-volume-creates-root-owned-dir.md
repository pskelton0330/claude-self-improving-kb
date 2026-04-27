---
type: lesson
date: 2026-01-15
severity: medium
systems: [example-app]
promoted_to_hot: false
---

## Symptom

After `docker compose up -d` on a fresh checkout, the app container exited immediately with `EACCES: permission denied, open '/data/cache.json'`. The host-side `./data/` directory had been created automatically by Docker on first run — but it was owned by `root:root`, so the non-root user inside the container (uid 1000) couldn't write to it.

## Root cause

When a bind-mount source path doesn't exist on the host, Docker creates it as `root:root` (the daemon's uid). The container's process runs as a different uid (1000 in this app), and silently fails to write. This only bites on first run — once the directory exists with correct ownership, subsequent runs work fine, which makes the bug appear flaky.

## Fix

Pre-create the directory in the repo with a `.gitkeep` so Docker never has to create it:

```sh
mkdir -p data
touch data/.gitkeep
git add data/.gitkeep
```

Or, in `docker-compose.yml`, switch from a bind mount to a named volume so Docker manages ownership inside its own volume tree:

```yaml
volumes:
  - app-data:/data    # was: ./data:/data
volumes:
  app-data:
```

The `.gitkeep` approach is simpler when you actually want host-side visibility (logs, debugging). The named volume is cleaner when you don't.

## Prevention

- Any bind mount source path that doesn't already exist in the repo should have a `.gitkeep` so it's checked in with correct ownership from the start.
- Add `mkdir -p` lines for runtime data dirs to the Dockerfile's `USER` block — that way the dir is created inside the image with correct ownership before the container starts, regardless of what the host does.
- Smoke test on a *fresh* checkout in CI, not just on the dev's already-warmed-up local repo. The bug only appears on first run.

## References

- [[example-app]]
- Docker docs: [bind mounts vs named volumes](https://docs.docker.com/storage/volumes/)
