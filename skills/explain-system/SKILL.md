---
name: explain-system
description: Trace and teach an existing system flow or business-domain behavior from code. Use when asked how something works, why a decision was made, or to understand complex backend/frontend interactions.
---

# Explain system

1. Identify the user's starting question and relevant entry points.
2. Follow the actual path through handlers, services, repositories, persistence, events, external dependencies and UI if applicable.
3. Explain who initiates each step, required preconditions, state changes, possible failures, retry/idempotency behavior, and outputs.
4. Separate verified code behavior from documentation, historical behavior, and hypotheses. Cite paths and symbols when available.
5. Use a short numbered flow, simple text diagram, or state table only if it materially clarifies the explanation.
6. End with: key invariants, where to inspect next, and 2–4 concepts worth understanding deeply.
7. Suggest a reusable knowledge entry only with explicit target and sensitivity classification.

Do not edit code unless the user explicitly asks.
