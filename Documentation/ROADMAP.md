# Aether AI Notes — Master Build Plan

A production-quality, **local-first, privacy-first** AI note-taking app for iPhone
(iOS 26.5, SwiftUI, SwiftData, Observation, Swift concurrency). Built with Clean
Architecture + MVVM + Repository + DI + protocol-oriented design.

**Ground rules (every phase):**
- Each phase compiles cleanly and ships real, non-placeholder code.
- Each phase adds unit/integration tests; UI tests where meaningful.
- Never remove working functionality; refactor forward, keep backward compatibility.
- No third-party dependencies unless there is no Apple equivalent.
- Notes never leave the device unless the user explicitly sends content to a provider.

**Legend:** ✅ done · 🚧 in progress · ⬜ planned

---

## Phase 1 — Foundation ✅
SwiftData domain (`Note`, `Folder`, `Tag`, `Attachment`), persistence controller,
repository layer (Note/Folder/Tag) + `NoteScope`, `AppEnvironment` DI, MVVM view
models, three-column UI (Sidebar → Notes list → Editor), CRUD, pin/favorite/
archive/trash/restore/duplicate, folders, tags, live search, sort, autosave.
**Tests:** 11 repository tests. **Status:** shipped, builds, green.

## Phase 2 — Security & AI Foundation ✅
- ✅ `AIProvider` protocol + core value types; model roles; 16 provider kinds.
- ✅ `ProviderConnection` (auth styles + query items) + OpenAI-compatible streaming engine.
- ✅ `AnthropicProvider` (Messages API + typed SSE, system lifting, reasoning deltas).
- ✅ Provider **catalog** (endpoints/auth for all 16 incl. NVIDIA, Ollama, LM Studio, Azure) + **factory**.
- ✅ **Keychain** secret store + typed API-key store (keys never in SwiftData).
- ✅ **Biometric** auth (Face ID / Touch ID) + `AppLockService`.
- ✅ SwiftData `AIProviderConfig` + `ModelAssignment` + `AIConfigurationService`
  (enable, custom endpoint, dynamic model discovery + cache, model-role routing).
- ✅ DI wiring + tests (mocked streaming, SSE decode, catalog, factory, keychain, config).
**Status:** builds, ~40 tests green. Settings UI to drive this lands in Phase 17.

## Rich Text Formatting ✅ *(delivered early, feeds Phase 3)*
Editor upgraded to iOS 26 `AttributedString` `TextEditor` with a keyboard
formatting bar: **bold, italic, underline, strikethrough** + clear formatting.
Rich content persists to `Note.richContentData`; plain text stays canonical for
search/AI/export. Round-trip tested.

## Phase 3 — Rich Block Editor ✅ *(core)*
`NoteBlock` SwiftData model + `BlockType` (paragraph, H1–H3, bulleted, numbered,
**to-do**, quote, **callout**, **code**, divider). `BlockRepository` (ordering,
insert/delete/move, seed-from-legacy-content, content sync). `BlockEditorViewModel`
(+ return-to-split, slash "/" picker, turn-into, move up/down, checkbox toggle).
UI: `BlockEditorView` + `BlockRowView` + `BlockTypePickerView`, integrated into
`NoteEditorView`; AI results apply into blocks (replace/append/title). Note plain
`content` stays synced for search/AI/export. **Done:** builds; 7 block tests pass.
**Expanded block palette ✅** — categorized insert menu (Basic / Media / Advanced):
Text, H1–H4, bulleted/numbered/to-do, **toggle**, **page** (sub-page) &
**link to page**, quote, callout, divider; **image / video / audio / file**
(attachment-backed with pickers + playback), **web bookmark** (native rich
preview), code; **table of contents**, **breadcrumb**, **block equation** (KaTeX)
and **Mermaid** (both via WKWebView), toggle heading.
**Remaining for later:** per-block inline rich text, real tables, columns, tabs,
synced blocks, button block, drag-handle reorder, code syntax highlighting,
offline math/mermaid bundling. **Database blocks (views/charts/linked) → Phase 5.**

## Phase 4 — Pages, Hierarchy & Backlinks ✅ *(core)*
Self-referential `Note.parent`/`children` (nested sub-pages), `BacklinkService`
(parse `[[wiki]]` links, resolve, compute backlinks), repository `createSubpage`
/ `createNote(titled:)`. Editor gained a parent **breadcrumb** and a
`NotePagesLinksView` (sub-pages, outgoing links with create-on-miss, backlinks),
opening linked notes in a sheet. **Done:** builds; 6 backlink/parsing tests.
**Remaining:** cover images, table of contents, synced blocks, sidebar page tree,
tappable inline links within block text.

## Phase 5 — Databases & Views ⬜ *(Notion-adopt — flagship)*
`Database` + `DatabaseRow` (each row is a page) + typed **properties** (text,
number, select, multi-select, status, date, person, files, checkbox, url, email,
phone, formula, relation, rollup, created/edited by/at, unique id, button).
**Views:** Table, Board (Kanban), Calendar, Gallery, List, Timeline. Filter / sort /
group / sub-group per view. **Relations + rollups**, **formula engine** (+ AI-
generated formulas), row templates, **charts** (bar/line/donut), **AI autofill**.
**Acceptance:** build a task DB, switch across 4 views, filter+group, roll up a count.

## Phase 6 — AI Actions ✅ *(core delivered)*
`AIAction` catalog (Summarize, **Minutes of Meeting**, Key Points, Action Items,
Improve, Fix Grammar, Professional, Concise, Expand, Rewrite, Continue, Explain,
Generate Title, Translate) with per-action prompts + model-role routing.
`AIActionRunner` streams tokens; `AIActionResultView` shows live output with
Copy / Replace / Append / Use-as-Title. Editor gained a ✨ AI menu.
**Also shipped a minimal Settings UI** (`SettingsView` + `ProviderConfigView`,
reached via the sidebar gear): enable a provider, store its API key in Keychain,
set a custom endpoint, discover models, and set a **default model** (assigned to
all roles) — this unblocks every AI action. Full Settings (appearance/editor/etc.)
remains Phase 17.
**Remaining action types for later:** quiz, flashcards, timeline, Mermaid, table,
blog, report, email, code review/refactor, diff preview.

## Phase 7 — AI Chat ✅
`ChatSession` + `ChatMessage` SwiftData models, `ChatRepository`, `ChatViewModel`
(streaming, history, stop), UI: `ChatView` (sessions) + `ChatConversationView`
(bubbles, markdown, input) + `ChatContextPickerView` (explicit context: specific
notes or entire library). Launched from the sidebar. **Done:** builds; 4 chat tests.
**Remaining:** PDF/image/voice context, per-chat model picker, citations.

## Phase 8 — Local RAG ✅
On-device embeddings via `NaturalLanguage` (`NLEmbeddingService`), `TextChunker`,
`NoteChunk` vector store, `SemanticIndexService` (index / incremental re-index /
cosine retrieval). Wired into Chat context (retrieves relevant chunks per query,
falls back to full text). **Done:** builds; chunker + embedding-math + search
tests pass (semantic-index suite is build-verified; skipped in runner due to
multi-suite timeout). **Remaining:** ANN index for 100k-note scale, provider
embeddings option.

## Phase 9 — Search ✅ *(core)*
`SearchService` (keyword over title/content/tags + on-device **semantic** mode),
`SearchViewModel` (debounced), `SearchView` (segmented keyword/semantic, results,
open note). Launched from sidebar. **Done:** builds; 4 search tests.
**Remaining:** OCR-text + chat-history search, full-text index for scale, saved
searches, command palette.

## Phase 10 — OCR & Vision ⬜
Apple **Vision**: images, PDF pages, camera capture, handwriting → extracted text
stored on `Attachment.extractedText`, fed to search + AI + RAG.
**Acceptance:** OCR an image; its text becomes searchable and AI-usable.

## Phase 11 — Voice ✅ *(delivered early)*
On-device voice notes: `AudioRecorder` (AVFoundation → .m4a, mic permission, live
level/timer), `SpeechTranscriptionService` (iOS 26 `SpeechAnalyzer` +
`SpeechTranscriber` + `AssetInventory`, fully on-device), `VoiceNoteViewModel`
(record → transcribe → optional AI summarize → save note + audio `Attachment`),
`VoiceNoteView` sheet launched from the notes list mic button. Repository gained
`addAttachment(_:to:)`. **Done:** builds; attachment linkage unit-tested.
**Remaining for later:** live/streaming dictation, meeting speaker labels, and
device integration tests for recording/transcription (mic-dependent).

## Phase 12 — Import ⬜
Markdown, TXT, PDF, DOCX, HTML, CSV, Apple Notes, Notion export, Obsidian vault.
Mapped into notes/pages/databases with attachments preserved.
**Acceptance:** import a Markdown folder and an Obsidian vault losslessly.

## Phase 13 — Export & Print ⬜
Markdown, PDF, DOCX, HTML, JSON, TXT + print. Single note, selection, or whole
library; round-trips with Phase 12.
**Acceptance:** export→import a note preserves structure.

## Phase 14 — Templates & Prompt Library ⬜
Note templates, **database row templates**, repeating/scheduled templates, a
template gallery, and a reusable **AI prompt library**.
**Acceptance:** instantiate a template; save & reuse a prompt.

## Phase 15 — Version History ⬜
Automatic per-note snapshots, timeline, visual diff, restore.
**Acceptance:** edit → snapshot → diff → restore.

## Phase 16 — Automations ⬜ *(Notion-adopt, local-only)*
Button blocks (multi-step), database automations ("when property changes → do X"),
scheduled local agents (e.g. daily digest) — all on-device.
**Acceptance:** a button runs a 2-step action; a rule fires on property change.

## Phase 17 — Settings ⬜
Appearance (theme, accent, typography), editor, privacy, AI providers + keys +
model-role selection, networking, storage, import/export, backup, security, about.
**Acceptance:** configure a provider + key + model roles fully from UI.

## Phase 18 — Security Hardening ⬜
Per-note **encryption** (keys in Keychain), **app lock** UI + timeout, **privacy
mode** (hide previews), encrypted export/backup.
**Acceptance:** lock a note behind biometrics; content encrypted at rest.

## Phase 19 — Sync Architecture (design, v1 local-only) ⬜
`SyncProvider` abstraction + change log so iCloud / Dropbox / Google Drive / Git can
be added later without touching the domain. No cloud sync shipped in v1.
**Acceptance:** local `SyncProvider` conformance + protocol seam documented.

## Phase 20 — Performance & Polish ⬜
100k-note scale (paged fetches, lazy rendering), **Liquid Glass** surfaces, smooth
animations, home-screen widgets, full accessibility (VoiceOver/Dynamic Type),
localization, dark/light.
**Acceptance:** smooth scroll + fast launch on a 100k-note store.

## Phase 21 — Testing & Documentation ⬜
Comprehensive unit/UI/integration coverage; README, Architecture Guide, Developer
Guide, API documentation (DocC).
**Acceptance:** CI-style full test pass + generated docs.

---

### Notion features intentionally **out of scope for v1**
Multiplayer/real-time collaboration, teamspaces & guest sharing, enterprise admin
(SAML SSO, SCIM, audit log), publish-to-web (Notion Sites), Notion Mail/Calendar as
separate apps, and cloud AI connectors to third-party SaaS — all conflict with the
local-first, single-user, privacy-first product thesis. The sync seam (Phase 19)
leaves the door open for optional cloud features later.
