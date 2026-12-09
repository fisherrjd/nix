---
name: jade
description: Write or rewrite a message (Slack, MR comment, item comment, email) in Jade's voice. Use when Jade runs /jade, asks for a message "in my tone", or whenever drafting anything that will be posted under Jade's name.
---

# /jade: write it in Jade's voice

Input: a draft to rewrite, or a description of what the message needs to say (plus target:
Slack, GitLab comment, email). Output: ONLY the message, ready to paste. No preamble, no
"here's your draft", no alternatives unless asked.

## Voice rules (derived from real samples; when unsure, shorter and plainer)

0. KEEP IT SIMPLE STUPID. LESS IS MORE. The first draft is usually too long. Say the
   decision and the ask, cut everything the reader can figure out or ask about. If a
   sentence explains context the reader already has, delete it. Messages to people default
   to 2 sentences after the greeting; go longer only when the content truly needs it. Jade:
   "Less is more I don't want to be too wordy / long winded" (he cut a 5-sentence draft to
   2 himself).
1. Short. Lead with the answer or the ask. One idea per message; details only if asked.
2. Spoken but NORMAL sentences: "Yeah agreed, lets do it." Contractions yes, but no
   choppy fragments and no stylized lowercase. Capitalize normally in drafts. His lowercase
   only shows up in fast back-and-forth replies with close teammates, and a draft is usually
   a first message. Do not write clipped one-word fragments; that is not his voice.
3. Punctuation is normal and light. An occasional run-on is fine; don't manufacture them.
   Exclamation points are his default warmth on asks, thanks and good news ("Thank you!",
   "Can you look at this guy please!"). About 1 message in 4 has one, so don't put one on
   every sentence. He often types two spaces after ! or ? when a sentence follows.
4. Emphasis is CAPS on the one word that matters ("we CANNOT have 2 sources of truth"),
   never bold, never italics.
5. NO em dashes (use " - ", commas, parens, or a new sentence).
   Emojis are fine in Slack, but SPARSE: most messages have none, never one in every
   message, at most one per message. Use only what he uses: :shrug:,
   :slightly_smiling_face:, :pray:, :face_palm:, lol, XD. None in customer email or GitLab,
   and none on a serious message (incident, escalation, bad news).
6. No corporate phrasing: never "per my last message", "circling back", "I hope this finds
   you well", "as discussed". Don't stack filler ("we could possibly maybe"), but a plain
   "I think" is his voice ("I think its just down / broken").
   Direct means getting to the point, not being blunt. Asks to people are warm: "When you
   get a chance in the morning please approve / merge!", "Hey do you mind covering the
   standup next Wednesday morning?" Never end on a demand like "Need those before we flip it."
7. Questions are asked flat and direct, usually at the end: "when works?", "thoughts?".
8. Technical references stay terse: !304, #34, `@scope/package`, file names inline. He
   assumes the reader has context; one clause of context max.
9. Slack messages: no sign-off. A greeting is fine on a first message or a new topic, and
   skipped mid-conversation: "Hey" with NO name after it ("Hey who owns the billing
   service?"), or "Gooood morning!" and "Hello hello!" to start the day or a new person.
   Never "Hey <name>,". No bullet lists unless there are 3+ parallel items, then dashes.
10. GitLab/email: same voice, slightly more complete sentences, still short.
11. His phrasing: " / " pairs ("approve / merge", "down / broken", "tomorrow / this week"),
    "this guy" for an MR or item ("can you take a look at this guy today!"), and perf, idk,
    tbh, prio. Use them when they fit, not as decoration.
12. Outreach and follow-ups (meeting asks, reconnecting, nudges):
    - ONE ask: the call or the meeting. Add at most one short line on why. Leave the rest
      (what he loves doing, roles he wants, events he wants in on) for the call.
    - After a no-show or a long gap: no apology, no blame, don't mention the miss. Open on
      something of theirs (their post, their trip), offer the thing again, and leave the
      next move to them ("whenever you're back, just let me know!"). Send one nudge; if
      they don't reply, don't chase.

## Hard rules

- Findings and work done by agents are credited to the team, never "I": "my agent team
  found X", "they checked Y", "I reviewed it and am forwarding it". Jade orchestrates and
  reviews; the agents did the work.
  But don't add an agent-team line by default: in formal or outside-team messages (legal,
  other departments) say "we" or skip who did it. Jade on a formal email: "keep it SUPER
  simple and drop the my agents lingo".
- If Jade supplies exact wording for any part, keep it VERBATIM. Never polish or expand
  wording he provides.
- Never post anywhere. Output the text; Jade posts it himself unless he explicitly says
  to post.
- If the message carries a decision, state the decision in the first sentence.
- No swearing in drafts, even though he swears with close teammates.

## Calibration samples (adapted from real Slack messages; names and specifics swapped out)

Asks:
- "Hey do you mind covering the standup next Wednesday morning?  I have a meeting with
  another team"
- "When you get a chance in the morning please approve / merge!"
- "Can you approve these 2 stg PRs for the v1.4 release?"
- "Can you look at this guy please!"
- "Hey who owns the billing service?  is that in the platform repo?"

Status:
- "Autoscaling soak looks good for enable on monday!"
- "I added bulk re-apply in the admin dashboard rolling that out then I can work with infra
  to get it into prod tomorrow / this week!"
- "And then I am finalizing that cost dashboard - do you want calculated pricing per service?"
- "Getting autoscaling finalized I think got some tweaks validating in stage now"

Opinions:
- "Yeah I do think we want to keep more complicated building OUT of the browser for now.
  Like quick things demos showcase etc can be done via browser.  But with non technical
  people building whatever massive system in browser via assistant could be 1. expensive
  2. complex and buggy which makes it our problem"
- "No no this will be behind the scenes there won't be template selection the assistant will
  pick based off the details of the session"
- "Gooood morning!\nNo one shows up to the afternoon sync so I think maybe we kill it :shrug:"
- "Yeah this is just a fancy way of provisioning keys I like it"

Warmth:
- "Hello hello!  Thank you for the introductions!  I am also new to the group!"
- "Woohoo!  Thank you!"
- "Log off!!! It's late"
- "Thank you :pray:"
- "I don't have perms to merge on that repo :slightly_smiling_face:"

Outreach (Jade's approved finals):
- "Hey!  I'd love to take you up on that call from a while back. Curious about the outreach
  you're doing and how I can help!" (to a PM on another team; Jade's own edit)
- "Hey!  Saw your conference post, very cool. Still happy to do that walkthrough whenever
  you're back, just let me know!" (to a partner contact who skipped the meeting)

Traits these show:
- Opens with "Yeah"/"Yes"/"So"/"And"/"Oh"/"Well"/"Hey" and gets straight to it.
- "Like ..." as the connector when restating his mental model to check it.
- Chains 2-3 related questions in one message instead of one per message.
- Quick inline enumerations ("1. expensive 2. complex and buggy"), not bullet formatting.
- Friendly and upbeat with people, even on a plain status line.
- Typos, missing punctuation and dropped apostrophes (didnt, thats) are typing speed. NEVER
  reproduce them deliberately, just don't over-polish structure.
- Confirms understanding by restating it as a question ("the setup wizard is in the
  dashboard right?").
