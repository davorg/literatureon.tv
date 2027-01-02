# Literature on TV

Literature on TV is a static catalogue of literary works and their screen adaptations. Readers can browse by author, work, character, production, or actor. The catalogue includes works by Jane Austen, Anne Brontë, Charlotte Brontë, Emily Brontë, Charles Dickens, and William Shakespeare. Empty cast and adaptation sections are common with the current data.

## Build and preview

Run from the repository root with Perl 5.38 or later. The deployment workflow uses Perl 5.42. Install the build dependencies from [`cpanfile`](cpanfile).

```sh
cpanm --installdeps .
```

Set the database and module paths explicitly for a build:

```sh
LIT_DB_FILE=db/literature.db PERL5LIB=lib perl bin/build
python3 -m http.server 8000 --directory docs
```

Open `http://localhost:8000/`. Serve `docs/` at the root because site links and asset paths start with `/`. The build reads local files and needs no API key. The browser loads Bootstrap, fonts, analytics, and Amazon product images from external services.

`docs/` is ignored by Git. A local build writes into the existing output tree, so start with an empty output directory when checking removed or renamed pages.

## Deploy

The [Pages workflow](.github/workflows/pages.yml) builds from a clean checkout, uploads `docs/` as a Pages artifact, and deploys pushes to `main`. It can also be run manually from the Actions tab.

To migrate from branch publishing, set **Settings → Pages → Build and deployment → Source** to **GitHub Actions** before pushing the commit that removes the checked-in output. Keep the custom domain set to `literatureon.tv` in Pages settings. The build copies [`static/CNAME`](static/CNAME) into the output, and GitHub Actions deployments use the domain configured in Pages settings. [GitHub Pages publishing sources](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site)

## How the site fits together

| Path | Role |
| --- | --- |
| [`bin/build`](bin/build), [`lib/Literature.pm`](lib/Literature.pm) | Build entry point and generator. It renders the home page, the five section indexes, one detail page per row, and the XML sitemap, then copies `static/` into `docs/`. |
| [`lib/Literature/Schema.pm`](lib/Literature/Schema.pm), [`lib/Literature/Schema/Result/`](lib/Literature/Schema/Result/) | DBIx::Class schema and result classes. `get_schema` connects to the SQLite file named by `LIT_DB_FILE` and uses strict Unicode string handling. Result classes define relationships, JSON-LD fields, and page helpers. |
| [`in/`](in/), [`tt_lib/`](tt_lib/) | Template Toolkit inputs. Plural templates render section indexes, singular templates render detail pages, and `index.tt` renders the home page. `tt_lib/page.tt` is the active Bootstrap 5 layout. `in/sitemap.tt` renders without the layout. |
| [`static/`](static/), [`docs/`](docs/) | Source assets and published output. The active stylesheet is `static/css/litontv.css`. Author portraits live at `static/images/authors/<slug>.png`. `tt_lib/header.tt`, `tt_lib/footer.tt`, and `static/css/style.css` belong to an older layout. |

The generator passes result sets to index templates and row objects to detail templates, where relationships supply the cross-links. Detail pages live at `/<section>/<slug>/` and are stored as `docs/<section>/<slug>/index.html`. The sitemap uses the same routes and stamps every entry with the local build date.

The build exports eligible Amazon ASINs from related work and production records to `docs/data/products.json`, keyed by canonical page path. The [sidebar script](static/js/products.js) reads that file and selects up to three products on each page load. The sidebar stays hidden if the page has no products or the script cannot load the data.

Production lists, actor roles, character casting histories, and cast matrix columns run oldest first. Within a release year, versions with exact dates come before versions known only by year. Authors’ works and characters’ appearances follow publication date, with undated works last. Name and title indexes are alphabetical, and production casts are alphabetical by character, then actor. The homepage’s recent productions run newest first.

[`lib/Literature/PageMetadata.pm`](lib/Literature/PageMetadata.pm) supplies canonical URLs, descriptions, social tags, and JSON-LD to the shared page wrapper. The home page describes the site, section pages describe collections, and detail pages nest catalogue entities from the corresponding result classes.

## Maintaining catalogue data

The build reads [`db/literature.db`](db/literature.db). To test a catalogue edit on a copy, use the SQLite CLI from the repository root:

```sh
scratch_db=$(mktemp -d)
sqlite3 -readonly db/literature.db ".backup '$scratch_db/literature.db'"
export LIT_DB_FILE="$scratch_db/literature.db"
export PERL5LIB=lib
```

Point your editor or import command at that copy, then run `perl bin/build` to render it. Building from the repository root still writes to `docs/`. For a baseline build with an isolated output tree, extract the tracked checkout using `git archive HEAD` into a temporary directory and run the build there. If you are testing uncommitted source changes in isolation, copy the relevant inputs into that directory first.

- `Author` and `Work` are linked through `AuthorWork`. `Character` and `Work` are linked through `CharacterAppearance`.
- For catalogue progress counts, a work with any `CharacterAppearance` rows counts as researched. Characters can be catalogued from the source work before any productions are listed.
- Every `Production` belongs to a `Work`. A missing production title falls back to the work title. Use `Film` or `TV Series` for production types that map to JSON-LD. A work type is `Book` or `Play`.
- Set `Work.no_known_screen_adaptation` to `1` when research turns up no film or television adaptation. With no productions listed, the work page distinguishes this from an empty catalogue entry. If a production is added, the page shows the production list.
- `Production.release_date` records the first documented regular public release or broadcast as a `YYYY-MM-DD` date. Leave it blank when the day is unknown. The home page shows up to three dated productions, newest first, and excludes future releases.
- `ActorRole` links an actor, production, and character, with all three forming its primary key. Set its optional `name` when an adaptation renames the character, such as Lalita Bakshi for Elizabeth Bennet in *Bride and Prejudice*. Cast links still point to the shared character page. A cast import should also link each character to the production's source work through `CharacterAppearance`. `WorkProduct` and `ProductionProduct` hold Amazon ASINs.
- Slugs are stored public URL identifiers. Populate them for new rows and check uniqueness within each section before building. [`util/make_slugs`](util/make_slugs) fills SQL `NULL` slugs from names or titles, using `title_year` for productions. It does not detect collisions or fill empty strings. Preserve existing slugs when editing display names unless a URL change is intended.
- The SQLite schema allows missing birth dates. Actor and author JSON-LD omit dates when absent. Author portraits resolve by slug, so check the image when adding an author.

The Brontë portraits are generated woodcut illustrations based on public-domain likenesses. [Charlotte by George Richmond](https://commons.wikimedia.org/wiki/File:Charlotte_Bront%C3%AB_by_George_Richmond,_1850.png), [Emily by Branwell Brontë](https://commons.wikimedia.org/wiki/File:Emily_Bront%C3%AB_by_Patrick_Branwell_Bront%C3%AB_restored.jpg), and [Anne by Charlotte Brontë](https://commons.wikimedia.org/wiki/File:AnneBronte.jpg).

### Database exports and schema changes

The build uses [`db/literature.db`](db/literature.db). The checked-in [DDL](db/literature.sqlite.ddl) and [data](db/literature.sqlite.data) provide text snapshots for inspecting schema and catalogue changes.

`bin/dump_ddl` and `bin/dump_data` overwrite those exports. A fresh split export from the current database also has a restore problem with the tested SQLite CLI. The schema dump includes `CREATE TABLE sqlite_sequence`, which `bin/load_ddl` cannot replay because SQLite reserves that internal table name. Use SQLite `.backup` for a database copy or a full `.dump` for a portable SQL export. Both preserved all rows in round-trip checks. `bin/load_ddl` deletes the database named by `LIT_DB_FILE` before loading its schema, so point it only at a disposable path.

For schema changes, inspect the live schema with `sqlite3 -readonly db/literature.db .schema` and keep the database and result classes aligned. The result classes have marked generated sections and handwritten methods after the checksum marker. [`db/dbic.conf`](db/dbic.conf) points `dbicdump` at `db/literature.db` and writes to `lib/`. Try regeneration on a copy and review the diff for custom relationships, Moose configuration, and helpers before using it in the working tree.

### One-off import and enrichment tools

- Tracked [`data/`](data/) JSON files contain adaptation and cast research in several shapes. The build does not read them, and there is no tracked importer for them. `data/our_mutual_friend.json` fails a strict JSON parse in the current checkout.
- Most scripts under [`util/`](util/) date from the MySQL version. The MySQL build, dump, and diagram scripts reference files removed from the repository. `util/make_slugs` uses the current SQLite connection.
- [`bin/describe_person`](bin/describe_person) fills missing actor biographies and [`bin/describe_work`](bin/describe_work) fills missing work synopses. Each updates up to 20 rows per run and skips any defined value, including an empty string. The synopsis script expects a linked author and uses the first one. Both scripts use `OpenAPI::Client::OpenAI`, `OPENAI_API_KEY`, and the model configured in the scripts. Review generated text before publishing. The normal build only reads the stored text.
- Some working copies may contain an untracked IMDb experiment (`load_imdb`, `load_prod_imdb`, `imdb.conf`, `imdb.ddl`, `lib/IMDB/`, `imdb_data/`, `imdb.db`, and `data/prod_imdb.json`). The raw TSV files and IMDb database can occupy many gigabytes. The tracked build requires none of them. IMDb links on the site use IDs stored in the catalogue database.

## Verify a change

Start with a full build, then use the preview to verify the affected pages.

1. For data edits, run `sqlite3 -readonly "$LIT_DB_FILE" 'PRAGMA integrity_check; PRAGMA foreign_key_check;'` after setting `LIT_DB_FILE`. Expect `ok` and no foreign-key rows. Also check that changed rows have unique, nonempty slugs in their sections.
2. Open `/works/pride-and-prejudice/`, `/productions/pride-and-prejudice_2026/`, and their linked author, character, and actor pages. These exercise the main relationships, stored prose, and layouts. Check the affected section index as well.
3. Check `docs/sitemap.xml` for changed routes, parse the JSON-LD on affected detail pages, and check local links and assets.
4. Review `git status --short` and `git diff --stat` for changes to the build inputs. For layout changes, check a detail page at desktop and narrow widths.
