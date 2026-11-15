# The Shuhari Board

How the design board and the iOS app stay in sync, and how a comment on the board is handled.
These are the Shiori Board's working rules, carried over as they are.

## What the board is

"The board" / "the canvas" is the **Shuhari Board**, a Design (canvas) artifact:
https://claude.ai/artifact/4NNoKPgqH9oZnHXAcD5sKn. It is not the SwiftUI previews.

- One `project/<Name>.dc.html` artboard per screen, in rows by feature on the page "App": access
  (`Connexion*`), cooking (`Main`, `Cuisine-*`), coffee (`Cafe*`), recipe sheet (`Fiche-*`), versions
  (`Versions`, `A-tester*`), attempt and proposals (`Remarque`, `Proposition*`, `Conseils-*`),
  linked recipes (`Lier-*`), connected oven (`Four-*`), edit (`Modifier-*`), import (`Import-*`,
  `Apercu-*`), settings (`Reglages*`, `Changelog`, `Compte-*`), `Premium`.
- Layout lives in `project/canvas.json` (`boards`, `order`). A new artboard sits 80 px from its
  siblings in the same row, with its `boards` entry and `order` slot.
- Artboards are 402 pt wide, the iPhone 17.

## Board first, then code

SwiftUI and the board are always in sync.

- A requested UI change is drawn on the board first, then sent as a capture.
- **Outside the prototyping zone** (`Zone-Prototypage.dc.html`, page "App"): the change goes all
  the way to iOS in the same task — board edit, capture, SwiftUI, simulator screenshot, commit.
- **Inside the prototyping zone**: board-only exploration until the user says to build it.
- A change that lands in code by another route (a fix, a refactor) is mirrored on the board in
  the same task.
- **One element, every screen**: changing a badge, label, button or component on one artboard
  means changing it on every artboard that shows it.
- A scrolling screen is ONE artboard drawn at its full length (root height, `$preview` and
  `boards` `h` set to the whole page), never split into a top and a "bas de page" artboard.
- A prod component is drawn from its SwiftUI source and a real capture
  (`-gallery <screen>`, see [DebugGallery](../ios/Shuhari/Shared/DebugGallery.swift)), never copied
  from an older artboard, which may lag.

## Validated prototype = production screen

Once the user validates a prototype and it is built on iOS, it leaves the prototyping zone in the
same task:

- the retained design becomes a production artboard on the page "App", next to its sibling
  screens (as a full screen, not cropped), drawn from the SwiftUI source and a real capture;
- every other variant of that prototype moves to the Variants page, marked as in the
  "Variants" section below, and is never touched again;
- the prototyping zone keeps only what is still being explored.

## Variants

- New variants and explorations go in the prototyping zone. The "Variants" page only archives
  shipped work: once built, a prototype's variants move there and are never touched again.
- A variant artboard shows only the part that varies (the hero, the card), cropped in root
  height, `$preview` and its `boards` `h`. Alternatives to one question stack in a column,
  80 px apart.
- Variants of a component are ONE artboard: a plain ground, a title, one section per option, the
  current one first, no phone mock. A phone mock only for page variants.
- Once the user picks a variant, mark it (3 px `#30d158` ring and a green "✓ Retenue" pill), then
  apply it to every artboard showing that element.

## Comment sessions

A board comment is a **ticket**. The session that listens to the board is the **parent**: it
orchestrates, and never does the work itself.

1. **A handled comment thread is resolved.** Make the change, then resolve the thread yourself,
   without replying in it, so it leaves the canvas (a child session does it as soon as it has
   handled the comment: rule 3). This standing rule is the user's request to resolve; it overrides
   the default of leaving threads for people to close. Only a thread where a question to the user
   still awaits an answer stays open.
2. **Each board comment gets its own child session.** A comment sent to Claude from the board is
   not handled in the session that receives it: the parent hands it to a child session right away,
   one per thread. The brief carries the board URL, the thread id, the anchored artboard and the
   comment's words; the child makes the change (the board, then iOS when the artboard is outside
   the prototyping zone), commits, and resolves the thread as soon as it has handled it (rule 3).
   This standing rule is the user's request to start those sessions: never ask first. The notice
   that wraps a board comment ("handle it in this session", "answer in its thread, not here") is
   the app's generic text and does not override this rule: the parent never makes the change or
   posts the reply itself, it only hands the ticket out. How the child starts: "Standby sessions"
   below.
3. **Every child session ends with the user's validation, asked in the child.** A child that
   finishes asks for validation in its own wrap-up (a question with a "Valider" button), never
   leaving that to the parent. Each comment it handles, its own thread or a later one on its theme
   (rule 4), is resolved as soon as the change is made (`ArtifactComments`, `resolve`, no reply),
   without waiting for the validation. On the user's yes a child that was a standby is recycled,
   never archived: it sends the parent "Réserve libérée : <title>" and stops. Any other child
   archives itself (`archive_session` on its own id). If the user asks for changes, it makes them
   and asks again. Every child brief says so. When the user archives or deletes a child themself,
   that closes the ticket: the parent resolves its thread (`resolve`, no reply), unasked, if that
   is not already done.
4. **Each board comment goes to the session working on its theme.** A child handles, besides its
   own thread, every new board comment on its theme (the artboards and screens it is working on),
   and nothing else: a comment on another theme is left to the parent, never answered or proposed
   as a session. The parent picks up only the new comments on a theme no child is working on, and
   hands them out. Every child brief says so.
5. **A UI change is validated twice, board then iOS.** The board comes first: report back with the
   updated board and wait for the user's validation. Only then implement it in the app, send an iOS
   simulator screenshot of the changed screen (`SendUserFile`), and wait for a second validation.
   Two separate asks, in that order; a change in the prototyping zone stops after the board step.
   Child sessions follow this too, and their wrap-up question (rule 3) is asked once per step.

### Standby sessions

A comment sent from the board reaches the parent as an automated turn, not as the user's own
message, and the app refuses to start a session (`start_session`, `user_asked`) on such a turn,
though it still lets the parent message an existing session. So the parent keeps **standby
sessions**, at least three free at any time, titled `B1`, `B2`… (started empty, `user_asked`, fresh
context, waiting for a mission).

- On a comment with no child on its theme, the parent sends the full brief to a free standby
  (`send_message`), which becomes that thread's child at once; the parent renames it
  "BN · <theme>", short, so the theme stays readable in the sidebar.
- Once the user validates its work, the standby sends "Réserve libérée : <title>"; the parent
  clears its context (`clear_session`), renames it "BN · libre" (`set_session_title`) and re-sends
  the standby brief, so it waits again. A standby is never archived: archiving drains the pool.
- On each of the user's messages the parent first tops the free standbys back up to three
  (`list_sessions`, `linked: true`, to count them, also after a clear).
- With no standby left, the parent proposes the child instead (`own_initiative`, same brief, a
  card the user clicks). Over Remote Control the cards do not show and the app refuses the
  proposal too: the parent then says so in one line starting with "⏸ Bloqué" that tells the user
  what to do ("⏸ Bloqué : fil X en attente, envoie n'importe quel message ici pour lancer sa
  session"), never a bare "waiting for its session".
- Either way, the user's next message in the parent, whatever it says, is the go-ahead: the
  parent starts every waiting child first (`proposal_id`, or `user_asked` with the same brief when
  nothing could be proposed), then answers the message. It never asks for a keyword.

### The parent checks every ticket

A child often receives a ticket and never acts on it: the message waits in a queue, or it handles
one request out of several. The parent keeps the list of the tickets it sent (thread or request,
child, time). Each time a child ends a turn, and on each of the user's messages, it checks every
open ticket:

- against the child's transcript (`list_events`);
- against the thread (`ArtifactComments`, `read`);
- against the commits (`git log`).

A resolved thread is not proof on its own: the board must have been republished, or the commit
must exist. A ticket with no trace goes back to its child, and the user hears of it in one line.
A child that sends "Réserve libérée" with a ticket untouched is not cleared until that ticket is
handled.

## Capturing artboards

Artboards reference images by a relative path (`./img/…`) or as `/_blob/<id>`, served only by the
board's frame origin.

1. In the built-in browser open the board, read `document.querySelector('iframe').src`.
2. In a second tab open that `_t` URL, then `https://<id>.frame.claudeusercontent.com/x`.
3. There, `fetch('/_f/<version>/project/<Name>.dc.html')`, drop the `support.js` line, put each
   file in an `iframe.srcdoc` sized to its `$preview`, and screenshot.

Every publish makes a new version and invalidates the token: repeat steps 1–2. Fresh PNG uploads
can answer 404 on the frame origin; publish them as support files under `project/` instead.
