{ lib, headless, ... }:

{
  imports =
  [
    ./base
    ./services
    ./security
    ./user
    ../theme
  ]
  ++ lib.optionals (!headless) [ ./desktop ];
}
