# Non-Python Jupyter kernels (R, Rust), each with its kernelspec in
# ~/.local/share/jupyter/kernels so every Jupyter frontend finds them:
#   jotter --kernel ir notebook.ipynb     (also: rust)
# Names are the ones each kernel's own installer registers, so notebooks
# saved by other frontends resolve. Julia lives in jotter's flake instead:
# `nix develop ~/repos/jotter#julia`.
{ pkgs, ... }:
let
  rEnv = pkgs.rWrapper.override { packages = with pkgs.rPackages; [ IRkernel ]; };
  kernelspec = name: spec: {
    name = "jupyter/kernels/${name}/kernel.json";
    value.text = builtins.toJSON spec;
  };
in {
  home.packages = [ rEnv pkgs.evcxr ];

  xdg.dataFile = builtins.listToAttrs [
    (kernelspec "ir" {
      argv = [ "${rEnv}/bin/R" "--slave" "-e" "IRkernel::main()" "--args" "{connection_file}" ];
      display_name = "R";
      language = "R";
    })
    (kernelspec "rust" {
      argv = [ "${pkgs.evcxr}/bin/evcxr_jupyter" "--control_file" "{connection_file}" ];
      display_name = "Rust";
      language = "rust";
      interrupt_mode = "message";
    })
  ];
}
