PYTHON := $(shell command -v python3 || echo python)
VENV := .venv
BIN := $(VENV)/bin

.PHONY: deps serve build gh_deploy

serve:
	$(BIN)/mkdocs serve

deps:
	$(PYTHON) -m venv $(VENV)
	$(BIN)/pip install -r requirements.txt

build:
	$(BIN)/mkdocs build

gh_deploy:
	$(BIN)/mkdocs gh-deploy --force --strict
