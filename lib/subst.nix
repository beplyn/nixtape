# subst { name = value; } text: replaces each @name@ with value.
{ lib }:

vars: text:
lib.replaceStrings
  (map (n: "@${n}@") (lib.attrNames vars))
  (map toString (lib.attrValues vars))
  text
