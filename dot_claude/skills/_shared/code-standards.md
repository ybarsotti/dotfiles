# The user's code standards

The user corrected agents for each rule below more than once, in review comments and in chat.
Every implementer, plan reviewer and code reviewer applies them. A reviewer reports a broken
rule as **HIGH**, with the file and line, and with the fix that the rule names. A rule in this
file is not a matter of taste: do not soften it to MEDIUM or LOW.

The rules apply to the lines that the change adds or edits. Old code that breaks a rule is not
a finding, unless the change copies it.

## 1. Structured data has a named type

- A value with fields gets a named type: a frozen `dataclass`, a `TypedDict`, a Pydantic or
  Ninja schema, a TypeScript `type` or `interface`, a Go `struct`. Reuse the type that the
  repository already has for it.
- A finding: a function that returns or takes `dict`, `dict[str, Any]`, `Mapping[str, Any]`,
  `object`, `Any`, `Record<string, unknown>` or `any` for a value with known fields.
- A finding: a chain of `.get()` calls on a raw payload outside the one function that parses it.
  Parse the payload once, at the edge, into the named type. Treat a malformed field there.
- A finding: a `str` for a value that has a closed set of values or a format. Use an enum, a
  `Literal`, a `date`, a `Decimal` or a value type.

## 2. A domain concept is a value type that owns its rules

An address, a postal code, a money amount, a date range or a carrier status gets its own value
type. That type owns equality, normalization and validation. A service uses the type. A
finding: helpers that normalize or compare raw strings or dicts of a domain concept in a
service. Plan the value type first, then the service.

## 3. Each layer does one job

- **API or endpoint:** authentication and the permission check, at the start of the flow,
  before the service call. Request parsing into the named type.
- **Service:** the business decision. It takes inputs that the API already checked.
- **Repository:** every query. A finding: an ORM query (`.objects`, `.raw(`, `select_for_update`),
  a raw SQL call or a permission check in a service.
- When the repository has a layer rules file, `~/.config/layer-rules/<origin repo name>.json`,
  its rules are part of this section. The `layer-check.sh` hook enforces them after each edit.

## 4. Less code

A change that needs many lines for a small effect explains each block in the plan. A reviewer
asks which block the requirement needs, and reports a block that no requirement needs.
