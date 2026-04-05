# Match Circus

An interactive decision-lab built in OCaml. Pick a scenario, tweak the inputs, run the evaluation, and see exactly which rule matched and why — step by step.

**Match Circus** helps you prototype and understand rule-based decisions: support ticket routing, discount eligibility, feature flag targeting, order fraud review, and more.

## Quick Start

```bash
# Install dependencies (requires opam)
opam install dream tyxml yojson alcotest qcheck qcheck-alcotest

# Build
dune build

# Run
dune exec web/server.exe

# Open http://localhost:8080
```

## Run Tests

```bash
dune runtest
```

This runs 26 tests: unit tests for the evaluator, scenario smoke tests, codec roundtrip tests, and QCheck property-based tests proving four structural invariants.

## Demo Scenarios

| Scenario | Question | Default Decision |
|----------|----------|------------------|
| **Discount Eligibility** | Can this customer get the discount? | 20% off + free shipping |
| **Ticket Routing** | Where should this support ticket go? | Route to Billing Specialists |
| **Feature Flag** | Should this feature flag turn on? | Flag ON (beta cohort) |
| **Order Review** | Does this order need human review? | APPROVE with standard checks |

Each scenario has 5 rules evaluated in order. The first match wins. Every rule shows its conditions, outcome, and a human-readable explanation.

## Architecture

```
match-circus/
├── core/              Pure domain logic (no IO dependencies)
│   ├── types.ml       Algebraic data types: value, condition, rule, trace
│   ├── evaluator.ml   Deterministic rule evaluator with trace output
│   ├── scenarios.ml   Built-in demo scenarios
│   └── codec.ml       Value parsing/serialization for forms
├── web/               HTTP layer (Dream + TyXML)
│   ├── server.ml      Routes, form decoding, request handling
│   └── views.ml       Type-safe HTML generation with CSS
├── test/              Verification
│   └── test_main.ml   Unit + property-based tests
└── dune-project       Build configuration
```

**Key boundary**: `core/` has zero dependency on Dream, TyXML, or any web library. The evaluator is a pure function: `rule list → (string × value) list → eval_trace`. It can be called from tests, CLI tools, or a completely different frontend without any changes.

## How This Showcases OCaml

### Algebraic Data Types

The domain is modeled entirely with variants and records (`types.ml`):

- `value` — a closed variant (`String | Int | Float | Bool | List`) that ensures every possible input shape is handled
- `comparison` — 8 operators, each a distinct variant, no stringly-typed dispatch
- `condition_result` — `Passed | Failed | FieldMissing`, making it impossible to forget an evaluation outcome
- `rule_result` — `Matched | NotMatched`, carrying the full condition trace
- `match_mode` — `All | Any`, enforcing valid combination semantics at the type level

### Exhaustive Pattern Matching

Every `match` on a variant is exhaustive. Adding a new `value` variant (e.g., `DateTime`) causes compiler errors everywhere it needs handling — in the evaluator, codec, and views. This is the opposite of stringly-typed systems where new types silently fall through.

The evaluator in `evaluator.ml` pattern-matches over `(comparison × value × value)` triples, handling every meaningful combination and producing explicit `Error` results for incompatible types.

### Immutable State Transitions

The evaluation pipeline is a pure fold: `List.map (eval_rule inputs) rules`. No mutation, no shared state, no side effects. The same inputs always produce the same trace. This is proven by the `prop_deterministic` property test running 200 random inputs.

### Modules with Crisp Boundaries

- `Types` — defines the domain vocabulary
- `Evaluator` — pure logic, depends only on `Types`
- `Codec` — serialization, depends only on `Types`
- `Scenarios` — example data, depends only on `Types`
- `Views` — HTML rendering, depends on the above but adds no logic
- `Server` — thin IO shell, wires routes to pure functions

### Result/Error Modeling Without Exceptions

`check_condition_value` returns `(unit, string) result` — never raises. `eval_condition` returns a `condition_result` variant. The evaluator accumulates results via `List.map`, and the trace carries complete success/failure information without any exception-based control flow.

### Pure Functions Separated from IO

The evaluator's signature tells the story:

```ocaml
val evaluate : rule list -> (string * value) list -> eval_trace
```

No `Lwt.t`, no `Dream.request`, no side effects. IO lives exclusively in `server.ml`.

## Property-Based Test Invariants

Four invariants proven with QCheck (200 random inputs each):

1. **Deterministic**: same rules + same inputs = identical trace
2. **Trace completeness**: trace length always equals rule count
3. **First-match semantics**: decision always comes from the first `Matched` entry
4. **Empty catch-all**: rules with no conditions always match

## Tradeoffs & Intentional Minimalism

- **No database**: scenarios are in-memory. This keeps the app stateless and instantly deployable. For persistence, URL query parameters preserve selected scenarios.
- **No JavaScript**: the entire UI is server-rendered HTML with CSS. Forms POST and re-render. This is intentional — it proves the interaction model works without client-side complexity.
- **No CSS framework**: ~120 lines of hand-written CSS with CSS custom properties. The result is clean, responsive, and dependency-free.
- **No auth/sessions**: this is a decision-lab, not a multi-tenant app. Dream's memory sessions are enabled (for future extensibility) but unused.
- **No DSL parser**: rules are defined as OCaml values. A future enhancement could add a text-based rule language, but the typed representation is the point.
- **4 scenarios, not 40**: enough to demonstrate the engine and show variety, not so many that the code becomes scenario-management boilerplate.
