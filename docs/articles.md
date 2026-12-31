# Articles («مقالات»)

## Reader format from 4.0.0

The article opens in a full-screen RTL reader with its own progress line and toolbar. Scrolling forward hides the toolbar; scrolling back restores it. The الف button adjusts body size, Arabic size, line spacing and page color. Reset follows the app theme. Preferences, per-language reading positions and bookmarks are local to the installation. Saved articles can be filtered from the articles list.

The bundled artwork uses region decoding of the two approved 1254 × 1254 reference sheets in res/raw. Only the day/night panorama and thumbnail rectangles are displayed; UI text and controls are native. Admin cover images take priority. Related articles rank shared title words, breaking ties in feed order. Copying an Arabic block copies the original Unicode, without the following source.

The public feed always includes plain `content` for sharing, older readers and offline caches. An optional ordered `blocks` array contains {type, text}. Supported types are paragraph, heading, subheading, arabic, quote, bullet and source. Unknown block types or missing blocks fall back to the full plain body. Local translations never inherit blocks from a different body.

The admin form defaults to plain text. In formatted mode, select a line or several lines and apply a style. Markers are editor-only. The reader uses Amiri Quran for Arabic and retains its exact Unicode text. Legacy text keeps its line order, with conservative visual styling for standalone vocalized passages, quotations and section labels. A leading exact duplicate of the title is hidden in the reader only.

Roll out the nullable formatted_source migration before enabling the updated API and admin editor. Existing rows need no conversion. If another editor changes the plain content, the API ignores stale formatting.

Articles are written and managed in the admin panel (`/admin/articles`: list, write, edit, publish or unpublish, delete). They come from the API, not from the app bundle.

- **Source:** `GET https://api.adhkar.ir/api/app-articles` returns every published article, newest first, in one response with an `ETag`. Each item maps to an article:
  - `slug` becomes the article id;
  - `title` and `content` are used as is;
  - `excerpt` becomes the summary, falling back to the first 140 characters of the content.
  - The author shows as «اذکار نور». Reading time is estimated from the word count. Older HTML content is converted to plain text.
- **Speed:**
  - The app warms the cache in the background at launch.
  - The last response is kept on disk (`articles` shared preferences) and parsed in memory, so the list appears instantly and nothing is re-parsed.
  - Opening the screen refreshes quietly, with no progress bar over cached articles.
  - Refreshes are skipped for 10 minutes after a check, and otherwise send `If-None-Match`, so an unchanged list returns a small 304.
  - Pull down or tap «تلاش دوباره» to bypass the ten-minute window. A failed manual refresh keeps cached items and shows a short error.
  - The optional HTTPS coverUrl appears in both the card and the reader. In the admin form, upload a 16:9 image or choose a background and apply the title design before saving. Saving text alone retains the current image.
  - The cache from the older `/api/posts` endpoint is still read until the first new response replaces it.
- **No cache yet:** a centred spinner shows while loading. Then either the list appears, or «هنوز مقاله‌ای منتشر نشده است.», or a friendly Persian error with «تلاش دوباره».
- **Arabic:** translations for the seeded articles are keyed by slug in `ui/language/ArabicArticles.kt`. Other articles show as published.
- **Seeded content:** the backend `AppArticlesSeeder` publishes two sourced articles (`virtue-of-remembering-allah`, `sayyid-al-istighfar`).
