(** Pure, deterministic rule evaluator.

    This module contains zero IO — it takes immutable inputs and produces
    immutable outputs. The evaluator is the core of Match Circus and
    demonstrates OCaml's strengths: exhaustive pattern matching over
    algebraic types, immutable data flow, and explicit error modeling. *)

open Types

(** Pretty-print a value for display in traces and error messages. *)
let show_value = function
  | String s -> Printf.sprintf "%S" s
  | Int n -> string_of_int n
  | Float f -> Printf.sprintf "%.2f" f
  | Bool b -> string_of_bool b
  | List vs ->
    let inner =
      List.map
        (function
          | String s -> Printf.sprintf "%S" s
          | Int n -> string_of_int n
          | Float f -> Printf.sprintf "%.2f" f
          | Bool b -> string_of_bool b
          | List _ -> "[...]")
        vs
    in
    "[" ^ String.concat ", " inner ^ "]"

(** Pretty-print a comparison operator. *)
let show_op = function
  | Eq -> "="
  | Neq -> "≠"
  | Gt -> ">"
  | Gte -> "≥"
  | Lt -> "<"
  | Lte -> "≤"
  | Contains -> "contains"
  | OneOf -> "one of"

(** Compare two values for ordering. Returns [None] if the types are
    incompatible (e.g. comparing a String to an Int). This is intentionally
    a total function that signals failure via [Option] rather than raising. *)
let compare_values (a : value) (b : value) : int option =
  match a, b with
  | Int x, Int y -> Some (Int.compare x y)
  | Float x, Float y -> Some (Float.compare x y)
  | Int x, Float y -> Some (Float.compare (float_of_int x) y)
  | Float x, Int y -> Some (Float.compare x (float_of_int y))
  | String x, String y -> Some (String.compare x y)
  | Bool x, Bool y -> Some (Bool.compare x y)
  | _ -> None

(** Check whether [actual] satisfies [op expected].
    Returns [Ok ()] on success, [Error reason] on failure.
    Every branch is exhaustive — adding a new operator or value variant
    forces the compiler to demand a handler here. *)
let check_condition_value (op : comparison) (actual : value) (expected : value)
    : (unit, string) result =
  match op with
  | Eq -> (
    match compare_values actual expected with
    | Some 0 -> Ok ()
    | Some _ ->
      Error
        (Printf.sprintf "%s does not equal %s" (show_value actual)
           (show_value expected))
    | None ->
      Error
        (Printf.sprintf "cannot compare %s with %s" (show_value actual)
           (show_value expected)))
  | Neq -> (
    match compare_values actual expected with
    | Some 0 ->
      Error
        (Printf.sprintf "%s should not equal %s" (show_value actual)
           (show_value expected))
    | Some _ -> Ok ()
    (* Incompatible types are inherently not-equal — this is intentional. *)
    | None -> Ok ())
  | Gt -> (
    match compare_values actual expected with
    | Some n when n > 0 -> Ok ()
    | Some _ ->
      Error
        (Printf.sprintf "%s is not greater than %s" (show_value actual)
           (show_value expected))
    | None ->
      Error
        (Printf.sprintf "cannot compare %s with %s" (show_value actual)
           (show_value expected)))
  | Gte -> (
    match compare_values actual expected with
    | Some n when n >= 0 -> Ok ()
    | Some _ ->
      Error
        (Printf.sprintf "%s is not ≥ %s" (show_value actual)
           (show_value expected))
    | None ->
      Error
        (Printf.sprintf "cannot compare %s with %s" (show_value actual)
           (show_value expected)))
  | Lt -> (
    match compare_values actual expected with
    | Some n when n < 0 -> Ok ()
    | Some _ ->
      Error
        (Printf.sprintf "%s is not less than %s" (show_value actual)
           (show_value expected))
    | None ->
      Error
        (Printf.sprintf "cannot compare %s with %s" (show_value actual)
           (show_value expected)))
  | Lte -> (
    match compare_values actual expected with
    | Some n when n <= 0 -> Ok ()
    | Some _ ->
      Error
        (Printf.sprintf "%s is not ≤ %s" (show_value actual)
           (show_value expected))
    | None ->
      Error
        (Printf.sprintf "cannot compare %s with %s" (show_value actual)
           (show_value expected)))
  | Contains -> (
    match actual, expected with
    | String haystack, String needle ->
      let hay = String.lowercase_ascii haystack in
      let ndl = String.lowercase_ascii needle in
      if
        String.length ndl <= String.length hay
        && (let found = ref false in
            for i = 0 to String.length hay - String.length ndl do
              if String.sub hay i (String.length ndl) = ndl then found := true
            done;
            !found)
      then Ok ()
      else
        Error
          (Printf.sprintf "%S does not contain %S" haystack needle)
    | List items, _ ->
      if List.exists (fun v -> compare_values v expected = Some 0) items then
        Ok ()
      else
        Error
          (Printf.sprintf "%s does not contain %s" (show_value actual)
             (show_value expected))
    | _ ->
      Error
        (Printf.sprintf "contains not supported for %s" (show_value actual)))
  | OneOf -> (
    match expected with
    | List options ->
      if List.exists (fun v -> compare_values actual v = Some 0) options then
        Ok ()
      else
        Error
          (Printf.sprintf "%s is not one of %s" (show_value actual)
             (show_value expected))
    | _ ->
      Error
        (Printf.sprintf "one_of requires a list, got %s"
           (show_value expected)))

(** Evaluate a single condition against the input map.
    Returns a [condition_result] — never raises. *)
let eval_condition (inputs : (string * value) list) (cond : condition)
    : condition_result =
  match List.assoc_opt cond.field inputs with
  | None -> FieldMissing { field = cond.field }
  | Some actual -> (
    match check_condition_value cond.op actual cond.expected with
    | Ok () ->
      Passed { field = cond.field; actual; expected = cond.expected }
    | Error reason ->
      Failed { field = cond.field; actual; expected = cond.expected; reason })

(** Evaluate a single rule against inputs.
    The [match_mode] determines whether all or any conditions must pass. *)
let eval_rule (inputs : (string * value) list) (rule : rule) : rule_result =
  let condition_results = List.map (eval_condition inputs) rule.conditions in
  let passed cr =
    match cr with
    | Passed _ -> true
    | Failed _ | FieldMissing _ -> false
  in
  let is_match =
    match rule.match_mode with
    | All -> List.for_all passed condition_results
    | Any -> List.exists passed condition_results
  in
  if is_match then Matched { rule; condition_results }
  else NotMatched { rule; condition_results }

(** Evaluate all rules against inputs using first-match semantics.
    Returns a complete [eval_trace] with:
    - the final decision (if any rule matched)
    - which rule matched
    - ordered per-rule results (trace order = rule definition order)

    This function is pure and deterministic: same inputs, same rules,
    same trace — always. *)
let evaluate (rules : rule list) (inputs : (string * value) list) : eval_trace =
  let rule_results = List.map (eval_rule inputs) rules in
  let first_match =
    List.find_opt
      (function Matched _ -> true | NotMatched _ -> false)
      rule_results
  in
  match first_match with
  | Some (Matched { rule; _ }) ->
    { decision = Some rule.outcome; matched_rule = Some rule; rule_results }
  | _ -> { decision = None; matched_rule = None; rule_results }
