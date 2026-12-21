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
- A finding: a `str` for a value that has a closed set of values. Use an enum: Python
  `StrEnum` (or `Enum`), TypeScript `enum` or an `as const` object with its derived type, Go a
  named type with constants. A `str` with a format gets a value type (`date`, `Decimal`, a
  value object).
- A finding: a `Literal` or a union of string literals for a closed set that the code uses in
  more than one place. A `Literal` is allowed only for one inline parameter of two or three
  values that nothing else reads.
- A finding: the same names written twice, such as a `Literal` and the keys of a registry
  dict, or two lists of the same values. One enum is the single source. The registry is keyed
  by the enum, and a test fails when the two differ. The values on the wire stay the same.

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

## 5. Collaborators are injected, and logic is decoupled

- A finding: business logic (a service, a rule, a calculation) that builds its own client,
  repository, session or settings, or reads one from a global, a singleton or a service
  locator. Pass it in through a constructor, an argument or the framework's injection point.
- A finding: a decision or calculation in the same body as the query, the call or the write.
  Split it into a pure method of a named type that takes plain values, and a thin shell that does
  the effect. Never a loose module-level function (see the next finding).
- A finding: a module-level function in a file under `services/` (or the service layer of the
  stack). The file holds a service class, and a pure decision is a method on a named type, such
  as a policy or value class. Allowed at module level: routes, tasks and factory constructors.
  Before a push, grep the diff for `^\+def ` and justify each hit. A review checks the same grep.
- A finding: a rule locked inside one caller, with its varying parts hard-coded (one case, one
  format, one list of types), when a second caller exists, is planned, or follows from the
  name. Move the rule behind a function, an interface or a table of cases that the caller
  receives. A new case is then a new entry, and the caller does not change.
- Do not add a DI framework, an interface with one implementation or a factory. A parameter is
  enough. A composition root, an entry point and a script may build their collaborators.

## 6. Shared code stays agnostic of the code that uses it

A core is any code that many others build on: an engine, a runner, a framework layer, a base
class, a shared module or a platform package. A consumer is a specific feature, plugin, block,
handler, provider or domain that runs on it. The core knows only the contract between them: the
ports, the registry and the data types. It never names, imports or branches on one consumer or
one domain. Dependencies point from the consumer to the core, never the other way.
- A finding: a file, class or function in the core named for the domain of one consumer
  (`invoice_readers.py` in an engine package that has a `plugins/billing/` folder). It moves to
  that consumer, or to the module that owns the domain.
- A finding: a domain word, a domain method on a shared object, a domain column or a flag for
  one consumer in core code. The consumer declares what it needs as data on the contract
  (its collaborators, scopes, typed outputs), and the core handles that data generically.
- A finding: the core imports a model, a repository or a service of one domain to do a
  consumer's work. The consumer receives that dependency from the composition root.
- A finding: an `if` or a `match` in the core on the kind of one consumer.
- A repository note such as "engine logic stays in this package" says where engine logic
  lives. It does not allow domain logic in the core.
- Before you add a file to a core, ask which consumer would not need it if the contract were
  right. Then change the contract, not the core.

## How a rule enters this file

When the user corrects the same thing in review or in chat, the agent that heard it adds the
rule here in the same change, with the finding wording above. A rule that lives only in a chat
reply is lost for the next review.
