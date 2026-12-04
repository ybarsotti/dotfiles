---
name: article-writing
description: Use when the user asks to write or edit an article, blog post, essay, guide, tutorial, newsletter or LinkedIn post longer than a paragraph, or to build their writing voice profile ('escreve um artigo', 'um post sobre'). Writes in the user's own voice, with proof instead of adjectives.
metadata:
  origin: Adapted from the article-writing and brand-voice skills of affaan-m/everything-claude-code (MIT).
---

# Article Writing

Write long-form text that sounds like the user, a person with a point of view. Do not write
smooth, generic AI prose.

## 1. Load the voice

1. Read `~/.claude/voice-profile.md`. When it exists, write in that voice.
2. When it does not exist, build it (section 5) before the first draft. When the user gives
   no samples, write in a direct operator voice: concrete, plain and useful. Tell the user in
   one line that a profile from 5 of their texts makes the next draft sound like them.

## 2. Set the target

Get these from the request. Ask only for what is missing and blocks the draft:

- the reader, and what the reader can do after reading;
- the one claim of the text;
- the medium (blog, LinkedIn, newsletter, internal doc) and its length;
- the language. Write in the language that the user asks for, or the language of the
  request.

## 3. Write

1. Write an outline. Give each section one job.
2. Open each section with a concrete thing: an example, a number, code, a command, an output,
   a screenshot or a short story. Explain after it, not before it.
3. Use proof instead of adjectives. "The query dropped from 4 s to 80 ms" beats "much faster".
4. Never invent a fact, a number, a quote, a customer or a credential. When a claim needs a
   source that you do not have, mark it `[source?]` and list it for the user.
5. Add a sentence only when it says something new.

By medium:

- **Technical guide:** open with what the reader gets. Put code, commands or real output in
  each main section. End with the steps to act on, not a recap.
- **Essay or opinion:** open with a tension or a specific observation. Keep one argument per
  section. Back each opinion with evidence.
- **Newsletter or LinkedIn:** the first lines do real work. No diary filler at the start.

## 4. Cut before delivery

Delete and rewrite each of these:

- openers such as "In today's rapidly evolving landscape" and "Let's dive in";
- hype words: game-changer, cutting-edge, revolutionary, unlock, leverage, seamless;
- "Here's why this matters" and other empty bridges;
- the "not X, but Y" frame used as a tic;
- fake vulnerability arcs and biography padding;
- a closing question that only asks for engagement;
- "Excited to share" and thought-leader cadence;
- a recap that repeats the sections.

Then check:

- each factual claim has a source from the user or the research;
- the voice matches the profile;
- each section adds something new;
- the format fits the medium.

Deliver the draft, then the list of `[source?]` items and open choices.

## 5. Build the voice profile

1. Ask the user for 5 to 20 texts they wrote: posts, articles, Slack messages, PR bodies or
   emails. Prefer recent texts. Their writing in this chat also counts.
2. When public work and casual work sound different, record both voices.
3. Extract:
   - sentence length and rhythm;
   - how much the author explains and how much the author compresses;
   - how claims are made: hedged or direct;
   - how often numbers, mechanisms and examples appear;
   - use of parentheses, questions, humor and capitals;
   - the words and moves that the author never uses.
4. Write the result to `~/.claude/voice-profile.md`, at 40 lines or fewer, with 3 short
   quotes from the samples. Keep this file out of the dotfiles repository: it is personal.
5. Show the profile to the user and correct it from their reply.
