# Evaluation tests: each case's `uci.settings` must equal `expected`, and each
# entry in `failures` must fail to evaluate.
{ pkgs, evalSettings }:
let
  inherit (pkgs) lib;
  eval = evalSettings pkgs;

  cases = import ./cases.nix;
  failures = import ./failures.nix;

  caseResults = lib.mapAttrs (
    name: c:
    let
      actual = eval { imports = c.modules; };
    in
    {
      ok = actual == c.expected;
      inherit actual;
      inherit (c) expected;
    }
  ) cases;

  failureResults = lib.mapAttrs (
    name: m: !(builtins.tryEval (builtins.deepSeq (eval m) true)).success
  ) failures;

  badCases = lib.filterAttrs (_: r: !r.ok) caseResults;
  badFailures = lib.filterAttrs (_: failed: !failed) failureResults;

  json = name: v: pkgs.writeText "${name}.json" (builtins.toJSON v);
in
pkgs.runCommand "nuci-modules-eval-tests"
  {
    nativeBuildInputs = [ pkgs.jq ];
  }
  ''
    status=0
    ${lib.concatStrings (
      lib.mapAttrsToList (name: r: ''
        echo "FAIL ${name}: settings differ (expected vs actual)"
        diff -u <(jq -S . ${json "${name}-expected" r.expected}) <(jq -S . ${json "${name}-actual" r.actual}) || true
        status=1
      '') badCases
    )}
    ${lib.concatMapStrings (name: ''
      echo "FAIL ${name}: expected an evaluation error, but it evaluated"
      status=1
    '') (lib.attrNames badFailures)}
    echo "${toString (lib.length (lib.attrNames cases))} cases, ${toString (lib.length (lib.attrNames failures))} expected failures"
    [ $status = 0 ] && touch $out
    exit $status
  ''
