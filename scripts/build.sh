#!/bin/sh
set -eu

mkdir -p dist
blood build cli.main -o ./dist/payforge-cli
blood build quickstart.main -o ./dist/payforge-quickstart

# Offline example from the README. Uses a fake transport and a fixture key.
./dist/payforge-quickstart | grep -F "prod_NWjs8kKbJWmuuc"

# CLI help must work without credentials or network access.
./dist/payforge-cli --help | grep -F "test mode only"
