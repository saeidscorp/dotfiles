
.PHONY: bootstrap
bootstrap:
	nix --extra-experimental-features "nix-command flakes" run .

.PHONY: update
update:
	home-manager switch --flake .#main

.PHONY: clean
clean:
	nix-collect-garbage -d

