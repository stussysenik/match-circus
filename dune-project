(lang dune 3.0)

(name match_circus)

(generate_opam_files true)

(source
 (github match-circus/match-circus))

(authors "Match Circus")

(maintainers "Match Circus")

(license MIT)

(package
 (name match_circus)
 (synopsis "An interactive decision-lab showcasing OCaml's pattern matching and algebraic types")
 (depends
  (ocaml
   (>= 5.0))
  (dream
   (>= 1.0))
  (tyxml
   (>= 4.5))
  (yojson
   (>= 2.0))
  (alcotest
   (and
    :with-test
    (>= 1.0)))
  (qcheck
   (and
    :with-test
    (>= 0.21)))
  (qcheck-alcotest
   (and
    :with-test
    (>= 0.21)))))
