LAYER ?= 01-network
DIR   := environments/lab/$(LAYER)

.PHONY: fmt bootstrap init plan apply destroy destroy-all

fmt:
	terraform fmt -recursive

bootstrap:
	terraform -chdir=bootstrap init
	terraform -chdir=bootstrap apply

init:
	terraform -chdir=$(DIR) init

plan:
	terraform -chdir=$(DIR) plan

apply:
	terraform -chdir=$(DIR) apply

destroy:
	terraform -chdir=$(DIR) destroy

destroy-all:
	terraform -chdir=environments/lab/03-compute destroy -auto-approve
	terraform -chdir=environments/lab/01-network destroy -auto-approve
