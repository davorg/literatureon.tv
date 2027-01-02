# Working in this repository

Read [README.md](README.md) for the build, catalogue schema, and verification steps.

- Build from the repository root with `LIT_DB_FILE=db/literature.db PERL5LIB=lib perl bin/build`.
- Make site changes in `in/`, `tt_lib/`, `static/`, `lib/Literature/`, or the catalogue database as appropriate. Build locally to preview changes. GitHub Actions generates and publishes `docs/` from the committed inputs.
- Use a copy of `db/literature.db` to test database changes. The split SQL exports can fail on restore, and `bin/load_ddl` deletes its target.
- Treat stored slugs as public URLs. Check for collisions and review stale generated paths if a URL is intentionally removed or changed.
- Keep the optional local IMDb import files out of unrelated builds and commits. The ordinary build requires neither the IMDb dataset nor OpenAI credentials.
