default:
    @just --list

# fast checks: core logic + CLI behavior (~30s)
test:
    ./scripts/test-core.sh
    ./scripts/smoke-cli.sh

# everything: core + speech + CLI + real-audio fixtures (slow)
test-full:
    ./scripts/smoke.sh

# real-audio fixture checks only (engine changes)
test-fixtures:
    ./scripts/smoke-fixtures.sh

build:
    swift build -c release

# build and copy to ~/.local/bin/scribe
install:
    ./scripts/install-cli.sh

clean:
    swift package clean
