(** Match Circus web server.

    A thin Dream application that wires HTTP routes to the pure domain
    core. All business logic lives in [Match_circus_core] — this module
    only handles request decoding, response encoding, and logging. *)

open Match_circus_core

(** Parse form inputs from POST body back into typed values.
    Uses the original scenario inputs as a type reference so we can
    coerce form strings to the correct domain types. *)
let parse_form_inputs (scenario : Types.scenario) (form : (string * string) list)
    : (string * Types.value) list =
  List.map
    (fun (name, _original) ->
      let form_key = "input_" ^ name in
      let raw = List.assoc_opt form_key form |> Option.value ~default:"" in
      (name, Codec.parse_value raw))
    scenario.inputs

(** GET / — show the selected scenario (or default to the first). *)
let handle_index request =
  let scenario_id =
    Dream.query request "scenario"
    |> Option.value ~default:(List.hd Scenarios.all).id
  in
  let scenario =
    Scenarios.find_by_id scenario_id
    |> Option.value ~default:(List.hd Scenarios.all)
  in
  let csrf_tag = Dream.csrf_tag request in
  Dream.html (Views.scenario_page ~csrf_tag Scenarios.all scenario)

(** POST /evaluate — run the evaluator and render results. *)
let handle_evaluate request =
  match%lwt Dream.form request with
  | `Ok form ->
    let scenario_id =
      List.assoc_opt "scenario" form |> Option.value ~default:"discount"
    in
    let scenario =
      Scenarios.find_by_id scenario_id
      |> Option.value ~default:(List.hd Scenarios.all)
    in
    let inputs = parse_form_inputs scenario form in
    let trace = Evaluator.evaluate scenario.rules inputs in
    Dream.log "Evaluated scenario=%s decision=%s" scenario_id
      (Option.value ~default:"none" trace.decision);
    Dream.html (Views.result_page ~csrf_tag:(Dream.csrf_tag request) Scenarios.all scenario inputs trace)
  | _ ->
    Dream.log "Form parse error";
    Dream.html ~status:`Bad_Request
      (Views.scenario_page ~csrf_tag:(Dream.csrf_tag request) Scenarios.all (List.hd Scenarios.all))

let () =
  Dream.run ~port:8080 ~interface:"127.0.0.1"
  @@ Dream.logger
  @@ Dream.memory_sessions
  @@ Dream.router
       [
         Dream.get "/" handle_index;
         Dream.post "/evaluate" handle_evaluate;
       ]
