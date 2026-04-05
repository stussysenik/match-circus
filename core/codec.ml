(** Value parsing and serialization.

    Converts between string representations (from HTML forms / URLs)
    and the typed [Types.value] domain. Uses [result] for explicit
    error handling — no exceptions for expected parse failures. *)

open Types

(** Try to parse a string into a typed [value].
    Attempts each type in order: bool, int, float, list, then string.
    Lists use the format: ["item1", "item2"] or [1, 2, 3]. *)
let parse_value (s : string) : value =
  let s = String.trim s in
  match String.lowercase_ascii s with
  | "true" -> Bool true
  | "false" -> Bool false
  | _ -> (
    match int_of_string_opt s with
    | Some n -> Int n
    | None -> (
      match float_of_string_opt s with
      | Some f -> Float f
      | None ->
        if
          String.length s >= 2
          && s.[0] = '['
          && s.[String.length s - 1] = ']'
        then
          let inner = String.sub s 1 (String.length s - 2) in
          let parts = String.split_on_char ',' inner in
          let items =
            List.map
              (fun p ->
                let p = String.trim p in
                let unquote s =
                  let len = String.length s in
                  if
                    len >= 2
                    && (s.[0] = '"' || s.[0] = '\'')
                    && s.[len - 1] = s.[0]
                  then String.sub s 1 (len - 2)
                  else s
                in
                let p = unquote p in
                match int_of_string_opt p with
                | Some n -> Int n
                | None -> (
                  match float_of_string_opt p with
                  | Some f -> Float f
                  | None -> String p))
              parts
          in
          List items
        else String s))

(** Serialize a [value] back to a human-editable string form. *)
let value_to_string (v : value) : string =
  match v with
  | String s -> s
  | Int n -> string_of_int n
  | Float f ->
    let s = Printf.sprintf "%.2f" f in
    s
  | Bool b -> string_of_bool b
  | List vs ->
    let parts =
      List.map
        (function
          | String s -> Printf.sprintf "\"%s\"" s
          | Int n -> string_of_int n
          | Float f -> Printf.sprintf "%.2f" f
          | Bool b -> string_of_bool b
          | List _ -> "[...]")
        vs
    in
    "[" ^ String.concat ", " parts ^ "]"

(** Describe the type of a value for form labels. *)
let type_label (v : value) : string =
  match v with
  | String _ -> "text"
  | Int _ -> "integer"
  | Float _ -> "decimal"
  | Bool _ -> "true/false"
  | List _ -> "list"
