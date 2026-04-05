(** HTML views for Match Circus.

    Uses TyXML for type-safe HTML generation — the compiler catches
    malformed markup at build time. Views are pure functions from
    domain data to HTML; no side effects. *)

open Tyxml.Html
open Match_circus_core.Types
open Match_circus_core.Evaluator
open Match_circus_core.Codec

(** CSS styles inlined for zero-dependency deployment. *)
let styles =
  {css|
    :root {
      --bg: #fdfdfc;
      --fg: #0f0f0e;
      --dim: #57534e;
      --faint: #78716c;
      --line: #e7e5e4;
      --surface: #ffffff;
      --ink: #ec6a37;
      --ink-soft: #fff4ef;
      --ink-deep: #c2410c;
      --ok: #059669;
      --ok-soft: #ecfdf5;
      --no: #e11d48;
      --no-soft: #fff1f2;
      --hold: #d97706;
      --hold-soft: #fffbeb;
      --mono: "SF Mono", ui-monospace, "Cascadia Mono", "Fira Code", monospace;
      --sans: "Inter", -apple-system, BlinkMacSystemFont, "Segoe UI", system-ui, sans-serif;
      --r: 6px;
    }
    *, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      font-family: var(--sans);
      background: var(--bg);
      color: var(--fg);
      line-height: 1.55;
      min-height: 100vh;
      -webkit-font-smoothing: antialiased;
    }
    .container { max-width: 820px; margin: 0 auto; padding: 3rem 1.5rem 2rem; }

    /* ── Header ── */
    header { margin-bottom: 2rem; }
    header h1 {
      font-size: 1.5rem;
      font-weight: 800;
      letter-spacing: -0.035em;
      line-height: 1.2;
    }
    header h1 span { color: var(--ink); }
    header p {
      color: var(--dim);
      font-size: 0.85rem;
      margin-top: 0.3rem;
      max-width: 42ch;
    }

    /* ── Scenario Nav ── */
    .scenarios {
      display: flex;
      gap: 6px;
      flex-wrap: wrap;
      margin-bottom: 1.5rem;
    }
    .scenarios a {
      padding: 0.35rem 0.75rem;
      border-radius: var(--r);
      text-decoration: none;
      font-size: 0.78rem;
      font-weight: 600;
      letter-spacing: -0.01em;
      color: var(--dim);
      background: transparent;
      border: 1.5px solid var(--line);
      transition: all 0.12s ease;
    }
    .scenarios a:hover {
      border-color: var(--ink);
      color: var(--ink);
      background: var(--ink-soft);
    }
    .scenarios a.active {
      background: var(--fg);
      color: var(--bg);
      border-color: var(--fg);
    }

    /* ── Card ── */
    .card {
      background: var(--surface);
      border: 1.5px solid var(--line);
      border-radius: calc(var(--r) + 2px);
      padding: 1.25rem 1.5rem;
      margin-bottom: 1rem;
    }
    .card h2 {
      font-size: 0.95rem;
      font-weight: 700;
      letter-spacing: -0.02em;
      margin-bottom: 0.15rem;
    }
    .card .description {
      color: var(--dim);
      font-size: 0.82rem;
      margin-bottom: 1rem;
      line-height: 1.5;
    }

    /* ── Input Grid ── */
    .input-grid {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 0.6rem;
    }
    @media (max-width: 600px) { .input-grid { grid-template-columns: 1fr; } }
    .field label {
      display: block;
      font-family: var(--mono);
      font-size: 0.72rem;
      font-weight: 600;
      margin-bottom: 0.2rem;
      color: var(--fg);
      letter-spacing: -0.01em;
    }
    .field label .type-hint {
      font-weight: 400;
      color: var(--faint);
    }
    .field input {
      width: 100%;
      padding: 0.4rem 0.6rem;
      border: 1.5px solid var(--line);
      border-radius: var(--r);
      font-size: 0.82rem;
      font-family: var(--mono);
      background: var(--bg);
      color: var(--fg);
      transition: border-color 0.12s, box-shadow 0.12s;
    }
    .field input:focus {
      outline: none;
      border-color: var(--ink);
      box-shadow: 0 0 0 2.5px var(--ink-soft);
    }

    /* ── Actions ── */
    .actions {
      display: flex;
      gap: 0.5rem;
      margin-top: 1rem;
    }
    button, .btn {
      padding: 0.45rem 1rem;
      border-radius: var(--r);
      font-size: 0.82rem;
      font-weight: 700;
      cursor: pointer;
      border: 1.5px solid transparent;
      transition: all 0.12s ease;
      text-decoration: none;
      display: inline-block;
      letter-spacing: -0.01em;
    }
    button[type="submit"] {
      background: var(--fg);
      color: var(--bg);
    }
    button[type="submit"]:hover {
      background: var(--ink-deep);
    }
    .btn-secondary {
      background: transparent;
      color: var(--dim);
      border-color: var(--line);
    }
    .btn-secondary:hover {
      color: var(--fg);
      border-color: var(--fg);
    }

    /* ── Decision Banner ── */
    .decision-banner {
      padding: 0.85rem 1rem;
      border-radius: var(--r);
      font-weight: 700;
      font-size: 0.9rem;
      margin-bottom: 1.25rem;
      letter-spacing: -0.02em;
      border-left: 3.5px solid;
    }
    .decision-banner.matched {
      background: var(--ok-soft);
      color: var(--ok);
      border-left-color: var(--ok);
    }
    .decision-banner.no-match {
      background: var(--hold-soft);
      color: var(--hold);
      border-left-color: var(--hold);
    }
    .decision-banner .rule-name {
      font-weight: 500;
      font-size: 0.78rem;
      opacity: 0.8;
      display: block;
      margin-top: 0.1rem;
    }

    /* ── Trace ── */
    .trace { list-style: none; }
    .trace-item {
      border: 1.5px solid var(--line);
      border-radius: var(--r);
      margin-bottom: 0.5rem;
      overflow: hidden;
    }
    .trace-header {
      padding: 0.55rem 0.85rem;
      display: flex;
      align-items: center;
      gap: 0.6rem;
      font-weight: 600;
      font-size: 0.82rem;
      letter-spacing: -0.01em;
    }
    .trace-header .badge {
      padding: 0.1rem 0.45rem;
      border-radius: 3px;
      font-family: var(--mono);
      font-size: 0.62rem;
      font-weight: 700;
      text-transform: uppercase;
      letter-spacing: 0.06em;
      flex-shrink: 0;
    }
    .badge-match { background: var(--ok-soft); color: var(--ok); }
    .badge-skip { background: var(--no-soft); color: var(--no); }
    .trace-body {
      padding: 0.5rem 0.85rem 0.65rem;
      border-top: 1px solid var(--line);
      background: var(--bg);
    }
    .trace-explanation {
      font-size: 0.78rem;
      color: var(--dim);
      margin-bottom: 0.35rem;
      font-style: italic;
      line-height: 1.45;
    }
    .condition-list {
      list-style: none;
      font-family: var(--mono);
      font-size: 0.76rem;
    }
    .condition-list li {
      padding: 0.15rem 0;
      display: flex;
      align-items: baseline;
      gap: 0.35rem;
    }
    .cond-pass { color: var(--ok); }
    .cond-fail { color: var(--no); }
    .cond-missing { color: var(--hold); }
    .cond-icon { font-weight: 800; width: 1em; text-align: center; flex-shrink: 0; }

    /* ── Footer ── */
    footer {
      text-align: center;
      margin-top: 2.5rem;
      padding-top: 1.25rem;
      border-top: 1px solid var(--line);
      color: var(--faint);
      font-size: 0.72rem;
    }
    footer code {
      font-family: var(--mono);
      background: var(--ink-soft);
      color: var(--ink-deep);
      padding: 0.08rem 0.3rem;
      border-radius: 3px;
      font-size: 0.7rem;
      font-weight: 600;
    }
  |css}

(** Render the scenario picker nav. *)
let scenario_nav (scenarios : scenario list) (active_id : string) =
  div
    ~a:[ a_class [ "scenarios" ] ]
    (List.map
       (fun (s : scenario) ->
         let cls = if s.id = active_id then [ "active" ] else [] in
         a
           ~a:
             [
               a_href ("/?scenario=" ^ s.id);
               a_class cls;
             ]
           [ txt s.name ])
       scenarios)

(** Render the input form for a scenario. *)
let input_form ~csrf_tag (scenario : scenario) (inputs : (string * value) list) =
  let field (name, value) =
    div
      ~a:[ a_class [ "field" ] ]
      [
        label
          ~a:[ a_label_for name ]
          [
            txt name;
            txt " ";
            span ~a:[ a_class [ "type-hint" ] ] [ txt ("(" ^ type_label value ^ ")") ];
          ];
        input
          ~a:
            [
              a_input_type `Text;
              a_name ("input_" ^ name);
              a_id name;
              a_value (value_to_string value);
            ]
          ();
      ]
  in
  form
    ~a:[ a_action "/evaluate"; a_method `Post ]
    [
      Unsafe.data csrf_tag;
      input ~a:[ a_input_type `Hidden; a_name "scenario"; a_value scenario.id ] ();
      div ~a:[ a_class [ "input-grid" ] ] (List.map field inputs);
      div
        ~a:[ a_class [ "actions" ] ]
        [
          button ~a:[ a_button_type `Submit ] [ txt "Run Evaluation" ];
          a
            ~a:
              [
                a_href ("/?scenario=" ^ scenario.id);
                a_class [ "btn"; "btn-secondary" ];
              ]
            [ txt "Reset" ];
        ];
    ]

(** Render a single condition result in the trace. *)
let render_condition_result (cr : condition_result) =
  match cr with
  | Passed { field; actual; expected } ->
    li
      ~a:[ a_class [ "cond-pass" ] ]
      [
        span ~a:[ a_class [ "cond-icon" ] ] [ Unsafe.data "&#x2713;" ];
        txt
          (Printf.sprintf "%s: %s = %s" field (show_value actual)
             (show_value expected));
      ]
  | Failed { field; actual; reason; _ } ->
    li
      ~a:[ a_class [ "cond-fail" ] ]
      [
        span ~a:[ a_class [ "cond-icon" ] ] [ Unsafe.data "&#x2717;" ];
        txt (Printf.sprintf "%s: %s — %s" field (show_value actual) reason);
      ]
  | FieldMissing { field } ->
    li
      ~a:[ a_class [ "cond-missing" ] ]
      [
        span ~a:[ a_class [ "cond-icon" ] ] [ txt "?" ];
        txt (Printf.sprintf "%s: field not found in inputs" field);
      ]

(** Render the evaluation trace. *)
let render_trace (trace : eval_trace) =
  let decision_banner =
    match trace.decision, trace.matched_rule with
    | Some d, Some r ->
      div
        ~a:[ a_class [ "decision-banner"; "matched" ] ]
        [
          txt ("Decision: " ^ d);
          span ~a:[ a_class [ "rule-name" ] ] [ txt ("Matched rule: " ^ r.name) ];
        ]
    | _ ->
      div
        ~a:[ a_class [ "decision-banner"; "no-match" ] ]
        [ txt "No rule matched — no decision could be made." ]
  in
  let trace_items =
    List.mapi
      (fun i rr ->
        let rule, crs, is_match =
          match rr with
          | Matched { rule; condition_results } -> (rule, condition_results, true)
          | NotMatched { rule; condition_results } ->
            (rule, condition_results, false)
        in
        let badge_cls = if is_match then "badge-match" else "badge-skip" in
        let badge_text = if is_match then "Match" else "Skip" in
        li
          ~a:[ a_class [ "trace-item" ] ]
          [
            div
              ~a:[ a_class [ "trace-header" ] ]
              [
                span
                  ~a:[ a_class [ "badge"; badge_cls ] ]
                  [ txt badge_text ];
                txt (Printf.sprintf "#%d %s" (i + 1) rule.name);
              ];
            div
              ~a:[ a_class [ "trace-body" ] ]
              [
                p
                  ~a:[ a_class [ "trace-explanation" ] ]
                  [ txt rule.explanation ];
                (if crs = [] then
                   p
                     ~a:[ a_class [ "trace-explanation" ] ]
                     [ txt "(No conditions — always matches)" ]
                 else
                   ul
                     ~a:[ a_class [ "condition-list" ] ]
                     (List.map render_condition_result crs));
              ];
          ])
      trace.rule_results
  in
  div
    [
      decision_banner;
      h2 [ txt "Evaluation Trace" ];
      p
        ~a:[ a_class [ "description" ] ]
        [
          txt
            "Rules are evaluated top-to-bottom. The first match wins. \
             Here's what happened:";
        ];
      ul ~a:[ a_class [ "trace" ] ] trace_items;
    ]

(** Render the full page layout. *)
let page_layout ~title:page_title (content : _ elt list) =
  let doc =
    html ~a:[ a_lang "en" ]
      (head
         (Tyxml.Html.title (txt page_title))
         [
           meta ~a:[ a_charset "utf-8" ] ();
           meta
             ~a:
               [
                 a_name "viewport";
                 a_content "width=device-width, initial-scale=1";
               ]
             ();
           meta
             ~a:
               [
                 a_name "description";
                 a_content "An interactive decision-lab built in OCaml. Pick a scenario, tweak the inputs, and see which rule matched and why.";
               ]
             ();
           style [ Unsafe.data styles ];
         ])
      (body
         [
           div
             ~a:[ a_class [ "container" ] ]
             (List.concat
                [
                  [
                    header
                      [
                        h1 [ txt "Match "; span [ txt "Circus" ] ];
                        p
                          [
                            txt
                              "An interactive decision-lab. Pick a scenario, \
                               tweak the inputs, and watch the rules evaluate \
                               step by step.";
                          ];
                      ];
                  ];
                  [ main content ];
                  [
                    footer
                      [
                        txt "Built with OCaml + Dream. Powered by ";
                        code [ txt "variants" ];
                        txt " and ";
                        code [ txt "pattern matching" ];
                        txt ". Zero JavaScript required.";
                      ];
                  ];
                ]);
         ])
  in
  Format.asprintf "%a" (Tyxml.Html.pp ()) doc

(** Render the main scenario page (no evaluation yet). *)
let scenario_page ~csrf_tag (scenarios : scenario list) (active : scenario) =
  page_layout ~title:("Match Circus — " ^ active.name)
    [
      scenario_nav scenarios active.id;
      div
        ~a:[ a_class [ "card" ] ]
        [
          h2 [ txt active.name ];
          p ~a:[ a_class [ "description" ] ] [ txt active.description ];
          input_form ~csrf_tag active active.inputs;
        ];
    ]

(** Render the results page after evaluation. *)
let result_page ~csrf_tag (scenarios : scenario list) (scenario : scenario)
    (inputs : (string * value) list) (trace : eval_trace) =
  page_layout ~title:("Match Circus — Results")
    [
      scenario_nav scenarios scenario.id;
      div
        ~a:[ a_class [ "card" ] ]
        [
          h2 [ txt scenario.name ];
          p ~a:[ a_class [ "description" ] ] [ txt scenario.description ];
          input_form ~csrf_tag scenario inputs;
        ];
      div ~a:[ a_class [ "card" ] ] [ render_trace trace ];
    ]
