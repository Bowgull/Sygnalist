# The Mac and the phone

The Mac decides, the phone shows and taps. Every request goes to `https://<the Mac>/jobs/...` over Tailscale, which
says who is asking. Taps also carry `X-Job-Hunt: 1`. Checked against the helper's own code on 2026-12-21: the files in
`Fixtures/` are its real answers to made-up data.

## Reading: `GET state?app`

JSON, not trimmed (`state` alone is the widget's, 16 KB at most, and has no people or emails). Times are ms since 1970.
0, null and missing all mean "not known". Only the ones marked *always* have to be there.

| Field | What |
|---|---|
| `at` *always* | when the Mac answered |
| `needs[]` *always* | cards that wait on him, in the Mac's order inside each kind |
| `fresh[]` *always* | new jobs, in the order to show them (the Mac sorts, the phone never does): `id`, `company`, `role`, `pay`, `where`, `posted`, `how`, `why`, `url`, `logo`, `source`, `agency` |
| `pipeline` *always* | `counts{}` and `stages{}` of rows. `toApply` holds bare ids, not rows |
| `next` | the next interview: `company`, `role`, `at`, `joinUrl`, `who`, `about`, `stories[]`, `ask[]` |
| `later` | the interviews after `next`, soonest first, up to 5: `company`, `role`, `at`, `who` |
| `folk[]` | people he asked or knows: `id`, `name`, `title`, `co`, `home`, `state` (asked, yes, wrote, back), `logo`, days `asked` `yes` `wrote` `back` `answered`, words `text` `reply` `answer`. Companies that said no or were dropped are already left out. Anyone past `asked` at a company with no application makes it a company of its own, "Talking" on the pipeline |
| `line` | what the Mac is on and what waits: `rows[]` of `id` `k` `t` `s` `logo` `typical` `t0`, `paused`, `stopping`. The one running is first and the only one with `t0` (when it began) |
| `agencies[]` | who finds him jobs, last spoke first: `k` ("ag" and a key), `name`, `logo`, `signed`, `at`, `folk[]` of `name` `title` `at`, `jobs[]` of `k` `name` `role` `logo` `at`, `story[]` of `at` `t` `them` |
| `mail[]` | emails from a company: `co`, `at`, `from`, `text` |
| `preparing[]` | what the Mac is making: `id`, `title`, `kind`, `status` (queued, preparing, failed), `started`, `typical`, `error`, `logo`, `read` (a new message he tapped) |
| `talks{}` | by company key: rows of `who` (you, claude), `text`, `at`, `on`, `failed`, `say` |
| `scan` | `status`, `step`, `steps[]`, `of`, `found`, `started`, `finished`, `typical`, `stopping`, `error` |
| `linkedin` | `note` when paused, `wait` when pacing |
| `queueWait`, `settings{}`, `done[]`, `weather`, `tod`, `mailAt` | as named |
| `marks` | true once the Mac remembers tap marks (see below). **Not sent yet** |

**A company's key** is its name in lower case with only a-z and 0-9 left. `home` on a card or a person, `co` on an email
and the keys of `talks` are all this.

**A card**: `id`, `title`, `line`, `kind`, `url`, `logo`, `co`, `home`, `who` (the person, or empty), `coName`. Then by kind:
- `reply`, `accepted`, `followup`: `draft`, `wrote`, `to`, `from`, `via`, `send{state, error}`
  - **A message starts unread.** `kind` reply, `line` "Messaged you on LinkedIn", `unread: true`, `at` (when it came, ms, may be
    missing), no `draft`, no `wrote`. The phone shows a slim row, and a tap on it posts `retry {id}`: the Mac reads the
    conversation and drafts an answer. While it does, the card is in `preparing` with `read: true` (queued, then preparing) and
    stays where he tapped it. It comes back with `wrote` and `draft`, and Approve. If it couldn't be read the card stays in
    `needs`, still `unread`, with the reason in `note`, and the row works again.
  - No `draft`, no Approve, ever. Change writes one by hand. `url` (https only) is for opening it himself, behind "...".
  - An `accepted` card may have no `wrote`.
- `invite`: `send{state, error}`
- `people`: `people[]` of `name`, `title`, `url`, `why`, `note`, `state` (ready, queued, sending, sent, failed, no), `error`; and `pick`
- `resume`: `pdf`, `answers[]` (below), `gaps[]`, `ok{pdf, answers}`, `sha{pdf, answers}`, `account`, `noLink`,
  `computer{state, why}`, `apply{state, why, left[], final, block, sure}`
- a reply that offers times: `slots[]` (ms, soonest first, 12 at most), `book` (their booking page, https), `slot` (the one he picked)
- a resume whose form asks for a cover letter: `cover{ok, text, file}`. It waits for his yes like the resume and answers
- a kind the phone doesn't know is a plain row

**Due**: `due[]` of `id`, `co`, `name`, `logo`, `kind` (take, reply, test, code), `what`, `from`, `said`, `at`, `url`, `code`.
A code shows only while it works. Anything else shows until Done or two days past `at`.

**New jobs** may carry `age{first, from, reposts}`, `repost{first, n}` and `cover` (its form asks for a letter). A first date
nobody shows is "unknown", never a guess.

**Talk rows** may carry `q` (the prep question: "say:1", or "know"), `as` (Claude playing that person) and `use` (a line he can keep).

**An answer**: `q`, `a` when the Mac is sure, else `guess` and `why`. `own` means he writes it, with no guess. `pick[]` are the form's
choices, `many` means several (sent as "A; B"), `loose` means Yes or No but he may type his own. A guess never counts until his yes.

`apply.block`: captcha, code, signin, paused, before, chrome, question, closed. Any other word is a plain stop with its `why`.

**A pipeline row**: `id` (only while the Mac works on it), `company`, `role`, `status`, `at`, `url`, `logo`, `pay`, `where`, `why`,
`how`, `posted`, `quiet`, `sent` (the day he applied), `viewed` (when they opened his application), `cv` (the resume that went), `rounds[]` of `at` `who` `note` `went` `joinUrl`,
`prep{about, stories[], ask[]}`.

**A no is never shown.** `closed` rows are dropped while reading, so no screen can get at them.

One broken row never hides the others. Lists that a tap points into by place (`people`, `answers`, `rounds`) are read
whole or not at all.

## Prep: `GET prep?co=<key>`, `GET learned`

`{"prep", "mine", "making", "learn"}`. `prep` is one interview's sheet: `n`, `who`, `title`, `how`, `keep[]`, groups `ask`, `say`,
`usual`, `know` as `[name, gold, items]`, `ans[]` and `usualAns[]` as `[open with, story key, land it]`, `story{key: [hue, icon
path, name, number, beats[], proves]}`, `intro{sub, tags[], first[], co, people, path[], words[]}`. `mine` keeps his marks by
part: `order[]`, `lit{i: 1 to 3}`, `txt{i}`, `q{i}`, `lead[]` (null until he touches a ribbon). `learn[]` is what the Mac noticed
and asks to keep. `GET learned` is `{"items"}`: waiting and kept. The full shapes are the Mac's own notes on the prep endpoints.

## Pictures

`GET logo/<key>.png`, and `GET file/<id>.png` for the first page of the resume named `/jobs/file/<id>.pdf`. The phone
fetches nothing else the Mac names.

## Tapping: `POST <path>`

At most 64 KB of JSON.

| Path | Body |
|---|---|
| `apply` (make a resume), `skip` | `{"id"}` |
| `approve`, `applyforme`, `atcomputer` | `{"id"}` |
| `retry` | `{"id"}`: something the Mac couldn't make, or an unread message |
| `okresume` | `{"id", "seen"}`: `seen` is the card's `sha`, so a yes only counts for what he saw |
| `okanswers` | `{"id", "seen", "texts"}`: every answer in the Mac's order. All of them or none: 200 only while `sha.answers` is still `seen` and each choice is one of the form's |
| `change` | `{"id", "text"}` |
| `ask` | `{"id", "co", "text"}`, id `job` when it is about the company and not a card |
| `person` | `{"id", "i", "what": "add" or "no"}` |
| `invite` | `{"id", "what": "accept" or "pass"}` |
| `act` | `{"id", "what": "later", "done" or "drop", "title"}` |
| `line` | `{"what": "pause" or "start"}`, `{"what": "next" or "out" or "stop", "id"}`: 409 once that row ran or left. Stop is only for the one running, next and out only for the rest |
| `round` | `{"co", "what": "next", "wait" or "off"}`, co is the key |
| `note` | `{"co", "n", "text"}`, n counts from 1 |
| `time` | `{"co", "at", "who"}` |
| `settings` | `{"key", "value"}` |
| `scan`, `stop` | `{}`, or `{"resume": true}` for a stopped scan |
| `ask` about the prep | `{"id": "job", "co", "text", "prep": {"w", "i"}}`, i left out for the whole sheet |
| `prepmine` | `{"co", "w"}` and one of `order[]`, `lit{i, n}`, `txt{i, text}`, `q{i, text}`, `lead{i, on}` |
| `prepq` | `{"co", "do": "pass", "w", "i"}`: a spare takes its spot |
| `learn` | `{"id", "do": "keep" or "forget"}` |
| `slot` | `{"id", "at", "text"}`: sets the draft and sends nothing. His Approve after it is the send, held against those words |
| `due` | `{"id"}`: done |
| `cover` | `{"id"}`: yes to the letter as he read it |
| `addiv` | `{"co", "who", "at", "how", "link"}`: how is Video, Phone or In person |

200 is done. 400, 404, 409 and 413 are a no: it is not sent again. 403 means the Mac isn't sure who is asking: nothing ran.
Anything else, or no answer: it may have run.

## A tap runs once

The phone writes a tap down before it sends it, and writes "tried" on it before it leaves. Then:

- It never got out (no signal, no such host, 403): it waits and goes again.
- No answer came: it may have run. It goes again, and the Mac's own checks turn a repeat away (the job is already taken, the
  message is already on its way). A no to a second try counts as done.
- Three have no such check on the Mac, or would hit something new. The phone reads the state first and only sends if it still
  has to: a question already in the talk, a scan that already began, an interview number that already ticked.
- A yes to words, a person or an answer is held against what the Mac has now. If it changed, it is not sent and he is told.

Send, apply, put away and "not moving on" wait 10 seconds on the phone first, so Undo never needs the Mac.

A scan or stop that couldn't reach the Mac in 30 minutes is dropped. Any other tap waits up to 24 hours, then comes back to
him. It is never dropped quietly.

**Better, when the Mac can:** every tap carries `X-Tap: <mark>`, made when he tapped and never changed. If the Mac keeps each
mark's answer for 3 days, gives it again without running the tap again, and sends `"marks": true` in the state, the phone
trusts that instead of looking first.
