(** Core domain types for Match Circus.

    This module encodes the entire decision-engine domain using algebraic data
    types. Every possible value, condition, and outcome is represented as a
    variant — the compiler enforces exhaustive handling everywhere. *)

(** A typed value that can appear in scenario inputs or rule conditions.
    Using a closed variant means we know every possible shape at compile time
    and the compiler will warn if we forget to handle one. *)
type value =
  | String of string
  | Int of int
  | Float of float
  | Bool of bool
  | List of value list

(** Comparison operators for rule conditions.
    Each variant maps to exactly one semantics — no stringly-typed operators. *)
type comparison =
  | Eq
  | Neq
  | Gt
  | Gte
  | Lt
  | Lte
  | Contains
  | OneOf

(** A single condition: "field <op> expected".
    Conditions are the atoms of our rule language. *)
type condition = {
  field : string;
  op : comparison;
  expected : value;
}

(** How multiple conditions within a rule combine.
    [All] = every condition must hold.  [Any] = at least one must hold. *)
type match_mode =
  | All
  | Any

(** A named rule with conditions and an outcome.
    Rules are evaluated in order; the first match wins (first-match semantics).
    [explanation] is the human-readable "why" shown in the trace. *)
type rule = {
  name : string;
  conditions : condition list;
  match_mode : match_mode;
  outcome : string;
  explanation : string;
}

(** The result of checking a single condition against the input. *)
type condition_result =
  | Passed of { field : string; actual : value; expected : value }
  | Failed of { field : string; actual : value; expected : value; reason : string }
  | FieldMissing of { field : string }

(** The result of evaluating one rule.
    [Matched] means all/any conditions passed.
    [NotMatched] carries the per-condition trace so the UI can show *why*. *)
type rule_result =
  | Matched of { rule : rule; condition_results : condition_result list }
  | NotMatched of { rule : rule; condition_results : condition_result list }

(** The full evaluation trace: final decision plus the ordered list of
    per-rule results. The trace order always matches the rule definition order. *)
type eval_trace = {
  decision : string option;
  matched_rule : rule option;
  rule_results : rule_result list;
}

(** A scenario bundles a name, description, typed inputs, and an ordered
    rule list. Scenarios are self-contained — no external state needed. *)
type scenario = {
  id : string;
  name : string;
  description : string;
  inputs : (string * value) list;
  rules : rule list;
}
