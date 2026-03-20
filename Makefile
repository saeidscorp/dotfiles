
.PHONY: update
update:
	home-manager switch --flake .#main

.PHONY: clean
clean:
	nix-collect-garbage -d

