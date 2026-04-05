(** Tests for Match Circus.

    Unit tests verify specific evaluator behavior.
    Property tests prove structural invariants that must hold for ALL inputs. *)

open Match_circus_core
open Match_circus_core.Types

(* ── Helpers ─────────────────────────────────────────────────── *)

let simple_inputs =
  [
    ("name", String "Alice");
    ("age", Int 30);
    ("score", Float 85.5);
    ("active", Bool true);
    ("tags", List [ String "vip"; String "early" ]);
  ]

let make_rule ?(match_mode = All) name conditions outcome explanation =
  { name; conditions; match_mode; outcome; explanation }

(* ── Unit Tests ──────────────────────────────────────────────── *)

let test_eq_match () =
  let rule =
    make_rule "Name check"
      [ { field = "name"; op = Eq; expected = String "Alice" } ]
      "found" "Exact string match"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "should match Alice" (Some "found") trace.decision

let test_eq_no_match () =
  let rule =
    make_rule "Name check"
      [ { field = "name"; op = Eq; expected = String "Bob" } ]
      "found" "Wrong name"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string)) "should not match" None trace.decision

let test_gt_match () =
  let rule =
    make_rule "Age check"
      [ { field = "age"; op = Gt; expected = Int 25 } ]
      "old enough" "Age > 25"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "should match age > 25" (Some "old enough") trace.decision

let test_contains_list () =
  let rule =
    make_rule "VIP check"
      [ { field = "tags"; op = Contains; expected = String "vip" } ]
      "is vip" "Has vip tag"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "should find vip in tags" (Some "is vip") trace.decision

let test_one_of () =
  let rule =
    make_rule "Name in set"
      [
        {
          field = "name";
          op = OneOf;
          expected = List [ String "Alice"; String "Bob"; String "Charlie" ];
        };
      ]
      "known" "Name is in allowed set"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "should be one of the set" (Some "known") trace.decision

let test_first_match_semantics () =
  let rule1 =
    make_rule "First"
      [ { field = "active"; op = Eq; expected = Bool true } ]
      "first wins" "First rule"
  in
  let rule2 =
    make_rule "Second"
      [ { field = "active"; op = Eq; expected = Bool true } ]
      "second loses" "Second rule"
  in
  let trace = Evaluator.evaluate [ rule1; rule2 ] simple_inputs in
  Alcotest.(check (option string))
    "first match should win" (Some "first wins") trace.decision

let test_any_mode () =
  let rule =
    make_rule ~match_mode:Any "Any match"
      [
        { field = "name"; op = Eq; expected = String "WRONG" };
        { field = "active"; op = Eq; expected = Bool true };
      ]
      "any hit" "At least one matches"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "any mode should match if one passes" (Some "any hit") trace.decision

let test_all_mode_fails_partial () =
  let rule =
    make_rule "All required"
      [
        { field = "name"; op = Eq; expected = String "Alice" };
        { field = "age"; op = Eq; expected = Int 99 };
      ]
      "all" "Both must pass"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "all mode should fail with partial" None trace.decision

let test_missing_field () =
  let rule =
    make_rule "Missing"
      [ { field = "nonexistent"; op = Eq; expected = String "x" } ]
      "found" "Field doesn't exist"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "missing field should not match" None trace.decision;
  match trace.rule_results with
  | [ NotMatched { condition_results = [ FieldMissing { field } ]; _ } ] ->
    Alcotest.(check string) "field name" "nonexistent" field
  | _ -> Alcotest.fail "expected FieldMissing result"

let test_empty_conditions_always_match () =
  let rule = make_rule "Catch-all" [] "default" "No conditions = always match" in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "empty conditions should always match" (Some "default") trace.decision

let test_float_comparison () =
  let rule =
    make_rule "Score check"
      [ { field = "score"; op = Gte; expected = Float 85.5 } ]
      "pass" "Score >= 85.5"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "should match exact float" (Some "pass") trace.decision

let test_cross_type_int_float () =
  let rule =
    make_rule "Cross-type"
      [ { field = "age"; op = Lt; expected = Float 31.0 } ]
      "young" "Int compared with float"
  in
  let trace = Evaluator.evaluate [ rule ] simple_inputs in
  Alcotest.(check (option string))
    "int/float cross comparison" (Some "young") trace.decision

let test_trace_order_matches_rule_order () =
  let rules =
    [
      make_rule "R1"
        [ { field = "name"; op = Eq; expected = String "WRONG" } ]
        "r1" "First";
      make_rule "R2"
        [ { field = "name"; op = Eq; expected = String "Alice" } ]
        "r2" "Second";
      make_rule "R3" [] "r3" "Third";
    ]
  in
  let trace = Evaluator.evaluate rules simple_inputs in
  let names =
    List.map
      (fun rr ->
        match rr with
        | Matched { rule; _ } -> rule.name
        | NotMatched { rule; _ } -> rule.name)
      trace.rule_results
  in
  Alcotest.(check (list string))
    "trace order = rule order" [ "R1"; "R2"; "R3" ] names

(* ── Scenario smoke tests ────────────────────────────────────── *)

let test_scenario_discount () =
  let s = Scenarios.discount_eligibility in
  let trace = Evaluator.evaluate s.rules s.inputs in
  Alcotest.(check (option string))
    "discount default" (Some "20% off + free shipping") trace.decision

let test_scenario_ticket () =
  let s = Scenarios.ticket_routing in
  let trace = Evaluator.evaluate s.rules s.inputs in
  Alcotest.(check (option string))
    "ticket default" (Some "Route to Billing Specialists") trace.decision

let test_scenario_flag () =
  let s = Scenarios.feature_flag in
  let trace = Evaluator.evaluate s.rules s.inputs in
  Alcotest.(check (option string))
    "flag default" (Some "Flag ON (beta cohort)") trace.decision

let test_scenario_order () =
  let s = Scenarios.order_review in
  let trace = Evaluator.evaluate s.rules s.inputs in
  Alcotest.(check (option string))
    "order default" (Some "APPROVE with standard checks") trace.decision

(* ── Codec tests ─────────────────────────────────────────────── *)

let test_parse_int () =
  Alcotest.(check bool) "parse int" true (Codec.parse_value "42" = Int 42)

let test_parse_float () =
  Alcotest.(check bool)
    "parse float" true (Codec.parse_value "3.14" = Float 3.14)

let test_parse_bool () =
  Alcotest.(check bool) "parse true" true (Codec.parse_value "true" = Bool true);
  Alcotest.(check bool)
    "parse false" true (Codec.parse_value "false" = Bool false)

let test_parse_list () =
  match Codec.parse_value "[\"a\", \"b\"]" with
  | List [ String "a"; String "b" ] -> ()
  | _ -> Alcotest.fail "expected list of strings"

let test_roundtrip_string () =
  let v = String "hello" in
  let s = Codec.value_to_string v in
  Alcotest.(check bool) "roundtrip" true (Codec.parse_value s = v)

(* ── Property Tests (QCheck) ─────────────────────────────────── *)

(** Generator for random values. *)
let gen_value =
  QCheck.Gen.(
    frequency
      [
        (3, map (fun s -> String s) (string_size ~gen:printable (int_range 0 20)));
        (3, map (fun n -> Int n) (int_range (-1000) 1000));
        (2, map (fun f -> Float f) (float_range (-1000.0) 1000.0));
        (2, map (fun b -> Bool b) bool);
      ])

(** Generator for random inputs (list of field-value pairs). *)
let gen_inputs =
  QCheck.Gen.(
    list_size (int_range 1 5)
      (pair (string_size ~gen:printable (int_range 1 10)) gen_value))

(** Generator for a random condition referencing one of the input fields. *)
let gen_condition fields =
  QCheck.Gen.(
    let* field = oneofl fields in
    let* op = oneofl [ Eq; Neq; Gt; Gte; Lt; Lte ] in
    let* expected = gen_value in
    return { field; op; expected })

(** Generator for a random rule with conditions over the given fields. *)
let gen_rule fields =
  QCheck.Gen.(
    let* name = string_size ~gen:printable (int_range 1 15) in
    let* n_conds = int_range 0 4 in
    let* conditions = list_repeat n_conds (gen_condition fields) in
    let* match_mode = oneofl [ All; Any ] in
    let* outcome = string_size ~gen:printable (int_range 1 10) in
    return
      {
        name;
        conditions;
        match_mode;
        outcome;
        explanation = "auto-generated";
      })

(** INVARIANT 1: Evaluation is deterministic.
    Same rules + same inputs = same result, always. *)
let prop_deterministic =
  QCheck.Test.make ~count:200 ~name:"evaluation is deterministic"
    QCheck.(make Gen.(pair gen_inputs (list_size (int_range 1 5) (gen_rule [ "a"; "b"; "c" ]))))
    (fun (inputs, rules) ->
      let t1 = Evaluator.evaluate rules inputs in
      let t2 = Evaluator.evaluate rules inputs in
      t1.decision = t2.decision
      && List.length t1.rule_results = List.length t2.rule_results)

(** INVARIANT 2: Trace length = rule count.
    Every rule produces exactly one trace entry. *)
let prop_trace_length =
  QCheck.Test.make ~count:200 ~name:"trace length equals rule count"
    QCheck.(make Gen.(pair gen_inputs (list_size (int_range 0 8) (gen_rule [ "x"; "y" ]))))
    (fun (inputs, rules) ->
      let trace = Evaluator.evaluate rules inputs in
      List.length trace.rule_results = List.length rules)

(** INVARIANT 3: First-match semantics — if there's a decision,
    it comes from the first Matched entry in the trace. *)
let prop_first_match =
  QCheck.Test.make ~count:200 ~name:"decision matches first Matched rule"
    QCheck.(make Gen.(pair gen_inputs (list_size (int_range 1 6) (gen_rule [ "a"; "b" ]))))
    (fun (inputs, rules) ->
      let trace = Evaluator.evaluate rules inputs in
      match trace.decision with
      | None ->
        List.for_all
          (function Matched _ -> false | NotMatched _ -> true)
          trace.rule_results
      | Some d -> (
        let first =
          List.find_opt
            (function Matched _ -> true | NotMatched _ -> false)
            trace.rule_results
        in
        match first with
        | Some (Matched { rule; _ }) -> rule.outcome = d
        | _ -> false))

(** INVARIANT 4: Empty conditions always match. *)
let prop_empty_conditions_match =
  QCheck.Test.make ~count:100 ~name:"empty conditions always match"
    QCheck.(make gen_inputs)
    (fun inputs ->
      let rule =
        {
          name = "catch-all";
          conditions = [];
          match_mode = All;
          outcome = "default";
          explanation = "test";
        }
      in
      let trace = Evaluator.evaluate [ rule ] inputs in
      trace.decision = Some "default")

(* ── Test runner ─────────────────────────────────────────────── *)

let () =
  let qcheck_to_alcotest =
    List.map QCheck_alcotest.to_alcotest
  in
  Alcotest.run "match_circus"
    [
      ( "evaluator",
        [
          Alcotest.test_case "eq match" `Quick test_eq_match;
          Alcotest.test_case "eq no match" `Quick test_eq_no_match;
          Alcotest.test_case "gt match" `Quick test_gt_match;
          Alcotest.test_case "contains list" `Quick test_contains_list;
          Alcotest.test_case "one_of" `Quick test_one_of;
          Alcotest.test_case "first match semantics" `Quick
            test_first_match_semantics;
          Alcotest.test_case "any mode" `Quick test_any_mode;
          Alcotest.test_case "all mode fails partial" `Quick
            test_all_mode_fails_partial;
          Alcotest.test_case "missing field" `Quick test_missing_field;
          Alcotest.test_case "empty conditions match" `Quick
            test_empty_conditions_always_match;
          Alcotest.test_case "float comparison" `Quick test_float_comparison;
          Alcotest.test_case "cross-type int/float" `Quick
            test_cross_type_int_float;
          Alcotest.test_case "trace order" `Quick
            test_trace_order_matches_rule_order;
        ] );
      ( "scenarios",
        [
          Alcotest.test_case "discount" `Quick test_scenario_discount;
          Alcotest.test_case "ticket routing" `Quick test_scenario_ticket;
          Alcotest.test_case "feature flag" `Quick test_scenario_flag;
          Alcotest.test_case "order review" `Quick test_scenario_order;
        ] );
      ( "codec",
        [
          Alcotest.test_case "parse int" `Quick test_parse_int;
          Alcotest.test_case "parse float" `Quick test_parse_float;
          Alcotest.test_case "parse bool" `Quick test_parse_bool;
          Alcotest.test_case "parse list" `Quick test_parse_list;
          Alcotest.test_case "roundtrip string" `Quick test_roundtrip_string;
        ] );
      ( "properties",
        qcheck_to_alcotest
          [
            prop_deterministic;
            prop_trace_length;
            prop_first_match;
            prop_empty_conditions_match;
          ] );
    ]
